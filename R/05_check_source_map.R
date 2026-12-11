# 05_check_source_map.R
# Checks the source map an AI search returned, before you rely on it. The script does not
# judge whether a source is good; it finds rows that break the rules of the search, so you
# know which rows to open and read yourself.
#
# Run from the project folder:
#   Rscript R/05_check_source_map.R examples/buzzards-bay
#   Rscript R/05_check_source_map.R systems/my-system
#
# Inputs:  <system folder>/inputs/groups.csv and <system folder>/source_map.csv
# Outputs: <system folder>/source_map_check.csv   one row per problem found
#          <system folder>/tier_summary.csv       best tier for each group
#
# What to check after running: the console shows how many groups are in each tier. Every
# group in groups.csv should be counted once. Tier D means no usable source was found; in
# Ecopath, leave that group's biomass blank and set an ecotrophic efficiency.

suppressMessages({library(dplyr); library(readr); library(stringr); library(here)})

args <- commandArgs(trailingOnly = TRUE)
sys_dir <- here(if (length(args) == 0) file.path("examples", "buzzards-bay") else args[1])
map_file <- file.path(sys_dir, "source_map.csv")
if (!file.exists(map_file)) stop("No source_map.csv in ", sys_dir, ". Save the AI's first table there.")
groups <- read_csv(file.path(sys_dir, "inputs", "groups.csv"), show_col_types = FALSE, col_types = cols(.default = "c"))
src    <- read_csv(map_file, show_col_types = FALSE, col_types = cols(.default = "c"))

need <- c("group", "rank", "tier", "data_type", "source_name", "source_url_or_doi", "office", "years",
          "spatial_coverage", "covers_more_than_study_area", "fields_needed", "conversion_route",
          "length_weight_needed", "published_value", "published_value_unit", "quote", "locator",
          "confidence", "notes")
if (length(setdiff(need, names(src))) > 0) stop("source_map.csv is missing columns: ", paste(setdiff(need, names(src)), collapse = ", "))

blank <- function(x) is.na(x) | str_squish(x) == ""
src <- src |> mutate(row = row_number() + 1,                      # line number in the CSV file
                     tier_letter = str_extract(tier, "^[ABCD]"))

# Each check returns the rows that fail it, with a plain-language reason and what to do.
problem <- function(rows, problem, action) rows |> transmute(row, group, source_name, problem = problem, action = action)
problems <- bind_rows(
  problem(src |> filter(is.na(tier_letter)),
          "Tier is not A, B, C or D.", "Set the tier."),
  problem(src |> filter(tier_letter %in% c("A", "B", "C"), blank(source_url_or_doi)),
          "No web address or DOI.", "Find the page, or treat the row as unverified."),
  problem(src |> filter(tier_letter %in% c("A", "B", "C"), blank(quote) | blank(locator)),
          "No quote or no locator.", "Open the source and copy the sentence that shows the data exist."),
  problem(src |> filter(!blank(published_value), blank(quote)),
          "A number is given without a quote from the source.", "Do not use the number until you have read it in the source."),
  problem(src |> filter(!blank(published_value), blank(published_value_unit)),
          "A number is given without a unit.", "Copy the unit from the source."),
  problem(src |> filter(tier_letter == "D", !blank(published_value)),
          "Tier D row carries a number.", "Tier D means nothing was found; remove the number or change the tier."),
  problem(src |> filter(tier_letter == "D", blank(notes)),
          "Tier D row does not say what was searched.", "Ask the AI which searches it tried for this group."),
  problem(src |> filter(str_detect(coalesce(quote, ""), regex("^\\W*NOT OPENED", ignore_case = TRUE))),
          "The AI could not open this source.", "Open the page yourself before relying on the row."),
  problem(src |> filter(str_detect(coalesce(office, ""), "@")),
          "The office column holds an email address.", "Keep offices and public pages only."),
  problem(src |> filter(!group %in% groups$group),
          "Group name is not in groups.csv.", "Correct the spelling so it matches the group list.")
) |> arrange(row)

# Groups the search did not cover at all
not_covered <- setdiff(groups$group, src$group)

# Best tier per group (A is best). Groups with no row are shown as "no row".
tier_summary <- groups |> select(group) |>
  left_join(src |> filter(!is.na(tier_letter)) |> group_by(group) |>
              summarise(best_tier = min(tier_letter), n_sources = n(), .groups = "drop"), by = "group") |>
  mutate(best_tier = coalesce(best_tier, "no row"), n_sources = coalesce(n_sources, 0L))

write_csv(problems, file.path(sys_dir, "source_map_check.csv"))
write_csv(tier_summary, file.path(sys_dir, "tier_summary.csv"))

cat("Groups in groups.csv:", nrow(groups), "   Rows in source_map.csv:", nrow(src), "\n\n")
cat("Best tier per group:\n"); print(table(tier_summary$best_tier))
cat("\nA = data in hand, B = request needed, C = value from a similar system, D = none found\n")
if (length(not_covered) > 0) cat("\nGroups with no row (ask the AI to search these):\n ", paste(not_covered, collapse = "; "), "\n")
d_groups <- tier_summary$group[tier_summary$best_tier == "D"]
if (length(d_groups) > 0) cat("\nNo source found (tier D): leave biomass blank in Ecopath and set an ecotrophic efficiency:\n ", paste(d_groups, collapse = "; "), "\n")
cat("\nRows to open and read yourself:", nrow(problems), "(listed in source_map_check.csv)\n")
if (nrow(problems) > 0) print(count(problems, problem, sort = TRUE), n = Inf)
