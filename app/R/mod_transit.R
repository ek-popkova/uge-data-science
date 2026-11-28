# mod_transit.R -- Public transport ridership (part A)
# Owner: A
#
# Scope: IDFM daily rail validations per station, heatwave days vs normal
# days, breakdown by station type and ticket type, map of changes.
#
# CONTRACT (the same for every module, see README):
#   transit_ui(id)              -> returns a bslib::nav_panel()
#   transit_server(id, shared)  -> moduleServer(); `shared` is described in
#                                  utils_data.R (make_shared)
# Rules: ns() for every id, no library() calls, no heavy work in reactives.
# Load your data with read_app_data("transit/<file>.rds"); the processed
# files are produced by scripts in pipeline/transit/.

transit_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::nav_panel(
    title = "Public transport",
    value = "transit",
    bslib::card(
      bslib::card_header("Public transport ridership"),
      bslib::card_body(
        shiny::p("STUB: replace this card with your visualisations."),
        shiny::verbatimTextOutput(ns("status"))
      )
    ),
    bslib::card(
      bslib::card_header("Data & caveats"),
      bslib::card_body(shiny::p("TODO (A): source, period, known limitations."))
    )
  )
}

transit_server <- function(id, shared) {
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
