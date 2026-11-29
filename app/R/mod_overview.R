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

# ---- Main plot -----------------------------------------------------------------

# Height in pixels of the main plot: one panel per year of the selection.
overview_plot_height <- function(n_years) 150 + 230 * max(1, n_years)

# The whole summer, day by day (README rule 8): one point per day for every day of the
# selection's year(s), the daily maximum temperature. The heatwave and baseline days of the
# selection are coloured, all other days are grey. A thin strip under the points shows the
# highest heat alert level of each day. `summer` is shared$summer_days().
overview_plot_summer <- function(summer) {
  levels <- names(alert_colors)
  summer$alert <- factor(
    ifelse(summer$alert_known, summer$alert_level, "no_data"), levels = levels
  )

  # The strip sits below the lowest tick of the temperature axis.
  y_low  <- floor(min(summer$tmax_c, na.rm = TRUE) / 5) * 5
  y_high <- ceiling(max(summer$tmax_c, na.rm = TRUE) / 5) * 5
  strip_h <- (y_high - y_low) * 0.06
  strip_mid <- y_low - 1 - strip_h / 2
  summer$strip_y <- strip_mid

  pts <- summer[order(summer$day_type != "other"), ]   # grey days first, coloured on top

  ggplot2::ggplot(summer, ggplot2::aes(date, tmax_c)) +
    ggplot2::geom_line(ggplot2::aes(group = year), colour = "grey80") +
    ggplot2::geom_point(data = pts, ggplot2::aes(colour = day_type), size = 2.2) +
    ggplot2::geom_tile(
      ggplot2::aes(y = strip_y, fill = alert), height = strip_h, width = 1.1
    ) +
    ggplot2::facet_wrap(ggplot2::vars(year), ncol = 1, scales = "free_x") +
    ggplot2::scale_x_date(date_labels = "%d %b") +
    ggplot2::scale_y_continuous(breaks = seq(y_low, y_high, by = 5)) +
    ggplot2::coord_cartesian(ylim = c(y_low - 1 - strip_h, y_high)) +
    scale_colour_daytype(name = NULL) +
    scale_fill_alert(name = "Heat alert") +
    ggplot2::guides(
      colour = ggplot2::guide_legend(order = 1, override.aes = list(size = 3)),
      fill = ggplot2::guide_legend(order = 2)
    ) +
    ggplot2::labs(x = NULL, y = "Daily maximum temperature (\u00b0C)") +
    theme_heat() +
    ggplot2::theme(legend.title = ggplot2::element_text(size = 10),
                   legend.text = ggplot2::element_text(size = 10))
}

# ---- UI -----------------------------------------------------------------------

overview_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::nav_panel(
    title = "Overview",
    value = "overview",
    bslib::card(
      bslib::card_header("Daily maximum temperature, summer"),
      bslib::card_body(
        shiny::plotOutput(ns("summer_plot"), height = "auto"),
        shiny::p(
          class = "text-muted small",
          "One point per day, 1 June to 30 September, at Paris-Montsouris. Orange: heatwave ",
          "days of the selected event. Blue: its baseline days. Grey: all other days. The strip ",
          "under the plot is the highest M\u00e9t\u00e9o-France heat alert level of the day ",
          "(grey: no alert data)."
        )
      )
    )
  )
}

# ---- Server -------------------------------------------------------------------

overview_server <- function(id, shared) {
  shiny::moduleServer(id, function(input, output, session) {
    output$summer_plot <- shiny::renderPlot(
      overview_plot_summer(shared$summer_days()),
      res = 96,
      height = function() overview_plot_height(length(unique(shared$summer_days()$year)))
    )
  })
}
