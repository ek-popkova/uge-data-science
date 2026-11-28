# utils_theme.R -- shared look and colours (owner: D)
#
# Every module uses these, so charts from A, B and C read as one dashboard.
# Only functions/constants are defined here (see note in utils_data.R).

# One colour pair for the whole project (Okabe-Ito vermillion / blue,
# colour-blind safe). Use the names "heatwave" and "baseline".
heat_colors <- c(heatwave = "#D55E00", baseline = "#0072B2")

daytype_labels <- c(heatwave = "Heatwave day", baseline = "Baseline day")

# bslib theme for the whole app.
app_theme <- function() {
  bslib::bs_theme(version = 5, primary = "#1F2937")
}

# ggplot2 theme: theme_heat() + scale_colour_daytype() / scale_fill_daytype()
theme_heat <- function(base_size = 12) {
  ggplot2::theme_minimal(base_size = base_size) +
    ggplot2::theme(
      plot.title.position = "plot",
      plot.title = ggplot2::element_text(face = "bold"),
      panel.grid.minor = ggplot2::element_blank(),
      legend.position = "bottom",
      strip.text = ggplot2::element_text(face = "bold")
    )
}

scale_colour_daytype <- function(...) {
  ggplot2::scale_colour_manual(
    values = heat_colors, labels = daytype_labels, ...
  )
}
scale_color_daytype <- scale_colour_daytype

scale_fill_daytype <- function(...) {
  ggplot2::scale_fill_manual(
    values = heat_colors, labels = daytype_labels, ...
  )
}
