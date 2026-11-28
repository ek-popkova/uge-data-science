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
# The README documents these tables; this list is what the code enforces.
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
    alert_level = "c", heatwave_official = "l", heatwave_t30 = "l",
    event_id = "c", day_type = "c"
  ),
  events = readr::cols(
    date_start = "D", date_end = "D", name = "c", type = "c",
    scope = "c", source = "c"
  )
)

# Zero-row tibble with the right column types for a shared table.
empty_shared <- function(name) {
  spec <- shared_specs[[name]]
  header <- paste0(paste(names(spec$cols), collapse = ","), "\n")
  readr::read_csv(I(header), col_types = spec, progress = FALSE)
}

# Read app/data/shared/<name>.csv. While the file does not exist yet (early in
# the project) an empty table with the right columns is returned, so every
# module can already be written against the final structure.
read_shared_csv <- function(name) {
  if (is.null(shared_specs[[name]])) {
    stop("Unknown shared table: ", name, call. = FALSE)
  }
  key <- paste0("shared/", name, ".csv")
  if (!is.null(.data_cache[[key]])) return(.data_cache[[key]])
  full <- app_data_path("shared", paste0(name, ".csv"))
  if (!file.exists(full)) return(empty_shared(name))
  .data_cache[[key]] <- readr::read_csv(
    full, col_types = shared_specs[[name]], progress = FALSE
  )
  .data_cache[[key]]
}

empty_weather <- function() {
  dplyr::tibble(
    date = as.Date(character()), station_id = character(),
    tmax_c = double(), tmin_c = double(), tmean_c = double(),
    precip_mm = double()
  )
}

# Load everything D provides to the modules. Called once in app.R.
load_shared_data <- function() {
  list(
    heatwave_events = read_shared_csv("heatwave_events"),
    days            = read_shared_csv("days"),
    events          = read_shared_csv("events"),
    weather         = read_app_data("shared/weather_daily.rds",
                                    default = empty_weather())
  )
}

# ---- The `shared` object handed to every module -----------------------------
# Tables (plain data frames, loaded once; the same names as the files):
#   shared$heatwave_events, shared$days, shared$events, shared$weather
#   All of them can be joined to `days` on `date`.
# Reactives (call them with parentheses inside the module server):
#   shared$event()          selected event_id, or "all"
#   shared$selected_days()  the rows of `days` that belong to the selected event
#                           (event_id equal to it): its heatwave days and, once the
#                           baseline rule is decided, its baseline days. With "all",
#                           the rows of every event. Use shared$days for every day.
make_shared <- function(data, event) {
  selected_days <- shiny::reactive({
    ev <- event()
    d <- data$days
    if (is.null(ev) || !nzchar(ev) || identical(ev, "all")) {
      d[!is.na(d$event_id), , drop = FALSE]
    } else {
      d[d$event_id %in% ev, , drop = FALSE]
    }
  })
  c(data, list(event = event, selected_days = selected_days))
}

# Choices for the sidebar event selector.
event_choices <- function(heatwave_events) {
  if (nrow(heatwave_events) == 0) return(c("All events" = "all"))
  c("All events" = "all",
    stats::setNames(heatwave_events$event_id,
                    dplyr::coalesce(heatwave_events$label,
                                    heatwave_events$event_id)))
}
