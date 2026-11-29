# 07_make_days.R -- build days.csv and heatwave_events.csv (part D)
#
# Run from the project root, after 01, 03 and 05 (open the .Rproj, then in the console):
#   source("pipeline/shared/07_make_days.R")
#
# Reads
#   app/data/shared/events.csv                          notable periods (edited by hand)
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
#   - alert_hours_orange_plus = number of hours (0-24, Paris time) of the day in orange or red
#   - heatwave_official = at least 12 hours of orange or red heat alert in Paris on that day,
#                         and the day is not a public holiday (main definition)
#   - heatwave_t30      = Montsouris tmax >= 30 on at least 3 days in a row (second flag)
#   - alert_level       = highest alert colour of the day in Paris time; days with no alert
#                         information at all (17-30 September) are set to "green"
#   - alert_known       = TRUE when the alert archive covers all 24 hours of the day
#   - tmax_c            = daily maximum temperature at Montsouris (from weather_daily.rds)
#   - event_id          = the official heatwave event of the day; baseline days carry the
#                         event_id of the heatwave they are compared with
#   - case              = "main" or "extra", the case of the event_id of the day
#   - day_type          = "heatwave" (the days of an official event), "baseline" (see below)
#                         or empty. Baseline rule: for each event, the days within 3 weeks
#                         before and after it, in the same year, on the same weekdays as
#                         the heatwave days, with the same school-holiday status, that are
#                         not public holidays, have a known green alert, a tmax below 30 and
#                         are not inside any period listed in events.csv (the Paris 2024
#                         Games, for now)
# Needs the jsonlite package (installed with shiny).

# ---- Save what is printed -----------------------------------------------------------
# The check file is replaced only when the whole script runs without an error. The two CSV
# files are written only after all the validations at the end of the data steps have passed.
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
min_alert_hours <- 12        # a heatwave day needs at least 12 hours of orange or red alert
dept        <- "75"          # Paris
heat_id     <- "6"           # phenomenon id of the heat wave ("canicule")
t30_limit   <- 30            # second definition: tmax >= 30 ...
t30_min_run <- 3             # ... on at least 3 days in a row
baseline_weeks <- 3          # baseline days: up to 3 weeks before and after an event

# events.csv is edited by hand. Every day inside one of its periods (date_start to
# date_end, both included) is never used as a baseline day.
events_file <- file.path(out_dir, "events.csv")
tz_paris    <- "Europe/Paris"
level_names <- c("1" = "green", "2" = "yellow", "3" = "orange", "4" = "red")

if (!requireNamespace("jsonlite", quietly = TRUE)) {
  stop("This script needs the jsonlite package: install.packages(\"jsonlite\")", call. = FALSE)
}
for (f in c(holidays_file, school_file, weather_file, events_file)) {
  if (!file.exists(f)) stop("Missing file: ", f, ". Run the earlier scripts first (from the project root); ",
                            "events.csv comes with the repository.", call. = FALSE)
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
# holiday (not a holiday itself). The school calendar's "Pont de l'Ascension" rows are not
# used: the 2024 one is in May, the 2025 one ends on 1 June (a Sunday).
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
level_by_day  <- tapply(hr$state, hr$day, max)
hours_by_day  <- tapply(hr$state, hr$day, length)
orange_by_day <- tapply(hr$state >= 3, hr$day, sum)

key <- as.character(days$date)
lvl <- as.integer(level_by_day[key])
hrs <- as.integer(hours_by_day[key]);  hrs[is.na(hrs)] <- 0L
n_orange <- as.integer(orange_by_day[key]); n_orange[is.na(n_orange)] <- 0L
n_no_info <- sum(hrs == 0L)
n_partial <- sum(hrs > 0L & hrs < 24L)
lvl[is.na(lvl)] <- 1L                                         # no alert information = green
days$alert_level <- unname(level_names[as.character(lvl)])
days$alert_hours_orange_plus <- n_orange
days$alert_known <- hrs == 24L

# Main definition: at least `min_alert_hours` hours of orange or red, and not a public holiday.
alert_enough <- days$alert_hours_orange_plus >= min_alert_hours
days$heatwave_official <- alert_enough & !days$is_public_holiday
dropped_holiday <- days$date[alert_enough & days$is_public_holiday]

# ---- Montsouris weather: the second flag and the peak of each event ---------------------
w <- readRDS(weather_file)
w <- w[order(w$date), ]
stopifnot(!anyNA(w$tmax_c), all(days$date %in% w$date))
tmax <- w$tmax_c[match(days$date, w$date)]
days$tmax_c <- tmax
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
    span <- if (d1 == d2) {
      fmt(d1)                                                     # 12 Aug
    } else if (format(d1, "%m") == format(d2, "%m")) {
      paste0(as.integer(format(d1, "%d")), "-", fmt(d2))          # 12-14 Aug
    } else paste(fmt(d1), "-", fmt(d2))                           # 29 Jun - 2 Jul
    events[[length(events) + 1]] <- data.frame(
      event_id = id,
      label = paste0("Heatwave ", span, " ", y),
      case = if (y == main_year) "main" else "extra",
      start_date = d1, end_date = d2, n_days = length(idx),
      max_alert_level = if (any(days$alert_level[idx] == "red")) "red" else "orange",
      peak_tmax_c = max(tmax[idx]),
      definition = paste0("at least ", min_alert_hours,
                          " h of orange or red heat alert for Paris on a day that is not a public holiday (Meteo-France)"),
      notes = NA_character_, stringsAsFactors = FALSE)
  }
}
if (length(events)) {
  heatwave_events <- do.call(rbind, events)
} else {
  cat("No official heatwave event found with the current rule.\n")
  heatwave_events <- data.frame(
    event_id = character(), label = character(), case = character(),
    start_date = as.Date(character()), end_date = as.Date(character()), n_days = integer(),
    max_alert_level = character(), peak_tmax_c = numeric(), definition = character(),
    notes = character(), stringsAsFactors = FALSE)
}

# ---- Baseline days ---------------------------------------------------------------------
days$day_type <- NA_character_
days$day_type[!is.na(days$event_id)] <- "heatwave"
periods <- read.csv(events_file, stringsAsFactors = FALSE, fileEncoding = "UTF-8")
stopifnot(all(c("date_start", "date_end", "name") %in% names(periods)))
periods$date_start <- as.Date(periods$date_start)
periods$date_end   <- as.Date(periods$date_end)
stopifnot(!anyNA(periods$date_start), !anyNA(periods$date_end),
          all(periods$date_end >= periods$date_start))
in_events <- vapply(days$date, function(d) any(d >= periods$date_start & d <= periods$date_end),
                    logical(1))

cands <- list()
funnel <- list()
for (e in seq_len(nrow(heatwave_events))) {
  ev  <- heatwave_events$event_id[e]
  ie  <- which(days$event_id == ev)                       # the heatwave days of the event
  d1  <- heatwave_events$start_date[e]; d2 <- heatwave_events$end_date[e]
  step <- list()
  ok <- days$year == as.integer(format(d1, "%Y")) & is.na(days$event_id) &
        days$date >= d1 - 7 * baseline_weeks & days$date <= d2 + 7 * baseline_weeks
  step$window <- sum(ok)
  same_wd <- vapply(seq_len(nrow(days)), function(i) days$weekday[i] %in% days$weekday[ie], logical(1))
  ok <- ok & same_wd;                                      step$same_weekday <- sum(ok)
  same_sch <- vapply(seq_len(nrow(days)), function(i)
    any(days$weekday[ie] == days$weekday[i] & days$school_holiday[ie] == days$school_holiday[i]),
    logical(1))
  ok <- ok & same_sch;                                     step$same_school_status <- sum(ok)
  ok <- ok & !days$is_public_holiday;                      step$no_public_holiday <- sum(ok)
  ok <- ok & days$alert_level == "green" & days$alert_known; step$green_and_known <- sum(ok)
  ok <- ok & days$tmax_c < t30_limit;                      step$tmax_below_30 <- sum(ok)
  ok <- ok & !in_events;                                   step$outside_events <- sum(ok)
  funnel[[ev]] <- unlist(step)
  i <- which(ok)
  if (length(i)) cands[[ev]] <- data.frame(row = i, event_id = ev,
                                           dist = pmin(abs(as.integer(days$date[i] - d1)),
                                                       abs(as.integer(days$date[i] - d2))),
                                           stringsAsFactors = FALSE)
}
n_shared <- 0L
if (length(cands)) {
  cands <- do.call(rbind, cands)
  # A day that qualifies for two events goes to the nearer one (the earlier one on a tie).
  n_shared <- sum(duplicated(cands$row))
  cands <- cands[order(cands$row, cands$dist, cands$event_id), ]
  cands <- cands[!duplicated(cands$row), ]
  days$day_type[cands$row] <- "baseline"
  days$event_id[cands$row] <- cands$event_id
}
days$case <- heatwave_events$case[match(days$event_id, heatwave_events$event_id)]

# ---- Validate, then write ---------------------------------------------------------------
days <- days[, c("date", "year", "month", "iso_week", "weekday", "is_weekend",
                 "is_public_holiday", "holiday_name", "school_holiday", "is_bridge_day",
                 "alert_level", "alert_hours_orange_plus", "alert_known", "tmax_c",
                 "heatwave_official", "heatwave_t30", "event_id", "case", "day_type")]
is_bl <- days$day_type %in% "baseline"
is_hw <- days$day_type %in% "heatwave"
stopifnot(
  nrow(days) == 244, !anyDuplicated(days$date),
  all(days$alert_hours_orange_plus >= 0 & days$alert_hours_orange_plus <= 24),
  !any(days$is_public_holiday & days$heatwave_official),       # a heatwave day is never a holiday
  all(days$alert_hours_orange_plus[days$heatwave_official] >= min_alert_hours),
  identical(is_hw, days$heatwave_official),
  all(days$event_id[!is.na(days$event_id)] %in% heatwave_events$event_id),
  all(days$alert_level[is_bl] == "green"), all(days$alert_known[is_bl]),
  all(days$tmax_c[is_bl] < t30_limit),
  !any(days$is_public_holiday[is_bl]), !any(in_events[is_bl]),
  !any(days$heatwave_official[is_bl]),
  identical(is.na(days$event_id), is.na(days$case)), identical(is.na(days$event_id), is.na(days$day_type))
)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
# eol = "\n": the same bytes on Windows and Linux, so the checksums in app/manifest.json
# match the files that git stores.
write.csv(days, file.path(out_dir, "days.csv"), row.names = FALSE, na = "", fileEncoding = "UTF-8",
          eol = "\n")
write.csv(heatwave_events, file.path(out_dir, "heatwave_events.csv"), row.names = FALSE, na = "",
          fileEncoding = "UTF-8", eol = "\n")

# ---- Checks (printed) ---------------------------------------------------------------------
cat("\n== days.csv ==\n")
cat("Rows:", nrow(days), "(expected 244) | duplicated dates:", sum(duplicated(days$date)), "\n")
cat("Days without any alert information (set to green):", n_no_info, "\n")
cat("Days with alert information for only part of the 24 hours:", n_partial, "\n")
cat("alert_known = FALSE on", sum(!days$alert_known), "days\n\n")
cat("Alert level per year (rows: year, columns: level; highest colour of the day):\n")
print(table(year = days$year, level = factor(days$alert_level, levels = unname(level_names))))
oh <- days[days$alert_hours_orange_plus > 0,
           c("date", "alert_level", "alert_hours_orange_plus", "is_public_holiday", "heatwave_official")]
cat("\nDays with at least one hour of orange or red (heatwave_official needs ", min_alert_hours,
    " hours and no public holiday):\n", sep = "")
print(oh, row.names = FALSE)
cat("Days with enough orange/red hours that are dropped because they are public holidays:",
    if (length(dropped_holiday)) paste(format(dropped_holiday), collapse = ", ") else "none", "\n")
cat("\nOfficial heatwave vs temperature rule (tmax >= ", t30_limit, " on ", t30_min_run,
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
has_oh <- days$date[days$alert_hours_orange_plus > 0]
cat("\nSante publique France orange/red dates with at least one orange/red hour in days.csv:",
    sum(spf %in% has_oh), "of", length(spf), "\n")
cat("Those that are not heatwave days (fewer than ", min_alert_hours, " hours, or a public holiday): ",
    if (any(spf %in% has_oh & !(spf %in% days$date[days$heatwave_official])))
      paste(format(spf[spf %in% has_oh & !(spf %in% days$date[days$heatwave_official])]), collapse = ", ")
    else "none", "\n", sep = "")
cat("Sante publique France dates with no orange/red hour at all:",
    if (any(!(spf %in% has_oh))) paste(format(spf[!(spf %in% has_oh)]), collapse = ", ") else "none", "\n")
extra <- days$date[days$heatwave_official & !(days$date %in% spf)]
cat("Official heatwave days not on that list:",
    if (length(extra)) paste(format(extra), collapse = ", ") else "none", "\n")

cat("\n== Heatwave and baseline days per event ==\n")
cat("Baseline: same year, up to ", baseline_weeks, " weeks before and after, same weekdays as the heatwave days,\n",
    "same school-holiday status, no public holiday, known green alert, tmax below ", t30_limit,
    ", not inside a period of events.csv:\n", sep = "")
if (nrow(periods)) cat(paste0("  ", format(periods$date_start), " to ", format(periods$date_end), "  ",
                              periods$name, "\n"), sep = "")
if (length(funnel)) {
  cat("Days left after each condition (conditions are applied in this order):\n")
  print(do.call(rbind, funnel))
  cnt <- do.call(rbind, lapply(heatwave_events$event_id, function(ev) {
    d <- days[days$event_id %in% ev, ]
    hw <- d[d$day_type %in% "heatwave", ]; bl <- d[d$day_type %in% "baseline", ]
    e <- heatwave_events[heatwave_events$event_id == ev, ]
    data.frame(event_id = ev, heatwave_days = nrow(hw), baseline_days = nrow(bl),
               before = sum(bl$date < e$start_date), after = sum(bl$date > e$end_date),
               tmax_heatwave_mean = round(mean(hw$tmax_c), 1),
               tmax_baseline_mean = round(mean(bl$tmax_c), 1),
               tmax_baseline_max = if (nrow(bl)) max(bl$tmax_c) else NA_real_,
               stringsAsFactors = FALSE)
  }))
  print(cnt, row.names = FALSE)
  cat("Days that qualified for two events (given to the nearer one):", n_shared, "\n")
  for (ev in heatwave_events$event_id) {
    bl <- days[days$event_id %in% ev & days$day_type %in% "baseline", ]
    cat("\nBaseline days of ", ev, ":\n  ",
        if (nrow(bl)) paste(format(bl$date, "%a %d %b"), collapse = ", ") else "none", "\n", sep = "")
  }
}

cat("\nWritten:", file.path(out_dir, "days.csv"), "and", file.path(out_dir, "heatwave_events.csv"), "\n")

.run_ok <- TRUE
}, finally = {
  sink()
  close(.tmp_con)
  if (.run_ok) {
    dir.create(dirname(check_file), recursive = TRUE, showWarnings = FALSE)
    if (isTRUE(file.copy(.tmp_out, check_file, overwrite = TRUE))) {
      message("\nOutput saved to ", check_file)
    } else {
      warning("Could not save the output to ", check_file, " (is the file open in another program?)",
              call. = FALSE)
    }
  }
  unlink(.tmp_out)
})
