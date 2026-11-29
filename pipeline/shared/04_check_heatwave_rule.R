# 04_check_heatwave_rule.R -- try simple heatwave rules on Montsouris (part D)
#
# Run from the project root (after 03_make_weather_daily.R):
#   source("pipeline/shared/04_check_heatwave_rule.R")
#
# Reads  app/data/shared/weather_daily.rds   (Paris-Montsouris, June-September 2024 and 2025)
# Prints the episodes found by several rules and checks which of them overlap
# the periods listed in events.csv (the Paris 2024 Games). The printed output is also saved to
# docs/checks/heatwave_rule_check.txt.
# This is a check only: the final rule and the output tables
# (days.csv, heatwave_events.csv) are built by 07_make_days.R. Base R only.
#
# Rules compared
#   tmax >= 30 / 31 / 32    simple rule: daily max at Montsouris at or above the
#                           threshold for at least `min_days` days in a row.
#   IBM 31/21 (approx.)     approximation of the health-alert indicator used by
#                           Meteo-France / Sante publique France for Paris: the 3-day
#                           mean of tmax >= 31 AND the 3-day mean of tmin >= 21.
#                           Here the 3 days are the day itself and the 2 following
#                           days, and every day of such a window is counted.
#                           The real alert is a forecast decision by Meteo-France
#                           (and uses its own reference station), so this is only
#                           a rough retrospective version.

# ---- Save what is printed -----------------------------------------------------------
# Everything this script prints is also written to docs/checks/heatwave_rule_check.txt, so the
# result of the check is kept in the repository. The file is replaced only when the
# whole script runs without an error. (The code below is not indented, to keep it
# easy to compare with earlier versions.)
check_file <- file.path("docs", "checks", "heatwave_rule_check.txt")
.tmp_out <- tempfile(fileext = ".txt")
.tmp_con <- file(.tmp_out, open = "wt", encoding = "UTF-8")
sink(.tmp_con, split = TRUE)
.run_ok <- FALSE
tryCatch({
cat("# pipeline/shared/04_check_heatwave_rule.R, run on ", format(Sys.time(), "%Y-%m-%d %H:%M %Z"),
    "\n# ", R.version.string, "\n\n", sep = "")

# ---- Settings ------------------------------------------------------------------
weather_file <- file.path("app", "data", "shared", "weather_daily.rds")
min_days     <- 3
thresholds   <- c(30, 31, 32)

# Notable periods (Paris 2024 Games): app/data/shared/events.csv
events_file <- file.path("app", "data", "shared", "events.csv")
if (!file.exists(events_file)) stop("Missing file: ", events_file, call. = FALSE)
periods <- read.csv(events_file, stringsAsFactors = FALSE, fileEncoding = "UTF-8")
periods <- data.frame(name = periods$name, start = as.Date(periods$date_start),
                      end = as.Date(periods$date_end), stringsAsFactors = FALSE)

if (!file.exists(weather_file)) {
  stop("Run pipeline/shared/03_make_weather_daily.R first (from the project root).",
       call. = FALSE)
}
w <- readRDS(weather_file)
w <- w[order(w$date), ]
w$year <- as.integer(format(w$date, "%Y"))
stopifnot(!anyNA(w$tmax_c), !anyNA(w$tmin_c))

# ---- Episodes: runs of consecutive hot days, one year at a time -----------------
find_episodes <- function(d, hot, rule) {
  out <- list()
  for (y in unique(d$year)) {
    i <- which(d$year == y)
    r <- rle(hot[i])
    ends   <- cumsum(r$lengths)
    starts <- ends - r$lengths + 1
    for (k in which(r$values & r$lengths >= min_days)) {
      idx <- i[starts[k]:ends[k]]
      out[[length(out) + 1]] <- data.frame(
        rule = rule, start = d$date[idx[1]], end = d$date[idx[length(idx)]],
        n_days = length(idx),
        tmax_max  = max(d$tmax_c[idx]),
        tmax_mean = round(mean(d$tmax_c[idx]), 1),
        tmin_mean = round(mean(d$tmin_c[idx]), 1),
        hottest_day = d$date[idx[which.max(d$tmax_c[idx])]],
        stringsAsFactors = FALSE
      )
    }
  }
  if (length(out) == 0) return(NULL)
  do.call(rbind, out)
}

episodes <- list()
for (th in thresholds) {
  episodes[[length(episodes) + 1]] <-
    find_episodes(w, w$tmax_c >= th, paste0("tmax >= ", th))
}

# IBM 31/21 approximation: window starting on day J covers J, J+1, J+2
n <- nrow(w)
win_ok <- rep(FALSE, n)
for (j in seq_len(n - 2)) {
  same_year <- w$year[j] == w$year[j + 2]
  win_ok[j] <- same_year &&
    mean(w$tmax_c[j:(j + 2)]) >= 31 && mean(w$tmin_c[j:(j + 2)]) >= 21
}
ibm_hot <- win_ok | c(FALSE, head(win_ok, -1)) | c(FALSE, FALSE, head(win_ok, -2))
episodes[[length(episodes) + 1]] <- find_episodes(w, ibm_hot, "IBM 31/21 (approx.)")

episodes <- do.call(rbind, episodes)
rules <- unique(episodes$rule)
all_rules <- c(paste0("tmax >= ", thresholds), "IBM 31/21 (approx.)")

# ---- Overlap with the periods of events.csv ---------------------------------------
overlap_days <- function(s, e, gs, ge) {
  a <- max(s, gs); b <- min(e, ge)
  if (a > b) 0L else as.integer(b - a) + 1L
}
episodes$days_in_events <- 0L
for (g in seq_len(nrow(periods))) {
  episodes$days_in_events <- episodes$days_in_events +
    mapply(overlap_days, episodes$start, episodes$end, periods$start[g], periods$end[g])
}

# ---- Print ----------------------------------------------------------------------------
cat("Paris-Montsouris, June-September 2024 and 2025 (", nrow(w), " days)\n", sep = "")
cat("Minimum length of an episode:", min_days, "days\n\n")

for (r in all_rules) {
  e <- episodes[episodes$rule == r, ]
  hot_days <- sum(if (r == "IBM 31/21 (approx.)") ibm_hot else
                    w$tmax_c >= as.numeric(sub("tmax >= ", "", r)))
  cat("== ", r, " ==\n", sep = "")
  if (nrow(e) == 0) {
    cat("No episode.\n\n")
    next
  }
  show <- e[, c("start", "end", "n_days", "tmax_max", "tmax_mean", "tmin_mean",
                "hottest_day", "days_in_events")]
  print(show, row.names = FALSE)
  cat(nrow(e), " episode(s), ", sum(e$n_days), " days in episodes",
      " (hot days in total: ", hot_days, ")\n\n", sep = "")
}

cat("== Summary (days in episodes) ==\n")
summary_tab <- do.call(rbind, lapply(all_rules, function(r) {
  e <- episodes[episodes$rule == r, ]
  data.frame(rule = r,
             episodes_2024 = sum(format(e$start, "%Y") == "2024"),
             episodes_2025 = sum(format(e$start, "%Y") == "2025"),
             days_2024 = sum(e$n_days[format(e$start, "%Y") == "2024"]),
             days_2025 = sum(e$n_days[format(e$start, "%Y") == "2025"]),
             days_in_events = sum(e$days_in_events),
             stringsAsFactors = FALSE)
}))
print(summary_tab, row.names = FALSE)

cat("\n== Hottest days of each period of events.csv (Montsouris) ==\n")
for (g in seq_len(nrow(periods))) {
  d <- w[w$date >= periods$start[g] & w$date <= periods$end[g], ]
  cat(periods$name[g], " (", format(periods$start[g]), " to ", format(periods$end[g]),
      "): days with tmax >= 30: ", sum(d$tmax_c >= 30),
      ", max tmax ", max(d$tmax_c), " on ", format(d$date[which.max(d$tmax_c)]),
      "\n", sep = "")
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
