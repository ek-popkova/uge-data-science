# 02_inspect_weather.R -- first look at the raw weather files (part D)
#
# Run from the project root:   source("pipeline/shared/02_inspect_weather.R")
#
# Prints
#   1. the columns of the weather files,
#   2. the Paris stations (position, altitude),
#   3. for every station and every summer (default: June-September 2024 and 2025),
#      the days missing from the file, the missing values and the values
#      flagged as doubtful.
# The printed output is also saved to docs/checks/weather_check.txt. Base R only.

# ---- Save what is printed -----------------------------------------------------------
# Everything this script prints is also written to docs/checks/weather_check.txt, so the
# result of the check is kept in the repository. The file is replaced only when the
# whole script runs without an error. (The code below is not indented, to keep it
# easy to compare with earlier versions.)
check_file <- file.path("docs", "checks", "weather_check.txt")
.tmp_out <- tempfile(fileext = ".txt")
.tmp_con <- file(.tmp_out, open = "wt", encoding = "UTF-8")
sink(.tmp_con, split = TRUE)
.run_ok <- FALSE
tryCatch({
cat("# pipeline/shared/02_inspect_weather.R, run on ", format(Sys.time(), "%Y-%m-%d %H:%M %Z"),
    "\n# ", R.version.string, "\n\n", sep = "")

# ---- Settings ------------------------------------------------------------------
weather_files <- file.path("data-raw", "shared", c(
  "Q_75_previous-1950-2024_RR-T-Vent.csv.gz",   # contains 2024
  "Q_75_latest-2025-2026_RR-T-Vent.csv.gz"      # contains 2025
))
years         <- c(2024, 2025)
summer_months <- 6:9                            # June to September
key_vars      <- c("TX", "TN", "TM", "RR")      # max / min / mean temperature, rain

if (!all(file.exists(weather_files))) {
  stop("Weather files not found. Run pipeline/shared/01_download.R first ",
       "(from the project root).", call. = FALSE)
}

# ---- 1. Columns ------------------------------------------------------------------
header <- names(utils::read.csv(gzfile(weather_files[2]), sep = ";", nrows = 1,
                                check.names = FALSE))
# The column classes below come from this header and are applied to both files.
stopifnot(identical(header, names(utils::read.csv(gzfile(weather_files[1]), sep = ";", nrows = 1,
                                                  check.names = FALSE))))
is_flag <- header %in% paste0("Q", header)      # QTX is the quality flag of TX, ...
cat(length(header), "columns in the file.\n\n")
cat("Measures and identification (", sum(!is_flag), "):\n", sep = "")
cat(strwrap(paste(header[!is_flag], collapse = "  "), width = 78), sep = "\n")
cat("\nEach measure X has a quality flag QX (", sum(is_flag), " columns): ",
    "0 = protected, 1 = validated, 9 = filtered, 2 = doubtful.\n",
    "Meaning of each column: data-raw/shared/Q_descriptif_champs_RR-T-Vent.csv\n\n",
    sep = "")

# ---- Read only what we need -------------------------------------------------------
keep <- c("NUM_POSTE", "NOM_USUEL", "LAT", "LON", "ALTI", "AAAAMMJJ",
          key_vars, paste0("Q", key_vars), "FFM")
classes <- ifelse(header %in% keep, NA, "NULL")  # NA = let R guess, "NULL" = skip
classes[header %in% c("NUM_POSTE", "AAAAMMJJ")] <- "character"

read_one <- function(f) {
  utils::read.csv(gzfile(f), sep = ";", colClasses = classes, na.strings = "",
                  stringsAsFactors = FALSE)
}
w <- rbind(read_one(weather_files[1]), read_one(weather_files[2]))
w$date <- as.Date(w$AAAAMMJJ, format = "%Y%m%d")
w$year <- as.integer(format(w$date, "%Y"))
w <- w[w$year %in% years & as.integer(format(w$date, "%m")) %in% summer_months, ]
w$station <- paste(w$NUM_POSTE, w$NOM_USUEL)

# All calendar days of the summer of year y
summer_days <- function(y) {
  d <- seq(as.Date(paste0(y, "-01-01")), as.Date(paste0(y, "-12-31")), by = "day")
  d[as.integer(format(d, "%m")) %in% summer_months]
}

# ---- 2. Stations ------------------------------------------------------------------
cat("Stations with data in the selected summers:\n")
stations <- w[!duplicated(w$station), c("station", "LAT", "LON", "ALTI")]
print(stations[order(stations$station), ], row.names = FALSE)

# ---- 3. Missing days and values ----------------------------------------------------
rows <- list()
details <- character()
for (s in sort(unique(w$station))) {
  for (y in years) {
    exp_days <- summer_days(y)
    sub <- w[w$station == s & w$year == y, ]
    idx <- match(exp_days, sub$date)            # NA = the day is not in the file
    row <- data.frame(station = s, year = y, expected = length(exp_days),
                      days_in_file = sum(!is.na(idx)))
    for (v in key_vars) {
      missing_v <- is.na(idx) | is.na(sub[[v]][idx])
      row[[paste0(v, "_missing")]] <- sum(missing_v)
      if (any(missing_v) && !all(missing_v)) {
        details <- c(details, sprintf("%s %d %s: %s", s, y, v,
                                      paste(format(exp_days[missing_v]), collapse = ", ")))
      }
    }
    row$doubtful <- sum(unlist(lapply(key_vars, function(v) {
      sum(sub[[paste0("Q", v)]] == 2, na.rm = TRUE)
    })))
    rows[[length(rows) + 1]] <- row
  }
}
summary_tbl <- do.call(rbind, rows)

cat("\nSummer coverage (", paste(month.abb[range(summer_months)], collapse = "-"),
    "), per station and year:\n", sep = "")
cat("  days_in_file = days present in the file; *_missing = days with no value",
    "(a day absent from the file counts as missing);\n",
    "  doubtful = values with quality flag 2. A column that is missing every day",
    "means the station does not measure it.\n\n")
print(summary_tbl, row.names = FALSE)

if (any(summary_tbl$days_in_file < summary_tbl$expected)) {
  cat("\nSome days are missing from the file for at least one station.\n")
} else {
  cat("\nNo day is missing from the file for any station in these summers.\n")
}
if (length(details)) {
  cat("\nIndividual missing values (only where a variable is partly missing):\n")
  cat(paste0("  ", details), sep = "\n")
}

.run_ok <- TRUE
}, finally = {
  sink()
  close(.tmp_con)
  if (.run_ok) {
    dir.create(dirname(check_file), recursive = TRUE, showWarnings = FALSE)
    if (isTRUE(file.copy(.tmp_out, check_file, overwrite = TRUE))) {
      message("\nOutput saved to ", check_file)
    } else {
      warning("Could not save the output to ", check_file,
              " (is the file open in another program?)", call. = FALSE)
    }
  }
  unlink(.tmp_out)
})
