# mod_overview.R -- Overview tab (part D)
# Owner: D
#
# CONTRACT (the same for every module, see README):
#   overview_ui(id)              -> returns a bslib::nav_panel()
#   overview_server(id, shared)  -> moduleServer(); `shared` is described in
#                                   utils_data.R (make_shared)
# Rules: ns() for every id, no library() calls, no heavy work in reactives.
#
# NAMES: every top-level object of this file starts with "overview_".
#
# This file has only the UI and the server. The functions they call are in:
#   fct_overview_plot.R     the main plot
#   fct_overview_cards.R    event cards, badges, Data & caveats card, placeholders
#   fct_overview_example.R  the "same dates last year" example
#   fct_overview_text.R     sentences built from the data
#   utils_format.R          date and text helpers

# ---- UI -----------------------------------------------------------------------

overview_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::nav_panel(
    title = "Overview",
    value = "overview",

    shiny::div(
      class = "mb-3",
      shiny::h4(class = "mb-1", "How did the 2025 heatwaves change mobility in \u00cele-de-France?"),
      shiny::p(
        class = "mb-1",
        "Did people use public transport less, drive more, or lose transport service? We compare ",
        "mobility on heatwave days with ordinary days of the same summer."
      ),
      shiny::p(class = "text-muted small mb-0",
               shiny::strong("Showing: "), shiny::textOutput(ns("selection_summary"), inline = TRUE))
    ),

    bslib::layout_columns(
      col_widths = bslib::breakpoints(sm = 12, lg = c(4, 4, 4)),
      fill = FALSE,
      overview_waiting_card("A", "Public transport"),
      overview_waiting_card("B", "Road traffic"),
      overview_waiting_card("C", "Supply & territories")
    ),

    bslib::card(
      bslib::card_header("Daily maximum temperature, summer"),
      bslib::card_body(
        shiny::plotOutput(ns("summer_plot"), height = "auto"),
        shiny::p(
          class = "text-muted small",
          "One point per day, 1 June to 30 September, at Paris-Montsouris; the dashed line is ",
          "30 \u00b0C. The strip shows the highest M\u00e9t\u00e9o-France heat alert level of each ",
          "day. A heatwave day needs at least 12 hours of orange or red alert, so a few days with ",
          "an orange strip have a grey point (a short alert, or a public holiday). Grey points ",
          "are all other days, including the heatwave days of other events. Pale bands mark ",
          "periods from the events table (so far the Paris 2024 Games, shown in 2024)."
        )
      )
    ),

    shiny::h5(class = "mt-2", "Heatwave events"),
    shiny::uiOutput(ns("event_cards")),

    bslib::card(
      bslib::card_header("Which days we compare, and why"),
      bslib::card_body(
        fillable = FALSE,
        bslib::layout_columns(
          col_widths = bslib::breakpoints(sm = 12, lg = c(6, 6)),
          fill = FALSE,
          shiny::div(
            shiny::h6(class = "fw-semibold", "A heatwave day"),
            shiny::p(
              class = "mb-0",
              "At least 12 hours of orange or red M\u00e9t\u00e9o-France heat alert in Paris, and ",
              "not a public holiday (a holiday changes mobility by itself). Consecutive heatwave ",
              "days form one event. A yellow alert does not count."
            )
          ),
          shiny::div(
            shiny::h6(class = "fw-semibold", "A baseline day"),
            shiny::p(
              class = "mb-0",
              "An ordinary day of the same summer, within 3 weeks of the event, with the same ",
              "weekday and school-holiday status as one of its heatwave days. Not a public ",
              "holiday, green alert, maximum below 30 \u00b0C, outside the Paris 2024 Games and their ",
              "run-up."
            )
          )
        ),
        bslib::accordion(
          id = ns("why"), open = FALSE, class = "mt-3",
          bslib::accordion_panel(
            "Why alerts and not just 30 \u00b0C?", value = "why_alerts",
            shiny::p(
              "The heat alert is the official warning given to the public. A single ",
              "temperature threshold at one station would pick different days."
            ),
            shiny::p(class = "mb-0", shiny::textOutput(ns("t30_mismatch"), inline = TRUE))
          ),
          bslib::accordion_panel(
            "Why not compare with the same dates last year?", value = "why_last_year",
            shiny::uiOutput(ns("year_example"))
          )
        )
      )
    ),

    shiny::uiOutput(ns("caveats"))
  )
}

# ---- Server -------------------------------------------------------------------

overview_server <- function(id, shared) {
  shiny::moduleServer(id, function(input, output, session) {
    output$selection_summary <- shiny::renderText(
      overview_selection_summary(shared$event(), shared$selected_days(), shared$heatwave_events)
    )

    # On a narrow screen the legend gets fewer columns (the width is known to the browser only).
    overview_is_compact <- function() {
      w <- session$clientData[[paste0("output_", session$ns("summer_plot"), "_width")]]
      !is.null(w) && w < overview_compact_width
    }
    output$summer_plot <- shiny::renderPlot(
      overview_plot_summer(shared$summer_days(), shared$events, compact = overview_is_compact()),
      res = 96,
      alt = paste0("Daily maximum temperature for every day of the summer. Heatwave and baseline ",
                   "days are coloured, the heat alert level of each day is a strip under the ",
                   "points, and pale bands mark the Paris 2024 Games periods."),
      height = function() {
        overview_plot_height(length(unique(shared$summer_days()$year)), overview_is_compact())
      }
    )

    # The same dates in two years side by side (does not depend on the sidebar).
    output$year_example <- shiny::renderUI(
      overview_year_example(shared$heatwave_events, shared$days, shared$events)
    )

    # Sources and limits (do not depend on the sidebar).
    output$caveats <- shiny::renderUI(
      overview_caveats_card(shared$heatwave_events, shared$days)
    )

    # One card per heatwave event of the selection.
    output$event_cards <- shiny::renderUI({
      ev <- shared$heatwave_events
      ev <- ev[ev$event_id %in% shared$selected_days()$event_id, , drop = FALSE]
      ev <- ev[order(ev$start_date), , drop = FALSE]
      n <- nrow(ev)
      if (!n) return(NULL)
      cards <- lapply(seq_len(n), function(i) overview_event_card(ev[i, ], shared$days))
      do.call(bslib::layout_columns, c(
        list(col_widths = bslib::breakpoints(sm = 12, lg = if (n == 1) 6 else 12 / n),
             fill = FALSE),
        cards
      ))
    })

    # How the 30 C rule and the alert rule disagree, over every day of the study period.
    output$t30_mismatch <- shiny::renderText({
      overview_t30_text(shared$days)
    })
  })
}
