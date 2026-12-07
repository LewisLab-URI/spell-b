# 03_build_status_page.R
# Builds the SPELL-B status page for one system: one self-contained HTML file that works
# offline. It gathers the group list, the source map, the biomass values, the contacts,
# the landings areas, the decision trail and the automatic checks, and puts them into
# R/templates/status.html.
#
# Run from the project folder:  Rscript R/03_build_status_page.R buzzards-bay
# Output: output/status/<system>_status.html
#
# What to check after running: the console prints how many groups are in each tier and
# which checks failed. Open the HTML and pick a group you know well.

suppressMessages({library(dplyr); library(readr); library(purrr); library(jsonlite); library(here); library(stringr)})
sys_id <- commandArgs(trailingOnly = TRUE)[1]; if (is.na(sys_id)) sys_id <- "buzzards-bay"
sys <- here("systems", sys_id); der <- file.path(sys, "data", "derived")
rd <- function(f) if (file.exists(f)) read_csv(f, show_col_types = FALSE, col_types = cols(.default = "c")) else NULL

# 1. Inputs -----------------------------------------------------------------------
cfg     <- fromJSON(file.path(sys, "system.json"))
groups  <- rd(file.path(der, "v3_groups_species.csv"))
ai      <- fromJSON(file.path(der, "decisions_ai.json"), simplifyVector = FALSE)
people  <- fromJSON(file.path(sys, "decisions_people.json"), simplifyVector = FALSE)
srcmap  <- bind_rows(rd(file.path(der, "source_map_vertebrates_inverts.csv")),
                     rd(file.path(der, "source_map_lower_trophic.csv")))
biomass <- rd(file.path(der, "biomass_values.csv"))          # made by 02_biomass.R
contacts <- rd(file.path(sys, "requests", "contacts.csv"))
emails  <- rd(file.path(sys, "requests", "draft_emails.csv"))
areas   <- rd(file.path(der, "areas_landings.csv"))
landsrc <- if (file.exists(file.path(sys, "landings_sources.json"))) fromJSON(file.path(sys, "landings_sources.json"), simplifyVector = FALSE) else list()
corrected <- c("Eelgrass", "Rays", "Salt marsh plants")       # groups a person changed (decisions D12, D14)
if (!is.null(srcmap) && nrow(srcmap) == 0) srcmap <- NULL   # no source map yet
if (!is.null(srcmap)) srcmap <- srcmap |> mutate(rank = suppressWarnings(as.integer(rank))) |> arrange(group, rank)

# 2. One record per group ----------------------------------------------------------
tier_of <- function(g) {
  s <- srcmap[srcmap$group == g, ]
  if (!is.null(s) && nrow(s) > 0) str_extract(s$tier[1], "[ABCD]") else "D"
}
grp <- map(seq_len(nrow(groups)), function(i) {
  g  <- groups$group[i]
  p  <- ai$params[[g]]; d <- ai$diet[[g]]
  so <- keep(ai$sorting, ~ .x$answer == g)
  s  <- if (!is.null(srcmap)) srcmap |> filter(group == g) |> select(-group) |> transpose() else list()
  b  <- if (!is.null(biomass)) biomass |> filter(group == g) else NULL
  bio <- if (!is.null(b) && nrow(b) > 0)
    list(value = suppressWarnings(as.numeric(b$biomass_g_m2_ww[1])), years = b$years[1], range = b$range[1],
         steps = str_split(b$steps[1], " \\|\\| ")[[1]]) else NULL
  tier <- tier_of(g); if (!is.null(bio) && !is.na(b$tier[1])) tier <- b$tier[1]
  next_step <- if (!is.null(bio) && !is.na(bio$value)) "Check the calculation." else if (!is.null(bio)) "Finish the calculation: fill the TODO steps." else switch(tier,
    A = "Data are public: download and calculate.", B = "Request the data (see Data requests).",
    C = "Check that the published value fits Buzzards Bay.", D = "Leave biomass blank; set ecotrophic efficiency in Ecopath.")
  status <- if (!is.null(bio) && !is.na(bio$value)) "Value ready" else if (!is.null(bio)) "Calculation started" else "Not started"
  list(name = g, status = status, n_species = as.integer(groups$n_species[i]),
       species = if (is.na(groups$species[i])) list() else str_split(groups$species[i], "; ")[[1]],
       description = groups$description[i], tl = p$trophic_level, tier = tier,
       params = p, diet = d, sorting = so, sources = s, biomass = bio, next_step = next_step,
       corrected = g %in% corrected, flags = list())
})
names(grp) <- map_chr(grp, "name")

# 3. Automatic checks ----------------------------------------------------------------
consumers <- names(grp)[map_lgl(grp, ~ !is.null(.x$params$qb_per_year))]
chk <- list()
add <- function(name, bad, detail_ok, detail_bad, action = "") {
  chk[[length(chk) + 1]] <<- list(name = name, pass = length(bad) == 0,
    detail = if (length(bad) == 0) detail_ok else detail_bad, action = if (length(bad) == 0) "" else action, groups = as.list(bad))
  for (b in bad) grp[[b]]$flags[[length(grp[[b]]$flags) + 1]] <<- name
}
add("Every living group has species",
    setdiff(names(grp)[map_int(grp, "n_species") == 0], c("Detritus", "Discards")),
    "All living groups contain at least one species.",
    "These groups have no species from the occurrence data. The AI designed them, but OBIS had no record to put in them.",
    "Decide for each: keep the group and add its species by hand (with a record), or drop it from the Ecopath model.")
add("Every consumer has a diet",
    consumers[map_lgl(consumers, ~ length(grp[[.x]]$diet$diet) == 0)],
    "Every group with a consumption rate has a diet.", "These consumers have an empty diet.")
add("Diets sum to 1",
    consumers[map_lgl(consumers, ~ { s <- sum(unlist(grp[[.x]]$diet$diet)); length(grp[[.x]]$diet$diet) > 0 && abs(s - 1) > 0.02 })],
    "All diet columns sum to 1 (within 0.02).", "These diet columns do not sum to 1.")
add("Lower and mid trophic groups are eaten by something",
    names(grp)[map_lgl(grp, ~ !is.null(.x$tl) && .x$tl < 3.5 && length(.x$diet$eaten_by) == 0 && !(.x$name %in% c("Discards")))],
    "Every group below trophic level 3.5 has at least one predator.",
    "These groups below trophic level 3.5 have no predator in the diet matrix.",
    "Open each group's Diet tab. If a known predator is missing, add it to that predator's diet in Ecopath and record the change; if the group is truly unexploited, Ecopath will give it a low ecotrophic efficiency, which is fine.")
add("Focal groups have a biomass source",
    intersect(cfg$focal_groups, names(grp)[map_chr(grp, "tier") == "D"]),
    "Every focal group in the research focus has at least a published value or a data request route.",
    "These focal groups have no biomass source yet.",
    "Search for a published density, or ask the local experts listed under Data requests.")
add("Groups with data in hand but no biomass value yet",
    names(grp)[map_chr(grp, "tier") == "A" & map_chr(grp, "status") != "Value ready"],
    "Every group with data in hand has a biomass value.",
    "The data for these groups exist and are public, but the biomass calculation is not finished.",
    "Download the data and finish the calculation; the Biomass tab of each group lists the missing steps.")
mp <- cfg$misplaced   # checks found by people or reviewers, listed in system.json
for (i in seq_len(NROW(mp))) add(mp$check[i], mp$groups[[i]], "", mp$detail[i], mp$action[i])
chk[[length(chk) + 1]] <- list(name = "Species the AI left out of the model", pass = FALSE,
  detail = cfg$set_aside_note, action = "Skim the set-aside list in 03_extra_ai_groups.json and move back any species that belongs in the food web, with a record.", groups = list())

# 4. Contacts with draft emails -----------------------------------------------------------
ct <- if (is.null(contacts)) list() else {
  if (!is.null(emails)) contacts <- left_join(contacts, emails |> select(office_id, to, subject, draft_email), by = "office_id")
  transpose(contacts)
}

# 5. Landings -------------------------------------------------------------------------
ar <- if (is.null(areas)) list() else areas |> mutate(across(c(stat_area_km2, overlap_km2, bay_share_of_stat_area_pct, stat_area_share_of_bay_pct, study_area_km2), as.numeric)) |> transpose()
a538 <- areas |> filter(area_id == "538"); a055 <- areas |> filter(area_id == "055")
study_km2 <- as.numeric(areas$study_area_km2[1])
ex_for <- function(a, label, area_name = sub(" \\(.*$", "", label)) {
  share <- as.numeric(a$bay_share_of_stat_area_pct) / 100
  list(title = label, steps = list(
    list(paste("Landings reported for", area_name, "in one year"), "P (pounds; awaiting data)"),
    list("Convert pounds to tonnes (1 lb = 0.000453592 t)", "L = P × 0.000453592 t"),
    list(paste("Area of", area_name), sprintf("%.1f km²", as.numeric(a$stat_area_km2))),
    list("Part of it inside Buzzards Bay", sprintf("%.1f km²", as.numeric(a$overlap_km2))),
    list("Bay's share of the reporting area", sprintf("%.1f%%", 100 * share)),
    list("Landings assigned to the bay", sprintf("L × %.3f tonnes", share)),
    list("Divide by the study area", sprintf("÷ %.1f km²", study_km2)),
    list("Landings in Ecopath units", sprintf("L × %.6f t/km²/yr (= g/m²/yr)", share / study_km2))))
}
landings <- list(
  help = cfg$landings_help, study_km2 = study_km2, study_m2 = study_km2 * 1e6, areas = ar,
  examples = list(ex_for(a055, "Massachusetts inshore area 055 (recommended)"), ex_for(a538, "NOAA statistical area 538")),
  note = sprintf("No landings numbers are in hand yet, so the examples carry P for the reported landings. State and federal landings are usually reported in pounds; convert to tonnes first, or the result will be about 2,200 times too large. About 2%% of the bay lies outside area 055, so the area 055 example slightly underestimates bay-wide catch. Buzzards Bay is %.1f%% of NOAA area 538 but %.1f%% of Massachusetts inshore area 055, so landings reported for area 055 need far less scaling and carry less risk of assigning offshore catch to the bay.", as.numeric(a538$bay_share_of_stat_area_pct), as.numeric(a055$bay_share_of_stat_area_pct)),
  methods = cfg$landings_methods, sources = landsrc)

# 6. Write the page ------------------------------------------------------------------------
decisions <- people$decisions
data <- list(system = cfg$system, groups = unname(grp), contacts = ct, landings = landings,
             decisions = decisions, versions = people$versions, checks = chk)
json <- toJSON(data, auto_unbox = TRUE, null = "null", na = "null", digits = NA)
json <- gsub("</", "<\\/", json, fixed = TRUE)   # keep the JSON from closing the script tag
tpl  <- paste(readLines(here("R", "templates", "status.html"), warn = FALSE), collapse = "\n")
html <- sub("__DATA__", json, tpl, fixed = TRUE) |> sub("__TITLE__", cfg$system$name, x = _, fixed = TRUE)
dir.create(here("output", "status"), showWarnings = FALSE, recursive = TRUE)
out <- here("output", "status", paste0(sys_id, "_status.html"))
writeLines(html, out, useBytes = TRUE)

cat("Groups by tier:\n"); print(table(map_chr(grp, "tier")))
cat("Checks needing a look:", paste(map_chr(keep(chk, ~ !.x$pass), "name"), collapse = "; "), "\n")
cat("Wrote", out, "(", round(file.size(out) / 1024), "KB )\n")
