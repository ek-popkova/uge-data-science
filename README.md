# Heatwaves and mobility in Île-de-France

Group project for the Data Science Visualisation course (Hackathon Mobilités 2026, **Challenge 1: mobility and climate adaptation**).

**Question:** how did the 2025 heatwaves change mobility in Île-de-France? Did people stay home more, use their car more, and was the transport supply affected?

**Deliverables:** a Shiny dashboard hosted on Posit Connect Cloud, this repository (R code), a written report, and the links to our LLM conversations.

## Getting started (for A, B and C)

Do steps 1 to 4 once. Then repeat steps 5 to 11 for every piece of work. `<part>` below is `transit` (A), `road` (B) or `supply` (C); the example branch name uses A's prefix, B uses `b/`, C uses `c/`.

1. **Get access.** Send D your GitHub username. D adds you to the repository; accept the invitation you receive by email. Install R 4.6.x, RStudio and Git, and tell Git who you are, once: `git config --global user.name "Your Name"` and `git config --global user.email "you@example.com"`. The first `git push` asks you to sign in to GitHub in a browser window.
2. **Clone the repository and open the project.**
   ```
   git clone https://github.com/ek-popkova/uge-data-science.git
   ```
   Then open **`uge-data-science.Rproj`** in RStudio. The working directory is now the project root, which every script assumes. renv installs itself on the first open (this can take a minute).
3. **Install the packages** at the exact versions of `renv.lock`, in the R console:
   ```r
   renv::restore()
   ```
4. **Run the app once**, to see that everything works:
   ```r
   shiny::runApp("app")
   ```
   Your tab already draws an example chart with **fake data**: one point per day for the whole summer, with the heatwave and baseline days of the selected event coloured. Switch the event in the sidebar to see how it changes. This chart is what your own data replaces (step 9).
5. **Create a branch** from an up-to-date `main`, in the RStudio Terminal:
   ```
   git switch main
   git pull
   git switch -c a/validations-daily
   ```
   The name is `<a|b|c>/<topic>`. Never commit to `main`.
6. **Put the raw data in `data-raw/<part>/`.** Create the folder if it does not exist. Its content is never committed (it is in `.gitignore`), so the others cannot see your downloads: write in your pipeline script where the file comes from, and fill in your own sources file, `docs/sources_<part>.md` (name, URL, download date, licence). If the file can be downloaded by a script, put that script in `pipeline/<part>/` too (see `pipeline/shared/01_download.R` for an example).
7. **Write the pipeline script.** Copy `pipeline/<part>/00_template.R` to `pipeline/<part>/01_<what_it_makes>.R` and fill in the TODOs: read the raw file, turn timestamps into a Paris `date`, aggregate to one row per day (or per day and station, sensor or commune), keep only the days of `days.csv`. For a table **without a date** (station coordinates, commune attributes such as income or green space) copy `00_template_static.R` instead. The template then checks the table (`date` is a Date, no duplicate rows, no dates outside the study period, IDs are character) and stops if something is wrong. Run it from the project root:
   ```r
   source("pipeline/transit/01_validations_day.R")
   ```
8. **Save the table as `.rds` in `app/data/<part>/`.** The template does this as its last step. Name it `<topic>_<grain>.rds` (for example `validations_station_day.rds`), keep it under about 25 MB (aggregate more if it is bigger) and follow the "Conventions" below. Add a short data dictionary in `app/data/<part>/README.md`: one line per column, with its type and meaning.
9. **Use it in your module.** Open `app/R/mod_<part>.R`. The working example is there: delete `<part>_example_data()` and read your table instead:
   ```r
   transit_daily <- read_app_data("transit/validations_day.rds")
   ```
   The example joins your table to `shared$summer_days()` on `date` and plots the whole summer with the selection marked (rule 8). The whole-summer chart needs **one value per date**: if your table has several rows per day (stations, sensors), add them up with `group_by(date)` and `summarise()` first (the example shows how), and join only `date` and the column you plot. Rename the plotted column, set the axis labels, delete the fake-data text, then add your own charts below it (an hourly profile, a map, a table per station do not need the join; keep the days of the selection with `dplyr::semi_join(your_table, shared$selected_days(), by = "date")`). Fill in the **Data & caveats** card.
10. **Run the app and check it.** `shiny::runApp("app")`. Try every entry of the sidebar selector (Main case, Extra case, All events, and one single event), and look at the console for errors. Warnings such as "Removed N rows containing missing values" are expected where your table has no value for a day of the summer.
11. **Commit, push and open a pull request.**
    ```
    git add pipeline/transit app/data/transit app/R/mod_transit.R docs/sources_transit.md docs/llm_links_transit.md
    git commit -m "Add daily validations for A"
    git push -u origin a/validations-daily
    ```
    On GitHub, open the pull request into `main` (GitHub offers a "Compare & pull request" button after the push). Say in it what the change adds and how to check it. D reviews and merges. If you installed a package, run `renv::snapshot()` first and tell D whether the app (not only a pipeline script) uses it.

**Before you open the pull request**, check that:
- the pipeline script runs from a fresh R session from the project root, and writes the `.rds` you committed;
- the pull request only contains files of your part (`pipeline/<part>/`, `app/data/<part>/`, `app/R/mod_<part>.R`, `docs/sources_<part>.md`, `docs/llm_links_<part>.md`), and `renv.lock` if you added a package;
- your tab shows the whole-summer view of rule 8 and a filled **Data & caveats** card;
- no fake data is left: `grep -n "FAKE\|EXAMPLE\|TODO" app/R/mod_<part>.R` finds nothing, and `<part>_example_data()` is gone.

**Staying in sync.** Update your branch from time to time, so you work with D's latest shared data:
```
git switch main
git pull
git switch a/validations-daily
git merge main
```
Do not edit the shared files yourself (`app/app.R`, `app/R/utils_*.R`, `app/data/shared/`, `pipeline/shared/`, this README). If you need a new column or another change in them, tell D. If `renv.lock` conflicts when you merge `main`, take the version from `main`, run `renv::restore()`, install your package again and run `renv::snapshot()`.

**If something goes wrong**

| What you see | What to do |
|---|---|
| `there is no package called '...'` | Run `renv::restore()` again. |
| The app shows "The app cannot start: the shared data files are not usable" | A file of `app/data/shared/` is missing or outdated. Run `git pull` on `main`, merge it into your branch (see above), or tell D. |
| `Run this script from the project root` | Open `uge-data-science.Rproj` (or `setwd()` to the folder that contains it) and run the script again. |
| Your tab shows "This tab could not be loaded" | Your module failed to start; the card shows the error (often a data file with another name, or one that was not committed). The other tabs keep working. |
| `Raw file not found` when you run your script | The raw file is not in `data-raw/<part>/`, or `raw_file` in your script has another name. |
| `some key columns are missing from daily`, `more than one row for the same key` (or another check of the template) | Your table breaks a convention; the message says which. Fix the aggregation in step 3 of your script. |
| Your chart is empty after you switched to your data | `shared$days` and your table have no `date` in common. Check that `date` is a `Date` (the Paris day), like `shared$days$date`. |

## Team and parts

| Part | Topic | Owner | Files |
|---|---|---|---|
| A | Public transport ridership: IDFM daily rail validations per station, heatwave vs normal days, by station type and ticket type, map of changes | _TBD_ | `app/R/mod_transit.R`, `pipeline/transit/`, `app/data/transit/` |
| B | Road traffic: Paris permanent road sensors, change in daily car traffic, hourly profiles | _TBD_ | `app/R/mod_road.R`, `pipeline/road/`, `app/data/road/` |
| C | Transport supply and territories: disruptions on heatwave days if the data exists, otherwise which areas lose the most mobility (income, green space) | _TBD_ | `app/R/mod_supply.R`, `pipeline/supply/`, `app/data/supply/` |
| D | Foundation and dashboard: weather data, shared heatwave/baseline days, calendar, repo, app shell, integration of A/B/C, deployment, final report | Ekaterina | `app/app.R`, `app/R/utils_*.R`, `app/R/mod_overview.R`, `app/data/shared/`, `pipeline/shared/`, `report/` |

## Repository layout

```
├── README.md
├── .gitignore, .gitattributes
├── uge-data-science.Rproj # open this in RStudio
├── renv.lock              # exact package versions (created by renv)
├── .Rprofile              # activates renv when the project opens (created by renv)
├── renv/                  # renv internals; only activate.R and settings.json are committed
├── app/                   # the ONLY thing that gets deployed
│   ├── app.R              # shell: packages, navbar, shared filter; error page if shared data is missing
│   ├── manifest.json      # generated by D with rsconnect::writeManifest("app"); regenerate it after any change to the packages, R code or data files
│   ├── R/                 # sourced automatically by Shiny
│   │   ├── utils_data.R   # data loading helpers, the `shared` object
│   │   ├── utils_theme.R  # theme and colours shared by all charts
│   │   ├── utils_modules.R# keeps a module that fails from breaking the other tabs
│   │   ├── utils_format.R # D: date and text helpers (English dates, "a, b and c", links), used by the Overview
│   │   ├── fct_overview_*.R # D: the functions of the Overview tab: plot, cards, example, text
│   │   ├── mod_overview.R # D: the Overview tab, only its ui and server
│   │   └── mod_<part>.R   # one module per part (A, B, C), each with a working example on fake data
│   ├── data/              # processed data only, committed
│   │   ├── shared/        # D: days.csv, heatwave_events.csv, events.csv, weather_daily.rds
│   │   └── transit/  road/  supply/   # A, B, C: your .rds tables and a README.md data dictionary
│   └── www/               # css, images
├── pipeline/              # scripts: raw data -> app/data (one folder per part)
│   ├── shared/            # D: numbered scripts 01 to 07
│   └── transit/  road/  supply/       # A, B, C: 00_template.R (daily tables), 00_template_static.R (tables without a date), then your own scripts
├── data-raw/              # raw downloads, one folder per part, NOT committed
├── report/                # final report and figures (D)
└── docs/                  # SOURCES.md (shared data), sources_<part>.md and llm_links_<part>.md (one file per part), and checks/ (saved output of the check scripts)
```

## Packages and R version

Packages are managed with [renv](https://rstudio.github.io/renv/), so everyone works with the same versions and nobody installs packages by hand. Setting up and running the app are steps 2 to 4 of "Getting started".

The app uses `shiny`, `bslib`, `dplyr`, `tidyr`, `lubridate`, `readr`, `ggplot2`, `plotly`, `leaflet`, `sf` and `scales`. Scripts in `pipeline/` may use more (`httr2`, `readxl`, ...); renv records them in the same lockfile.

**Adding a package:**
```r
renv::install("<package>")   # install it into the project library
# ... use it in your code ...
renv::snapshot()             # record it in renv.lock
```
`renv.lock` is a shared file: include it in your pull request and **tell D if the package is used by the app**, because the deployment manifest has to be updated too.

`renv.lock` records the R version it was created with (4.6.2). Use R 4.6.x.

## Module contract

Every part is one file `app/R/mod_<part>.R` with a `*_ui` and a `*_server` function. The file also contains a working example with fake data (a daily value joined to `shared$summer_days()` and drawn for the whole summer); replace its fake data with yours.

```r
transit_ui <- function(id) {
  ns <- NS(id)
  nav_panel(title = "Public transport", value = "transit", ...)  # one top-level tab
}

transit_server <- function(id, shared) {
  moduleServer(id, function(input, output, session) {
    # shared$event()         -> the selection: an event_id, "main" (default), "extra" or "all"
    # shared$selected_days() -> the rows of `days` of the selection (its heatwave and baseline days)
    # shared$summer_days()   -> the whole summer of the selection's year(s), selection marked
    ...
  })
}
```

**`shared`** is a list built by the shell (`make_shared()` in `app/R/utils_data.R`):

| Element | What it is |
|---|---|
| `shared$heatwave_events`, `shared$days`, `shared$events`, `shared$weather` | Shared tables, loaded once, named like their files (see "Shared data files"). All of them join to `days` on `date` |
| `shared$event()` | Reactive: the selection in the sidebar: an `event_id`, or `"main"` (the events of the main case, 2025; **the default**), `"extra"` (2024) or `"all"` |
| `shared$selected_days()` | Reactive: the rows of `days` that belong to the selection (`event_id` equal to it, or `case` equal to it for `"main"` and `"extra"`), i.e. their heatwave days and baseline days, told apart by `day_type`. With `"all"`, the rows of every event, both cases. For every day of the period use the table `shared$days` |
| `shared$summer_days()` | Reactive: the whole summer (1 June to 30 September), one row per day, for the year or years of the selection (2025 for `"main"`, 2024 for `"extra"`, both years for `"all"`). It has the columns of `days` plus `in_selection` (`TRUE` for the days of `selected_days()`). Only the selection is marked: on every other day `day_type` is `"other"`, `event_id` and `case` are `NA` and `heatwave_official` is `FALSE`, so another event's days of the same year look like ordinary days (the real values stay in `shared$days`). **Rule 8 uses this** |

Rules for modules:

1. Use `ns()` for every input/output id.
2. No `library()` calls inside modules; packages are attached once in `app/app.R`.
3. Files in `app/R/` only **define** functions and constants. No top-level code that needs an attached package, so load order never matters.
4. Load data with `read_app_data("<part>/<file>.rds")`. No hard-coded paths in renderers.
5. No heavy computation in reactives: pre-aggregate in `pipeline/`.
6. Use `theme_heat()`, `scale_colour_daytype()` / `scale_fill_daytype()` and `heat_colors` from `utils_theme.R`, so all tabs look the same.
7. End your tab with a short **Data & caveats** card (source, period, limitations). It feeds the report.
8. **Show the whole summer, day by day, not only one number.** Every tab has at least one view with one point, bar or tile per day for the whole study period (1 June to 30 September) of the years in the selection, taken from `shared$summer_days()` (not from `selected_days()`, which holds only the event's days, and not rebuilt from `shared$days` by each module). In it only the selection is marked (`day_type` is `heatwave` or `baseline` on its days and `other` on all the rest). Colour by `day_type` with `scale_colour_daytype()` / `scale_fill_daytype()`: the other days are grey and have no legend entry. Summary numbers (a mean, a difference) may come next to this view, never instead of it. The example in each module does exactly this, and `day_type` / `in_selection` are the columns to colour and filter by. The reason is that the baseline days sit in different parts of the summer (June, July, the August holiday low season), and the reader should see where they are and how the measure behaves on the days in between.
9. **Prefix every top-level object of your module file with `<part>_`** (`transit_example_data`, `road_plot_map`, ...). All files of `app/R/` share one namespace, so two people defining a helper with the same name silently override each other.
10. **The `value` of your `nav_panel()` is your module id** (`"transit"`, `"road"`, `"supply"`). If your module fails to start, the shell shows the error inside this tab and the other tabs keep working (`app/R/utils_modules.R`); it finds the tab through this value.

### Result box on the Overview (what A, B and C hand over)

The top of the Overview tab has one box each for A, B and C. A box shows **one headline result per event**, so a visitor sees the finding before opening your tab. To fill it, write one small table with a script in `pipeline/<part>/`:

`app/data/<part>/headline_event.rds` (`<part>` is `transit`, `road` or `supply`), **one row per event** of `heatwave_events.csv` (`2024-hw1`, `2025-hw1`, `2025-hw2`):

| Column | Type | What it is |
|---|---|---|
| `event_id` | character | The event, as in `heatwave_events.csv` |
| `value` | numeric | The headline result for that event: the change on its heatwave days compared with its baseline days, as a percentage of the baseline (for example `-6.4` means 6.4 % lower on the heatwave days). `NA` if you have no result for that event |
| `n_heatwave_days` | integer | How many heatwave days of the event your value is based on: at most `n_days` of the event in `heatwave_events.csv`, fewer if some of its days have no data. The box shows it next to the value (for example "-6.4 % on 3 days"), because a percentage on one day reads as more certain than it is |
| `label` | character | What `value` measures, short, for the box: for example `Change in daily validations` |
| `unit` | character | The unit of `value`: `%` unless your result is not a percentage |

Rules: one value per event (the one you would put first in the report, not a list); `label` and `unit` are the same on every row, so the three events can be compared; the number is computed once, in the pipeline, and is the same as the one in your tab and in the report. D will read the file with `read_app_data("<part>/headline_event.rds")` and fill the box with it; until the file exists the box says "Result pending".

## Conventions

| Topic | Convention |
|---|---|
| Language | English everywhere: code, column names, file names, dashboard, report. |
| Names | `snake_case`, lowercase. Files are `<topic>_<grain>.rds`, e.g. `validations_station_day.rds`. |
| Dates | `Date` class, local calendar day in `Europe/Paris`. The column is always called `date`. The weather is the one exception, see "What a day means" below. |
| Timestamps | `POSIXct` with `tzone = "Europe/Paris"`, column `datetime`. Local hour is an integer `hour` (0-23). |
| IDs | Always **character**, never numeric, so leading zeros survive. Column name is `<entity>_id` (`station_id`, `sensor_id`). |
| Territories | INSEE codes as character: `commune_id` (5 chars), `dep` (2 chars). How Paris arrondissements (75101-75120 vs 75056) are handled is decided once we see the data. |
| Coordinates | WGS84 (EPSG:4326). Points as `lon`, `lat` (numeric, lon first), or `sf` objects in 4326. A projected CRS (Lambert-93, EPSG:2154) is only used inside pipelines for distances/areas, never stored. |
| Units | °C, mm, km, counts as integers. Store raw values or ratios; percent formatting happens in the UI. |
| File formats | Tables: `.rds`. Geometries: GeoJSON. The three shared reference tables (`days`, `heatwave_events`, `events`): CSV (UTF-8, comma, `.` decimal). |
| Size | Pre-aggregate in the pipeline. Each committed file under about 25 MB (GitHub rejects files over 100 MB). A total budget for `app/data/` is set once we see the datasets. |
| Daily tables | A table that is joined to `days` has a `date` column of class `Date`, only dates of the study period (the days of `days.csv`), and one row per `date` (or per `date` and `<entity>_id`). The template script of each pipeline folder checks this. |
| Reserved names | A daily table of A, B or C must not have a column named like a column of `days` (`year`, `month`, `iso_week`, `weekday`, `tmax_c`, `case`, `event_id`, `day_type`, `in_selection`, ...): joined to `days`, the column would clash. Name yours after what it measures (`validations`, `vehicles`). |
| Provenance | Every dataset is described in your own `docs/sources_<part>.md` (name, URL, download date, licence) and gets a short data dictionary in `app/data/<part>/README.md`. |

The exact columns of the A/B/C tables are agreed after we look at the datasets.

### What "a day" means in the shared data

Everything is joined on `date`, so it matters which day each source means:

| Source | Day used |
|---|---|
| Heat alerts | The Paris calendar day. The alert timeline is in UTC; every hour is converted to `Europe/Paris`. The day's level is the highest level in force during its 24 hours, and `alert_hours_orange_plus` counts its hours in orange or red. Météo-France ends an alert at 06:00 Paris time, so the last day of an alert often has only 6 such hours. |
| Public holidays | The calendar date as published. |
| School holidays | The producer's timestamps are UTC (midnight in Paris is stored as 22:00 or 23:00 UTC of the day before); they are converted to `Europe/Paris` before taking the date. |
| Weather (Météo-France daily files) | Météo-France's own climatological day, defined in UTC, so not exactly the Paris calendar day. Rain is documented as 06:00 UTC of day J to 06:00 UTC of day J+1. The file does not document the window of the temperature columns, but it gives the time of the daily maximum (`HTX`, hhmm). At Paris-Montsouris, on the 244 days of the study period, 233 maxima are between 11:00 and 17:59 and the earliest and latest are 01:43 and 20:08. On the 36 days with a maximum of at least 30 °C, all are between 11:00 and 17:59. Whether those hours are UTC or Paris time, the maximum is on the same calendar day, so `tmax_c` is used as the value of day J and is not re-cut. The numbers are printed by `02_inspect_weather.R` (saved in `docs/checks/weather_check.txt`). |
| A/B/C mobility data | The local Paris day. Convert timestamps with `Europe/Paris` before taking the date. |

## Shared data files (`app/data/shared/`, written by D)

**Everything joins on `date`.** `days.csv` has one row per day. `weather_daily.rds` and the daily tables of A, B and C are joined to it on `date`. Only `heatwave_events.csv` and `events.csv` describe periods, not single days.

**Study period:** 1 June to 30 September of 2024 and 2025 (244 days). 2025 is the main case; 2024 is an extra case (its only heatwave comes right after the Olympics).

**Heatwave definition.** The main definition is the official one: a day is a heatwave day (`heatwave_official`) when the heat alert for Paris (département 75) from Météo-France was **orange or red for at least 12 hours** of that day, and the day is **not a public holiday**. Yellow is kept as a separate level. A simple temperature rule (daily maximum at Paris-Montsouris of at least 30 °C on at least 3 days in a row) is kept as a second flag, `heatwave_t30`, in case the official definition gives too few days. The two do not match: of the 244 days, 16 are in a run of at least 3 days at 30 °C or more without being heatwave days (15 had less than 12 hours of orange or red alert, 1 is a public holiday), and 1 heatwave day (12 Aug 2024, 37.1 °C) is not in such a run, because the run needs 3 hot days in a row. Use `day_type == "baseline"`, not `heatwave_official == FALSE`, for the comparison days. The check scripts in `pipeline/shared/` explain and test both definitions; their saved output is in `docs/checks/`.

`days.csv`, one row per date:

| Column | Type | Meaning |
|---|---|---|
| `date` | Date | The day |
| `year`, `month`, `iso_week` | integer | |
| `weekday` | integer | ISO: Monday = 1 ... Sunday = 7 |
| `is_weekend`, `is_public_holiday`, `school_holiday`, `is_bridge_day` | logical | Île-de-France is all school zone C |
| `holiday_name` | character | Name of the public holiday, `NA` (empty in the CSV file) otherwise |
| `alert_level` | character | Highest Météo-France heat alert level in force in Paris at any hour of that day: `green`, `yellow`, `orange` or `red`. The archive has no heat alert information after about 16 September (the surveillance season ends on 15 September), so 17-30 September are `green` and `alert_known` is `FALSE` |
| `alert_hours_orange_plus` | integer | Number of hours (0 to 24, Paris time) of the day in orange or red |
| `alert_known` | logical | `TRUE` when the alert archive covers all 24 hours of the day. `FALSE` on 17-30 September (no alert information, `alert_level` set to `green`) and on 1 June of each year (only 18 hours covered). Do not treat `alert_level == "green"` as "normal" when this is `FALSE` |
| `tmax_c` | numeric | Daily maximum temperature at Paris-Montsouris (same value as in `weather_daily.rds`) |
| `heatwave_official` | logical | `TRUE` when `alert_hours_orange_plus` is at least 12 and the day is not a public holiday. **Main definition** |
| `heatwave_t30` | logical | Second definition: Montsouris maximum of at least 30 °C on at least 3 consecutive days |
| `event_id` | character | The event the day belongs to (`heatwave_events.event_id`): the heatwave itself for its heatwave days, the heatwave they are compared with for its baseline days. `NA` (empty in the CSV file) for every other day |
| `case` | character | `main` (2025) or `extra` (2024), the case of the `event_id`. `NA` when `event_id` is `NA` |
| `day_type` | character | `heatwave` (the days of an official event), `baseline` (see "Baseline days") or `NA` (empty in the CSV file) |

**Baseline days.** For each event, the baseline days are the days that

- are within 3 weeks before or after the event and in the same year;
- fall on the same weekdays as the heatwave days of the event (a 2-day Monday-Tuesday event is compared with Mondays and Tuesdays);
- have the same school-holiday status as the heatwave day of that weekday;
- are not public holidays and have a `green` alert (no yellow, orange or red) with `alert_known` true;
- have a `tmax_c` below 30 °C;
- are not inside any period listed in `events.csv`. For now these are the Paris 2024 Games: 15 to 25 July (run-up: the Olympic lanes were activated on 15 July and the security perimeters and Olympic Village on 18 July), 26 July to 11 August (Olympic Games) and 28 August to 8 September (Paralympic Games). Sources in `docs/SOURCES.md`, section 5.

The days between the two Games (12 to 27 August 2024) are **not** excluded, although the set-up of the Paralympic ceremony around the Concorde started on 11 August and some Olympic lanes stayed active. They are the only baseline days of event `2024-hw1`; to exclude them, add a row to `events.csv` for those days, and that event then has no baseline days.

The window is 3 weeks (`baseline_weeks` in `07_make_days.R`). A window of 2 weeks was compared: it keeps 19 baseline days instead of 25 and does not change the August case, because the early and late August days stay in the window, so 3 weeks is kept. August is the holiday low season, so the baseline of `2025-hw2` (late July, early and late August) is less comparable than the June baseline of `2025-hw1`; this is why rule 8 asks for the whole-summer view, where the reader sees where the baseline days are.

A baseline day gets the `event_id` of its heatwave; a day that fits two events goes to the nearer one. Because the baseline is taken from the same summer, it follows the year-level changes in mobility, but it is not always placed on both sides of the event: `2025-hw1` has baseline days only before it and `2024-hw1` only after it (the counts before and after are printed). Heatwave days are never public holidays, so the baseline needs no holiday matching beyond excluding holidays. The number of days kept for each event is printed by `07_make_days.R` and saved in `docs/checks/days_check.txt`. `heatwave_t30` is not used in the rule. One caveat: Sunday 8 June 2025 is a baseline day of `2025-hw1` although it is the Sunday of the Pentecost weekend (Whit Monday, 9 June, is a public holiday and excluded); the baseline of that event has only 8 days, and this one is the least typical.

`heatwave_events.csv`, one row per official heatwave event (a run of consecutive `heatwave_official` days, of any length):

| Column | Type | Meaning |
|---|---|---|
| `event_id` | character | e.g. `2025-hw1` |
| `label` | character | Display name |
| `case` | character | `main` (2025) or `extra` (2024) |
| `start_date`, `end_date` | Date | First and last day |
| `n_days` | integer | Length of the event |
| `max_alert_level` | character | `red` if any day of the event had a red alert, otherwise `orange` |
| `peak_tmax_c` | numeric | Highest daily maximum temperature at Montsouris |
| `definition` | character | Which rule or source defined the event |
| `notes` | character | Free text |

`events.csv`, notable periods that can explain outliers (the Paris 2024 Games, strikes, festivals, ...). It is edited by hand, and `07_make_days.R` never uses a day inside one of its periods as a baseline day, so add a row only for a period you want to keep out of the baseline:

| Column | Type | Meaning |
|---|---|---|
| `date_start`, `date_end` | Date | |
| `name`, `type`, `scope`, `source` | character | `scope` = area affected |

Both tables are built by `pipeline/shared/07_make_days.R` (output saved in `docs/checks/days_check.txt`).

Rebuilding the shared files, from the project root, in this order: `01_download.R`, `03_make_weather_daily.R`, `05_download_vigilance.R`, `07_make_days.R`. The scripts `02_inspect_weather.R`, `04_check_heatwave_rule.R` and `06_inspect_vigilance.R` only look at the data and save what they print to `docs/checks/`.

`weather_daily.rds`: `date`, `station_id`, `tmax_c`, `tmin_c`, `tmean_c`, `precip_mm`. One station, Paris-Montsouris (`75114001`), one row per day, same study period (built by `pipeline/shared/03_make_weather_daily.R`). See "What a day means" above for the weather day.

The column types are set in `app/R/utils_data.R` for the columns listed here (an extra column is read with a guessed type); if you change a table here, change it there too. If a file is missing or has a missing column, the app does not start: it shows an error page that lists the problems.

## Git workflow

The steps are in "Getting started". The rules:

- **Everything goes through pull requests**, including small fixes. Nobody commits directly to `main`.
- Work on a branch named after your part: `a/<topic>`, `b/<topic>`, `c/<topic>`, `d/<topic>`.
- A pull request only touches the files of its own part (`pipeline/<part>/`, `app/data/<part>/`, `app/R/mod_<part>.R`), plus `docs/sources_<part>.md`, `docs/llm_links_<part>.md` and `renv.lock` when you add a package. Changes to the other shared files (`app/app.R`, `app/R/utils_*.R`, `app/data/shared/`, `pipeline/shared/`, `README.md`) go through D.
- D reviews and merges, because `main` is what gets deployed. After each merge, update your branch (see "Staying in sync").
- Never commit raw data (`data-raw/` is ignored) or files over 25 MB.

## Deployment

The dashboard is deployed on [Posit Connect Cloud](https://connect.posit.cloud) from this public repository, using `app/app.R` and `app/manifest.json`. D regenerates the manifest with `rsconnect::writeManifest(appDir = "app")` whenever the packages, the R code or the data files change, and the app is redeployed from `main`. `rsconnect` is installed on D's machine and is not in `renv.lock`.

The manifest stores a checksum of every file, so it must be made from the files as git stores them: all text files use `\n` line endings (`.gitattributes`). Files created on Windows before that rule may still have `\r\n` in the working folder; to fix it, commit everything, then run `git add --renormalize .`, `git rm -r --cached . -q` and `git reset --hard`, and write the manifest after that.

If a shared data file is missing or incomplete, the deployed app shows an error page that lists the problems instead of starting. If one module fails to start, only its tab shows the error.

## LLM usage and conversation links

The course asks us to share the complete links to our LLM conversations; they are part of the grade. Each part keeps its own file, so nobody edits the same file:

| Part | File |
|---|---|
| A | `docs/llm_links_transit.md` |
| B | `docs/llm_links_road.md` |
| C | `docs/llm_links_supply.md` |
| D | `docs/llm_links_shared.md` |
