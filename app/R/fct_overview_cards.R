# fct_overview_cards.R -- cards and small tags of the Overview tab (owner: D)
#
# Event cards, alert badges, the "Data & caveats" card and the placeholders for A, B and C.
# Only functions/constants are defined here (see note in utils_data.R).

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

# Source and limits of the shared data. The numbers come from the shared tables.
overview_caveats_card <- function(hev, days) {
  n_days <- function(case, type) sum(days$case %in% case & days$day_type %in% type)
  events_of <- function(case) hev$event_id[hev$case %in% case]
  baseline_of <- function(ids) {
    vapply(ids, function(id) sum(days$event_id %in% id & days$day_type %in% "baseline"), integer(1))
  }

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
      paste0("The main case (2025) has only ",
             overview_plural(n_days("main", "heatwave"), "heatwave day"),
             " in ", overview_plural(length(main_ids), "event"), ", with ",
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
      paste0("It has ", overview_plural(n_days("extra", "heatwave"), "heatwave day"), " (",
             overview_and(overview_fmt_day(extra$start_date, year = TRUE)),
             "), right after the Olympics, and ",
             overview_plural(n_days("extra", "baseline"), "baseline day"),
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
