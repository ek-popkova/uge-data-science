# 03_make_weather_daily.R -- build weather_daily.rds (part D)
#
# Run from the project root:   source("pipeline/shared/03_make_weather_daily.R")
#
# Input : the raw Meteo-France daily files in data-raw/shared/ (see 01_download.R)
# Output: app/data/shared/weather_daily.rds     one row per day, one station
#         report/figures/weather_tmax_montsouris.png   plot of daily max temperature
#
# Columns of weather_daily.rds (README, "Shared data files"):
#   date (Date), station_id (character), tmax_c, tmin_c, tmean_c, precip_mm (double)
#
# Choices made here:
#   * Station: PARIS-MONTSOURIS (75114001), complete data in summers 2024 and 2025.
#   * Period : June to September of 2024 and 2025 (every day, 122 days per year).
#   * Values flagged "doubtful" (quality flag 2) are set to NA. Flags 0, 1 and 9
#     are kept. A day missing from the file stays in the table with NA values,
#     so the table always has one row per calendar day.
#   * Rain (RR) is the total from 06:00 to 06:00 UTC attributed to day J,
#     not the calendar-day total.
#
# Base R for the data; ggplot2 for the plot (installed by renv).

# ---- Settings ------------------------------------------------------------------
weather_files <- file.path("data-raw", "shared", c(
  "Q_75_previous-1950-2024_RR-T-Vent.csv.gz",   # contains 2024
  "Q_75_latest-2025-2026_RR-T-Vent.csv.gz"      # contains 2025
))
station_id <- "75114001"                        # PARIS-MONTSOURIS
years      <- c(2024, 2025)
months     <- 6:9                               # June to September

out_rds <- file.path("app", "data", "shared", "weather_daily.rds")
out_png <- file.path("report", "figures", "weather_tmax_montsouris.png")

if (!all(file.exists(weather_files))) {
  stop("Weather files not found. Run pipeline/shared/01_download.R first ",
       "(from the project root).", call. = FALSE)
}

# ---- Read only the columns we need --------------------------------------------------
wanted <- c("NUM_POSTE", "NOM_USUEL", "AAAAMMJJ",
            "TX", "TN", "TM", "RR", "QTX", "QTN", "QTM", "QRR")
header <- names(utils::read.csv(gzfile(weather_files[2]), sep = ";", nrows = 1,
                                check.names = FALSE))
# The column classes below come from this header and are applied to both files.
stopifnot(identical(header, names(utils::read.csv(gzfile(weather_files[1]), sep = ";", nrows = 1,
                                                  check.names = FALSE))))
classes <- ifelse(header %in% wanted, NA, "NULL")   # NA = let R guess, "NULL" = skip
classes[header %in% c("NUM_POSTE", "NOM_USUEL", "AAAAMMJJ")] <- "character"

read_one <- function(f) {
  utils::read.csv(gzfile(f), sep = ";", colClasses = classes, na.strings = "",
                  stringsAsFactors = FALSE)
}
raw <- rbind(read_one(weather_files[1]), read_one(weather_files[2]))
raw <- raw[raw$NUM_POSTE == station_id, ]
if (nrow(raw) == 0) stop("Station ", station_id, " not found in the files.", call. = FALSE)
cat("Station:", unique(raw$NOM_USUEL), "(", station_id, ")\n")

raw$date <- as.Date(raw$AAAAMMJJ, format = "%Y%m%d")
if (anyDuplicated(raw$date)) stop("Duplicated dates for this station.", call. = FALSE)

# ---- One row for every calendar day of the period ------------------------------------
all_days <- seq(as.Date(paste0(min(years), "-01-01")),
                as.Date(paste0(max(years), "-12-31")), by = "day")
all_days <- all_days[as.integer(format(all_days, "%Y")) %in% years &
                     as.integer(format(all_days, "%m")) %in% months]

w <- raw[match(all_days, raw$date), ]            # NA row where the day is missing
w$date <- all_days

# ---- Quality: doubtful values (flag 2) become NA ------------------------------------
n_doubtful <- 0
clean <- function(value, flag) {
  doubtful <- !is.na(flag) & flag == 2
  n_doubtful <<- n_doubtful + sum(doubtful)
  value[doubtful] <- NA_real_
  as.numeric(value)
}
weather_daily <- data.frame(
  date       = w$date,
  station_id = rep(station_id, nrow(w)),         # always character
  tmax_c     = clean(w$TX, w$QTX),
  tmin_c     = clean(w$TN, w$QTN),
  tmean_c    = clean(w$TM, w$QTM),
  precip_mm  = clean(w$RR, w$QRR),
  stringsAsFactors = FALSE
)
weather_daily <- weather_daily[order(weather_daily$date), ]
rownames(weather_daily) <- NULL

cat("Doubtful values set to NA:", n_doubtful, "\n")

# ---- Checks and report --------------------------------------------------------------
stopifnot(!anyDuplicated(weather_daily$date),
          is.character(weather_daily$station_id),
          inherits(weather_daily$date, "Date"))

cat("\nRows:", nrow(weather_daily), "(", length(years), "years x",
    nrow(weather_daily) / length(years), "days )\n")
cat("Days missing from the raw file:", sum(is.na(match(all_days, raw$date))), "\n")
cat("Missing values per column:\n")
print(colSums(is.na(weather_daily[c("tmax_c", "tmin_c", "tmean_c", "precip_mm")])))
cat("\nSummary by year and month (max temperature, deg C):\n")
ym <- data.frame(year  = as.integer(format(weather_daily$date, "%Y")),
                 month = format(weather_daily$date, "%m"),
                 tmax_c = weather_daily$tmax_c)
print(aggregate(tmax_c ~ year + month, data = ym,
                FUN = function(x) round(c(mean = mean(x), max = max(x)), 1)),
      row.names = FALSE)

# ---- Save ---------------------------------------------------------------------------
dir.create(dirname(out_rds), recursive = TRUE, showWarnings = FALSE)
saveRDS(weather_daily, out_rds)
cat("\nSaved", out_rds, "(", file.size(out_rds), "bytes )\n")

# ---- Plot: daily maximum temperature, one panel per year ----------------------------------
library(ggplot2)
source(file.path("app", "R", "utils_theme.R"))   # theme_heat(): same look as the app

plot_data <- weather_daily
plot_data$year <- factor(format(plot_data$date, "%Y"))

# Hottest day of each year, labelled on the plot
hottest <- do.call(rbind, lapply(split(plot_data, plot_data$year), function(d) {
  d[which.max(d$tmax_c), ]
}))
hottest$label <- paste0(format(hottest$date, "%d %b"), ": ", hottest$tmax_c, " °C")

p <- ggplot(plot_data, aes(date, tmax_c)) +
  geom_line(colour = "grey25", linewidth = 0.5, na.rm = TRUE) +
  geom_point(data = hottest, colour = "#D55E00", size = 2.5) +
  geom_text(data = hottest, aes(label = label), colour = "#D55E00",
            vjust = -0.9, size = 3.5, fontface = "bold") +
  facet_wrap(~ year, ncol = 1, scales = "free_x") +
  scale_x_date(date_breaks = "1 month", date_labels = "%b",
               expand = expansion(mult = 0.01)) +
  scale_y_continuous(limits = c(NA, max(plot_data$tmax_c, na.rm = TRUE) + 3)) +
  labs(
    title    = "Daily maximum temperature, Paris-Montsouris",
    subtitle = "June to September 2024 and 2025",
    x = NULL, y = "Maximum temperature (°C)",
    caption  = "Source: Météo-France, daily climatological data (station 75114001)"
  ) +
  theme_heat()

print(p)                                          # shows in the RStudio Plots pane
dir.create(dirname(out_png), recursive = TRUE, showWarnings = FALSE)
ggsave(out_png, p, width = 9, height = 6, dpi = 150, bg = "white")
cat("Saved", out_png, "\n")
