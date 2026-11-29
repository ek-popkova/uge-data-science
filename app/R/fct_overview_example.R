# fct_overview_example.R -- the "same dates last year" example of the Overview tab (owner: D)
#
# The dates of one event in the year before and in its own year, side by side.
# Only functions/constants are defined here (see note in utils_data.R).

# The event whose dates are shown for the year before and for its own year, side by side.
overview_example_event <- "2025-hw2"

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
