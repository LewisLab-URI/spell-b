# SPELL-B: data-based starting biomass and landings for Ecopath models

## Pick up here
7 Dec 2026: First working version for Buzzards Bay. `output/status/buzzards-bay_status.html` is built from
R/01-04 plus `python/extract_ai_decisions.py`; an independent usability review was run and its main
findings fixed (draft-email view with recipient and subject, "I checked this contact" column saved in the
browser and exported, tier key, biomass status separate from evidence tier, pounds-to-tonnes step in
landings, actions on every check, keyboard tabs). Source map and contacts came from three research
agents on 7 Dec; mass.gov pages were not opened by them, so DMF and MassWildlife rows need a person.
Next (after the 9 Dec talk): the time-window layer (see decisions log, 7 Dec base period). Eelgrass: Costa 1988 bed biomass added (1984-85); Costa also maps 1980s eelgrass area, usable for an 1980s base period; Baywatchers download (Kris, browser);
build the hybrid fleet table for the landings request; length-weight route in 02_biomass.R once any count
and length data arrive. Pushed to GitHub 7 Dec; ask before each push.

## What this is
A companion to SPELL (Scott Spillias's AI-EwE-Diets), which builds the structure of an Ecopath food web from a paragraph. SPELL-B takes SPELL's group list and study area and works out, for each group, where a starting biomass can come from, how to request data that are not public, and how each value is calculated in g/m2 wet weight (numerically equal to t/km2). It does the same for fisheries landings, as biomass removed per year. Rule: the AI finds, converts and documents; it never invents a biomass value. First test system: Buzzards Bay, Massachusetts. Lead: Kris Lewis.

## How it works (stages)
1. **Source map.** One row per group: tier (A data in hand; B data exist, request needed; C published value from a similar system; D none found, Ecopath estimates biomass from an assumed ecotrophic efficiency), data type, conversion route, office, data set and fields to request, shared email, named person, confidence in that person and the page it came from, and a "checked by Kris" column. Draft request emails go to `systems/<system>/requests/`.
2. **Biomass per species, rolled up to groups,** in g/m2 wet weight, recent mean (e.g., 2015-2024, years shown per value). Where a source has only abundance and lengths, weight comes from length-weight relationships in FishBase or SeaLifeBase, with the relationship's source recorded.
3. **Landings as biomass removed** (g/m2 per year). Default: proportional area. Landings for a reporting area x (study area / reporting area). Alternatives, each labeled with its assumption: habitat-weighted area, survey density inside versus outside the study area, trip locations where confidential data allow.
4. **HTML status page** (`output/status/`), rebuilt on each run: tier of each group, values done and pending, open data requests, landings calculations step by step.

## Layout
- `R/` calculations Kris can check: length-weight, unit conversions, area scaling, g/m2 tables, the status page (Quarto). R, tidyverse, `here::here()`.
- `python/` the search agent that reads SPELL outputs and queries data catalogs.
- `data_catalog/` the list of known data sources, by group type and region.
- `systems/<system>/data/raw/` downloaded data, read-only; `data/derived/` made by scripts; `requests/` draft emails. Data folders are not in git.
- `docs/` methods notes.
- `output/status/` the HTML status page.

## How to rebuild
To be written once the first scripts exist.

## Data and sources
- SPELL (Synthesising Parameters for Ecosystem modelling with LLMs): Spillias et al. 2026, Environmental Modelling & Software, https://doi.org/10.1016/j.envsoft.2026.106865 ; code https://github.com/s-spillias/AI-EwE-Diets
- SPELL Buzzards Bay v3 outputs: `~/projects/AI-EwE-Diets/MODELS/buzzards_bay_v3/` (process log: `../SPELL-BuzzardsBay/PROCESS-LOG.md`).
- Study area: Buzzards Bay NEP official boundary, 650.3 km2 (`../SPELL-BuzzardsBay/inputs/buzzards_bay_study_area.geojson`).
- Ecopath best practice: Heymans et al. 2016, https://doi.org/10.1016/j.ecolmodel.2015.12.007

## Decisions log
- 7 Dec 2026: Started as a companion to SPELL. Working name SPELL-B pending Scott's agreement.
- 7 Dec 2026: R for every calculation Kris checks; Python only for the search agent.
- 7 Dec 2026: Biomass in g/m2 wet weight, years shown per value. (The earlier 'recent multi-year mean' is replaced by the base-period rule below.)
- 7 Dec 2026: Base period (Kris): every source must line up in time with one base period; values from other years are flagged, not silently mixed. Base period = a 3-year mean. Candidate periods are scored by coverage; a period qualifies only if every fleet has landings in it; among qualifying periods, pick the earliest whose biomass coverage reaches 80% of the best period's. Goal: go as far back as the data allow. To build: structured start/end years per source, a coverage grid, a Time window tab on the status page.
- 7 Dec 2026: Fleets are hybrid (Kris): mostly by gear; named for the target species where one fishery dominates a gear (lobster pot, quahog and shellfish hand harvest); recreational as its own fleet. Keeps bycatch in the model and matches how dealer and trip reports are coded.
- 7 Dec 2026: Landings scaled by proportional area by default; other methods offered as labeled alternatives.
- 7 Dec 2026: Status page must be well designed and easy for an ecosystem modeler to use (Kris). Built with the frontend-design guidance; then a separate reviewer agent, given only the page and the modeler's tasks (not the designer's reasoning), tests it and reports usability problems before Kris sees it.
- 7 Dec 2026: Allow-list .gitignore: landings data may come under confidentiality rules.
