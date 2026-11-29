# app.R -- Shiny app shell (owner: D)
#
# Run locally from the repository root:   shiny::runApp("app")
#
# Files in app/R/ (helpers and modules) are sourced automatically by Shiny
# BEFORE this file is evaluated. They must only define functions/constants and
# must not call library() or rely on attached packages at source time.
# All packages the app needs are attached here, once.

library(shiny)
library(bslib)
library(dplyr)
library(tidyr)
library(lubridate)
library(readr)
library(ggplot2)
library(plotly)
library(leaflet)
library(sf)
library(scales)

# ---- Shared data: loaded once per R process, not once per user session ------
# If a shared file is missing or has missing columns, the app shows an error page that
# lists the problems (see data_error_page() in R/utils_data.R) instead of starting.
shared_data <- tryCatch(load_shared_data(), error = function(e) e)
data_ok <- !inherits(shared_data, "error")

if (data_ok) {
  # ---- UI -------------------------------------------------------------------
  # Each module's *_ui() returns a bslib::nav_panel(), i.e. one top-level tab.
  ui <- page_navbar(
    title = "Heatwaves and mobility in Île-de-France",
    id = "main_nav",
    lang = "en",
    theme = app_theme(),
    # Normal scrolling pages: cards keep their own height instead of being squeezed to the
    # window height (bslib's default is a "fill" layout, which shrinks cards to fit).
    fillable = FALSE,
    sidebar = sidebar(
      title = "Filters",
      selectInput(
        "event", "Heatwave event",
        choices = event_choices(shared_data$heatwave_events),
        selected = default_event(shared_data$heatwave_events)
      ),
      helpText("The selected event applies to every tab.")
    ),
    # A module whose UI fails shows its error in its own tab (see utils_modules.R).
    module_ui_or_error(overview_ui, "overview", "Overview"),                 # D
    module_ui_or_error(transit_ui,  "transit",  "Public transport"),         # A
    module_ui_or_error(road_ui,     "road",     "Road traffic"),             # B
    module_ui_or_error(supply_ui,   "supply",   "Supply & territories")      # C
  )

  # ---- Server ---------------------------------------------------------------
  server <- function(input, output, session) {
    # `shared` is the only thing modules receive from the shell (see README).
    shared <- make_shared(shared_data, event = reactive(input$event))

    # A module whose server fails at start shows its error in its own tab and the
    # others keep working (see utils_modules.R).
    run_module_server(overview_server, "overview", shared)  # D
    run_module_server(transit_server,  "transit",  shared)  # A
    run_module_server(road_server,     "road",     shared)  # B
    run_module_server(supply_server,   "supply",   shared)  # C
  }
} else {
  problems <- strsplit(conditionMessage(shared_data), "\n", fixed = TRUE)[[1]]
  message("Shared data problem(s):\n", paste(problems, collapse = "\n"))
  ui <- data_error_page(problems)
  server <- function(input, output, session) {}
}

shinyApp(ui, server)
