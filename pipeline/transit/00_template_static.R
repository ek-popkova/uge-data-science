# 00_template_static.R -- template for a table WITHOUT a date (part A: public transport)
#
# For descriptive tables that do not change from day to day: station or sensor
# coordinates and attributes, commune characteristics (income, green space), and so on.
# A table with one row per day (or per day and station) uses 00_template.R instead.
#
# HOW TO USE
#   1. Copy this file to pipeline/transit/02_<what_it_makes>.R and fill in the TODOs.
#   2. Run from the project root:   source("pipeline/transit/02_<what_it_makes>.R")
#   3. Commit the script and the .rds it writes to app/data/transit/ (raw data is not committed).
#
# In the module, read it with read_app_data("transit/<name>.rds") and join it to your daily
# table on the ID column (station_id). Points are stored as `lon`, `lat` (WGS84); areas as
# GeoJSON files in app/data/transit/, read with sf::st_read() (README, "Conventions").
#
# Write here, because the report uses it (and add a row to docs/sources_transit.md):
#   * Source: TODO name, URL, download date, licence
#   * One row of the output is: TODO (e.g. one station)
#   * Columns: TODO name (type): meaning

# ---- Settings ------------------------------------------------------------------
if (!file.exists("uge-data-science.Rproj")) {
  stop("Run this script from the project root: open uge-data-science.Rproj in RStudio.", call. = FALSE)
}
rm(list = intersect("static", ls()))
part     <- "transit"
raw_file <- file.path("data-raw", part, "TODO_raw_file.csv")            # TODO
out_file <- file.path("app", "data", part, "TODO_topic.rds")            # TODO, e.g. "stations.rds"
key      <- "station_id"             # TODO: the column that identifies a row

if (!file.exists(raw_file)) {
  stop("Raw file not found: ", raw_file, "\nPut the download in data-raw/", part,
       "/ (not committed) and set `raw_file` above.", call. = FALSE)
}

# ---- 1. Read and clean ------------------------------------------------------------
# Read IDs as text so leading zeros survive (INSEE commune codes have 5 characters).
# TODO: adapt to your file.
raw <- readr::read_csv(raw_file, col_types = readr::cols(.default = "c"))
# static <- raw |>
#   dplyr::transmute(station_id = as.character(station_id), lon = as.numeric(lon), lat = as.numeric(lat), ...)
if (!exists("static")) {
  stop("Fill in step 1: the script must create a table called `static`.", call. = FALSE)
}

# ---- 2. Checks -----------------------------------------------------------------------
stopifnot(
  "`static` must be a data frame with rows"            = is.data.frame(static) && nrow(static) > 0,
  "key column missing from `static`"                    = key %in% names(static),
  "`station_id` must be character"                           = is.character(static[[key]]),
  "missing values in the key"                           = !anyNA(static[[key]]),
  "more than one row for the same key"                  = !anyDuplicated(static[[key]]),
  "no `date` column here: use 00_template.R for daily tables" = !"date" %in% names(static),
  "`lon` must be between -180 and 180 (WGS84)"          = !"lon" %in% names(static) || all(static$lon >= -180 & static$lon <= 180, na.rm = TRUE),
  "`lat` must be between -90 and 90 (WGS84)"            = !"lat" %in% names(static) || all(static$lat >= -90 & static$lat <= 90, na.rm = TRUE)
)
cat(nrow(static), "rows,", ncol(static), "columns.\n")

# ---- 3. Write ---------------------------------------------------------------------------
dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
saveRDS(static, out_file)
size_mb <- file.size(out_file) / 1e6
cat("Written:", out_file, sprintf("(%.1f MB)\n", size_mb))
if (size_mb > 25) warning("The file is over 25 MB: simplify it before committing it.")
