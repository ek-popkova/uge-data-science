# fct_overview_plot.R -- the main plot of the Overview tab (owner: D)
#
# The whole summer, day by day: daily maximum temperature, heat alert strip, event bands.
# Only functions/constants are defined here (see note in utils_data.R).

# Below this plot width (in pixels) the legend is laid out in fewer columns so it is not cut off.
overview_compact_width <- 640

# Height in pixels of the main plot: one panel per year of the selection, plus the legend.
overview_plot_height <- function(n_years, compact = FALSE) {
  150 + (if (compact) 90 else 40) + 250 * max(1, n_years)
}

# Short text for the top of an event band, made from the name in events.csv: without the
# bracket, and without "Paris 2024 ". A name with a colon gives the part after it, so
# "Paris 2024 Olympic Games: run-up (Olympic lanes ...)" -> "Run-up" and
# "Paris 2024 Olympic Games" -> "Olympic Games".
overview_event_label <- function(name) {
  x <- sub("\\s*\\(.*$", "", name)
  after <- sub("^.*?: ", "", x)
  after <- paste0(toupper(substring(after, 1, 1)), substring(after, 2))
  ifelse(grepl(": ", x, fixed = TRUE), after, sub("^Paris 2024 ", "", x))
}

# The periods of events.csv as bands for the plot: one row per period and panel (year), cut
# to the days that are on the plot. `summer` is shared$summer_days().
overview_event_bands <- function(events, summer) {
  if (is.null(events)) return(NULL)
  events <- events[!is.na(events$date_start) & !is.na(events$date_end), , drop = FALSE]
  if (!nrow(events)) return(NULL)
  first <- tapply(as.numeric(summer$date), summer$year, min)   # first and last day per panel
  last <- tapply(as.numeric(summer$date), summer$year, max)
  bands <- lapply(seq_len(nrow(events)), function(i) {
    yr <- as.integer(format(events$date_start[i], "%Y"))
    if (!as.character(yr) %in% names(first)) return(NULL)
    from <- max(as.numeric(events$date_start[i]), first[[as.character(yr)]])
    to <- min(as.numeric(events$date_end[i]), last[[as.character(yr)]])
    if (from > to) return(NULL)
    data.frame(year = yr, from = as.Date(from, origin = "1970-01-01"),
               to = as.Date(to, origin = "1970-01-01"),
               mid = as.Date((from + to) / 2, origin = "1970-01-01"),
               label = overview_event_label(events$name[i]))
  })
  do.call(rbind, bands)
}

# The whole summer, day by day (README rule 8): one point per day for every day of the
# selection's year(s), the daily maximum temperature. The heatwave and baseline days of the
# selection are coloured, all other days are grey. A thin strip under the points shows the
# highest heat alert level of each day. `summer` is shared$summer_days(); `compact` is TRUE on
# a narrow screen (see overview_compact_width). `events` is shared$events: its periods are drawn
# as pale bands with a short label at the top.
overview_plot_summer <- function(summer, events = NULL, compact = FALSE) {
  levels <- names(alert_colors)
  summer$alert <- factor(
    ifelse(summer$alert_known, summer$alert_level, "no_data"), levels = levels
  )

  # The strip sits below the lowest tick of the temperature axis and has its own axis label.
  y_low  <- floor(min(summer$tmax_c, na.rm = TRUE) / 5) * 5
  y_high <- ceiling(max(summer$tmax_c, na.rm = TRUE) / 5) * 5
  strip_h <- (y_high - y_low) * 0.06
  strip_mid <- y_low - 1.5 - strip_h / 2
  summer$strip_y <- strip_mid

  pts <- summer[order(summer$day_type != "other"), ]   # grey days first, coloured on top

  # Event periods: pale bands, with room above the temperature axis for their labels.
  bands <- overview_event_bands(events, summer)
  band_pad <- if (is.null(bands)) 0 else 4

  # The "30 C" label sits at the right end of each panel (late September is never that hot).
  last_day <- stats::aggregate(date ~ year, data = summer, FUN = max)
  last_day$label <- "30 \u00b0C"

  # The hottest day of each panel that has no orange or red alert (at least 30 C): it looks
  # like a mistake in the chart, so it gets a small label.
  cand <- summer[summer$alert_known %in% TRUE & summer$alert_level %in% c("green", "yellow") &
                   !is.na(summer$tmax_c) & summer$tmax_c >= 30, , drop = FALSE]
  hot <- cand[integer(0), , drop = FALSE]
  if (nrow(cand)) {
    hot <- do.call(rbind, lapply(split(cand, cand$year), function(x) x[which.max(x$tmax_c), , drop = FALSE]))
    hot$label <- paste0(sprintf("%.1f", hot$tmax_c), " \u00b0C,\n", hot$alert_level,
                         if (compact) " alert" else " alert only")
  }

  p <- ggplot2::ggplot(summer, ggplot2::aes(date, tmax_c)) +
    {
      if (!is.null(bands)) list(
        ggplot2::geom_rect(
          data = bands, ggplot2::aes(xmin = from - 0.5, xmax = to + 0.5, ymin = -Inf, ymax = Inf),
          inherit.aes = FALSE, fill = "#EEE9F6", alpha = 0.8, colour = "white", linewidth = 0.6
        ),
        ggplot2::geom_text(
          data = bands, ggplot2::aes(x = mid, y = y_high + band_pad - 0.3, label = label),
          inherit.aes = FALSE, vjust = 1, size = if (compact) 2.2 else 3, lineheight = 0.9,
          colour = "#5B4B7A", check_overlap = TRUE
        )
      )
    } +
    ggplot2::geom_hline(yintercept = 30, linetype = "dashed", colour = "grey45", linewidth = 0.4) +
    ggplot2::geom_text(
      data = last_day, ggplot2::aes(x = date, y = 30, label = label), inherit.aes = FALSE,
      hjust = 1, vjust = -0.5, size = 3.2, colour = "grey35"
    ) +
    ggplot2::geom_line(ggplot2::aes(group = year), colour = "grey80") +
    ggplot2::geom_point(data = pts, ggplot2::aes(colour = day_type), size = 2.2) +
    {
      if (nrow(hot)) ggplot2::geom_text(
        data = hot, ggplot2::aes(label = label), hjust = 1, vjust = 0, nudge_x = if (compact) -0.5 else -1.5,
        nudge_y = 0.3, size = if (compact) 2.2 else 3, lineheight = 0.9, colour = "grey30"
      )
    } +
    ggplot2::geom_tile(
      ggplot2::aes(y = strip_y, fill = alert), height = strip_h, width = 1.1
    ) +
    ggplot2::facet_wrap(ggplot2::vars(year), ncol = 1, scales = "free_x") +
    ggplot2::scale_x_date(labels = overview_date_labels) +
    ggplot2::scale_y_continuous(
      breaks = c(strip_mid, seq(y_low, y_high, by = 5)),
      labels = c("Alert", seq(y_low, y_high, by = 5))
    ) +
    ggplot2::coord_cartesian(ylim = c(y_low - 1.5 - strip_h, y_high + band_pad)) +
    scale_colour_daytype(name = NULL) +
    scale_fill_alert(name = "Heat alert") +
    ggplot2::guides(
      colour = ggplot2::guide_legend(order = 1, override.aes = list(size = 3)),
      fill = ggplot2::guide_legend(order = 2, ncol = if (compact) 2 else NULL)
    ) +
    ggplot2::labs(x = NULL, y = "Daily maximum temperature (\u00b0C)") +
    theme_heat() +
    ggplot2::theme(legend.title = ggplot2::element_text(size = 10),
                   legend.text = ggplot2::element_text(size = 10),
                   legend.box = "vertical", legend.box.just = "left",
                   legend.spacing.y = grid::unit(0, "pt"))
  p
}
