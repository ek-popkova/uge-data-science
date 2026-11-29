# 00_template.R -- template for a pipeline script (part A: public transport)
#
# HOW TO USE
#   1. Copy this file to pipeline/transit/01_<what_it_makes>.R and fill in the TODOs.
#      Keep the template itself unchanged, so everyone can copy it.
#   2. Open uge-data-science.Rproj (the working directory must be the project root)
#      and run:   source("pipeline/transit/01_<what_it_makes>.R")
#   3. Commit the script and the .rds it writes to app/data/transit/. The raw data is
#      NOT committed (data-raw/ is ignored), so say below where it comes from.
#
# Input : raw files in data-raw/transit/
# Output: app/data/transit/<topic>_<grain>.rds     (README, "Conventions")
#
# Write here, because the report uses it (and add a row to docs/sources_transit.md):
#   * Source: TODO name, URL, download date, licence
#   * One row of the output is: TODO (e.g. one station on one day)
#   * Columns: TODO name (type): meaning
#   * Choices made: TODO filters, missing values, how timestamps become dates

# ---- Settings ------------------------------------------------------------------
if (!file.exists("uge-data-science.Rproj")) {
  stop("Run this script from the project root: open uge-data-science.Rproj in RStudio.", call. = FALSE)
}
rm(list = intersect("daily", ls()))   # an old `daily` from a previous run must not count
part     <- "transit"
raw_file <- file.path("data-raw", part, "TODO_raw_file.csv")            # TODO
out_file <- file.path("app", "data", part, "TODO_topic_grain.rds")      # TODO, e.g. "validations_day.rds"
key      <- c("date", "station_id")   # TODO: the columns that identify a row (use "date" alone for a one-row-per-day table)
tz       <- "Europe/Paris"

# The days of the study: the same ones as the shared table (1 June to 30 September
# of 2024 and 2025). Anything outside is dropped, so every table lines up with `days`.
study_days <- readr::read_csv(
  file.path("app", "data", "shared", "days.csv"),
  col_types = readr::cols_only(date = "D")
)$date

if (!file.exists(raw_file)) {
  stop("Raw file not found: ", raw_file, "\nPut the download in data-raw/", part,
       "/ (not committed) and set `raw_file` above.", call. = FALSE)
}

# This table must have one row per key, with `date` (a Date, Paris day) in the key. A table
# without a date (station coordinates, commune attributes) uses 00_template_static.R.
# The whole-summer chart of your module needs one value per date: aggregate over stations
# there (see mod_transit.R), or in a second table written here.

# ---- 1. Read ---------------------------------------------------------------------
# Read IDs as text so leading zeros survive, then convert the other columns.
# TODO: adapt to your file (delimiter, encoding, column names).
raw <- readr::read_csv(raw_file, col_types = readr::cols(.default = "c"))

# ---- 2. Clean ----------------------------------------------------------------------
# TODO: build `date` (class Date, local Paris day) and the ID columns (character).
# Timestamps in UTC must be converted BEFORE taking the date, otherwise the evening
# hours land on the wrong day:
#   raw$datetime <- lubridate::with_tz(lubridate::ymd_hms(raw$timestamp, tz = "UTC"), tz)
#   raw$date     <- as.Date(raw$datetime, tz = tz)
#   raw$station_id <- as.character(raw$station_id)

# ---- 3. One row per key ---------------------------------------------------------------
# TODO: aggregate to the grain of the output and keep only the study days, e.g.
#   daily <- raw |>
#     dplyr::group_by(date, station_id) |>
#     dplyr::summarise(validations = sum(as.numeric(n_value), na.rm = TRUE), .groups = "drop")
#   daily <- daily[daily$date %in% study_days, ]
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
