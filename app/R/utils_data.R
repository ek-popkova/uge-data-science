# utils_data.R -- data loading helpers (owner: D)
#
# Everything the app reads lives under app/data/:
#   * shared reference tables (CSV, written by D)  -> read_shared_csv()
#   * processed tables from A / B / C and weather  -> read_app_data() (.rds)
# Both helpers cache what they read, so a file is loaded once per R process.
#
# NOTE: this file is sourced before app.R attaches any package, so it only
# defines functions/constants and refers to packages with `pkg::fun`.

.data_cache <- new.env(parent = emptyenv())

# Path of a file inside app/data. Shiny runs with the app directory as the
# working directory, both locally and on Connect Cloud.
app_data_path <- function(...) file.path("data", ...)

# Read an .rds table from app/data/<path>.
#   read_app_data("transit/validations_station_day.rds")
# If the file is missing: stop with a clear message, or return `default`
# when one is given (the default is not cached).
read_app_data <- function(path, default = NULL) {
  if (!is.null(.data_cache[[path]])) return(.data_cache[[path]])
  full <- app_data_path(path)
  if (!file.exists(full)) {
    if (is.null(default)) stop("Data file not found: ", full, call. = FALSE)
    return(default)
  }
  .data_cache[[path]] <- readRDS(full)
  .data_cache[[path]]
}

# ---- Shared reference tables (CSV) ------------------------------------------
# Column types are set explicitly, so IDs stay character and dates stay Date.
# The README documents these tables. The types below are set for the named columns.
# A missing file or a missing column is reported by shared_problems() and stops the
# app with an error page (see app.R); an extra column is read with a guessed type.
shared_specs <- list(
  heatwave_events = readr::cols(
    event_id = "c", label = "c", case = "c", start_date = "D", end_date = "D",
    n_days = "i", max_alert_level = "c", peak_tmax_c = "d",
    definition = "c", notes = "c"
  ),
  days = readr::cols(
    date = "D", year = "i", month = "i", iso_week = "i", weekday = "i",
    is_weekend = "l", is_public_holiday = "l", holiday_name = "c",
    school_holiday = "l", is_bridge_day = "l",
    alert_level = "c", alert_hours_orange_plus = "i", alert_known = "l", tmax_c = "d",
    heatwave_official = "l", heatwave_t30 = "l",
    event_id = "c", case = "c", day_type = "c"
  ),
  events = readr::cols(
    date_start = "D", date_end = "D", name = "c", type = "c",
    scope = "c", source = "c"
  )
)

# Read app/data/shared/<name>.csv. A missing file is an error (use shared_problems()
# first to get a readable list of what is wrong).
read_shared_csv <- function(name) {
  if (is.null(shared_specs[[name]])) {
    stop("Unknown shared table: ", name, call. = FALSE)
  }
  key <- paste0("shared/", name, ".csv")
  if (!is.null(.data_cache[[key]])) return(.data_cache[[key]])
  full <- app_data_path("shared", paste0(name, ".csv"))
  if (!file.exists(full)) stop("Shared data file not found: ", full, call. = FALSE)
  .data_cache[[key]] <- readr::read_csv(
    full, col_types = shared_specs[[name]], progress = FALSE
  )
  .data_cache[[key]]
}

# What is wrong with the shared files, as a character vector (empty when all is well):
# files that do not exist, columns missing from a file, a `days` table without rows.
shared_problems <- function() {
  problems <- character()
  for (name in names(shared_specs)) {
    full <- app_data_path("shared", paste0(name, ".csv"))
    if (!file.exists(full)) {
      problems <- c(problems, paste0("Missing file: ", full))
      next
    }
    header <- tryCatch(
      names(readr::read_csv(full, n_max = 0, col_types = readr::cols(.default = "c"),
                            progress = FALSE)),
      error = function(e) NULL
    )
    if (is.null(header)) {
      problems <- c(problems, paste0("Cannot read file: ", full))
      next
    }
    absent <- setdiff(names(shared_specs[[name]]$cols), header)
    if (length(absent)) {
      problems <- c(problems, paste0(full, ": missing column(s) ", paste(absent, collapse = ", ")))
    }
  }
  weather <- app_data_path("shared", "weather_daily.rds")
  if (!file.exists(weather)) {
    problems <- c(problems, paste0("Missing file: ", weather))
  } else {
    w <- tryCatch(readRDS(weather), error = function(e) NULL)
    if (!is.data.frame(w)) {
      problems <- c(problems, paste0("Cannot read file: ", weather))
    } else if (length(miss <- setdiff(c("date", "tmax_c"), names(w)))) {
      problems <- c(problems, paste0(weather, ": missing column(s) ", paste(miss, collapse = ", ")))
    }
  }
  if (!length(problems)) {
    if (nrow(read_shared_csv("days")) == 0) {
      problems <- c(problems, paste0(app_data_path("shared", "days.csv"), " has no rows"))
    }
  }
  problems
}

# The page shown instead of the app when the shared data cannot be loaded.
data_error_page <- function(problems) {
  bslib::page_fluid(
    title = "Heatwaves and mobility in Île-de-France",
    shiny::div(
      class = "alert alert-danger mt-4", role = "alert",
      shiny::h4("The app cannot start: the shared data files are not usable"),
      shiny::tags$ul(lapply(problems, shiny::tags$li)),
      shiny::p("Update the repository (git pull) so that app/data/shared/ is complete; ",
               "if the files are still missing, tell D, who builds them with ",
               "pipeline/shared/07_make_days.R (see the README, section \"Shared data files\").")
    )
  )
}

# Load everything D provides to the modules. Called once in app.R. Stops with an
# error (listing every problem) when a shared file is missing or has missing columns.
load_shared_data <- function() {
  problems <- shared_problems()
  if (length(problems)) stop(paste(problems, collapse = "\n"), call. = FALSE)
  list(
    heatwave_events = read_shared_csv("heatwave_events"),
    days            = read_shared_csv("days"),
    events          = read_shared_csv("events"),
    weather         = read_app_data("shared/weather_daily.rds")
  )
}

# ---- The `shared` object handed to every module -----------------------------
# Tables (plain data frames, loaded once; the same names as the files):
#   shared$heatwave_events, shared$days, shared$events, shared$weather
#   All of them can be joined to `days` on `date`.
# Reactives (call them with parentheses inside the module server):
#   shared$event()          the selection in the sidebar: an event_id, or "main" (the events
#                           of the main case, 2025; the default), "extra" (the other
#                           events, 2024) or "all" (every event)
#   shared$selected_days()  the rows of `days` that belong to the selection (event_id equal
#                           to it, or `case` equal to it for "main" and "extra"): their
#                           heatwave days and baseline days, told apart by `day_type`.
#                           Use shared$days for every day.
#   shared$summer_days()    the whole summer, one row per day, for the year(s) of the
#                           selection (1 Jun-30 Sep), with the columns of `days`, plus
#                           `in_selection` (TRUE for the days of selected_days()). Only
#                           the selection is marked: on every other day `day_type` is "other",
#                           `event_id` and `case` are NA and `heatwave_official` is FALSE (the
#                           real values are still in shared$days). Use it for README rule 8.
make_shared <- function(data, event) {
  selected_days <- shiny::reactive({
    ev <- event()
    d <- data$days
    if (is.null(ev) || !nzchar(ev) || identical(ev, "all")) {
      d[!is.na(d$event_id), , drop = FALSE]
    } else if (ev %in% c("main", "extra")) {
      d[d$case %in% ev, , drop = FALSE]
    } else {
      d[d$event_id %in% ev, , drop = FALSE]
    }
  })
  summer_days <- shiny::reactive({
    sel <- selected_days()
    d <- data$days
    years <- unique(lubridate::year(sel$date))
    if (length(years)) d <- d[lubridate::year(d$date) %in% years, , drop = FALSE]
    d$in_selection <- d$date %in% sel$date
    # Only the selection is marked: the columns that mark an event are masked elsewhere.
    # (The real values are still in shared$days.)
    d$day_type[!d$in_selection] <- "other"
    d$event_id[!d$in_selection] <- NA_character_
    d$case[!d$in_selection] <- NA_character_
    d$heatwave_official[!d$in_selection] <- FALSE
    d
  })
  c(data, list(event = event, selected_days = selected_days, summer_days = summer_days))
}

# Choices for the sidebar event selector: the cases first (main = 2025, the default;
# extra = 2024; all), then each single event.
event_choices <- function(heatwave_events) {
  if (nrow(heatwave_events) == 0) return(c("All events" = "all"))
  case_label <- function(case, title) {
    yrs <- sort(unique(format(heatwave_events$start_date[heatwave_events$case %in% case], "%Y")))
    if (length(yrs)) paste0(title, " (", paste(yrs, collapse = ", "), ")") else NULL
  }
  cases <- character()
  for (k in c("main", "extra")) {
    lbl <- case_label(k, if (k == "main") "Main case" else "Extra case")
    if (!is.null(lbl)) cases[lbl] <- k
  }
  cases["All events"] <- "all"
  singles <- stats::setNames(heatwave_events$event_id,
                             dplyr::coalesce(heatwave_events$label, heatwave_events$event_id))
  list("Cases" = cases, "Single event" = singles)
}

# The event selected when the app starts: the main case.
default_event <- function(heatwave_events) {
  if (any(heatwave_events$case %in% "main")) "main" else "all"
}
