# mod_supply.R -- Transport supply and territories (part C)
# Owner: C
#
# Scope: disruptions on heatwave days if the data exists; otherwise a spatial
# analysis of which areas lose the most mobility (income, green space).
#
# CONTRACT (the same for every module, see README):
#   supply_ui(id)              -> returns a bslib::nav_panel()
#   supply_server(id, shared)  -> moduleServer(); `shared` is described in
#                                 utils_data.R (make_shared)
# Rules: ns() for every id, no library() calls, no heavy work in reactives.
# Load your data with read_app_data("supply/<file>.rds"); the processed files
# are produced by scripts in pipeline/supply/.

supply_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::nav_panel(
    title = "Supply & territories",
    value = "supply",
    bslib::card(
      bslib::card_header("Transport supply and territories"),
      bslib::card_body(
        shiny::p("STUB: replace this card with your visualisations."),
        shiny::verbatimTextOutput(ns("status"))
      )
    ),
    bslib::card(
      bslib::card_header("Data & caveats"),
      bslib::card_body(shiny::p("TODO (C): source, period, known limitations."))
    )
  )
}

supply_server <- function(id, shared) {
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
