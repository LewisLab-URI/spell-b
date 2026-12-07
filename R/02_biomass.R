# 02_biomass.R
# Biomass per group in g/m2 wet weight, from data in hand, with every step written out.
# A group gets a value only when every number in its chain has a source. Where a step is
# missing, the chain is written up to that step and the missing number is marked TODO, so
# the status page shows how far the calculation has got.
#
# Run: Rscript R/02_biomass.R buzzards-bay
# Output: systems/<system>/data/derived/biomass_values.csv
#   group, tier, biomass_g_m2_ww (NA until complete), years, range, steps (" || " separated)
# Check: eelgrass area should be 21.0 km2 (2020 MassDEP survey), about 3.2% of the bay.

suppressMessages({library(dplyr); library(readr); library(here)})
sys_id <- commandArgs(trailingOnly = TRUE)[1]; if (is.na(sys_id)) sys_id <- "buzzards-bay"
der <- here("systems", sys_id, "data", "derived")
areas <- read_csv(file.path(der, "areas_landings.csv"), show_col_types = FALSE)
eg    <- read_csv(file.path(der, "eelgrass_area.csv"), show_col_types = FALSE)
bay_km2 <- areas$study_area_km2[1]

rows <- list()

# Eelgrass: bed area x biomass per m2 of bed / bay area -------------------------------
eg_frac <- eg$eelgrass_km2[1] / bay_km2
rows[[length(rows) + 1]] <- tibble(
  group = "Eelgrass", tier = "A", biomass_g_m2_ww = NA_real_, years = as.character(eg$survey_year[1]), range = NA_character_,
  steps = paste(c(
    sprintf("Eelgrass bed area inside the study area: %.1f km² (%d mapped beds, MassDEP Eelgrass Mapping Project, Buzzards Bay survey %s; https://www.mass.gov/info-details/massgis-data-massdep-eelgrass-phase-6-2019-2023). Done.", eg$eelgrass_km2[1], eg$n_polygons[1], eg$survey_year[1]),
    sprintf("Share of the study area covered by eelgrass: %.1f ÷ %.1f km² = %.4f (%.1f%%). Done.", eg$eelgrass_km2[1], bay_km2, eg_frac, 100 * eg_frac),
    "Biomass per m² of eelgrass bed (g wet weight, shoots plus roots and rhizomes): TODO. Best lead: Costa 1988, Eelgrass in Buzzards Bay: distribution, production, and historical changes in abundance, doi:10.5962/bhl.title.4797 (open in a browser; the library blocks scripts). If it gives dry weight, a dry-to-wet ratio is also needed (lead: Wickham et al. 2018, doi:10.1016/j.aquabot.2018.09.006).",
    sprintf("Bay-wide eelgrass biomass = biomass per m² of bed × %.4f. Waiting on the step above.", eg_frac)
  ), collapse = " || "))

# Phytoplankton: chlorophyll a x carbon:chlorophyll x wet:carbon x depth ----------------------
rows[[length(rows) + 1]] <- tibble(
  group = "Diatoms", tier = "A", biomass_g_m2_ww = NA_real_, years = "1992-2018 (summer)", range = NA_character_,
  steps = paste(c(
    "Summer chlorophyll a (µg/L) at more than 150 stations: Buzzards Bay Coalition Baywatchers, data doi:10.26025/1912/25762; data paper doi:10.1038/s41597-021-00856-4. TODO: download in a browser (the archive blocks scripts) into data/raw/baywatchers/.",
    "Convert chlorophyll to carbon with a carbon:chlorophyll ratio. TODO: no quotable ratio yet (lead: Cloern et al. 1995, doi:10.4319/lo.1995.40.7.1313, gives a model, not one number).",
    "Convert carbon to wet weight. TODO: no quotable factor yet.",
    "Multiply by mean water depth to get per m². TODO: mean depth of the study area (bathymetry layer).",
    "Split total phytoplankton among diatoms, dinoflagellates, nanoplankton and picoplankton. TODO: an assumption until a composition study is found; the same chain applies to all four groups."
  ), collapse = " || "))

out <- bind_rows(rows)
write_csv(out, file.path(der, "biomass_values.csv"))
cat(nrow(out), "groups with a calculation started;", sum(!is.na(out$biomass_g_m2_ww)), "complete\n")
