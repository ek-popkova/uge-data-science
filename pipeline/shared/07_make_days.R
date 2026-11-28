# 07_make_days.R -- build days.csv and heatwave_events.csv (part D)
#
# Run from the project root, after 01, 03 and 05 (open the .Rproj, then in the console):
#   source("pipeline/shared/07_make_days.R")
#
# Reads
#   data-raw/shared/jours_feries_metropole.csv          public holidays
#   data-raw/shared/fr-en-calendrier-scolaire.csv       school calendar
#   data-raw/shared/vigilance/*.json                    heat alert bulletins (05)
#   app/data/shared/weather_daily.rds                   Montsouris weather (03)
# Writes
#   app/data/shared/days.csv              one row per day, 1 June - 30 September 2024 and 2025
#   app/data/shared/heatwave_events.csv   one row per official heatwave event
# The printed output is also saved to docs/checks/days_check.txt.
#
# What is decided here (see README, "Shared data files"):
#   - heatwave_official = orange or red heat alert in Paris on that day (main definition)
#   - heatwave_t30      = Montsouris tmax >= 30 on at least 3 days in a row (second flag)
#   - alert_level       = highest alert colour of the day in Paris time; days with no alert
#                         information at all (17-30 September) are set to "green"
#   - event_id          = the official heatwave event of the day. Baseline days get the
#                         event_id of "their" heatwave later, when the baseline rule is decided
#   - day_type          = left empty until the baseline rule is decided
# Needs the jsonlite package (installed with shiny).

# ---- Save what is printed -----------------------------------------------------------
# The file is replaced only when the whole script runs without an error.
check_file <- file.path("docs", "checks", "days_check.txt")
.tmp_out <- tempfile(fileext = ".txt")
.tmp_con <- file(.tmp_out, open = "wt", encoding = "UTF-8")
sink(.tmp_con, split = TRUE)
.run_ok <- FALSE
tryCatch({
cat("# pipeline/shared/07_make_days.R, run on ", format(Sys.time(), "%Y-%m-%d %H:%M %Z"),
    "\n# ", R.version.string, "\n\n", sep = "")

# ---- Settings ------------------------------------------------------------------
holidays_file <- file.path("data-raw", "shared", "jours_feries_metropole.csv")
school_file   <- file.path("data-raw", "shared", "fr-en-calendrier-scolaire.csv")
vigilance_dir <- file.path("data-raw", "shared", "vigilance")
weather_file  <- file.path("app", "data", "shared", "weather_daily.rds")
out_dir       <- file.path("app", "data", "shared")

years       <- c(2024, 2025)
months      <- 6:9
main_year   <- 2025          # case "main"; the other year is case "extra"
dept        <- "75"          # Paris
heat_id     <- "6"           # phenomenon id of the heat wave ("canicule")
t30_limit   <- 30            # second definition: tmax >= 30 ...
t30_min_run <- 3             # ... on at least 3 days in a row
tz_paris    <- "Europe/Paris"
level_names <- c("1" = "green", "2" = "yellow", "3" = "orange", "4" = "red")

if (!requireNamespace("jsonlite", quietly = TRUE)) {
  stop("This script needs the jsonlite package: install.packages(\"jsonlite\")", call. = FALSE)
}
for (f in c(holidays_file, school_file, weather_file)) {
  if (!file.exists(f)) stop("Missing file: ", f, ". Run the earlier scripts first (from the project root).",
                            call. = FALSE)
}
bulletins <- list.files(vigilance_dir, pattern = "^[0-9]{8}_[0-9]{6}\\.json$", full.names = TRUE)
if (length(bulletins) == 0) stop("No bulletins in ", vigilance_dir,
                                 ". Run pipeline/shared/05_download_vigilance.R first.", call. = FALSE)

# ---- The days -------------------------------------------------------------------
all_days <- seq(as.Date(paste0(min(years), "-01-01")), as.Date(paste0(max(years), "-12-31")), by = "day")
days_seq <- all_days[as.integer(format(all_days, "%Y")) %in% years &
                     as.integer(format(all_days, "%m")) %in% months]
days <- data.frame(date = days_seq)
days$year     <- as.integer(format(days$date, "%Y"))
days$month    <- as.integer(format(days$date, "%m"))
days$iso_week <- as.integer(format(days$date, "%V"))
days$weekday  <- as.integer(format(days$date, "%u"))        # Monday = 1 ... Sunday = 7
days$is_weekend <- days$weekday >= 6

# ---- Public holidays --------------------------------------------------------------
hol <- read.csv(holidays_file, stringsAsFactors = FALSE, fileEncoding = "UTF-8")
hol$date <- as.Date(hol$date)
days$is_public_holiday <- days$date %in% hol$date
days$holiday_name <- hol$nom_jour_ferie[match(days$date, hol$date)]

# A bridge day: the Friday after a Thursday holiday, or the Monday before a Tuesday
# holiday (not a holiday itself). The school calendar's "Pont de l'Ascension" is not used:
# it falls in May, outside the study period.
before_tue <- (days$date + 1) %in% hol$date & as.POSIXlt(days$date + 1)$wday == 2
after_thu  <- (days$date - 1) %in% hol$date & as.POSIXlt(days$date - 1)$wday == 4
days$is_bridge_day <- !days$is_public_holiday & !days$is_weekend &
  ((days$weekday == 1 & before_tue) | (days$weekday == 5 & after_thu))

# ---- School holidays (Ile-de-France: Paris, Creteil, Versailles, all zone C) --------
sc <- read.csv2(school_file, stringsAsFactors = FALSE, fileEncoding = "UTF-8-BOM")
sc <- data.frame(desc = sc[[1]], pop = sc[[2]], start = sc[[3]], end = sc[[4]], acad = sc[[5]],
                 stringsAsFactors = FALSE)
sc <- sc[grepl("^(Paris|Versailles|Cr.teil)$", sc$acad) & grepl("^Vacances", sc$desc) &
         sc$pop != "Enseignants", ]
# The timestamps are UTC (midnight in Paris is 22:00 or 23:00 UTC of the day before).
to_paris_date <- function(x) {
  as.Date(format(as.POSIXct(x, format = "%Y-%m-%dT%H:%M:%S", tz = "UTC"), tz = tz_paris))
}
sc$s <- to_paris_date(sc$start)
sc$e <- to_paris_date(sc$end)                              # the day classes resume
sc <- unique(sc[, c("desc", "s", "e")])
days$school_holiday <- vapply(days$date, function(d) any(d >= sc$s & d < sc$e), logical(1))

# ---- Heat alerts: one level per day ---------------------------------------------------
# Same method as 06_inspect_vigilance.R (checked there against the Sante publique France
# dates): hour by hour, the colour of the LATEST bulletin that covers the hour; the level
# of a day is the highest colour of its 24 hours in Paris time.
as_utc <- function(x) as.POSIXct(x, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
paris_items <- function(b) {
  out <- list()
  for (per in b$periods) {
    for (dom in per$timelaps$domain_ids) {
      if (!identical(as.character(dom$domain_id), dept)) next
      for (ph in dom$phenomenon_items) {
        if (!identical(as.character(ph$phenomenon_id), heat_id)) next
        for (it in ph$timelaps_items) {
          out[[length(out) + 1]] <- data.frame(
            begin = as_utc(it$begin_time), end = as_utc(it$end_time),
            color = as.integer(it$color_id), stringsAsFactors = FALSE)
        }
      }
    }
  }
  if (length(out)) do.call(rbind, out) else NULL
}

cat("Reading", length(bulletins), "bulletins ...\n")
rows <- list()
for (f in bulletins) {
  fn <- basename(f)
  j <- tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) {
    message("Cannot read ", fn, ": ", conditionMessage(e)); NULL })
  if (is.null(j)) next
  b <- if (!is.null(j$product)) j$product else j
  it <- paris_items(b)
  if (is.null(it)) next
  t_upd <- if (length(b$update_time)) as_utc(b$update_time[[1]]) else as.POSIXct(NA, tz = "UTC")
  t_file <- as.POSIXct(substr(fn, 1, 15), format = "%Y%m%d_%H%M%S", tz = "UTC")
  rows[[length(rows) + 1]] <- cbind(file = fn, snap_time = if (is.na(t_upd)) t_file else t_upd, it,
                                    stringsAsFactors = FALSE)
}
if (length(rows) == 0) stop("No canicule timeline for Paris in any bulletin. Run 06_inspect_vigilance.R.",
                            call. = FALSE)
rows <- do.call(rbind, rows)
rows <- rows[order(rows$snap_time, rows$file), ]

h0 <- as.POSIXct(format(min(rows$begin, na.rm = TRUE), "%Y-%m-%d %H:00:00", tz = "UTC"), tz = "UTC")
hours <- seq(h0, max(rows$end, na.rm = TRUE), by = "hour")
state <- rep(NA_integer_, length(hours))
for (r in seq_len(nrow(rows))) {
  covered <- hours >= rows$begin[r] & hours < rows$end[r]
  state[covered] <- rows$color[r]                 # later bulletins overwrite earlier ones
}
hr <- data.frame(day = as.Date(format(hours, tz = tz_paris)), state = state)
hr <- hr[!is.na(hr$state), ]
level_by_day <- tapply(hr$state, hr$day, max)
hours_by_day <- tapply(hr$state, hr$day, length)

lvl <- as.integer(level_by_day[as.character(days$date)])
hrs <- as.integer(hours_by_day[as.character(days$date)])
n_no_info <- sum(is.na(lvl))
n_partial <- sum(!is.na(lvl) & hrs < 24)
lvl[is.na(lvl)] <- 1L                                         # no alert information = green
days$alert_level <- unname(level_names[as.character(lvl)])
days$heatwave_official <- lvl >= 3

# ---- Montsouris weather: the second flag and the peak of each event ---------------------
w <- readRDS(weather_file)
w <- w[order(w$date), ]
stopifnot(!anyNA(w$tmax_c), all(days$date %in% w$date))
tmax <- w$tmax_c[match(days$date, w$date)]
hot <- tmax >= t30_limit
days$heatwave_t30 <- FALSE
for (y in years) {
  i <- which(days$year == y)
  r <- rle(hot[i]); ends <- cumsum(r$lengths); starts <- ends - r$lengths + 1
  for (k in which(r$values & r$lengths >= t30_min_run)) days$heatwave_t30[i[starts[k]:ends[k]]] <- TRUE
}

# ---- Official heatwave events -----------------------------------------------------------
days$event_id <- NA_character_
events <- list()
for (y in years) {
  i <- which(days$year == y)
  r <- rle(days$heatwave_official[i]); ends <- cumsum(r$lengths); starts <- ends - r$lengths + 1
  n <- 0
  for (k in which(r$values)) {
    n <- n + 1
    idx <- i[starts[k]:ends[k]]
    id <- sprintf("%d-hw%d", y, n)
    days$event_id[idx] <- id
    d1 <- days$date[idx[1]]; d2 <- days$date[idx[length(idx)]]
    fmt <- function(d) paste(as.integer(format(d, "%d")), month.abb[as.integer(format(d, "%m"))])
    span <- if (format(d1, "%m") == format(d2, "%m")) {
      paste0(as.integer(format(d1, "%d")), "-", fmt(d2))          # 12-15 Aug
    } else paste(fmt(d1), "-", fmt(d2))                           # 29 Jun - 2 Jul
    events[[length(events) + 1]] <- data.frame(
      event_id = id,
      label = paste0("Heatwave ", span, " ", y),
      case = if (y == main_year) "main" else "extra",
      start_date = d1, end_date = d2, n_days = length(idx),
      max_alert_level = if (any(days$alert_level[idx] == "red")) "red" else "orange",
      peak_tmax_c = max(tmax[idx]),
      definition = "orange or red heat alert for Paris (Meteo-France)",
      notes = NA_character_, stringsAsFactors = FALSE)
  }
}
heatwave_events <- do.call(rbind, events)

days$day_type <- NA_character_                                # decided later (baseline rule)

# ---- Write ------------------------------------------------------------------------------
days <- days[, c("date", "year", "month", "iso_week", "weekday", "is_weekend",
                 "is_public_holiday", "holiday_name", "school_holiday", "is_bridge_day",
                 "alert_level", "heatwave_official", "heatwave_t30", "event_id", "day_type")]
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
write.csv(days, file.path(out_dir, "days.csv"), row.names = FALSE, na = "", fileEncoding = "UTF-8")
write.csv(heatwave_events, file.path(out_dir, "heatwave_events.csv"), row.names = FALSE, na = "",
          fileEncoding = "UTF-8")

# ---- Checks (printed) ---------------------------------------------------------------------
cat("\n== days.csv ==\n")
cat("Rows:", nrow(days), "(expected 244) | duplicated dates:", sum(duplicated(days$date)), "\n")
cat("Days without any alert information (set to green):", n_no_info, "\n")
cat("Days with alert information for only part of the 24 hours:", n_partial, "\n\n")
cat("Alert level per year (rows: year, columns: level):\n")
print(table(year = days$year, level = factor(days$alert_level, levels = unname(level_names))))
cat("\nOfficial heatwave (orange/red) vs temperature rule (tmax >= ", t30_limit, " on ", t30_min_run,
    "+ days in a row), number of days:\n", sep = "")
print(table(official = days$heatwave_official, t30 = days$heatwave_t30))
cat("\nWeekend / public holiday / school holiday / bridge days:",
    sum(days$is_weekend), "/", sum(days$is_public_holiday), "/", sum(days$school_holiday), "/",
    sum(days$is_bridge_day), "\n")
cat("Public holidays in the period:",
    paste(format(days$date[days$is_public_holiday]), days$holiday_name[days$is_public_holiday],
          sep = " ", collapse = "; "), "\n")
cat("Bridge days:", paste(format(days$date[days$is_bridge_day]), collapse = ", "), "\n")
sh <- days$date[days$school_holiday]
cat("School holidays: ", format(min(sh[sh < as.Date("2025-01-01")])), " to ",
    format(max(sh[sh < as.Date("2025-01-01")])), " (2024) and ",
    format(min(sh[sh > as.Date("2025-01-01")])), " to ", format(max(sh[sh > as.Date("2025-01-01")])),
    " (2025)\n", sep = "")

cat("\n== heatwave_events.csv ==\n")
print(heatwave_events[, c("event_id", "case", "start_date", "end_date", "n_days", "max_alert_level",
                          "peak_tmax_c")], row.names = FALSE)

# The Sante publique France dates used in 06 (orange or red in Ile-de-France)
spf <- as.Date(c("2024-08-12", "2024-08-13", "2025-06-29", "2025-06-30", "2025-07-01", "2025-07-02",
                 "2025-08-12", "2025-08-13", "2025-08-14", "2025-08-15"))
miss <- spf[!(spf %in% days$date[days$heatwave_official])]
cat("\nSante publique France orange/red dates not found in days.csv:",
    if (length(miss)) paste(format(miss), collapse = ", ") else "none", "\n")
extra <- days$date[days$heatwave_official & !(days$date %in% spf)]
cat("Official heatwave days not on that list:",
    if (length(extra)) paste(format(extra), collapse = ", ") else "none", "\n")

cat("\nWritten:", file.path(out_dir, "days.csv"), "and", file.path(out_dir, "heatwave_events.csv"), "\n")

.run_ok <- TRUE
}, finally = {
  sink()
  close(.tmp_con)
  if (.run_ok) {
    dir.create(dirname(check_file), recursive = TRUE, showWarnings = FALSE)
    file.copy(.tmp_out, check_file, overwrite = TRUE)
    message("\nOutput saved to ", check_file)
  }
  unlink(.tmp_out)
})
