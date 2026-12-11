# SPELL-B: finding biomass and landings sources for Ecopath models

SPELL-B helps you find the observational data behind two of the hardest inputs to an Ecopath with Ecosim food web model: the starting biomass of each functional group and the fisheries landings. It writes the instructions for an AI web search, checks what the search returns, and states plainly when no source could be found.

**Status:** early version (0.1.0, December 2026), tested on one system (Buzzards Bay, Massachusetts). The search prompt writer and the checker work for any system. The biomass and landings calculation scripts are a worked example for Buzzards Bay and are not yet general.

## A companion to SPELL

SPELL-B and [SPELL](https://github.com/s-spillias/AI-EwE-Diets) are companion tools.

- **SPELL** (Synthesising Parameters for Ecosystem modelling with LLMs), by Scott Spillias and colleagues, builds the structure of a food web: the functional groups, the diet matrix, and parameters such as production and consumption rates. Paper: Spillias et al. 2026, *Environmental Modelling & Software*, <https://doi.org/10.1016/j.envsoft.2026.106865>. Code: <https://github.com/s-spillias/AI-EwE-Diets>.
- **SPELL-B** takes a group list and a study area and finds where the starting **b**iomass and the landings can come from.

Use SPELL for the other parameters and SPELL-B for biomass and landings. SPELL-B also works with a group list you typed yourself; SPELL is not required.

## What SPELL-B does, and what it will not do

Finding real observations is the slow part of building a food web model: monitoring programs, fishery-independent surveys, stock assessments, habitat maps, and dealer and trip reports are scattered across agencies and often are not public. SPELL-B takes on that search.

SPELL-B follows one rule: **the AI finds and documents sources; it never invents a biomass or landings value.**

- Every source needs a web address or DOI, a sentence copied word for word from the source, and where that sentence is, so you can check it.
- Observations come first. A value taken from another ecosystem model is labeled as such.
- When nothing usable is found for a group, the result says so (tier D) and lists what was searched. In Ecopath, you then leave that group's biomass blank and set an ecotrophic efficiency so that Ecopath estimates it ([Heymans et al. 2016](https://doi.org/10.1016/j.ecolmodel.2015.12.007) describe good practice).
- Every result is a lead for a person to open and read. AI search can misread or misreport a page.

### Evidence tiers
| Tier | Meaning |
|---|---|
| A | Data are public and can be downloaded now |
| B | Data exist, but an agency or group must be asked for them |
| C | Only a published value from a similar system was found |
| D | None found |

## Quick start

You need [R](https://www.r-project.org/) (4.1 or later) and an AI assistant that can search the web.

1. **Download** this repository (green "Code" button, then "Download ZIP", or `git clone https://github.com/LewisLab-URI/spell-b.git`).
2. **Install the R packages** once, in R:
   ```r
   install.packages(c("dplyr", "readr", "stringr", "here"))
   ```
3. **Set up your system.** Copy the `template` folder to `systems/<your-system>` and fill in the two files in `inputs/`:
   - `study_area.csv`: one row with the system name, region, area (km2), boundary source, base period, and model purpose. Two optional columns list the landings reporting areas and fisheries you already know.
   - `groups.csv`: one row per functional group, with columns `group`, `species` (scientific names separated by semicolons) and `description`. If you used SPELL, take the group list from its output.
4. **Write the search prompt.** From the project folder, in a terminal:
   ```
   Rscript R/00_write_search_prompt.R systems/<your-system>
   ```
   The script writes two prompts to `systems/<your-system>/prompts/`.
5. **Run the search.** Choose one:
   - *Any AI assistant with web search:* open `search_prompt.md`, paste the part below the line into the assistant, and save its two tables as `source_map.csv` and `landings_sources.csv` in your system folder.
   - *Claude Code:* open the project folder and ask it to follow `search_prompt_claude_code.md`. It runs several searches at once, has a separate checker confirm each quote, and saves the tables for you.
6. **Check the result.**
   ```
   Rscript R/05_check_source_map.R systems/<your-system>
   ```
   The console prints the number of groups in each tier, the groups with no source, and the groups the search missed. `source_map_check.csv` lists the rows to open and read yourself.

Everything under `systems/` stays on your computer: git ignores it, because landings data are often confidential.

## Worked example

`examples/buzzards-bay/` holds a complete run for a 75-group model: the inputs, both prompts, a 143-row source map, the offices that hold the data, and the check files. Start with its [README](examples/buzzards-bay/README.md). To confirm your installation works, run steps 4 and 6 on `examples/buzzards-bay`; step 6 should report 34 groups in tier A, 21 in B, 7 in C and 13 in D.

## What is in this repository
| Path | What it holds |
|---|---|
| `R/00_write_search_prompt.R` | Writes the search prompts from your inputs (any system) |
| `R/05_check_source_map.R` | Checks the source map the search returned (any system) |
| `R/01_study_areas.R` to `R/04_draft_emails.R`, `R/templates/`, `python/` | The Buzzards Bay working pipeline: area scaling for landings, biomass calculations with every step written out, a status page, and draft data requests. These scripts need data that are not in the repository and are being generalized. |
| `template/` | Blank inputs to copy for a new system |
| `examples/buzzards-bay/` | The worked example |

## Units
- Biomass: g/m2 wet weight, numerically equal to t/km2, the unit Ecopath uses.
- Landings: g/m2 per year (equal to t/km2 per year).

## Limits
- The search only reads public web pages. Data behind a login, in unpublished reports, or held by a person will not be found.
- Some agency websites block automated readers. The search marks those sources NOT OPENED, and the checker lists them for you to open in a browser.
- An AI assistant can paraphrase a page while presenting the text as a quote. Check quotes against the source before you rely on them.
- A tier D result means the search found nothing, not that no data exist. Local experts often know of data sets that are not online.
- The checker confirms that each row has the required evidence. It does not confirm that the evidence is correct; a person must open the source.
- When you request data, write to the office named on its public page, and follow the data provider's confidentiality rules.

## Suggest a change or tell us what you need

SPELL-B is new, and it will improve fastest with input from people building real models. Suggestions, problems and requests are all welcome, for example:

- a group or data type for which the search did poorly;
- a monitoring program, survey or landings database the search should know about;
- a step in the instructions that was unclear;
- a feature your model needs, such as another unit or another region's reporting areas.

To send one, open an issue: <https://github.com/LewisLab-URI/spell-b/issues/new>. An issue is a short public note attached to this repository; you need a free GitHub account, and no coding is involved. Please say which system you are modeling and what you expected to happen. Do not paste confidential landings data into an issue.

If you would like to change the code or the prompts yourself, pull requests are welcome too.

## Citing
Please cite SPELL-B using `CITATION.cff` (the "Cite this repository" button on GitHub), and cite SPELL for the companion tool:

Spillias, S., Fulton, E. A., Boschetti, F., Bulman, C., Strzelecki, J., & Trebilco, R. (2026). AI-driven knowledge synthesis for food web parameterisation. *Environmental Modelling & Software*, 197, 106865. <https://doi.org/10.1016/j.envsoft.2026.106865>

## License and contact
MIT License (see `LICENSE`). Developed by Kristy A. Lewis, Graduate School of Oceanography, University of Rhode Island. For questions, see the section on suggesting a change above.
