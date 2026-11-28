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
shared_data <- load_shared_data()

# ---- UI ---------------------------------------------------------------------
# Each module's *_ui() returns a bslib::nav_panel(), i.e. one top-level tab.
ui <- page_navbar(
  title = "Heatwaves and mobility in Île-de-France",
  id = "main_nav",
  theme = app_theme(),
  sidebar = sidebar(
    title = "Filters",
    selectInput(
      "event", "Heatwave event",
      choices = event_choices(shared_data$heatwave_events)
    ),
    helpText("The selected event applies to every tab.")
  ),
  overview_ui("overview"),   # D
  transit_ui("transit"),     # A
  road_ui("road"),           # B
  supply_ui("supply")        # C
)

# ---- Server -----------------------------------------------------------------
server <- function(input, output, session) {
  # `shared` is the only thing modules receive from the shell (see README).
  shared <- make_shared(shared_data, event = reactive(input$event))

  overview_server("overview", shared)  # D
  transit_server("transit", shared)    # A
  road_server("road", shared)          # B
  supply_server("supply", shared)      # C
}

shinyApp(ui, server)
