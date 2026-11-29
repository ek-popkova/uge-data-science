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

# Axis labels like "1 Jun", in English whatever the language of the R session.
overview_date_labels <- function(x) {
  ifelse(is.na(x), NA_character_,
         paste(as.integer(format(x, "%d")), month.abb[as.integer(format(x, "%m"))]))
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

# ---- Event cards ---------------------------------------------------------------

# A baseline with fewer days than this is called weak on the card.
overview_min_baseline <- 5

# Dates are written without the system locale, so the dashboard is in English everywhere.
overview_fmt_day <- function(date, weekday = NULL, year = FALSE) {
  txt <- paste(as.integer(format(date, "%d")), month.abb[as.integer(format(date, "%m"))])
  if (year) txt <- paste(txt, format(date, "%Y"))
  if (!is.null(weekday)) {
    txt <- paste(c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")[weekday], txt)
  }
  txt
}

overview_fmt_range <- function(start, end) {
  if (start == end) return(overview_fmt_day(start, year = TRUE))
  if (format(start, "%Y-%m") == format(end, "%Y-%m")) {
    return(paste0(as.integer(format(start, "%d")), "-", overview_fmt_day(end, year = TRUE)))
  }
  paste(overview_fmt_day(start), "-", overview_fmt_day(end, year = TRUE))
}

# The list of days of one type as small tags, in the colours of the chart.
overview_day_chips <- function(days, type) {
  if (!nrow(days)) return(shiny::p(class = "text-muted small mb-0", "none"))
  days <- days[order(days$date), ]
  tint <- c(heatwave = "#FBE3D3", baseline = "#D6E8F4")[[type]]
  style <- paste0("background:", tint, ";color:#1F2937;border:1px solid ", heat_colors[[type]], ";")
  shiny::div(
    class = "d-flex flex-wrap gap-1",
    lapply(seq_len(nrow(days)), function(i) {
      shiny::span(class = "badge fw-normal", style = style,
                  overview_fmt_day(days$date[i], weekday = days$weekday[i]))
    })
  )
}

# NULL when the baseline is fine; otherwise one sentence saying why it is weak.
overview_baseline_note <- function(n, before, after) {
  if (n == 0) return("No baseline days.")
  one_sided <- if (n > 0 && after == 0) "before" else if (n > 0 && before == 0) "after" else NA
  few <- n < overview_min_baseline
  days_txt <- paste(n, if (n == 1) "baseline day" else "baseline days")
  why <- if (few && !is.na(one_sided)) {
    paste0("only ", days_txt, ", all ", one_sided, " the event")
  } else if (few) {
    paste0("only ", days_txt)
  } else if (!is.na(one_sided)) {
    paste0("all ", days_txt, " are ", one_sided, " the event, none ", 
           if (one_sided == "before") "after" else "before")
  } else {
    return(NULL)
  }
  paste0("Weak baseline: ", why, ".")
}

# One card: dates, peak, highest alert, case, and the list of heatwave and baseline days.
# `event` is one row of shared$heatwave_events, `days` is shared$days.
overview_event_card <- function(event, days) {
  d <- days[days$event_id %in% event$event_id, , drop = FALSE]
  hw <- d[d$day_type %in% "heatwave", , drop = FALSE]
  bl <- d[d$day_type %in% "baseline", , drop = FALSE]
  peak <- hw[which.max(hw$tmax_c), , drop = FALSE]
  before <- sum(bl$date < event$start_date)
  after <- sum(bl$date > event$end_date)
  note <- overview_baseline_note(nrow(bl), before, after)

  level <- event$max_alert_level
  case_label <- paste0(if (event$case == "main") "Main case" else "Extra case", " (",
                       format(event$start_date, "%Y"), ")")
  row <- function(label, ...) {
    shiny::tagList(shiny::tags$dt(class = "col-4 fw-normal text-muted", label),
                   shiny::tags$dd(class = "col-8 mb-1", ...))
  }

  bslib::card(
    fill = FALSE,
    height = "100%",
    bslib::card_header(
      class = "d-flex justify-content-between align-items-center gap-2",
      shiny::span(class = "fw-semibold", event$label),
      shiny::span(class = "badge text-bg-secondary fw-normal", case_label)
    ),
    bslib::card_body(
      fillable = FALSE,
      shiny::tags$dl(
        class = "row mb-2",
        row("Dates", paste0(overview_fmt_range(event$start_date, event$end_date),
                            " (", event$n_days, if (event$n_days == 1) " day)" else " days)")),
        row("Peak", paste0(sprintf("%.1f", peak$tmax_c), " \u00b0C on ",
                           overview_fmt_day(peak$date, weekday = peak$weekday))),
        row("Max alert", overview_alert_badge(level))
      ),
      shiny::p(class = "fw-semibold mb-1", paste0("Heatwave days (", nrow(hw), ")")),
      overview_day_chips(hw, "heatwave"),
      shiny::p(class = "fw-semibold mt-3 mb-1",
               paste0("Baseline days (", nrow(bl), "): ", before, " before, ", after, " after")),
      overview_day_chips(bl, "baseline"),
      if (!is.null(note)) shiny::div(class = "alert alert-warning py-2 px-3 small mt-3 mb-0", note)
    )
  )
}

# A small coloured tag for an alert level ("green", ..., "no_data").
overview_alert_badge <- function(level) {
  shiny::span(
    class = "badge fw-normal",
    style = paste0("background:", alert_colors[[level]], ";color:",
                   if (level == "red") "#FFFFFF" else "#1F2937", ";"),
    alert_labels[[level]]
  )
}

# ---- "Why not last year" example --------------------------------------------------

# The event whose dates are shown for the year before and for its own year, side by side.
overview_example_event <- "2025-hw2"

overview_weekday_names <- c("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
                            "Sunday")

# The same calendar dates one year earlier.
overview_year_before <- function(date) {
  as.Date(paste0(as.integer(format(date, "%Y")) - 1, format(date, "-%m-%d")))
}

# Rows of `days` for some dates, plus whether each date is inside a Games period of events.csv.
overview_example_rows <- function(dates, days, events) {
  rows <- days[match(dates, days$date), , drop = FALSE]
  rows$date <- dates
  games <- events[events$type %in% "games", , drop = FALSE]
  rows$games <- vapply(dates, function(d) any(d >= games$date_start & d <= games$date_end),
                       logical(1))
  rows$heatwave <- rows$day_type %in% "heatwave"
  rows
}

# Two small tables (one per year), one column per date. A row is shown only when its values
# are not the same everywhere (a row that is "No" on every date says nothing).
overview_example_tables <- function(last_rows, this_rows, y0, y1) {
  yes_no <- function(x) ifelse(is.na(x), "-", ifelse(x, "Yes", "No"))
  weekday <- function(r) {
    shiny::tagList(
      substr(overview_weekday_names[r$weekday], 1, 3),
      if (isTRUE(r$is_weekend)) shiny::tagList(shiny::tags$br(),
                                               shiny::span(class = "text-muted small", "weekend"))
    )
  }
  alert <- function(r) {
    if (is.na(r$alert_known)) return("-")
    overview_alert_badge(if (r$alert_known) r$alert_level else "no_data")
  }
  # label, a function giving the cell of one date, and a function giving its text (for the
  # "same everywhere?" test)
  specs <- list(
    list("Weekday", weekday, function(r) overview_weekday_names[r$weekday]),
    list("School holidays", function(r) yes_no(r$school_holiday), function(r) yes_no(r$school_holiday)),
    list("Tmax (\u00b0C)", function(r) if (is.na(r$tmax_c)) "-" else sprintf("%.1f", r$tmax_c),
         function(r) as.character(r$tmax_c)),
    list("Heat alert", alert, function(r) as.character(r$alert_level)),
    list("Heatwave day", function(r) yes_no(r$heatwave), function(r) yes_no(r$heatwave)),
    list("Paris Games", function(r) yes_no(r$games), function(r) yes_no(r$games))
  )
  texts <- function(spec) {
    vapply(c(split(last_rows, seq_len(nrow(last_rows))), split(this_rows, seq_len(nrow(this_rows)))),
           spec[[3]], character(1))
  }
  specs <- Filter(function(spec) length(unique(texts(spec))) > 1, specs)

  one_table <- function(rows, year) {
    cells <- function(fun) lapply(seq_len(nrow(rows)), function(i) shiny::tags$td(fun(rows[i, ])))
    shiny::tagList(
      shiny::p(class = "fw-semibold mb-1", year),
      shiny::div(
        class = "table-responsive",
        shiny::tags$table(
          class = "table table-sm align-middle mb-0 text-nowrap",
          shiny::tags$thead(shiny::tags$tr(
            shiny::tags$th(""),
            lapply(rows$date, function(d) shiny::tags$th(overview_fmt_day(d)))
          )),
          shiny::tags$tbody(lapply(specs, function(spec) {
            shiny::tags$tr(shiny::tags$th(scope = "row", class = "fw-normal text-muted", spec[[1]]),
                           cells(spec[[2]]))
          }))
        )
      )
    )
  }
  bslib::layout_columns(
    col_widths = bslib::breakpoints(sm = 12, lg = c(6, 6)), fill = FALSE,
    shiny::div(one_table(last_rows, y0)),
    shiny::div(one_table(this_rows, y1))
  )
}

# The content of the "same dates last year" panel, or NULL when the example event or the
# earlier year is not in the data. `days` is the unmasked shared$days.
overview_year_example <- function(hev, days, events) {
  ev <- hev[hev$event_id %in% overview_example_event, , drop = FALSE]
  if (!nrow(ev)) return(NULL)
  dates <- seq(ev$start_date, ev$end_date, by = "day")
  before <- overview_year_before(dates)
  if (!all(before %in% days$date)) return(NULL)
  this_rows <- overview_example_rows(dates, days, events)
  last_rows <- overview_example_rows(before, days, events)
  y1 <- format(ev$start_date, "%Y")
  y0 <- format(before[1], "%Y")

  # One sentence on the weekdays: the first date that is a weekend in one year and not in
  # the other, or else the first date.
  m <- which(this_rows$is_weekend != last_rows$is_weekend)[1]
  if (is.na(m)) {
    weekday_txt <- paste0(
      "The same dates fall on different weekdays: ",
      overview_fmt_day(dates[1], weekday = this_rows$weekday[1], year = TRUE),
      " would be compared with ",
      overview_fmt_day(before[1], weekday = last_rows$weekday[1], year = TRUE), ".")
  } else {
    weekday_txt <- paste0(
      overview_weekday_names[this_rows$weekday[m]], " ", overview_fmt_day(dates[m], year = TRUE),
      " would be compared with a ", overview_weekday_names[last_rows$weekday[m]], " in ", y0, ".")
  }
  range_txt <- function(x) paste0(sprintf("%.1f", min(x, na.rm = TRUE)), " to ",
                                  sprintf("%.1f", max(x, na.rm = TRUE)), " \u00b0C")
  temp_txt <- paste0(" The same dates reached ", range_txt(last_rows$tmax_c), " in ", y0,
                     " and ", range_txt(this_rows$tmax_c), " in ", y1, ".")

  # A Games period that ended in the week before the first of these dates.
  games <- events[events$type %in% "games" & events$date_end < before[1], , drop = FALSE]
  games_txt <- ""
  if (nrow(games)) {
    g <- games[which.max(games$date_end), , drop = FALSE]
    gap <- as.integer(before[1] - g$date_end)
    if (gap <= 7) {
      games_txt <- paste0(
        " The ", g$name, " ended on ", overview_fmt_day(g$date_end, year = TRUE), ", ",
        if (gap == 1) "the day" else paste(gap, "days"), " before the first of these dates.")
    }
  }
  hw_before <- last_rows[last_rows$heatwave, , drop = FALSE]
  hw_txt <- if (nrow(hw_before)) {
    paste0(" ", overview_and(overview_fmt_day(hw_before$date, weekday = hw_before$weekday,
                                              year = TRUE)),
           if (nrow(hw_before) == 1) " was itself a heatwave day." else " were heatwave days.")
  } else ""

  shiny::tagList(
    shiny::p(class = "text-muted small",
             paste0(ev$label, " and the same dates in ", y0, ".")),
    overview_example_tables(last_rows, this_rows, y0, y1),
    shiny::p(class = "mt-3 mb-0", weekday_txt, temp_txt, games_txt, hw_txt,
             " So we compare each heatwave with ordinary days of the same summer.")
  )
}

# ---- Data & caveats ----------------------------------------------------------------

# "a", "a and b", "a, b and c"
overview_and <- function(x) {
  x <- as.character(x)
  if (length(x) <= 1) return(x)
  paste0(paste(x[-length(x)], collapse = ", "), " and ", x[length(x)])
}

# Text and tags joined without the whitespace Shiny puts between sibling nodes, so that a
# comma or a full stop right after a link does not get a space in front of it.
overview_inline <- function(...) {
  parts <- lapply(list(...), function(x) {
    if (inherits(x, "shiny.tag")) as.character(x) else htmltools::htmlEscape(x)
  })
  shiny::HTML(paste0(unlist(parts), collapse = ""))
}

# Where the repository files are on GitHub (docs/ is not part of the deployed app).
overview_repo_url <- "https://github.com/ek-popkova/uge-data-science/blob/main/"

overview_link <- function(text, url) {
  shiny::tags$a(href = url, target = "_blank", rel = "noopener", text)
}

# Source and limits of the shared data. The numbers come from the shared tables.
overview_caveats_card <- function(hev, days) {
  n_days <- function(case, type) sum(days$case %in% case & days$day_type %in% type)
  events_of <- function(case) hev$event_id[hev$case %in% case]
  baseline_of <- function(ids) {
    vapply(ids, function(id) sum(days$event_id %in% id & days$day_type %in% "baseline"), integer(1))
  }
  plural <- function(n, word) paste(n, if (n == 1) word else paste0(word, "s"))

  main_ids <- events_of("main")
  extra_ids <- events_of("extra")
  extra <- hev[hev$event_id %in% extra_ids, , drop = FALSE]

  # Dates of the baseline days of the extra case (they lie between the Olympic and the
  # Paralympic Games: checked in docs/checks/days_check.txt).
  extra_baseline <- days$date[days$case %in% "extra" & days$day_type %in% "baseline"]

  # Heatwave days that have exactly 12 hours of orange or red alert: a stricter threshold would
  # drop them.
  hw <- days[days$heatwave_official %in% TRUE, , drop = FALSE]
  at12 <- hw[hw$alert_hours_orange_plus %in% 12, , drop = FALSE]
  threshold_txt <- paste0(
    nrow(at12), " of the ", nrow(hw), " heatwave days have exactly 12 hours of orange or red alert",
    if (nrow(at12)) paste0(" (", overview_and(overview_fmt_day(at12$date, year = TRUE)), ")") else "",
    ", so a stricter threshold would drop them."
  )

  limits <- list(
    shiny::tags$li(
      shiny::strong("Few heatwave days. "),
      paste0("The main case (2025) has only ", plural(n_days("main", "heatwave"), "heatwave day"),
             " in ", plural(length(main_ids), "event"), ", with ",
             overview_and(baseline_of(main_ids)), " baseline days, so the results rest on a handful ",
             "of days.")
    ),
    shiny::tags$li(
      shiny::strong("The 12-hour threshold matters. "),
      threshold_txt
    ),
    shiny::tags$li(
      shiny::strong("August is low season. "),
      "The August heatwave is compared with days of the holiday low season, which makes its ",
      "baseline less comparable than the June one."
    ),
    if (nrow(extra)) shiny::tags$li(
      shiny::strong("2024 is only an extra case. "),
      paste0("It has ", plural(n_days("extra", "heatwave"), "heatwave day"), " (",
             overview_and(overview_fmt_day(extra$start_date, year = TRUE)),
             "), right after the Olympics, and ", plural(n_days("extra", "baseline"), "baseline day"),
             if (length(extra_baseline)) paste0(" (", overview_and(overview_fmt_day(extra_baseline)),
                                                "), both between the Olympic and the Paralympic Games"),
             ".")
    ),
    shiny::tags$li(
      shiny::strong("One station for the whole region. "),
      "The temperature is measured at Paris-Montsouris and stands for all of \u00cele-de-France."
    ),
    shiny::tags$li(
      shiny::strong("One atypical baseline day. "),
      "Sunday 8 June 2025 is a baseline day of the first 2025 event, but it is the Sunday of the ",
      "Pentecost weekend, so it is less typical than other Sundays."
    ),
    shiny::tags$li(
      shiny::strong("Other causes are not controlled. "),
      "Baseline days are matched on weekday and school holidays and leave out public holidays, ",
      "hot days and the Paris 2024 Games and their run-up. Rain, strikes and other ",
      "disruptions are not taken into account."
    )
  )

  bslib::card(
    fill = FALSE,
    bslib::card_header("Data & caveats"),
    bslib::card_body(
      fillable = FALSE,
      bslib::layout_columns(
        col_widths = bslib::breakpoints(sm = 12, lg = c(6, 6)), fill = FALSE,
        shiny::div(
          shiny::p(class = "fw-semibold mb-1", "Sources"),
          shiny::tags$ul(
            class = "small",
            shiny::tags$li(
              shiny::strong("Weather: "),
              overview_inline(
                "M\u00e9t\u00e9o-France, ",
                overview_link("daily climatological data",
                              "https://www.data.gouv.fr/datasets/donnees-climatologiques-de-base-quotidiennes/"),
                ", station Paris-Montsouris."
              )
            ),
            shiny::tags$li(
              shiny::strong("Heat alerts: "),
              overview_inline(
                "M\u00e9t\u00e9o-France, ",
                overview_link("archived vigilance",
                              "https://www.data.gouv.fr/datasets/vigilance-meteorologique-archivee"),
                " (heat wave alert for Paris, in Paris time). There is no alert information ",
                "on 1 June (only part of the day is covered) and from 17 September: ",
                "the grey part of the strip."
              )
            ),
            shiny::tags$li(
              shiny::strong("Paris for the whole region: "),
              overview_inline(
                "from June to September in 2024 and 2025 all 8 d\u00e9partements of \u00cele-de-France ",
                "had exactly the same orange and red alert hours. Only 2 yellow days differ (25 and 28 June 2025), ",
                "and neither is a baseline day. Check: ",
                overview_link("docs/checks/vigilance_check.txt",
                              paste0(overview_repo_url, "docs/checks/vigilance_check.txt")),
                "."
              )
            ),
            shiny::tags$li(
              shiny::strong("Public holidays: "),
              overview_inline(
                overview_link("Jours f\u00e9ri\u00e9s en France",
                              "https://www.data.gouv.fr/datasets/jours-feries-en-france/"),
                " (etalab)."
              )
            ),
            shiny::tags$li(
              shiny::strong("School holidays: "),
              overview_inline(
                overview_link("Le calendrier scolaire",
                              "https://www.data.gouv.fr/datasets/le-calendrier-scolaire/"),
                " (Minist\u00e8re de l'\u00c9ducation nationale), zone C: Paris, Cr\u00e9teil ",
                "and Versailles."
              )
            ),
            shiny::tags$li(
              shiny::strong("Paris 2024 Games: "),
              overview_inline(
                "dates from ",
                overview_link("Service-public.fr",
                              "https://www.service-public.gouv.fr/particuliers/actualites/A17119?lang=en"),
                " and government pages."
              )
            )
          ),
          shiny::p(class = "text-muted small mb-0",
                   overview_inline(
                     "Period: 1 June to 30 September of 2024 and 2025. The weather, alert, holiday and ",
                     "school-calendar files are under the Licence Ouverte v2.0 (the Games dates come ",
                     "from web pages); details and download dates are in ",
                     overview_link("docs/SOURCES.md", paste0(overview_repo_url, "docs/SOURCES.md")),
                     "."
                   ))
        ),
        shiny::div(
          shiny::p(class = "fw-semibold mb-1", "Main limits"),
          shiny::tags$ul(class = "small", limits)
        )
      )
    )
  )
}

# ---- Placeholders for the results of A, B and C ------------------------------------

# A small card that waits for the headline result of one analysis part.
overview_waiting_card <- function(part, topic) {
  bslib::card(
    fill = FALSE,
    style = "border-style: dashed;",
    bslib::card_body(
      fillable = FALSE,
      shiny::p(class = "text-muted small mb-1", paste0(part, " \u00b7 ", topic)),
      shiny::p(class = "mb-0", "Result pending")
    )
  )
}

# ---- 30 C rule against the alert rule ----------------------------------------------

# One sentence on how the two definitions disagree (days.csv: `heatwave_t30` is a run of at
# least 3 days with a maximum of 30 C or more, `heatwave_official` is the alert rule).
overview_t30_text <- function(d) {
  only_t30 <- d[d$heatwave_t30 %in% TRUE & !(d$heatwave_official %in% TRUE), , drop = FALSE]
  only_alert <- d[d$heatwave_official %in% TRUE & !(d$heatwave_t30 %in% TRUE), , drop = FALSE]
  n_hol <- sum(only_t30$is_public_holiday %in% TRUE)
  n_other <- nrow(only_t30) - n_hol
  first <- paste0(
    "Over the two summers, ", nrow(only_t30), " days are in a run of at least 3 days at 30 \u00b0C ",
    "or more but are not heatwave days: ", n_other, " had less than 12 hours of orange or red ",
    "alert", if (n_hol) paste0(" and ", n_hol, if (n_hol == 1) " was a public holiday" else
                                " were public holidays") else "", "."
  )
  second <- if (nrow(only_alert)) {
    paste0(
      " In the other direction, ", nrow(only_alert),
      if (nrow(only_alert) == 1) " heatwave day is" else " heatwave days are",
      " not in such a run: ",
      overview_and(paste0(overview_fmt_day(only_alert$date, weekday = only_alert$weekday, year = TRUE),
                          " (", sprintf("%.1f", only_alert$tmax_c), "\u00a0\u00b0C)")),
      "; the 30\u00a0\u00b0C rule needs 3 hot days in a row."
    )
  } else " Every heatwave day is in such a run."
  paste0(first, second)
}

# ---- Selection summary -------------------------------------------------------------

# "Main case (2025): 2 events, 7 heatwave days, 23 baseline days".
# `event` is shared$event(), `selected` is shared$selected_days(), `hev` the events table.
overview_selection_summary <- function(event, selected, hev) {
  if (!length(event) || is.na(event) || !nzchar(event)) event <- "all"   # as in make_shared()
  ch <- event_choices(hev)
  flat <- if (is.list(ch)) c(ch[["Cases"]], ch[["Single event"]]) else ch
  name <- names(flat)[match(event, flat)]
  if (is.na(name)) name <- event
  plural <- function(n, word) paste(n, if (n == 1) word else paste0(word, "s"))
  n_events <- length(unique(stats::na.omit(selected$event_id)))
  n_hw <- sum(selected$day_type %in% "heatwave")
  n_bl <- sum(selected$day_type %in% "baseline")
  paste0(name, ": ", plural(n_events, "event"), ", ", plural(n_hw, "heatwave day"), ", ",
         plural(n_bl, "baseline day"), ".")
}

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
