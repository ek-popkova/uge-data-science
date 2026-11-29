# utils_theme.R -- shared look and colours (owner: D)
#
# Every module uses these, so charts from A, B and C read as one dashboard.
# Only functions/constants are defined here (see note in utils_data.R).

# One colour pair for the whole project (Okabe-Ito vermillion / blue,
# colour-blind safe). Use the names "heatwave" and "baseline". Every other day is grey:
# "other" is the value shared$summer_days() gives to days outside the selection.
heat_colors <- c(heatwave = "#D55E00", baseline = "#0072B2", other = "#BDBDBD")

daytype_labels <- c(heatwave = "Heatwave day", baseline = "Baseline day", other = "Other day")

# The legend lists only heatwave and baseline: grey days need no key. A missing day_type
# (NA) is drawn in the same grey and gets no key either. To list "Other day" too, pass
# breaks = names(heat_colors) to the scale.
daytype_scale_args <- function(...) {
  args <- list(values = heat_colors, breaks = c("heatwave", "baseline"),
               na.value = heat_colors[["other"]])
  dots <- list(...)                 # not modifyList(): it would drop name = NULL
  args[names(dots)] <- dots
  # one label per legend key (the scale needs labels and breaks of the same length)
  if (is.null(args$labels)) args$labels <- unname(daytype_labels[args$breaks])
  args
}

# Colours of the Meteo-France heat alert levels (the strip under the Overview chart). They are
# lighter (orange) and darker (red) than heat_colors[["heatwave"]] on purpose, so an orange
# alert is not read as a heatwave day. "no_data"
# is for days the alert archive does not cover (`alert_known` is FALSE); it is neutral grey on
# purpose, so it is not read as "green".
alert_colors <- c(green = "#8CC084", yellow = "#F2D349", orange = "#FDB863",
                  red = "#B2182B", no_data = "#E3E3E3")

alert_labels <- c(green = "Green", yellow = "Yellow", orange = "Orange", red = "Red",
                  no_data = "No alert data")

scale_fill_alert <- function(...) {
  ggplot2::scale_fill_manual(values = alert_colors, labels = alert_labels, drop = FALSE, ...)
}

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
  do.call(ggplot2::scale_colour_manual, daytype_scale_args(...))
}
scale_color_daytype <- scale_colour_daytype

scale_fill_daytype <- function(...) {
  do.call(ggplot2::scale_fill_manual, daytype_scale_args(...))
}
