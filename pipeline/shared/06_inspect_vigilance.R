# 06_inspect_vigilance.R -- first look at the heat alerts for Paris (part D)
#
# Run from the project root (after 05_download_vigilance.R):
#   source("pipeline/shared/06_inspect_vigilance.R")
#
# Reads the files in data-raw/shared/vigilance/ and prints
#   1. the structure of one bulletin file (what the fields look like),
#   2. what is found for Paris (departement 75) and the heat wave phenomenon,
#   3. the alert level of Paris for every day of June-September 2024 and 2025
#      (one number per day: the highest level in force that day),
#   4. a check against the alert dates written in the Sante publique France
#      bulletins (the ones we found while looking for a definition),
#   5. the same reading for the 8 departements of Ile-de-France, compared with Paris
#      (section 6 of the output: the heatwave days are defined with Paris and used for
#      the whole region).
# The printed output is also saved to docs/checks/vigilance_check.txt.
# Needs the jsonlite package (installed with shiny).
#
# File layout (seen in the real files):
#   product$periods[[k]]               k = "J" (rest of the bulletin's day) and "J1" (next day)
#     $timelaps$domain_ids[[i]]        one entry per departement: domain_id, max_color_id
#       $phenomenon_items[[m]]         phenomenon_id ("6" = canicule), phenomenon_max_color_id
#         $timelaps_items[[n]]         begin_time, end_time (UTC), color_id
# Colours: 1 green, 2 yellow, 3 orange, 4 red. Paris = domain_id "75" (ids such as
# "7510" are the coastal strips of other departements, not Paris).
#
# How a day is read (a choice made here, to be confirmed after we see the output):
#   Bulletins are issued several times a day and each one covers the time from its
#   issue to the end of the next day. We rebuild what was in force hour by hour: for
#   every hour, the colour given by the LATEST bulletin that covers it. The level of a
#   day is the highest colour of its 24 hours (Paris time).

# ---- Save what is printed -----------------------------------------------------------
# Everything this script prints is also written to docs/checks/vigilance_check.txt, so the
# result of the check is kept in the repository. The file is replaced only when the
# whole script runs without an error. (The code below is not indented, to keep it
# easy to compare with earlier versions.)
check_file <- file.path("docs", "checks", "vigilance_check.txt")
.tmp_out <- tempfile(fileext = ".txt")
.tmp_con <- file(.tmp_out, open = "wt", encoding = "UTF-8")
sink(.tmp_con, split = TRUE)
.run_ok <- FALSE
tryCatch({
cat("# pipeline/shared/06_inspect_vigilance.R, run on ", format(Sys.time(), "%Y-%m-%d %H:%M %Z"),
    "\n# ", R.version.string, "\n\n", sep = "")

# ---- Settings ------------------------------------------------------------------
in_dir   <- file.path("data-raw", "shared", "vigilance")
dept     <- "75"          # Paris
idf_depts <- c("75", "77", "78", "91", "92", "93", "94", "95")   # the 8 departements of Ile-de-France
heat_id  <- "6"           # phenomenon id of the heat wave ("canicule")
years    <- c(2024, 2025)
months   <- 6:9
tz_paris <- "Europe/Paris"
color_names <- c("1" = "green", "2" = "yellow", "3" = "orange", "4" = "red")

# Alert periods reported by Sante publique France (Ile-de-France bulletins):
# minimum level we expect for Paris on these days.
expected <- data.frame(
  day = as.Date(c("2024-08-12", "2024-08-13",
                  "2025-06-28", "2025-06-29", "2025-06-30", "2025-07-01", "2025-07-02",
                  "2025-08-11", "2025-08-12", "2025-08-13", "2025-08-14", "2025-08-15")),
  min_level = c(3, 3,
                2, 3, 3, 4, 3,
                2, 3, 3, 3, 3),
  note = c("orange", "orange",
           "yellow", "orange", "orange", "red from noon", "red until 06:00, orange until 22:00",
           "yellow", "orange", "orange", "orange", "orange, ended during this day"),
  stringsAsFactors = FALSE
)

if (!requireNamespace("jsonlite", quietly = TRUE)) {
  stop("The jsonlite package is missing: run renv::install(\"jsonlite\").", call. = FALSE)
}
files <- list.files(in_dir, pattern = "^[0-9]{8}_[0-9]{6}\\.json$", full.names = TRUE)
if (length(files) == 0) {
  stop("No files in ", in_dir, ". Run pipeline/shared/05_download_vigilance.R first.",
       call. = FALSE)
}
cat(length(files), "bulletin files in", in_dir, "\n\n")

read_bulletin <- function(f) jsonlite::fromJSON(f, simplifyVector = FALSE)
# The fields sit inside a "product" block (or at the top, in an older layout).
body <- function(j) if (!is.null(j$product)) j$product else j
as_utc <- function(x) as.POSIXct(x, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
one <- function(x) if (length(x)) x[[1]] else NA

# The canicule items of one departement in one bulletin, as a data frame (one row per item).
heat_items <- function(b, dep) {
  out <- list()
  for (per in b$periods) {
    for (dom in per$timelaps$domain_ids) {
      if (!identical(as.character(dom$domain_id), dep)) next
      for (ph in dom$phenomenon_items) {
        if (!identical(as.character(ph$phenomenon_id), heat_id)) next
        for (it in ph$timelaps_items) {
          out[[length(out) + 1]] <- data.frame(
            echeance = as.character(one(per$echeance)),
            begin = as_utc(it$begin_time), end = as_utc(it$end_time),
            color = as.integer(it$color_id), stringsAsFactors = FALSE)
        }
      }
    }
  }
  if (length(out)) do.call(rbind, out) else NULL
}
paris_items <- function(b) heat_items(b, dept)

# ---- 1. Structure of one file --------------------------------------------------------
# A bulletin of the evening of the probe day if there is one, else the last file.
pick <- files[grepl("^20250701_", basename(files))]
sample_file <- if (length(pick)) pick[length(pick)] else files[length(files)]
j <- read_bulletin(sample_file)
b <- body(j)
cat("== 1. Structure of ", basename(sample_file), " ==\n", sep = "")
cat("Top-level fields:", paste(names(j), collapse = ", "), "\n")
if (!is.null(j$product)) cat("Fields inside 'product':", paste(names(b), collapse = ", "), "\n")
cat("update_time:", format(one(b$update_time)), "  domain_id:", format(one(b$domain_id)),
    "  global_max_color_id:", format(one(b$global_max_color_id)), "\n")
for (per in b$periods) {
  doms <- vapply(per$timelaps$domain_ids, function(d) as.character(d$domain_id), "")
  cat("period ", format(one(per$echeance)), ": ", format(one(per$begin_validity_time)), " to ",
      format(one(per$end_validity_time)), " | ", length(doms), " domain entries",
      " | fields: ", paste(names(per), collapse = ", "), "\n", sep = "")
}
per1 <- b$periods[[1]]
doms1 <- vapply(per1$timelaps$domain_ids, function(d) as.character(d$domain_id), "")
cat("Domain ids (first period): ", paste(utils::head(doms1, 10), collapse = " "), " ... ",
    paste(utils::tail(doms1, 6), collapse = " "), "\n", sep = "")
cat("Paris ('", dept, "') present: ", dept %in% doms1, "\n\n", sep = "")

# ---- 2. Paris and the heat wave phenomenon ----------------------------------------------
cat("== 2. Paris (", dept, "), phenomenon ", heat_id, " (canicule) in the same file ==\n", sep = "")
pi_one <- paris_items(b)
if (is.null(pi_one)) {
  cat("Nothing found. Check the domain id and the phenomenon id above.\n\n")
} else {
  pi_one$begin <- format(pi_one$begin, "%Y-%m-%d %H:%M UTC")
  pi_one$end   <- format(pi_one$end, "%Y-%m-%d %H:%M UTC")
  print(pi_one, row.names = FALSE)
  cat("\n")
}

# ---- 3. All files: Paris / canicule timeline ---------------------------------------------
rows <- list()
snap <- list()
idf_rows <- list()      # the other departements of Ile-de-France (used in section 6)
for (f in files) {
  jj <- tryCatch(read_bulletin(f), error = function(e) NULL)
  if (is.null(jj)) { message("Cannot read ", basename(f)); next }
  bb <- body(jj)
  fn <- basename(f)
  t_file <- as.POSIXct(substr(fn, 1, 15), format = "%Y%m%d_%H%M%S", tz = "UTC")
  t_upd <- as_utc(one(bb$update_time))
  t_snap <- if (is.na(t_upd)) t_file else t_upd
  pit <- paris_items(bb)
  for (dd in setdiff(idf_depts, dept)) {
    it_d <- heat_items(bb, dd)
    if (!is.null(it_d)) {
      idf_rows[[length(idf_rows) + 1]] <- cbind(file = fn, snap_time = t_snap, dept = dd, it_d,
                                                stringsAsFactors = FALSE)
    }
  }
  if (!is.null(pit)) rows[[length(rows) + 1]] <- cbind(file = fn, snap_time = t_snap, pit,
                                                       stringsAsFactors = FALSE)
  snap[[length(snap) + 1]] <- data.frame(file = fn, snap_time = t_snap,
                                         has_heat = !is.null(pit), stringsAsFactors = FALSE)
}
snap <- do.call(rbind, snap)
if (length(rows) == 0) stop("No canicule timeline for Paris in any file: check sections 1 and 2.",
                            call. = FALSE)
rows <- do.call(rbind, rows)
rows <- rows[order(rows$snap_time, rows$file), ]
snap$snap_day <- as.Date(format(snap$snap_time, tz = tz_paris))
cat("== 3. All bulletins ==\n")
cat("Bulletins read:", nrow(snap), "\n")
cat("Bulletins with a canicule timeline for Paris:", sum(snap$has_heat),
    "| without:", sum(!snap$has_heat), "\n")
cat("Timeline items found:", nrow(rows), " (periods:", paste(names(table(rows$echeance)), collapse = ", "), ")\n")
cat("Colours seen for Paris:", paste(names(table(rows$color)), collapse = " "), "\n")
off_hour <- sum(as.numeric(rows$begin) %% 3600 != 0 | as.numeric(rows$end) %% 3600 != 0, na.rm = TRUE)
cat("Items whose start or end is not on a full hour:", off_hour, "\n\n")

# ---- 4. One level per day ------------------------------------------------------------------
# Hour by hour: the colour given by the latest bulletin covering that hour.
h0 <- as.POSIXct(format(min(rows$begin, na.rm = TRUE), "%Y-%m-%d %H:00:00", tz = "UTC"), tz = "UTC")
h1 <- max(rows$end, na.rm = TRUE)
hours <- seq(h0, h1, by = "hour")
state <- rep(NA_integer_, length(hours))
for (r in seq_len(nrow(rows))) {
  covered <- hours >= rows$begin[r] & hours < rows$end[r]
  state[covered] <- rows$color[r]            # later bulletins overwrite earlier ones
}
hr <- data.frame(day = as.Date(format(hours, tz = tz_paris)), state = state)

days <- seq(as.Date(paste0(min(years), "-01-01")),
            as.Date(paste0(max(years), "-12-31")), by = "day")
days <- days[as.integer(format(days, "%Y")) %in% years &
             as.integer(format(days, "%m")) %in% months]
daily <- data.frame(
  day = days,
  level = vapply(days, function(d) {
    s <- hr$state[hr$day == d]
    if (all(is.na(s))) NA_integer_ else max(s, na.rm = TRUE)
  }, integer(1)),
  hours_known = vapply(days, function(d) sum(!is.na(hr$state[hr$day == d])), integer(1)),
  n_bulletins = vapply(days, function(d) sum(snap$snap_day == d), integer(1))
)
daily$level_name <- unname(color_names[as.character(daily$level)])
daily$year <- as.integer(format(daily$day, "%Y"))

cat("== 4. Alert level of Paris per day ==\n")
cat("Days without any information:", sum(is.na(daily$level)), "of", nrow(daily), "\n")
cat("Days with fewer than 24 hours covered:", sum(daily$hours_known < 24), "\n")
cat("Bulletins per day: min", min(daily$n_bulletins), " median", stats::median(daily$n_bulletins),
    " max", max(daily$n_bulletins), "\n\n")
cat("Days per level (rows: year, columns: level):\n")
print(table(year = daily$year, level = factor(daily$level_name, levels = unname(color_names))))

cat("\nRuns of consecutive days at yellow or higher:\n")
hot <- !is.na(daily$level) & daily$level >= 2
rl <- rle(hot)
ends <- cumsum(rl$lengths); starts <- ends - rl$lengths + 1
runs <- do.call(rbind, lapply(which(rl$values), function(k) {
  idx <- starts[k]:ends[k]
  data.frame(start = daily$day[idx[1]], end = daily$day[idx[length(idx)]],
             n_days = length(idx), max_level = unname(color_names[as.character(max(daily$level[idx]))]),
             orange_or_red_days = sum(daily$level[idx] >= 3), stringsAsFactors = FALSE)
}))
if (is.null(runs)) cat("None.\n") else print(runs, row.names = FALSE)

# ---- 5. Check against the Sante publique France dates ------------------------------------------
cat("\n== 5. Check against the alert dates in the Sante publique France bulletins ==\n")
chk <- merge(expected, daily[, c("day", "level", "level_name", "n_bulletins")], by = "day", all.x = TRUE)
chk$ok <- !is.na(chk$level) & chk$level >= chk$min_level
chk$expected <- unname(color_names[as.character(chk$min_level)])
print(chk[, c("day", "expected", "level_name", "ok", "n_bulletins", "note")], row.names = FALSE)
cat("\nExpected days matched:", sum(chk$ok), "of", nrow(chk), "\n")
extra <- daily[!is.na(daily$level) & daily$level >= 3 & !(daily$day %in% expected$day), ]
if (nrow(extra) == 0) {
  cat("No other orange/red day in June-September 2024 and 2025.\n")
} else {
  cat("Orange/red days that are NOT in the expected list:\n")
  print(extra[, c("day", "level_name", "n_bulletins")], row.names = FALSE)
}

# ---- 6. The 8 departements of Ile-de-France compared with Paris -------------------------------------
# The heatwave days are defined with the alert for Paris and used for the whole region. Here the
# same hour-by-hour reading is applied to every departement of Ile-de-France, to see whether the
# alert of Paris stands for the others.
cat("\n== 6. The 8 departements of Ile-de-France compared with Paris ==\n")
idf <- if (length(idf_rows)) do.call(rbind, idf_rows) else NULL
absent <- setdiff(idf_depts, c(dept, if (!is.null(idf)) unique(idf$dept)))
if (length(absent)) {
  cat("No canicule timeline found for departement(s):", paste(absent, collapse = ", "), "\n")
}
# One row per day: the highest level of the day (0 = no information) and the number of hours in
# orange or red, from the timeline of one departement.
dept_daily <- function(rows_d) {
  st <- rep(NA_integer_, length(hours))
  rows_d <- rows_d[order(rows_d$snap_time, rows_d$file), ]
  for (r in seq_len(nrow(rows_d))) {
    st[hours >= rows_d$begin[r] & hours < rows_d$end[r]] <- rows_d$color[r]
  }
  data.frame(
    day = days,
    level = vapply(days, function(d) {
      s <- st[hr$day == d]
      if (all(is.na(s))) 0L else as.integer(max(s, na.rm = TRUE))
    }, integer(1)),
    hours_orange_plus = vapply(days, function(d) sum(st[hr$day == d] >= 3, na.rm = TRUE), integer(1))
  )
}
present <- setdiff(idf_depts, absent)
by_dept <- lapply(present, function(dd) dept_daily(if (dd == dept) rows else idf[idf$dept == dd, ]))
names(by_dept) <- present
par <- by_dept[[dept]]
tab <- data.frame(
  departement = present,
  days_with_orange_or_red = vapply(by_dept, function(x) sum(x$hours_orange_plus >= 1), integer(1)),
  days_with_12h_or_more = vapply(by_dept, function(x) sum(x$hours_orange_plus >= 12), integer(1)),
  orange_red_hours_differ_from_Paris = vapply(by_dept, function(x) sum(x$hours_orange_plus != par$hours_orange_plus), integer(1)),
  highest_level_differs_from_Paris = vapply(by_dept, function(x) sum(x$level != par$level), integer(1)),
  row.names = NULL
)
cat("Days per departement (June-September 2024 and 2025), and days that differ from Paris:\n")
print(tab, row.names = FALSE)

lv <- vapply(by_dept, function(x) x$level, integer(nrow(par)))
differs <- apply(lv, 1, function(r) length(unique(r)) > 1)
cat("\nDays where the highest level is not the same in every departement:", sum(differs), "\n")
if (any(differs)) {
  lvl_txt <- function(x) ifelse(x == 0, "none", unname(color_names[as.character(x)]))
  dd_tab <- data.frame(day = par$day[differs],
                       as.data.frame(apply(lv[differs, , drop = FALSE], 2, lvl_txt),
                                     stringsAsFactors = FALSE),
                       check.names = FALSE)
  print(dd_tab, row.names = FALSE)
}
cat("Days where the orange/red status differs between departements:",
    sum(apply(lv >= 3, 1, function(r) length(unique(r)) > 1)), "\n")

days_file <- file.path("app", "data", "shared", "days.csv")
if (file.exists(days_file)) {
  dys <- utils::read.csv(days_file, stringsAsFactors = FALSE)
  dys$date <- as.Date(dys$date)
  base_days <- dys$date[dys$day_type %in% "baseline"]
  yellow_up <- apply(lv >= 2, 1, any)
  cat("Baseline days in days.csv:", length(base_days), "| of which yellow or higher in any departement:",
      sum(par$day %in% base_days & yellow_up), "\n")
  hw_days <- dys$date[dys$heatwave_official %in% TRUE]
  cat("Heatwave days in days.csv:", length(hw_days), "| of which with at least 12 h of orange/red in",
      "every departement:", sum(vapply(hw_days, function(d) {
        all(vapply(by_dept, function(x) x$hours_orange_plus[x$day == d] >= 12, logical(1)))
      }, logical(1))), "\n")
} else {
  cat("app/data/shared/days.csv not found: run 07_make_days.R to compare with the baseline days.\n")
}
same_hours <- all(tab$orange_red_hours_differ_from_Paris == 0)
cat("\nSame orange and red hours as Paris in every departement:", same_hours, "\n")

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
