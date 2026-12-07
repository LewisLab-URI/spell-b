# 04_draft_emails.R
# One draft data-request email per office in requests/contacts.csv, for Kris to check,
# edit and send herself. Nothing is sent by this script.
#
# Run: Rscript R/04_draft_emails.R buzzards-bay
# Output: systems/<system>/requests/draft_emails.csv (office_id, to, subject, draft_email)
# Check: each draft names the right data set, years and area; greeting uses a named
# person only when the contact table rates that person high or medium confidence.

suppressMessages({library(dplyr); library(readr); library(stringr); library(purrr); library(here)})
sys_id <- commandArgs(trailingOnly = TRUE)[1]; if (is.na(sys_id)) sys_id <- "buzzards-bay"
req <- here("systems", sys_id, "requests")
ct  <- read_csv(file.path(req, "contacts.csv"), show_col_types = FALSE, col_types = cols(.default = "c"))
areas <- read_csv(here("systems", sys_id, "data", "derived", "areas_landings.csv"), show_col_types = FALSE)
bay_km2 <- round(areas$study_area_km2[1], 1)

# Landings requests name the reporting areas that hold the bay (from 01_study_areas.R).
landings_note <- sprintf(paste0(
  "For landings, the most useful breakdown is by Massachusetts inshore statistical area 055, ",
  "which holds %.0f%% of the bay (the bay is %.0f%% of area 055), and, if available, NOAA ",
  "statistical area 538 (the bay is only %.0f%% of area 538)."),
  areas$stat_area_share_of_bay_pct[areas$area_id == "055"],
  areas$bay_share_of_stat_area_pct[areas$area_id == "055"],
  areas$bay_share_of_stat_area_pct[areas$area_id == "538"])
# Only offices that hold landings records get the landings paragraph (not, e.g., the lobster survey).
is_landings <- function(x) str_detect(x, regex("statistic|ACCSP|GARFO|recreational|MRIP", ignore_case = TRUE))

first_name_greeting <- function(name, conf, shared) {
  if (is.na(name) || !str_detect(coalesce(conf, ""), regex("^(high|medium)", ignore_case = TRUE))) return("Hello,")
  clean0 <- str_remove_all(name, "^(Capt\\.|Dr\\.|R\\.)\\s*") |> str_remove(",.*$") |> str_remove("\\s*\\(.*\\)")
  # A shared inbox is read by staff: greet generally and ask them to pass it on.
  if (!is.na(shared) && shared != "") return(paste0("Hello,\n\nCould you please pass this request to ", clean0, ", or to whoever handles these data?"))
  clean <- str_remove_all(name, "^(Capt\\.|Dr\\.|R\\.)\\s*") |> str_remove(",.*$") |> str_remove("\\s*\\(.*\\)")
  paste0("Dear ", clean, ",")
}

drafts <- ct |> rowwise() |> mutate(
  to = coalesce(na_if(shared_email, ""), "(see request route)"),
  subject = paste0("Data request: ", str_trunc(program, 110), " for a Buzzards Bay food web model"),
  draft_email = paste0(
    first_name_greeting(named_person, person_confidence, shared_email), "\n\n",
    "I am an assistant professor at the University of Rhode Island Graduate School of Oceanography, ",
    "and I am building an Ecopath food web model of Buzzards Bay (the Buzzards Bay National Estuary Program ",
    "boundary, ", bay_km2, " km2) to examine how nitrogen loading and warming affect eelgrass, shellfish ",
    "and fished species. The model needs a starting biomass for each group and the catch taken from the bay.\n\n",
    "I am writing to ask whether I could obtain the following:\n",
    what_to_request, "\n\n",
    if (is_landings(paste(office, program))) paste0(landings_note, "\n\n") else "",
    "I would use the data only for this model, follow any confidentiality or aggregation rules you set, ",
    "and credit your program in any presentation or publication. If there is a request form or data-sharing ",
    "agreement, I am glad to complete it. If someone else is the right person to ask, I would be grateful ",
    "for a pointer.\n\n",
    "Thank you for your time.\n\n",
    "Kris Lewis\nAssistant Professor\nGraduate School of Oceanography, University of Rhode Island")
) |> ungroup() |> select(office_id, to, subject, draft_email)

write_csv(drafts, file.path(req, "draft_emails.csv"))
cat(nrow(drafts), "draft emails written;", sum(is_landings(paste(ct$office, ct$program))), "mention the landings areas\n")
cat("\nExample (office 4):\n", drafts$draft_email[drafts$office_id == "4"], "\n")
