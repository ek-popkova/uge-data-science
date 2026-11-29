# utils_format.R -- date and text helpers (owner: D)
#
# Small formatting helpers used by the Overview functions. Dates are written without the
# system locale, so the dashboard is in English whatever the language of the R session.
# Only functions/constants are defined here (see note in utils_data.R).
# The names keep the "overview_" prefix: all files of app/R/ share one namespace.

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

# Axis labels like "1 Jun", in English whatever the language of the R session.
overview_date_labels <- function(x) {
  ifelse(is.na(x), NA_character_,
         paste(as.integer(format(x, "%d")), month.abb[as.integer(format(x, "%m"))]))
}

overview_weekday_names <- c("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
                            "Sunday")

# The same calendar dates one year earlier.
overview_year_before <- function(date) {
  as.Date(paste0(as.integer(format(date, "%Y")) - 1, format(date, "-%m-%d")))
}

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

# "1 event", "2 events": the number and the word, with an "s" added unless the number is 1.
overview_plural <- function(n, word) paste(n, if (n == 1) word else paste0(word, "s"))
