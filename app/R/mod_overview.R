# mod_overview.R -- Overview tab (part D)
# Owner: D
#
# CONTRACT (the same for every module, see README):
#   overview_ui(id)              -> returns a bslib::nav_panel()
#   overview_server(id, shared)  -> moduleServer(); `shared` is described in
#                                   utils_data.R (make_shared)
# Rules: ns() for every id, no library() calls, no heavy work in reactives.

overview_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::nav_panel(
    title = "Overview",
    value = "overview",
    bslib::card(
      bslib::card_header("How did the 2025 heatwaves change mobility in Île-de-France?"),
      bslib::card_body(
        shiny::p("STUB: the project overview and key findings will go here."),
        shiny::p("The three analysis tabs compare heatwave days with baseline days.")
      )
    ),
    bslib::layout_columns(
      col_widths = c(4, 4, 4),
      bslib::value_box(
        title = "Heatwave days (selected event)",
        value = shiny::textOutput(ns("n_heatwave"))
      ),
      bslib::value_box(
        title = "Baseline days (selected event)",
        value = shiny::textOutput(ns("n_baseline"))
      ),
      bslib::value_box(
        title = "Heatwave events loaded",
        value = shiny::textOutput(ns("n_events"))
      )
    ),
    bslib::card(
      bslib::card_header("Data & caveats"),
      bslib::card_body(shiny::p("TODO (D): weather source, heatwave definition, baseline rule."))
    )
  )
}

overview_server <- function(id, shared) {
  shiny::moduleServer(id, function(input, output, session) {
    # Baseline days stay at 0 until the baseline rule is decided (day_type is empty).
    output$n_heatwave <- shiny::renderText(sum(shared$selected_days()$heatwave_official))
    output$n_baseline <- shiny::renderText(
      sum(shared$selected_days()$day_type == "baseline", na.rm = TRUE)
    )
    output$n_events   <- shiny::renderText(nrow(shared$heatwave_events))
  })
}
