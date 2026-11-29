# Data sources

Raw files are downloaded by the scripts in `pipeline/<part>/` into `data-raw/`, which is not committed. The sources record where every dataset comes from, so that each number in the dashboard and the report can be traced back to its source. This file covers the shared data of part D; parts A, B and C each keep their own file (`docs/sources_transit.md`, `docs/sources_road.md`, `docs/sources_supply.md`), so that nobody edits the same file.

## Shared data (part D)

Downloaded with `pipeline/shared/01_download.R` on **2026-11-28** (Europe/Paris). The script also writes `data-raw/shared/_download_log.csv` with the same URLs, sizes and checksums.

### 1. Daily weather, Paris

| | |
|---|---|
| Producer | Météo-France |
| Dataset | [Données climatologiques de base - quotidiennes](https://www.data.gouv.fr/datasets/donnees-climatologiques-de-base-quotidiennes/) |
| Licence | Licence Ouverte v2.0 |
| Scope | Département 75 (Paris), parameter group RR-T-Vent (precipitation, temperature, wind) |

| File | URL | Size (bytes) | MD5 | Covers |
|---|---|---|---|---|
| `Q_75_previous-1950-2024_RR-T-Vent.csv.gz` | https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/QUOT/Q_75_previous-1950-2024_RR-T-Vent.csv.gz | 4023506 | `ab8bda3ae8090a6b31af329c734b8142` | 1950-01-01 to 2024-12-31 (we use 2024) |
| `Q_75_latest-2025-2026_RR-T-Vent.csv.gz` | https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/QUOT/Q_75_latest-2025-2026_RR-T-Vent.csv.gz | 125399 | `285210bd69195443657df9f9417553cf` | 2025-01-01 to 2026-11-26 (we use 2025) |
| `Q_descriptif_champs_RR-T-Vent.csv` | https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/QUOT/Q_descriptif_champs_RR-T-Vent.csv | 3563 | `997ceed827ddf5164094e02b87a632c5` | Description of every column |

Notes (checked in the downloaded files):
- Semicolon-separated, 60 columns. The date is `AAAAMMJJ` (yyyymmdd). Every measure has a quality-flag column starting with `Q`; the meaning of each column is in `Q_descriptif_champs_RR-T-Vent.csv`.
- There is one row per station and day. 2024 has 2196 rows (6 stations x 366 days). In 2025-2026 six stations have data: LUXEMBOURG, TOUR EIFFEL, LARIBOISIERE, PARIS-MONTSOURIS, PARIS-MONTSOURIS-DOUBLE and LONGCHAMP. PARIS-MONTSOURIS has the longest record of all Paris stations (27394 rows).
- The `latest` file is refreshed daily and is renamed at the turn of the year (e.g. `latest-2026-2027`), so these URLs only match the situation in November 2026. The checksums above identify the exact versions we used.
- Open decision: which station(s) define the Paris temperature, and the heatwave definition itself.

### 2. Public holidays

| | |
|---|---|
| Producer | Gouvernement français (etalab) |
| Dataset | [Jours fériés en France](https://www.data.gouv.fr/datasets/jours-feries-en-france/) |
| Licence | Licence Ouverte v2.0 |
| File | `jours_feries_metropole.csv` |
| URL | https://etalab.github.io/jours-feries-france-data/csv/jours_feries_metropole.csv |
| Size / MD5 | 11159 bytes, `7e0a1750c82dd99a28536d9c731df5c2` |

Notes:
- Comma-separated, columns `date`, `annee`, `zone`, `nom_jour_ferie`. 286 rows covering 2006 to 2031, metropolitan France only (no Alsace-Moselle specifics).

### 3. School calendar

| | |
|---|---|
| Producer | Ministère de l'Éducation nationale |
| Dataset | [Le calendrier scolaire](https://www.data.gouv.fr/datasets/le-calendrier-scolaire/) |
| Licence | Licence Ouverte v2.0 |
| File | `fr-en-calendrier-scolaire.csv` |
| URL | https://data.education.gouv.fr/api/explore/v2.1/catalog/datasets/fr-en-calendrier-scolaire/exports/csv?use_labels=true |
| Size / MD5 | 274107 bytes, `aa1d753a12dd13d0563b366a4e87f148` |

Notes:
- Semicolon-separated, UTF-8 with a BOM, 2587 rows, all zones and overseas territories, school years up to 2028-2029. Columns: `Description`, `Population`, `Date de début`, `Date de fin`, `Académies`, `Zones`, `annee_scolaire`.
- There is one row per académie. Zone C appears as five académies (Créteil, Montpellier, Paris, Toulouse, Versailles). For Île-de-France keep Paris, Créteil and Versailles, and drop duplicates.
- **Dates are UTC timestamps** such as `2025-07-04T22:00:00+00:00`, which is midnight in Paris. Convert to `Europe/Paris` before taking the date: cutting the first 10 characters gives one day too early. The end date is the day classes resume (per the producer's note, classes resume on the morning of the indicated day), so a holiday day satisfies start <= day < end.
- `Population` is `-` for most rows and `Élèves` for the summer holidays (teacher dates can differ).
- The file also has "Pont de l'Ascension" rows. The 2024 one is in May, the 2025 one runs from 29 May to 1 June (a Sunday, so no weekday of the study period is affected), so `is_bridge_day` in `days.csv` is derived from the public holidays instead (Friday after a Thursday holiday, Monday before a Tuesday holiday). `school_holiday` uses the rows whose description starts with "Vacances", `Population` other than `Enseignants`, for Paris, Créteil and Versailles.

## Heat alerts (part D)

### 4. Météo-France heat alerts ("Vigilance canicule")

Downloaded with `pipeline/shared/05_download_vigilance.R` on **2026-11-28** (Europe/Paris). The script writes `data-raw/shared/vigilance/_download_log.csv` with the URL and size of every file.

| | |
|---|---|
| Producer | Météo-France |
| Dataset | [Vigilance météorologique archivée](https://www.data.gouv.fr/datasets/vigilance-meteorologique-archivee) |
| Licence | Licence Ouverte v2.0 (as stated on the dataset page) |
| Files | `CDP_CARTE_EXTERNE.json` ("map" product), one per bulletin |
| URL pattern | `https://files.data.gouv.fr/meteofrance/data/vigilance/metropole/AAAA/MM/JJ/HHMMSS/CDP_CARTE_EXTERNE.json` (`HHMMSS` = time of the bulletin, UTC) |
| What we kept | 820 files, 165.7 MB, every bulletin of the UTC days 1 June to 30 September of 2024 and 2025 (244 days, 2 to 9 bulletins per day; the bulletins of the evening of 31 May are not included, which is why 1 June of each year has only 18 hours of alert information). Saved as `data-raw/shared/vigilance/YYYYMMDD_HHMMSS.json` |
| Format description | Météo-France, "Descriptif technique des informations Vigilance METROPOLE" (https://donneespubliques.meteofrance.fr/client/document/descriptiftechnique_vigilancemetropole_donneespubliques_v4_20230911_307.pdf) |
| Archive coverage | From 2022-11-28 (older bulletins: http://vigilance-public.meteo.fr/) |

Notes (checked in the downloaded files):
- Each file is one bulletin: `product$periods` has a period `J` (from the bulletin to the end of that day) and `J1` (the next day). Inside, `timelaps$domain_ids` has one entry per département (Paris is `"75"`; ids like `"7510"` are coastal strips), and each entry has `phenomenon_items`. Heat wave ("canicule") is `phenomenon_id` `"6"`; its `timelaps_items` give `begin_time`, `end_time` (UTC) and `color_id`: 1 green, 2 yellow, 3 orange, 4 red.
- Of the 1356 bulletin folders of the period, 820 contain a `CDP_CARTE_EXTERNE.json`; the other 536 are skipped by the script (they do not contain a map file; we did not look at what they hold instead).
- There is no canicule entry after about 16 September (the heat surveillance runs from 1 June to 15 September), so 17-30 September 2024 and 2025 have no alert information. `days.csv` sets those days to `green`.
- A day's alert level is rebuilt in `pipeline/shared/06_inspect_vigilance.R`: for every hour the colour given by the latest bulletin covering it, and the highest colour of the 24 hours of the day (Paris time).
- Alert periods in Île-de-France found in the Santé publique France bulletins, used to check the result: orange 2024-08-12 to 13; yellow 2025-06-28, orange 2025-06-29 to 07-02 (red from noon on 07-01 until 06:00 on 07-02); yellow 2025-08-11, orange 2025-08-12 to 15.

### 5. Paris 2024 Games: dates used to exclude days from the baseline

Consulted on **2026-11-29**. These pages are web documents, not downloaded datasets; they are used for the dates in `app/data/shared/events.csv`.

| Date | What | Source |
|---|---|---|
| 26 Jul to 11 Aug 2024 and 28 Aug to 8 Sep 2024 | Olympic and Paralympic Games | Service-public.fr, "JO 2024: plan ahead!" (https://www.service-public.gouv.fr/particuliers/actualites/A17119?lang=en) |
| 15 Jul 2024 | The Olympic lanes (185 km in Île-de-France) are activated. Some are not deactivated between the Olympic and Paralympic Games (the government page refers to a calendar that we could not open, since the site blocks automated access) | https://anticiperlesjeux.gouv.fr/etapes-cles/voies-olympiques-paralympiques-routes |
| 18 Jul to 26 Jul 2024 (13:00) | Security perimeters along the Seine for the opening ceremony; some metro and RER stations closed 18-25 July | https://anticiperlesjeux.gouv.fr/en/je-minforme/voies-olympiques-perimetres-securite-routes ; Paris Info, "How to get around Paris, 18 to 26 July" (https://events.parisinfo.com/adherents/comment_circuler_dans_paris_en.pdf) |
| 18 Jul 2024 | Opening of the Athletes' Village | Ministère de la Transition écologique, press release on the mobility committee (https://www.ecologie.gouv.fr/presse/reunion-travail-mobilites-jeux-olympiques-paralympiques-paris-2024) |
| 20 Jul to 8 Sep 2024 | Île-de-France Mobilités transport plan with 15% more service, with changed fares | https://www.iledefrance-mobilites.fr/actualites/tarification-jo-paris-2024 |
| from 11 Aug 2024 | Set-up of the Paralympic opening ceremony (28 Aug) around the Champs-Élysées and the Place de la Concorde, with traffic and parking restrictions | Ville de Paris (https://www.paris.fr/pages/ceremonie-d-ouverture-des-jeux-olympiques-perimetres-de-securite-et-circulation-26954) |
| 17 Jun to 17 Jul 2024 | Installation work on the Seine quays, with partial closures, before the security perimeters (local, not used for the dates) | Paris Info, "Security perimeters and installation" (https://events.parisinfo.com/adherents/circulation_ceremonie_d'ouverture_en.pdf) |
