# 05_download_vigilance.R -- download the archived Meteo-France heat alerts (part D)
#
# Run from the project root:   source("pipeline/shared/05_download_vigilance.R")
#
# Downloads the "carte" (map) file of every vigilance bulletin of the days we
# need into data-raw/shared/vigilance/ (git-ignored). Nothing is processed here;
# 06_inspect_vigilance.R reads the files.
# Base R only. Licence Ouverte v2.0 (see docs/SOURCES.md after the first run).
#
# Source: dataset "Vigilance meteorologique archivee" on data.gouv.fr
#   https://www.data.gouv.fr/datasets/vigilance-meteorologique-archivee
# Archive layout (public static files, found in a public project that reads it):
#   <base_url>/AAAA/MM/JJ/HHMMSS/<files of that bulletin>
# One folder per bulletin: several per day (early morning, afternoon, and any
# re-evaluation). The archive starts on 2022-11-28. The file we want is the "carte"
# (map) one: its name contains CARTE_EXTERNE. The script looks at what each
# folder contains instead of assuming an exact file name.
# File format: "Descriptif technique des informations Vigilance METROPOLE"
#   (Meteo-France, https://donneespubliques.meteofrance.fr/client/document/descriptiftechnique_vigilancemetropole_donneespubliques_v4_20230911_307.pdf)
#
# The script first looks at ONE day (probe_day) and stops with a clear message if
# the archive does not look as expected, before downloading anything else.

# ---- Settings ------------------------------------------------------------------
base_url  <- getOption("vigilance_base_url",
                       "https://files.data.gouv.fr/meteofrance/data/vigilance/metropole")
out_dir   <- file.path("data-raw", "shared", "vigilance")
years     <- c(2024, 2025)
months    <- 6:9                 # June to September, same period as the weather
overwrite <- FALSE               # TRUE = download again even if the file exists
probe_day <- as.Date("2025-07-01")   # looked at first, as a test of the archive

# ---- Helpers -------------------------------------------------------------------
# Raw-bytes check (locale independent): a JSON file must start with { or [ and
# must not be an HTML/XML error page.
looks_json <- function(path) {
  size <- file.size(path)
  if (is.na(size) || size == 0) return(FALSE)
  first <- readBin(path, "raw", n = 50)
  if (length(first) >= 3 && identical(first[1:3], as.raw(c(0xef, 0xbb, 0xbf)))) {
    first <- first[-(1:3)]                                   # UTF-8 BOM
  }
  is_space <- first %in% as.raw(c(0x20, 0x09, 0x0a, 0x0d))
  first <- first[cumsum(!is_space) > 0]                      # drop leading whitespace
  length(first) > 0 && first[1] %in% as.raw(c(0x7b, 0x5b))
}

# Download to a temporary file; returns the path of the file or NULL on failure.
fetch <- function(url, attempts = 3) {
  for (i in seq_len(attempts)) {
    tmp <- tempfile()
    ok <- tryCatch({
      utils::download.file(url, tmp, mode = "wb", quiet = TRUE, method = "libcurl")
      file.exists(tmp) && file.size(tmp) > 0
    }, error = function(e) FALSE, warning = function(w) FALSE)
    if (isTRUE(ok)) return(tmp)
    if (file.exists(tmp)) unlink(tmp)
    if (i < attempts) Sys.sleep(1.5 * i)
  }
  NULL
}

# Text of a downloaded page with every non-ASCII byte replaced by "?", so that the
# string functions below never fail on an unexpected encoding.
page_text <- function(path) {
  b <- readBin(path, "raw", n = file.size(path))
  b[as.integer(b) > 127L | (as.integer(b) < 32L & !(b %in% as.raw(c(9, 10, 13))))] <- as.raw(63)
  rawToChar(b)
}

# The links on a directory page, reduced to the last part of each link
# (folders without the trailing slash). NULL if the page cannot be downloaded.
list_links <- function(url, attempts = 2) {
  tmp <- fetch(url, attempts = attempts)
  if (is.null(tmp)) return(NULL)
  on.exit(unlink(tmp))
  txt <- page_text(tmp)
  hrefs <- regmatches(txt, gregexpr("href=\"[^\"]+\"", txt))[[1]]
  hrefs <- sub("^href=\"", "", sub("\"$", "", hrefs))
  last  <- basename(sub("/+$", "", sub("[?#].*$", "", hrefs)))
  list(links = unique(last[nzchar(last)]), text = txt)
}

# The bulletin folders (HHMMSS) listed on the page of one day, e.g. .../2025/07/01/
list_snapshots <- function(day) {
  url <- paste0(base_url, "/", format(day, "%Y/%m/%d"), "/")
  pg <- list_links(url)
  if (is.null(pg)) return(list(ok = FALSE, snapshots = character(), url = url, text = ""))
  list(ok = TRUE, snapshots = sort(grep("^[0-9]{6}$", pg$links, value = TRUE)),
       url = url, text = pg$text)
}

# The "carte" file inside one bulletin folder (NA if there is none).
find_carte <- function(folder_url) {
  pg <- list_links(folder_url)
  if (is.null(pg)) return(list(name = NA_character_, links = NULL, text = ""))
  hit <- grep("CARTE_EXTERNE.*\\.json$", pg$links, value = TRUE, ignore.case = TRUE)
  list(name = if (length(hit)) hit[1] else NA_character_, links = pg$links, text = pg$text)
}

# ---- Start ------------------------------------------------------------------------
if (!file.exists("app/app.R")) {
  stop("Run this from the project root (open uge-data-science.Rproj first).",
       call. = FALSE)
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
options(timeout = max(120, getOption("timeout")))

# ---- Probe: look at one day before doing anything else --------------------------------
message("Probe: ", format(probe_day), " at ", base_url)
p <- list_snapshots(probe_day)
if (!p$ok || length(p$snapshots) == 0) {
  message("\nThe page ", p$url, "\ndid not give a list of bulletin folders (HHMMSS).")
  if (nzchar(p$text)) {
    message("Start of what came back (please send this to Claude):\n",
            substr(p$text, 1, 800))
  } else {
    message("Nothing could be downloaded from that address (no internet, or the ",
            "address has changed).")
  }
  stop("Archive layout not as expected. Nothing was downloaded.", call. = FALSE)
}
message("  ", length(p$snapshots), " bulletin folder(s) on that day.")
probe <- lapply(p$snapshots, function(sn) find_carte(paste0(p$url, sn, "/")))
has_carte <- vapply(probe, function(x) !is.na(x$name), logical(1))
message("  Folders with a CARTE_EXTERNE .json file: ", sum(has_carte), " of ", length(has_carte))
if (!any(has_carte)) {
  message("\nNo bulletin folder of that day contains a CARTE_EXTERNE .json file.")
  message("What the first folders contain (please send this to Claude):")
  for (k in seq_len(min(3, length(probe)))) {
    message("  ", p$snapshots[k], ": ",
            if (is.null(probe[[k]]$links)) "(page not readable)" else
              paste(utils::head(probe[[k]]$links, 15), collapse = ", "))
  }
  stop("No map file found in the archive folders. Nothing was downloaded.", call. = FALSE)
}
k1 <- which(has_carte)[1]
message("  Example: ", p$snapshots[k1], "/", probe[[k1]]$name)
probe_file <- fetch(paste0(p$url, p$snapshots[k1], "/", probe[[k1]]$name))
if (is.null(probe_file) || !looks_json(probe_file)) {
  stop("The map file is not readable JSON: ",
       paste0(p$url, p$snapshots[k1], "/", probe[[k1]]$name), call. = FALSE)
}
message("  ", file.size(probe_file), " bytes, looks like JSON. Probe OK.\n")
unlink(probe_file)

# ---- Download every day of the period --------------------------------------------------
days <- seq(as.Date(paste0(min(years), "-01-01")),
            as.Date(paste0(max(years), "-12-31")), by = "day")
days <- days[as.integer(format(days, "%Y")) %in% years &
             as.integer(format(days, "%m")) %in% months]
message("Days to fetch: ", length(days), " (", paste(range(days), collapse = " to "), ")")
message("Every bulletin folder is listed first, so this takes a while ",
        "(roughly 10-30 minutes). Files already downloaded are skipped on a re-run.")

log_rows <- list()
for (k in seq_along(days)) {
  d <- days[k]
  ls_d <- list_snapshots(d)
  if (!ls_d$ok || length(ls_d$snapshots) == 0) {
    message("[", format(d), "] no bulletin folders found")
    log_rows[[length(log_rows) + 1]] <- data.frame(
      day = format(d), snapshot = NA_character_, url = ls_d$url,
      status = "NO FOLDER", bytes = NA_real_, stringsAsFactors = FALSE)
    next
  }
  for (s in ls_d$snapshots) {
    dest <- file.path(out_dir, paste0(format(d, "%Y%m%d"), "_", s, ".json"))
    carte <- find_carte(paste0(ls_d$url, s, "/"))
    url <- if (is.na(carte$name)) paste0(ls_d$url, s, "/") else paste0(ls_d$url, s, "/", carte$name)
    if (is.na(carte$name)) {
      status <- "no map file in folder"
    } else if (file.exists(dest) && !overwrite) {
      status <- "skipped (already there)"
    } else {
      tmp <- fetch(url)
      if (!is.null(tmp) && looks_json(tmp)) {
        if (file.exists(dest)) unlink(dest)
        file.copy(tmp, dest)
        status <- "downloaded"
      } else {
        status <- "FAILED"
        message("[", format(d), "] FAILED: ", url)
      }
      if (!is.null(tmp)) unlink(tmp)
      Sys.sleep(0.05)
    }
    log_rows[[length(log_rows) + 1]] <- data.frame(
      day = format(d), snapshot = s, url = url, status = status,
      bytes = if (status != "no map file in folder" && file.exists(dest)) file.size(dest) else NA_real_,
      stringsAsFactors = FALSE)
  }
  if (k %% 10 == 0 || k == length(days)) {
    message("  ", k, " / ", length(days), " days done (", format(d), ")")
  }
}
log <- do.call(rbind, log_rows)
log$logged_at <- format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")
utils::write.csv(log, file.path(out_dir, "_download_log.csv"), row.names = FALSE)

# ---- Summary ----------------------------------------------------------------------------
files <- list.files(out_dir, pattern = "^[0-9]{8}_[0-9]{6}\\.json$")
message("\nFiles in ", out_dir, ": ", length(files), " (",
        round(sum(file.size(file.path(out_dir, files))) / 1e6, 1), " MB)")
print(table(log$status))
per_day <- table(substr(files, 1, 8))
message("Bulletins per day: min ", min(per_day), ", median ", median(per_day),
        ", max ", max(per_day))
message("Days with files: ", length(per_day), " of ", length(days))
message("Log written to ", file.path(out_dir, "_download_log.csv"))

if (any(log$status %in% c("FAILED", "NO FOLDER"))) {
  stop("Some days or files could not be downloaded, see the messages above. ",
       "Run the script again: files already downloaded are skipped.", call. = FALSE)
}
