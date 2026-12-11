# 00_write_search_prompt.R
# Writes the instructions (the "prompt") that start an AI web search for starting-biomass
# and landings sources for an Ecopath model. Nothing is searched by this script: it only
# turns your group list and study area into a prompt you give to an AI assistant.
#
# Run from the project folder:
#   Rscript R/00_write_search_prompt.R examples/buzzards-bay     (the worked example)
#   Rscript R/00_write_search_prompt.R systems/my-system         (your own system)
#
# Inputs, in <system folder>/inputs/:
#   study_area.csv  one row: where the model is and what it is for
#   groups.csv      one row per functional group: group, species, description
#                   (the group list SPELL writes, or one you typed yourself)
#
# Outputs, in <system folder>/prompts/:
#   search_prompt.md              paste into any AI assistant that can search the web
#   search_prompt_claude_code.md  the same rules, written for Claude Code, which can run
#                                 several searches at once and save the files for you
#   source_map_blank.csv          empty table with the column names the AI must fill
#   landings_sources_blank.csv    empty table for landings sources
#
# What to check after running: open search_prompt.md. The study area, the base period and
# every one of your groups should appear in it. The console prints the number of groups.

suppressMessages({library(dplyr); library(readr); library(stringr); library(here)})

# 1. Read the inputs ---------------------------------------------------------------------
args <- commandArgs(trailingOnly = TRUE)
sys_dir <- here(if (length(args) == 0) file.path("examples", "buzzards-bay") else args[1])
inp <- file.path(sys_dir, "inputs")
if (!file.exists(file.path(inp, "groups.csv")) || !file.exists(file.path(inp, "study_area.csv"))) {
  stop("Expected groups.csv and study_area.csv in ", inp, ". Copy the files in template/inputs/ to start.")
}
area   <- read_csv(file.path(inp, "study_area.csv"), show_col_types = FALSE, col_types = cols(.default = "c"))
groups <- read_csv(file.path(inp, "groups.csv"), show_col_types = FALSE, col_types = cols(.default = "c"))

need_area   <- c("system_name", "region", "area_km2", "boundary_source", "base_period", "model_purpose")
need_groups <- c("group", "species", "description")
if (length(setdiff(need_area, names(area))) > 0)     stop("study_area.csv is missing: ", paste(setdiff(need_area, names(area)), collapse = ", "))
if (length(setdiff(need_groups, names(groups))) > 0) stop("groups.csv is missing: ", paste(setdiff(need_groups, names(groups)), collapse = ", "))
if (nrow(area) != 1) stop("study_area.csv must have exactly one row.")
groups <- groups |> filter(!is.na(group), group != "")
if (anyDuplicated(groups$group) > 0) stop("Duplicate group names: ", paste(unique(groups$group[duplicated(groups$group)]), collapse = ", "))
val <- function(x, if_missing) if (is.null(x) || is.na(x) || x == "") if_missing else x

# 2. The column names the AI must return ---------------------------------------------------
# Kept in one place so the prompt, the blank tables and 05_check_source_map.R all agree.
source_cols <- c(
  group = "Group name, exactly as in the group list.",
  rank = "1 for the best source you found for this group, 2 for the next, up to 3. Rank by how well the source fits the study area and base period.",
  tier = "A, B, C or D (defined above).",
  data_type = "biomass, density, abundance_only, concentration, cover_or_area, catch_per_effort, published_value, or none.",
  source_name = "Name of the program, data set or paper.",
  source_url_or_doi = "The page you opened, or the DOI. Leave blank only for tier D.",
  office = "The agency office or organization that holds the data. No personal names.",
  years = "Years the data cover, as the source states them (for an ongoing program, write for example 2005-present).",
  spatial_coverage = "Where the data were collected, as the source states it.",
  covers_more_than_study_area = "Start with yes or no. If yes, add how the study area could be separated out.",
  fields_needed = "The variables to download or request (for example catch weight, tow area, lengths).",
  conversion_route = "Each step from these data to g/m2 wet weight. Write TODO for any number you do not have a source for.",
  length_weight_needed = "yes or no: must counts and lengths be turned into weight?",
  published_value = "A number only if the source prints one. Otherwise blank.",
  published_value_unit = "The unit exactly as printed.",
  quote = "A sentence copied word for word from the source that shows the data or value exist. If you could not open the page, start this field with NOT OPENED.",
  locator = "Where the quote is: page, table, section or web page heading.",
  confidence = "high, medium or low, with a few words on why.",
  notes = "Anything a modeler should know: seasonal bias, gear selectivity, access rules. For tier D, list the searches you tried."
)
landings_cols <- c(
  fishery = "Fleet or fishery (for example lobster pot, otter trawl, recreational hook and line).",
  groups_caught = "Group names from the group list that this fishery lands, separated by semicolons. Write none in the group list if it lands none of them.",
  source_name = "Name of the landings program or data set. If you found no landings source for a fishery, write none found and list in notes the searches you tried.",
  source_url = "The page you opened.",
  office = "The agency office that holds the records. No personal names.",
  reporting_area = "The statistical or reporting area the landings are recorded for, and how it relates to the study area.",
  years = "Years available.",
  units = "Units as reported (often pounds).",
  access = "public download, public query tool, or request needed.",
  confidentiality = "Any rule that limits small-cell or vessel-level data, as the source states it.",
  quote = "A sentence copied word for word from the source.",
  locator = "Where the quote is.",
  confidence = "high, medium or low, with a few words on why.",
  notes = "Anything else a modeler should know."
)
col_list <- function(cols) paste0("- `", names(cols), "`: ", cols, collapse = "\n")

# 3. The parts of the prompt ------------------------------------------------------------------
group_lines <- paste0(
  seq_len(nrow(groups)), ". **", groups$group, "**",
  ifelse(is.na(groups$species) | groups$species == "", "", paste0(" (", groups$species, ")")),
  ifelse(is.na(groups$description) | groups$description == "", "", paste0(": ", str_squish(groups$description))),
  collapse = "\n")

study_block <- paste0(
  "- System: ", area$system_name, "\n",
  "- Region: ", area$region, "\n",
  "- Study area: ", area$area_km2, " km2 (boundary: ", area$boundary_source, ")\n",
  "- Base period for the model: ", area$base_period, "\n",
  "- What the model is for: ", area$model_purpose, "\n",
  "- Landings reporting areas already known: ", val(area$landings_reporting_areas, "none yet; please identify them"), "\n",
  "- Fisheries already known: ", val(area$known_fisheries, "none listed; please identify them"))

rules_block <- paste(
  "1. **Never invent, estimate or average a biomass or landings number.** Report a number only when a source prints it, and copy the unit exactly. If a step needs a number you could not find, write TODO for that step.",
  "2. **Observational data come first.** I am looking for the data that are hard to find: monitoring programs, fishery-independent surveys, stock assessments, aerial and acoustic counts, habitat maps, dealer and trip reports. A value taken from another ecosystem model is not an observation; if you list one, mark it tier C and say that it is model-derived.",
  "3. **Open every source before you list it.** Each row needs the address of a page you opened, a sentence copied word for word from it, and where that sentence is. If a page would not open (some agency sites block automated readers), you may still list the source as a lead: start `quote` with NOT OPENED, give any text you saw in search results after those words, and set `confidence` to low. Never present search-result text as a quote from a page you opened.",
  "4. **Say plainly when nothing was found.** If no usable source exists for a group, give it one tier D row with `data_type` none, and list in `notes` the searches you tried. A tier D row is a useful result. Do not fill the gap with a guess or a value from a distant system.",
  "5. **Match the place and the time.** Prefer data collected inside the study area during the base period. If a source covers a larger area or other years, say so in `covers_more_than_study_area` and `years`.",
  "6. **Offices, not people.** Name the office or program that holds the data and its public page. Do not list personal names, personal email addresses or phone numbers.",
  "7. **Do not contact anyone, fill in any form, or log in anywhere.** Only read public pages.",
  sep = "\n")

tiers_block <- paste(
  "- **A, data in hand:** the data are public and can be obtained now, by download or through a public query tool.",
  "- **B, request needed:** the data exist, but an agency or group must be asked for them.",
  "- **C, value from a similar system:** only a published value from another place or time was found. Say which place and why it is comparable. A value for a whole stock or a region much larger than the study area also belongs here; say that it is stock-wide or region-wide.",
  "- **D, none found:** nothing usable was found. In Ecopath the modeler will leave biomass blank and set an ecotrophic efficiency so that Ecopath estimates it.",
  sep = "\n")

search_order <- paste(
  "For each group, look in this order and stop when you have up to three good sources:",
  "1. Monitoring programs and surveys inside the study area (state and local agencies, estuary programs, universities, non-profit monitoring groups).",
  "2. State, provincial and national agency surveys and stock assessments that include the study area.",
  "3. Data repositories and data papers (for example agency data portals, institutional repositories, journals that publish data sets).",
  "4. Peer-reviewed papers and agency reports that print a biomass or density for the study area.",
  "5. Only then, a published value from the nearest comparable system (tier C).",
  "",
  "For landings, find for each fishery: who records commercial landings, who records recreational catch, which reporting or statistical areas cover the study area, what years are available, and what must be requested because of confidentiality rules.",
  sep = "\n")

output_block <- paste0(
  "Return two tables as CSV text, each in its own code block, with exactly these columns in this order.\n\n",
  "**Table 1: `source_map.csv`** (one row per source; every group must have at least one row)\n\n", col_list(source_cols), "\n\n",
  "**Table 2: `landings_sources.csv`** (one row per fishery and source)\n\n", col_list(landings_cols), "\n\n",
  "After the tables, list: (a) the groups that ended in tier D, (b) any group you did not get to, and (c) any page you wanted to read but could not open.")

header <- paste0(
  "# Search prompt: biomass and landings sources for ", area$system_name, "\n\n",
  "Written by SPELL-B (R/00_write_search_prompt.R). ", nrow(groups), " groups.\n\n")

task_block <- paste0(
  "I am building an Ecopath with Ecosim food web model and need to know where a starting biomass for each functional group, and the fisheries landings, can come from. ",
  "Your task is to find the sources and document them. You are not asked to produce the biomass values.\n\n",
  "Biomass will be expressed in g/m2 wet weight (numerically equal to t/km2), and landings in g/m2 per year.")

# 4. Version for any AI assistant ----------------------------------------------------------------
prompt_any <- paste0(
  header,
  "Paste everything below the line into an AI assistant that can search the web. If the reply is cut off, say \"continue with the next groups\". Save the two tables as `source_map.csv` and `landings_sources.csv` in this system's folder, then run `Rscript R/05_check_source_map.R <system folder>`.\n\n---\n\n",
  "## Task\n\n", task_block, "\n\n",
  "## Study area\n\n", study_block, "\n\n",
  "## Rules\n\n", rules_block, "\n\n",
  "## Evidence tiers\n\n", tiers_block, "\n\n",
  "## Where to look\n\n", search_order, "\n\n",
  "## What to return\n\n", output_block, "\n\n",
  if (nrow(groups) > 10) "Work through the list ten groups at a time, in the order given, and tell me where you stopped.\n\n" else "",
  "## Functional groups\n\n", group_lines, "\n")

# 5. Version for Claude Code -------------------------------------------------------------------------
rel_dir <- str_remove(sys_dir, paste0("^", fixed(here()), "/?"))
prompt_cc <- paste0(
  header,
  "Give this file to Claude Code from the project folder, for example: \"Follow ", file.path(rel_dir, "prompts", "search_prompt_claude_code.md"), "\".\n\n---\n\n",
  "## Task\n\n", task_block, "\n\n",
  "## Study area\n\n", study_block, "\n\n",
  "## Rules\n\n", rules_block, "\n\n",
  "## Evidence tiers\n\n", tiers_block, "\n\n",
  "## Where to look\n\n", search_order, "\n\n",
  "## How to run the search\n\n",
  "1. Split the functional groups below into batches of about ten related groups (for example marine mammals and birds, fishes, invertebrates, plants and plankton), plus one batch for landings.\n",
  "2. Start one search agent per batch. Give each agent the Task, Study area, Rules, Evidence tiers and Where to look sections word for word, its own groups, and the column list below.\n",
  "3. When the search agents finish, start one separate checking agent that has not seen their reasoning. It opens the address in every row and confirms that the quote is on that page. Rows that fail are kept, with `confidence` set to low and the reason in `notes`.\n",
  "4. Write the combined tables to `", file.path(rel_dir, "source_map.csv"), "` and `", file.path(rel_dir, "landings_sources.csv"), "`. Do not write any other file outside `", rel_dir, "/`.\n",
  "5. Run `Rscript R/05_check_source_map.R ", rel_dir, "` and report its output.\n",
  "6. Finish with a short report: number of groups in each tier, the tier D groups and what was searched for each, and any page that could not be opened.\n\n",
  "## Columns\n\n",
  "**`source_map.csv`**\n\n", col_list(source_cols), "\n\n",
  "**`landings_sources.csv`**\n\n", col_list(landings_cols), "\n\n",
  "## Functional groups\n\n", group_lines, "\n")

# 6. Write the files -----------------------------------------------------------------------------------
out <- file.path(sys_dir, "prompts"); dir.create(out, showWarnings = FALSE, recursive = TRUE)
writeLines(enc2utf8(prompt_any), file.path(out, "search_prompt.md"), useBytes = TRUE)
writeLines(enc2utf8(prompt_cc),  file.path(out, "search_prompt_claude_code.md"), useBytes = TRUE)
writeLines(paste(names(source_cols), collapse = ","),   file.path(out, "source_map_blank.csv"))
writeLines(paste(names(landings_cols), collapse = ","), file.path(out, "landings_sources_blank.csv"))

cat("System:", area$system_name, "\n")
cat("Groups in the prompt:", nrow(groups), "\n")
cat("Wrote 4 files to", out, "\n")
cat("Next: open search_prompt.md, paste it into an AI assistant with web search, and save its two tables.\n")
