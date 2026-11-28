# mod_road.R -- Road traffic (part B)
# Owner: B
#
# Scope: Paris permanent road sensors, change in daily car traffic during
# heatwaves, hourly profiles.
#
# CONTRACT (the same for every module, see README):
#   road_ui(id)              -> returns a bslib::nav_panel()
#   road_server(id, shared)  -> moduleServer(); `shared` is described in
#                               utils_data.R (make_shared)
# Rules: ns() for every id, no library() calls, no heavy work in reactives.
# Load your data with read_app_data("road/<file>.rds"); the processed files
# are produced by scripts in pipeline/road/.

road_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::nav_panel(
    title = "Road traffic",
    value = "road",
    bslib::card(
      bslib::card_header("Road traffic"),
      bslib::card_body(
        shiny::p("STUB: replace this card with your visualisations."),
        shiny::verbatimTextOutput(ns("status"))
      )
    ),
    bslib::card(
      bslib::card_header("Data & caveats"),
      bslib::card_body(shiny::p("TODO (B): source, period, known limitations."))
    )
  )
}

road_server <- function(id, shared) {
  shiny::moduleServer(id, function(input, output, session) {
    # Shows that the shell -> module wiring works; delete when you start.
    output$status <- shiny::renderText({
      shiny::req(shared$event())
      paste0(
        "Selected event: ", shared$event(), "\n",
        "Rows in shared$selected_days(): ", nrow(shared$selected_days())
      )
    })
  })
}
