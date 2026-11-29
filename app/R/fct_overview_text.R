# fct_overview_text.R -- sentences of the Overview tab, built from the shared data (owner: D)
#
# Only functions/constants are defined here (see note in utils_data.R).

# A baseline with fewer days than this is called weak on the card.
overview_min_baseline <- 5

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

# "Main case (2025): 2 events, 7 heatwave days, 23 baseline days".
# `event` is shared$event(), `selected` is shared$selected_days(), `hev` the events table.
overview_selection_summary <- function(event, selected, hev) {
  if (!length(event) || is.na(event) || !nzchar(event)) event <- "all"   # as in make_shared()
  ch <- event_choices(hev)
  flat <- if (is.list(ch)) c(ch[["Cases"]], ch[["Single event"]]) else ch
  name <- names(flat)[match(event, flat)]
  if (is.na(name)) name <- event
  n_events <- length(unique(stats::na.omit(selected$event_id)))
  n_hw <- sum(selected$day_type %in% "heatwave")
  n_bl <- sum(selected$day_type %in% "baseline")
  paste0(name, ": ", overview_plural(n_events, "event"), ", ",
         overview_plural(n_hw, "heatwave day"), ", ", overview_plural(n_bl, "baseline day"), ".")
}
