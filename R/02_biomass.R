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
# Bed biomass: aboveground dry weight in five Buzzards Bay beds, 1984-1985, from Costa 1988
# (doi:10.5962/bhl.title.4797; copy in data/raw/literature/). Printed page numbers given.
# Two values are lower bounds ("exceeded", "greater than"), so the mean is a lower bound too.
eg_frac <- eg$eelgrass_km2[1] / bay_km2
costa <- tibble(
  bed  = c("Wareham, bed WAGN1", "Outside Salters Point Pond", "Barneys Joy, Dartmouth",
           "Westport River West Branch (new 1984 bed)", "Woods Hole area"),
  g_dw_m2_above = c(75, 160, 190, 200, 250),
  lower_bound   = c(FALSE, FALSE, FALSE, TRUE, TRUE),
  page          = c(147, 140, 140, 137, 153))
bed_mean_dw <- mean(costa$g_dw_m2_above)            # check: 175 g dry wt per m2 of bed
bay_dw_above <- bed_mean_dw * eg_frac               # check: about 5.6 g dry wt per m2 of bay
rows[[length(rows) + 1]] <- tibble(
  group = "Eelgrass", tier = "A", biomass_g_m2_ww = NA_real_,
  years = sprintf("bed area %s; bed biomass 1984-1985", eg$survey_year[1]),
  range = sprintf("Interim: %.1f g dry wt/m² of bay, aboveground only (bed values %d to %d+ g dry wt/m²)",
                  bay_dw_above, min(costa$g_dw_m2_above), max(costa$g_dw_m2_above)),
  steps = paste(c(
    sprintf("Eelgrass bed area inside the study area: %.1f km² (%d mapped beds, MassDEP Eelgrass Mapping Project, Buzzards Bay survey %s; https://www.mass.gov/info-details/massgis-data-massdep-eelgrass-phase-6-2019-2023). Done.", eg$eelgrass_km2[1], eg$n_polygons[1], eg$survey_year[1]),
    sprintf("Share of the study area covered by eelgrass: %.1f ÷ %.1f km² = %.4f (%.1f%%). Done.", eg$eelgrass_km2[1], bay_km2, eg_frac, 100 * eg_frac),
    sprintf("Aboveground biomass per m² of bed, dry weight, five Buzzards Bay beds measured 1984-1985 (Costa 1988, doi:10.5962/bhl.title.4797): %s. Mean %.0f g dry wt/m²; a lower bound, because two values are given as 'exceeded' or 'greater than'. The Westport value does not say dry weight. These beds are about 40 years older than the 2020 bed map. Done, with those caveats.",
            paste(sprintf("%s %d%s (p. %d)", costa$bed, costa$g_dw_m2_above, ifelse(costa$lower_bound, "+", ""), costa$page), collapse = "; "), bed_mean_dw),
    "Add belowground biomass (roots and rhizomes). TODO: Costa 1988 gives production above and below ground (393 vs 350 g C/m²/yr, pp. 25-26), not belowground biomass; need a below:above biomass ratio from a published New England study.",
    "Convert dry weight to wet weight. TODO: need a quotable dry:wet ratio for Zostera marina (lead: Wickham et al. 2018, doi:10.1016/j.aquabot.2018.09.006; not yet checked).",
    sprintf("Bay-wide eelgrass biomass = biomass per m² of bed × %.4f. Interim, aboveground dry weight only: %.0f × %.4f = %.1f g dry wt/m². Final wet-weight value waits on the two steps above.", eg_frac, bed_mean_dw, eg_frac, bay_dw_above)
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
