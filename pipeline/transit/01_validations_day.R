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
  # rows with an unparsed date would vanish silently in the filter below
  if (anyNA(x$date)) {
    warning("Unparsed dates in ", label, ": check the date format of this file.", call. = FALSE)
  }
  x %>%
    filter(date %in% study_days) %>%
    mutate(validations = as.numeric(gsub("[^0-9]", "", NB_VALD))) %>%
    group_by(date) %>%
    summarise(validations = sum(validations, na.rm = TRUE), .groups = "drop")
}

# For files where the date column is called JOUR and parses with one format.
daily_total <- function(f, reader, date_fmt) {
  reader(f, col_types = cols_only(
    JOUR    = col_date(format = date_fmt),
    NB_VALD = col_character()
  )) %>%
    rename(date = JOUR) %>%
    per_day(basename(f))
}

# day/month/2-digit year (01/07/24)
s1old <- daily_total(raw_path("2024_S1_NB_FER.txt"), read_tsv, "%d/%m/%Y")
t3old <- daily_total(raw_path("2024_T3_NB_FER.txt"), read_tsv, "%d/%m/%y")

# day/month/4-digit year (01/07/2025)
t3new <- daily_total(raw_path("2025_T3_NB_FER.csv"), read_csv, "%d/%m/%Y")
t4new <- daily_total(raw_path("2025_T4_NB_FER.csv"), read_csv, "%d/%m/%Y")

# year-first (2024-10-01; t4old was already read as a date)
t4old <- daily_total(raw_path("2024_T4_NB_FER.txt"), read_tsv, "%Y-%m-%d")

# the date column is called "Date" in this file
t2new <- read_csv(raw_path("2025_T2_NB_FER.csv"),
                  col_types = cols_only(
                    Date    = col_date(format = "%d/%m/%Y"),
                    NB_VALD = col_character()
                  )) %>%
  rename(date = Date) %>%
  per_day("2025_T2_NB_FER.csv")

# the date comes with a time (2025-01-01 0:00:00): keep the first 10 characters
t1new <- read_csv(raw_path("2025_T1_NB_FER.csv"),
                  col_types = cols_only(
                    JOUR    = col_character(),
                    NB_VALD = col_character()
                  )) %>%
  mutate(date = as.Date(substr(JOUR, 1, 10), format = "%Y-%m-%d")) %>%
  select(date, NB_VALD) %>%
  per_day("2025_T1_NB_FER.csv")

daily <- bind_rows(s1old, t3old, t4old, t1new, t2new, t3new, t4new) %>%
  arrange(date)

if (!exists("daily")) {
  stop("Fill in steps 1 to 3: the script must create a table called `daily`.", call. = FALSE)
}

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
