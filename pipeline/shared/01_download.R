# 01_download.R -- download the raw shared data (part D)
#
# Run from the project root (open uge-data-science.Rproj, then in the console):
#   source("pipeline/shared/01_download.R")
#
# Downloads into data-raw/shared/ (git-ignored). Nothing is processed here.
# Base R only, so no extra packages are needed.
#
# What it downloads (all under the Licence Ouverte v2.0, see docs/SOURCES.md):
#   1. Daily weather, Paris (departement 75), Meteo-France, data.gouv.fr
#        - 1950-2024 file  -> contains 2024
#        - 2025-2026 file  -> contains 2025 (and 2026 so far)
#        - field descriptions (what each column means)
#   2. Public holidays, metropolitan France (data.gouv.fr, etalab)
#   3. School calendar, all zones (data.gouv.fr, Ministere de l'Education
#      nationale). Paris, Creteil and Versailles are in zone C.
#
# NOTE: Meteo-France publishes the weather as "previous" and "latest" files.
# They are renamed when the year changes (the file names below are the ones
# valid in November 2026) and the "latest" file is refreshed every day. The
# download date of each file is written to data-raw/shared/_download_log.csv.

# ---- Settings ----------------------------------------------------------------
out_dir   <- file.path("data-raw", "shared")
overwrite <- FALSE   # TRUE = download again even if the file already exists

# Also fetch the "autres parametres" weather files (humidity, sunshine,
# radiation, ...)? Not needed for now, so off.
include_other_weather_params <- FALSE

# ---- What to download ----------------------------------------------------------
meteo_base <- "https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/QUOT/"

sources <- data.frame(
  id = c("weather_75_1950_2024", "weather_75_2025_2026", "weather_fields",
         "public_holidays", "school_calendar"),
  file = c("Q_75_previous-1950-2024_RR-T-Vent.csv.gz",
           "Q_75_latest-2025-2026_RR-T-Vent.csv.gz",
           "Q_descriptif_champs_RR-T-Vent.csv",
           "jours_feries_metropole.csv",
           "fr-en-calendrier-scolaire.csv"),
  url = c(paste0(meteo_base, "Q_75_previous-1950-2024_RR-T-Vent.csv.gz"),
          paste0(meteo_base, "Q_75_latest-2025-2026_RR-T-Vent.csv.gz"),
          paste0(meteo_base, "Q_descriptif_champs_RR-T-Vent.csv"),
          "https://etalab.github.io/jours-feries-france-data/csv/jours_feries_metropole.csv",
          "https://data.education.gouv.fr/api/explore/v2.1/catalog/datasets/fr-en-calendrier-scolaire/exports/csv?use_labels=true"),
  stringsAsFactors = FALSE
)

if (include_other_weather_params) {
  sources <- rbind(sources, data.frame(
    id = c("weather_75_1950_2024_other", "weather_75_2025_2026_other",
           "weather_fields_other"),
    file = c("Q_75_previous-1950-2024_autres-parametres.csv.gz",
             "Q_75_latest-2025-2026_autres-parametres.csv.gz",
             "Q_descriptif_champs_autres-parametres.csv"),
    url = paste0(meteo_base, c("Q_75_previous-1950-2024_autres-parametres.csv.gz",
                               "Q_75_latest-2025-2026_autres-parametres.csv.gz",
                               "Q_descriptif_champs_autres-parametres.csv")),
    stringsAsFactors = FALSE
  ))
}

# ---- Helpers -------------------------------------------------------------------
# Cheap sanity check: an error page saved as a data file is the classic failure.
#   gz = TRUE  -> the file must start with the gzip magic bytes
#   gz = FALSE -> the file must not look like an HTML/XML page
# Works on raw bytes only (no string functions), so it does not depend on the
# locale or on a multibyte character (e.g. "e" with an accent) being cut.
looks_ok <- function(path, gz = FALSE) {
  size <- file.size(path)
  if (is.na(size) || size == 0) return(FALSE)
  first <- readBin(path, "raw", n = 200)
  if (gz) {
    return(length(first) >= 2 && identical(first[1:2], as.raw(c(0x1f, 0x8b))))
  }
  if (length(first) >= 3 && identical(first[1:3], as.raw(c(0xef, 0xbb, 0xbf)))) {
    first <- first[-(1:3)]                                  # UTF-8 BOM
  }
  is_space <- first %in% as.raw(c(0x20, 0x09, 0x0a, 0x0d))
  first <- first[cumsum(!is_space) > 0]                     # drop leading whitespace
  b <- as.integer(first)
  upper <- b >= 65L & b <= 90L
  b[upper] <- b[upper] + 32L                                # ASCII lower-case
  low <- as.raw(b)
  starts_with <- function(pattern) {
    p <- charToRaw(pattern)
    length(low) >= length(p) && identical(low[seq_along(p)], p)
  }
  !(starts_with("<!doctype") || starts_with("<html") || starts_with("<?xml"))
}

# Download to a temporary file first, so a failed download never leaves a
# half-written file under the final name. Up to 3 attempts.
download_one <- function(url, dest, attempts = 3) {
  tmp <- paste0(dest, ".part")
  on.exit(if (file.exists(tmp)) unlink(tmp), add = TRUE)
  for (i in seq_len(attempts)) {
    ok <- tryCatch({
      utils::download.file(url, tmp, mode = "wb", quiet = TRUE, method = "libcurl")
      looks_ok(tmp, gz = grepl("\\.gz$", dest))
    }, error = function(e) {
      message("    attempt ", i, " failed: ", conditionMessage(e))
      FALSE
    }, warning = function(w) {
      message("    attempt ", i, " warning: ", conditionMessage(w))
      FALSE
    })
    if (isTRUE(ok)) {
      if (file.exists(dest)) unlink(dest)
      return(file.rename(tmp, dest))
    }
    if (file.exists(tmp)) unlink(tmp)
    if (i < attempts) Sys.sleep(2 * i)
  }
  FALSE
}

# ---- Run -----------------------------------------------------------------------
if (!file.exists("app/app.R")) {
  stop("Run this from the project root (open uge-data-science.Rproj first).",
       call. = FALSE)
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
options(timeout = max(600, getOption("timeout")))  # the weather file is ~4 MB

results <- lapply(seq_len(nrow(sources)), function(i) {
  s <- sources[i, ]
  dest <- file.path(out_dir, s$file)
  if (file.exists(dest) && !overwrite) {
    message("[skip] ", s$file, " already exists (set overwrite <- TRUE to refresh)")
    status <- "skipped (already there)"
  } else {
    message("[get ] ", s$file)
    status <- if (download_one(s$url, dest)) "downloaded" else "FAILED"
    if (status == "FAILED") message("       FAILED: ", s$url)
  }
  data.frame(
    id = s$id, file = s$file, url = s$url, status = status,
    bytes = if (status != "FAILED" && file.exists(dest)) file.size(dest) else NA_real_,
    md5 = if (status != "FAILED" && file.exists(dest)) unname(tools::md5sum(dest)) else NA_character_,
    downloaded_at = if (status == "downloaded") format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z") else NA_character_,
    stringsAsFactors = FALSE
  )
})
results <- do.call(rbind, results)

# Keep the download date of files that were skipped this time: merge with the
# previous log (new rows win).
log_path <- file.path(out_dir, "_download_log.csv")
if (file.exists(log_path)) {
  old <- utils::read.csv(log_path, stringsAsFactors = FALSE)
  keep <- old[!(old$id %in% results$id), , drop = FALSE]
  skipped <- results$status == "skipped (already there)"
  prev <- old[match(results$id[skipped], old$id), "downloaded_at"]
  results$downloaded_at[skipped] <- prev
  results <- rbind(keep[, names(results)], results)
}
utils::write.csv(results, log_path, row.names = FALSE)

message("\nFiles in ", out_dir, ":")
print(results[, c("file", "status", "bytes")], row.names = FALSE)
message("\nLog written to ", log_path)

if (any(results$status == "FAILED")) {
  stop("Some downloads failed, see messages above. Run the script again.",
       call. = FALSE)
}
