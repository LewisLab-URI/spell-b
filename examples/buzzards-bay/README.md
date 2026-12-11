# Worked example: Buzzards Bay, Massachusetts

A 75-group food web for Buzzards Bay (study area 650.2 km2, Buzzards Bay National Estuary Program boundary). The group list was built with SPELL; SPELL-B then searched for where each group's starting biomass could come from.

## Read this first
- The source map was produced by AI search agents on 7 December 2026. A person has **not** yet opened every source. Treat each row as a lead to check, not as a verified fact.
- `source_map_check.csv` lists the rows that break the search rules (for example a missing quote). Those rows are left in on purpose, so you can see what the checker catches.
- 13 of the 75 groups ended in tier D: no usable source was found. They are listed in `tier_summary.csv`.
- No biomass or landings values are included, and no data files. Named staff, personal email addresses and phone numbers have been removed; `offices.csv` lists offices and their public pages only.

## Files
| File | What it holds |
|---|---|
| `inputs/study_area.csv` | Where the model is and what it is for |
| `inputs/groups.csv` | The 75 functional groups, their species and a description |
| `prompts/search_prompt.md` | The search prompt for any AI assistant, written by `R/00_write_search_prompt.R` |
| `prompts/search_prompt_claude_code.md` | The same search, written for Claude Code |
| `source_map.csv` | 143 candidate sources, each with a tier, a web address or DOI, a quote and a locator |
| `offices.csv` | 26 offices and programs that hold data, what to request from each, and the public page |
| `tier_summary.csv` | Best tier for each group, written by `R/05_check_source_map.R` |
| `source_map_check.csv` | Rows to open and read yourself, written by `R/05_check_source_map.R` |

## Best tier per group
| Tier | Meaning | Groups |
|---|---|---|
| A | Data are public and can be downloaded | 34 |
| B | Data exist; a request is needed | 21 |
| C | Only a published value from a similar system | 7 |
| D | None found | 13 |

To rebuild the prompts and the two check files, run from the project folder:

```
Rscript R/00_write_search_prompt.R examples/buzzards-bay
Rscript R/05_check_source_map.R examples/buzzards-bay
```
