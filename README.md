# Colorado Springs injury crashes, 2025

GES 4070 / 5070 Geovisualization, Project 1 (UCCS, Fall 2026). Code and data behind the GeoViz poster:
where and when reported injury crashes happened in Colorado Springs in 2025, and how the pattern
looks per 1,000 residents by census tract.

## How to run

1. Install R packages once: `install.packages(c("sf", "dplyr", "ggplot2", "classInt"))`
2. Open `Project1.Rproj` in RStudio (or set the working directory to this folder).
3. To redo the analysis, download the raw crash file first (see "Raw crash data" below), then Source
   `01_analysis.R` (cleaning, spatial join, rates, audit tables in `data/processed/`).
4. Source `02_poster_figures.R` (poster-size figures in `plot/poster_v2/`). This only needs the files
   already in `data/processed/`, so it runs without step 3.

All paths are relative. The raw crash CSV is never modified. The scripts were run end to end in
R 4.3.3 (package versions in `data/processed/R_session_info.txt`).

## What is in `data/`

| Folder | Contents |
| --- | --- |
| `crash/` | Not included (see "Raw crash data"). Put `CSPD_Crash_Data_2025_raw.csv` here to run step 3 |
| `census/` | ACS 2020-2024 5-year B01003 total population, El Paso County tracts |
| `boundaries/` | 2025 Colorado Springs place boundary; detailed 2024 Colorado tracts (Census TIGER/Line) |
| `tl_2023_08041_roads/` | 2023 TIGER/Line roads, El Paso County (used for road lines and labels on the point map) |
| `processed/` | Outputs of `01_analysis.R`: cleaned crashes, audit tables, tract rates, GeoPackage |

## Raw crash data

The raw CSPD file has one row per person involved, including age, race, sex, ethnicity and citation
number, so it is not republished here. To rebuild it, download calendar-2025 records from the CSPD
open data API and save the result as `data/crash/CSPD_Crash_Data_2025_raw.csv`:

`https://policedata.coloradosprings.gov/resource/bjpt-tkzq.csv` with
`$where=accidentdatetime between "2025-01-01T00:00:00" and "2025-12-31T23:59:59"` and `$limit=10000`.

The analysis used the file retrieved September 29, 2026. The portal can be updated later, so counts
may differ slightly if you download it again. The processed tables in `data/processed/` are the
results from that snapshot.

## Sources

- CSPD Crash Data: https://policedata.coloradosprings.gov/Traffic-Crashes/Crash-Data/bjpt-tkzq
  (data explanations: https://policedata.coloradosprings.gov/stories/s/Disclaimers-and-Explanations-of-Crash-Data/9au7-wfgq/)
- 2025 place boundary: https://www2.census.gov/geo/tiger/TIGER2025/PLACE/tl_2025_08_place.zip
- 2024 detailed tracts: https://www2.census.gov/geo/tiger/TIGER2024/TRACT/tl_2024_08_tract.zip
- ACS B01003: https://data.census.gov/table/ACSDT5Y2024.B01003
- 2023 roads: https://www2.census.gov/geo/tiger/TIGER2023/ROADS/tl_2023_08041_roads.zip

## Key counts (from `data/processed/cleaning_audit.csv` and `rate_eligibility_audit.csv`)

- 8,329 source rows are 8,324 distinct crashes.
- 1,276 injury crashes in the source; 210 have no coordinates and 28 fall outside the city boundary,
  leaving 1,038 mapped injury crashes.
- 135 census tracts touch the city: 85 are fully inside (population rate calculated), 50 are partial
  (no rate). The rate map covers 761 mapped injury crashes; 277 fall in the excluded partial tracts.

## Limits

- Counts describe reported crashes, not individual driving risk. Residential population is not
  traffic exposure.
- Recorded hours are used as stored; the source time zone is not verified.
- Crashes without coordinates are excluded from maps and from the time charts.
- Tract rates use only tracts fully inside the city; partial tracts are not apportioned by area.
  ACS values are estimates with margins of error (kept in `data/processed/`).
- Boundary vintages differ (2024 tracts, January 1, 2025 city limits).
