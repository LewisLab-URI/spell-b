# 01_study_areas.R
# Areas used to turn landings (reported for fishing statistical areas) into g/m2 per year
# for the study area, and the eelgrass bed area inside the study area.
#
# Inputs (all in systems/buzzards-bay/data/raw/, read-only):
#   study_area/buzzards_bay_study_area.geojson   Buzzards Bay NEP boundary (650.2 km2 in EPSG:5070)
#   noaa_stat_areas/Statistical_Areas_2010.shp   NOAA NEFSC fishing statistical areas
#     (https://www.fisheries.noaa.gov/resource/map/greater-atlantic-region-statistical-areas)
#   noaa_stat_areas/final_mass_inshore_stat.shp  Massachusetts inshore statistical areas (same download)
#   massdep_eelgrass_phase6/EELGRASS_PHASE6_POLY.shp  MassDEP eelgrass, Phase 6 (2019-2023)
# Outputs (systems/buzzards-bay/data/derived/):
#   areas_landings.csv   each statistical area that overlaps the bay: its area, the overlap,
#                        and the bay's share of the statistical area
#   eelgrass_area.csv    eelgrass area inside the bay, by survey year
#
# Areas are computed in an equal-area projection (EPSG:5070, NAD83 / Conus Albers), so
# km2 values are true areas. Check: the bay should come out at about 650 km2.

suppressMessages({library(sf); library(dplyr); library(readr); library(here)})
sf_use_s2(FALSE)
sys  <- here("systems", "buzzards-bay")
raw  <- file.path(sys, "data", "raw")
out  <- file.path(sys, "data", "derived")
albers <- 5070
km2 <- function(x) as.numeric(st_area(x)) / 1e6

# 1. Study area --------------------------------------------------------------
bay <- st_read(file.path(raw, "study_area", "buzzards_bay_study_area.geojson"), quiet = TRUE) |>
  st_transform(albers) |> st_union() |> st_make_valid()
bay_km2 <- km2(bay)
cat("Study area:", round(bay_km2, 1), "km2 (expect about 650)\n")

# 2. Statistical areas that overlap the bay ----------------------------------
overlap_table <- function(layer, id_col, label) {
  x <- st_read(layer, quiet = TRUE) |> st_transform(albers) |> st_make_valid()
  x$area_id <- as.character(x[[id_col]])
  hit <- x[lengths(st_intersects(x, bay)) > 0, ]
  tibble(
    layer = label,
    area_id = hit$area_id,
    stat_area_km2 = km2(hit),
    overlap_km2 = sapply(seq_len(nrow(hit)), function(i) km2(st_intersection(hit[i, ], bay)))
  ) |>
    mutate(
      bay_share_of_stat_area_pct = 100 * overlap_km2 / stat_area_km2,   # % of the statistical area that is bay
      stat_area_share_of_bay_pct = 100 * overlap_km2 / bay_km2           # % of the bay inside this statistical area
    ) |>
    filter(overlap_km2 > 0.01)
}
areas <- bind_rows(
  overlap_table(file.path(raw, "noaa_stat_areas", "Statistical_Areas_2010.shp"), "Id",
                "NOAA statistical area"),
  overlap_table(file.path(raw, "noaa_stat_areas", "final_mass_inshore_stat.shp"), "Names",
                "Massachusetts inshore statistical area")
) |> mutate(study_area_km2 = bay_km2, study_area_m2 = bay_km2 * 1e6)
print(areas, width = Inf)
write_csv(areas, file.path(out, "areas_landings.csv"))

# 3. Eelgrass inside the bay -------------------------------------------------
eg <- st_read(file.path(raw, "massdep_eelgrass_phase6", "EELGRASS_PHASE6_POLY.shp"), quiet = TRUE) |>
  st_transform(albers) |> st_make_valid()
cat("Eelgrass layer fields:", paste(names(eg), collapse = ", "), "\n")
eg_in <- suppressWarnings(st_intersection(eg, bay))
year_col <- intersect(c("YEAR", "Year", "SURVEY_YR", "SURVEYYR"), names(eg_in))[1]
eg_area <- eg_in |>
  mutate(area_km2 = km2(eg_in), survey_year = if (!is.na(year_col)) .data[[year_col]] else NA) |>
  st_drop_geometry() |>
  group_by(survey_year) |>
  summarise(eelgrass_km2 = sum(area_km2), n_polygons = n(), .groups = "drop") |>
  mutate(eelgrass_m2 = eelgrass_km2 * 1e6, pct_of_study_area = 100 * eelgrass_km2 / bay_km2)
print(eg_area)
write_csv(eg_area, file.path(out, "eelgrass_area.csv"))
