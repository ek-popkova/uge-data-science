# mod_road.R -- Road traffic (part B)
# Owner: B
#
# Scope: Paris permanent road sensors, change in daily car traffic during
# heatwaves, hourly profiles.
#
# CONTRACT (the same for every module, see README):
#   road_ui(id)              -> returns a bslib::nav_panel()
#   road_server(id, shared)  -> moduleServer(); `shared` is described in
#                              utils_data.R (make_shared)
# Rules: ns() for every id, no library() calls, no heavy work in reactives.
# Load your data with read_app_data("road/<file>.rds"); the processed files
# are produced by scripts in pipeline/road/ (start from 00_template.R there).
#
# NAMES: every top-level object of this file starts with "road_" (all files of app/R/
# share one namespace, so a helper called plot_map() in two modules would silently
# override each other).
#
# THIS FILE CONTAINS A WORKING EXAMPLE WITH FAKE DATA: one value per day,
# joined to the shared days on `date`, drawn for the whole summer with the
# heatwave and baseline days of the selection marked (README, rule 8).
# To make it yours: replace road_example_data() with your table (step 1 in the
# server), rename the column in the plot, and change the labels.

# ---- Example data: DELETE this function when you use real data ---------------
# Fake numbers, one per day: lower at weekends and in August, a little lower on
# hot days, plus noise. They mean nothing; they only give the chart something to show.
road_example_data <- function(days) {
  set.seed(42)
  n <- nrow(days)
  value <- 100 *
    ifelse(days$is_weekend, 0.7, 1) *
    ifelse(days$month == 8, 0.8, 1) *
    ifelse(days$tmax_c >= 30, 0.92, 1) *
    stats::runif(n, 0.95, 1.05)
  data.frame(date = days$date, vehicles = round(value, 1))
}

road_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::nav_panel(
    title = "Road traffic",
    value = "road",
    bslib::card(
      bslib::card_header("Road traffic: EXAMPLE with fake data"),
      bslib::card_body(
        shiny::plotOutput(ns("summer_plot"), height = "420px"),
        shiny::p(class = "text-muted small",
                 "Fake numbers. One point per day for the whole summer; the heatwave and ",
                 "baseline days of the selected event are coloured, all other days are grey.")
      )
    ),
    bslib::card(
      bslib::card_header("Data & caveats"),
      bslib::card_body(shiny::p("TODO (B): source, period, known limitations."))
    )
  )
}

road_server <- function(id, shared) {
  shiny::moduleServer(id, function(input, output, session) {

    # ---- 1. Your data -----------------------------------------------------------
    # EXAMPLE: fake data. Replace this line with your processed table, which must
    # have one row per `date` (aggregate in the pipeline, or with dplyr here):
    #   road_daily <- read_app_data("road/traffic_day.rds")
    road_daily <- road_example_data(shared$days)

    # ---- 2. Join to the whole summer on `date` ------------------------------------
    # shared$summer_days() has every day of the selection's year(s); `day_type` is
    # "heatwave" / "baseline" for the selected event and "other" for the rest.
    #
    # The whole-summer chart needs ONE value per date. If your table has several rows
    # per date (stations, sensors, ...), add them up (or average them) first:
    #   road_daily <- road_daily |>
    #     dplyr::group_by(date) |>
    #     dplyr::summarise(vehicles = sum(vehicles), .groups = "drop")
    # Join only `date` and the column you plot: a column of yours with the name of a
    # column of `days` (year, month, day_type, tmax_c, ...) would break the chart or be
    # renamed to .x / .y (see the list of reserved names in the README).
    summer <- shiny::reactive({
      dplyr::left_join(shared$summer_days(),
                       dplyr::select(road_daily, date, vehicles), by = "date")
    })
    # Other charts (an hourly profile, a map, a table per station) are not joined to
    # the summer. Keep the days of the selection with
    #   dplyr::semi_join(your_table, shared$selected_days(), by = "date")

    # ---- 3. The chart: one point per day, selection marked ------------------------
    output$summer_plot <- shiny::renderPlot({
      x <- summer()
      pts <- x[order(x$day_type != "other"), ]   # grey days first: coloured ones on top
      ggplot2::ggplot(x, ggplot2::aes(date, vehicles)) +
        ggplot2::geom_line(ggplot2::aes(group = year), colour = "grey80") +
        ggplot2::geom_point(data = pts, ggplot2::aes(colour = day_type), size = 2) +
        ggplot2::facet_wrap(ggplot2::vars(year), ncol = 1, scales = "free_x") +
        ggplot2::scale_x_date(date_labels = "%d %b") +
        scale_colour_daytype(name = NULL) +
        ggplot2::labs(x = NULL, y = "Vehicles per day (FAKE, index)") +
        theme_heat()
    })
  })
}
