# 01_validations_day.R -- daily rail validations, Ile-de-France (part A: public transport)
#
# Run from the project root (open uge-data-science.Rproj):
#   source("pipeline/transit/01_validations_day.R")
#
# Input : raw files in data-raw/transit/ (not committed)
#           2024: S1, T3, T4 as tab-separated .txt   2025: T1 to T4 as comma-separated .csv
# Output: app/data/transit/validations_day.rds
#
#   * Source: Ile-de-France Mobilites (IDFM), validations on the rail network (NB_FER),
#     documentation: https://eu.ftp.opendatasoft.com/stif/Validations/Donnees_de_validation.pdf
#     download URL: TODO, download date: TODO, licence: TODO
#     (add a row to docs/sources_transit.md)
#   * One row of the output is: one day (all stations and all ticket types added up)
#   * Columns:
#       date        (Date):    IDFM operating day (JOUR), 04:00 to 03:59 the next morning
#       validations (numeric): number of validations at entry on the rail network
#   * Choices made:
#       - only the date and NB_VALD columns are read; all other columns are skipped
#         (this also avoids the "ND" values in the network code column)
#       - every file has its own date format (see the calls in step 1 to 3)
#       - NB_VALD is read as text and everything except digits is removed ("2 093" -> 2093)
#       - NB_VALD = 5 means "5 or fewer" (documentation); left unchanged: in T3 2025 these
#         are 1.0% of the rows and 0.005% of the validations
#       - JOUR is already a day, so there is no time zone conversion
#       - each file is cut down to the study days right after reading

# ---- Settings ------------------------------------------------------------------
if (!file.exists("uge-data-science.Rproj")) {
  stop("Run this script from the project root: open uge-data-science.Rproj in RStudio.", call. = FALSE)
}
rm(list = intersect("daily", ls()))   # an old `daily` from a previous run must not count
library(readr)
library(dplyr)
library(sf)

part     <- "transit" # changed
raw_dir  <- file.path("data-raw", part)
out_file <- file.path("app", "data", part, "validations_day.rds")
key      <- "date"            # one row per day
tz       <- "Europe/Paris"    # not used here: JOUR is already a day, there are no timestamps

# The days of the study: the same ones as the shared table (1 June to 30 September
# of 2024 and 2025). Anything outside is dropped, so every table lines up with `days`.
study_days <- readr::read_csv(
  file.path("app", "data", "shared", "days.csv"),
  col_types = readr::cols_only(date = "D")
)$date

raw_names <- c("2024_S1_NB_FER.txt", "2024_T3_NB_FER.txt", "2024_T4_NB_FER.txt",
               "2025_T1_NB_FER.csv", "2025_T2_NB_FER.csv", "2025_T3_NB_FER.csv",
               "2025_T4_NB_FER.csv")
raw_path  <- function(name) file.path(raw_dir, name)
not_found <- raw_names[!file.exists(raw_path(raw_names))]
if (length(not_found)) {
  stop("Raw file(s) not found:\n  ", paste(raw_path(not_found), collapse = "\n  "),
       "\nPut the downloads in data-raw/", part, "/ (not committed).", call. = FALSE)
}

# ---- 1. Read, 2. Clean, 3. One row per key ------------------------------------------
# Every file is read, cleaned, added up per day and cut down to the study days in one go,
# so only a small table per file stays in memory.

# Gets a table with `date` (Date) and `NB_VALD` (text); returns one row per study day.
per_day <- function(x, label) {
  
  # one name for the ID column: ID_ZDC in most files, ID_ZdC in one
  # alternatively i thought of changing the csv
  zdc_col <- grep("^ID_ZDC$", names(x), ignore.case = TRUE, value = TRUE)
  if (length(zdc_col) != 1) stop("No unique ID_ZDC column in ", label, call. = FALSE)
  x <- rename(x, ID_ZDC = all_of(zdc_col))
  
  
  if (anyNA(x$date)) {
    warning("Unparsed dates in ", label, ": check the date format of this file.", call. = FALSE)
  }
  x %>%
    mutate(date = as.Date(substr(as.character(date), 1, 10))) %>%
    filter(date %in% study_days) %>%
    mutate(validations = if (is.character(NB_VALD)) as.numeric(gsub("[^0-9]", "", NB_VALD))
           else as.numeric(NB_VALD)) %>%
    group_by(date, ID_ZDC) %>%
    summarise(validations = sum(validations, na.rm = TRUE), .groups = "drop")
}

# different schemas, date and ID_ZDC varies with newer
#s1old
schema_old_s1= cols(
  JOUR = col_date(format="%d/%m/%Y"),
  CODE_STIF_TRNS = col_character(),
  CODE_STIF_RES = col_character(),
  CODE_STIF_ARRET = col_character(),
  LIBELLE_ARRET = col_character(),
  ID_ZDC = col_character(),
  CATEGORIE_TITRE = col_character(),
  NB_VALD = col_double()
)

# t3old
schema_old_t3 = cols(
  JOUR = col_date(format="%d/%m/%y"),
  CODE_STIF_TRNS = col_character(),
  CODE_STIF_RES = col_character(),
  CODE_STIF_ARRET = col_character(),
  LIBELLE_ARRET = col_character(),
  ID_ZDC = col_character(),
  CATEGORIE_TITRE = col_character(),
  NB_VALD = col_character() # has empty space
)

# t4old
schema_old_t4 = cols(
  JOUR = col_date(format="%Y-%m-%d"),
  CODE_STIF_TRNS = col_character(),
  CODE_STIF_RES = col_character(),
  CODE_STIF_ARRET = col_character(),
  LIBELLE_ARRET = col_character(),
  ID_ZDC = col_character(),
  CATEGORIE_TITRE = col_character(),
  NB_VALD = col_double()
)

# t1new
schemat1= cols(
  JOUR = col_datetime(format="%Y-%m-%d %H:%M:%S"),
  CODE_STIF_TRNS = col_character(),
  CODE_STIF_RES = col_character(),
  CODE_STIF_ARRET = col_character(),
  LIBELLE_ARRET = col_character(),
  ID_ZdC = col_character(),
  CATEGORIE_TITRE = col_character(),
  NB_VALD = col_double()
)

# t2new differs with s1old by date 
schemat2= cols(
  Date = col_date(format="%d/%m/%Y"),
  CODE_STIF_TRNS = col_character(),
  CODE_STIF_RES = col_character(),
  CODE_STIF_ARRET = col_character(),
  LIBELLE_ARRET = col_character(),
  ID_ZDC = col_character(),
  CATEGORIE_TITRE = col_character(),
  NB_VALD = col_double()
)

# t3new aligns with s1old
# t4new aligns with s1old
#  H%mm%ss



# For files where the date column is called JOUR and parses with one format.
daily_total <- function(f, reader,schema,date_format="JOUR") {
    reader(f, col_types = schema) %>% 
    rename(date = all_of(date_format)) %>%
    per_day(basename(f))
}


s1old <- daily_total(raw_path("2024_S1_NB_FER.txt"), read_tsv, schema_old_s1)
t3old <- daily_total(raw_path("2024_T3_NB_FER.txt"), read_tsv, schema_old_t3) #%>% fix 
         #mutate(NB_VALD = as.numeric(gsub("\\s+", "", NB_VALD)))
t4old <- daily_total(raw_path("2024_T4_NB_FER.txt"), read_tsv, schema_old_t4)

t3new <- daily_total(raw_path("2025_T3_NB_FER.csv"), read_csv, schema_old_s1)
t4new <- daily_total(raw_path("2025_T4_NB_FER.csv"), read_csv, schema_old_s1) # not in study range

t2new <- daily_total(raw_path("2025_T2_NB_FER.csv"), read_csv, schemat2, date_format = "Date")

# the date comes with a time (2025-01-01 0:00:00): keep the first 10 characters
# t1new <- read_csv(raw_path("2025_T1_NB_FER.csv"),
#                   col_types = cols_only(
#                     JOUR    = col_character(),
#                     NB_VALD = col_character()
#                   )) %>%
#   mutate(date = as.Date(substr(JOUR, 1, 10), format = "%Y-%m-%d")) %>%
#   select(date, NB_VALD) %>%
#   per_day("2025_T1_NB_FER.csv")

#not neccessary, not in study interval
t1new <- daily_total(raw_path("2025_T1_NB_FER.csv"), read_csv, schemat1)

daily <- bind_rows(s1old, t3old, t4old, t1new, t2new, t3new, t4new) %>%
  arrange(date)

if (!exists("daily")) {
  stop("Fill in steps 1 to 3: the script must create a table called `daily`.", call. = FALSE)
}

# https://www.comeetie.fr/partage/idfm_entpe/IntroDataIdFM.html
# fixes the problems with the ID_REFA_LDA: 0, Port Dauphine, NA
daily = daily |>
  
  # i think we dont need because we already summarised
  # group_by(JOUR,ID_REFA_LDA) |>
  # summarise(NB_VALD=sum(NB_VALD),NAME=first(LIBELLE_ARRET)) |>
  # mutate(year=year(JOUR)) |>
  # arrange(ID_REFA_LDA,JOUR) |> 
  # ungroup() |>
  #mutate(ID_ZDC=ifelse(is.na(ID_ZDC),474152,ID_ZDC)) # correction des données de porte dauphine
  filter(ID_ZDC !="?" & ID_ZDC !=0)  # supression des données sans localisation

anyNA(daily$ID_ZDC)                # should be FALSE after cleaning
anyDuplicated(daily[c("date", "ID_ZDC")])   # should be 0

### Now coordinate binding #########
# first get csv with dots
schemacords <- cols_only(
  ZdCId        = col_character(),
  ZdCXEpsg2154 = col_number(),
  ZdCYEpsg2154 = col_number()
)

cords =read_delim(raw_path("zones-de-correspondance.csv"),delim=";",col_types = schemacords)
cords %>% count(ZdCId, sort = TRUE) %>% head()

joined <- daily %>%
  mutate(ID_ZDC = as.character(ID_ZDC)) %>%
  left_join(cords, by = c("ID_ZDC" = "ZdCId"), relationship = "many-to-one")


key <- c("date", "ID_ZDC")   # one row per day and station, set where the table gets its final shape

### Compare the 
# ---- 4. Checks -------------------------------------------------------------------------
# The script stops here if the table breaks the conventions, before anything is written.
stopifnot(
  "`daily` must be a data frame with rows" = is.data.frame(daily) && nrow(daily) > 0,
  "some key columns are missing from `daily` (see `key` in the settings)" = all(key %in% names(daily)),
  "`date` must be a Date column"          = inherits(daily$date, "Date"),
  "`date` has missing values"             = !anyNA(daily$date),
  "dates outside the study period"        = all(daily$date %in% study_days),
  "more than one row for the same key"    = !anyDuplicated(daily[key]),
  "ID columns must be character"          = all(vapply(daily[grep("_id$", names(daily))], is.character, logical(1)))
)
missing_days <- setdiff(as.character(study_days), as.character(unique(daily$date)))
cat(nrow(daily), "rows,", length(unique(daily$date)), "of", length(study_days), "study days.\n")
if (length(missing_days)) {
  cat("Study days with no data (check that this is expected):", length(missing_days), "\n")
  cat("  e.g.", paste(utils::head(missing_days, 5), collapse = ", "), "\n")
}

# ---- 5. Write ----------------------------------------------------------------------------
dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
saveRDS(daily, out_file)
size_mb <- file.size(out_file) / 1e6
cat("Written:", out_file, sprintf("(%.1f MB)\n", size_mb))
if (size_mb > 25) warning("The file is over 25 MB: aggregate more before committing it.")
cat("Next: use it in app/R/mod_transit.R with read_app_data(\"transit/", basename(out_file), "\").\n", sep = "")


# ==== Steps from our conversation that are NOT NECESSARY ANYMORE (kept as comments) =========

# Not necessary anymore: removing the single tables to free memory.
# After filtering to the study days and adding up, each table has at most about 120 rows.
# rm(s1old, t3old, t4old, t1new, t2new, t3new, t4new); gc()

# Not necessary anymore: adding up a day that appears in two files (safety net after bind_rows).
# Step 4 stops the script if a date appears twice ("more than one row for the same key").
# daily <- daily %>% group_by(date) %>% summarise(validations = sum(validations), .groups = "drop")

# Not necessary anymore: manual checks of NA dates, date range, duplicates and gaps.
# Step 4 checks for missing dates, dates outside the study period and duplicates, and prints
# the study days without data. Unparsed dates are reported by the warning in per_day().
# sum(is.na(daily$date)); range(daily$date)
# daily %>% count(date) %>% filter(n > 1)
# setdiff(seq(min(daily$date), max(daily$date), by = "day"), daily$date) %>% as.Date()
# sapply(list(s1old, t3old, t4old, t1new, t2new, t3new, t4new), nrow)
#   (with the June-September filter, t4old, t1new and t4new are empty: that is expected)

# Not necessary anymore: comparing the column names of all files.
# Every file is renamed to `date` and `validations` inside the code above.
# lapply(list(s1old, t3old, t4old, t1new, t2new, t3new, t4new), names)

# Not necessary anymore: problems() of the raw reads and a list of non-numeric NB_VALD values.
# The only problems found in NB_VALD were thousands separators ("2 093"), which gsub() removes;
# the "ND" values sit in the network code column, which is not read at all.
# bad <- raw$NB_VALD[is.na(as.integer(gsub("[^0-9]", "", raw$NB_VALD)))]
# length(bad); table(bad)

# Not necessary anymore: treating the masked value NB_VALD == 5 ("5 or fewer").
# Checked once on T3 2025: 1.0% of the rows, 0.005% of the validations -> left unchanged.
# raw <- read_csv(raw_path("2025_T3_NB_FER.csv"),
#                 col_types = cols_only(NB_VALD = col_character())) %>%
#   mutate(NB_VALD = as.integer(gsub("[^0-9]", "", NB_VALD)))
# mean(raw$NB_VALD == 5)
# sum(raw$NB_VALD[raw$NB_VALD == 5]) / sum(raw$NB_VALD)

# Not necessary anymore: saving a separate daily.rds by hand. Step 5 writes the .rds file.
# saveRDS(daily, "daily.rds")
