# Injury crash clusters and emergency response coverage, Colorado Springs, 2025

GES 4080 Spatial Analysis and Modeling, Final Project (UCCS, Fall 2026). ArcGIS Pro project behind the
final poster: where 2025 injury crashes form stable clusters in Colorado Springs, and how well fire
stations and adult hospital emergency departments cover them by drive time.

## How to rerun (ArcGIS Pro)

1. Open `GES4080_FinalProject.aprx`. Everything is in `GES4080_FinalProject.gdb`.
2. **Clusters:** Density-based Clustering (HDBSCAN) on the 1,038 injury crashes at minimum cluster sizes 10, 15 and 25. Compare with Standard Distance (compactness) and Near on the circles (separation). Min 15 is used.
3. **Network:** `tl_2023_08041_roads` filtered to drivable classes (S1100, S1200, S1400, S1630, S1640), projected to NAD 1983 UTM 13N into the `NetworkFD` feature dataset (`Roads_drive`). `SpeedMph` is assumed by class and `DriveMin = Shape_Length / (SpeedMph * 26.8224)`. `Roads_ND` is built with cost `DriveTime` (minutes) and connectivity **Any Vertex** (End Point leaves cross streets unconnected, because TIGER features run through intersections).
4. **Service areas:** Service Area layer on `Roads_ND`, Driving Time, away from facilities, cutoffs 4, 6, 8 minutes, Dissolve, Disks. Run once for the 25 fire stations and once for the 4 adult EDs. Saved as `FireSA_4_6_8` and `HospitalSA_4_6_8`.
5. **Overlay:** the 523 clustered crashes (Cluster ID not -1) were joined to each surface set (Spatial Join, one to many, Within) and counted by cutoff with Summary Statistics.
6. **Closest facility:** Closest Facility layer on `Roads_ND` with the 14 min 15 cluster centers (`Centers_min15`) as incidents, run once for the 25 fire stations and once for the 4 adult EDs (Travel From facility, cost `DriveTime`). Exported to `results/`.
7. **Sensitivity:** service area surfaces re-run at 2, 3, 4, 5, 6, 7, 8, 9, 10 and 12 minutes (Disks), and the 523 clustered crashes counted inside each (same Spatial Join and Summary Statistics) to get a coverage curve for fire stations and adult EDs.
8. **Intersections:** crossings of differently named TIGER roads were extracted (Intersect, Multipart To Singlepart, Delete Identical: 28,858 unique points) and the distance from every injury crash to the nearest one measured with Near (geodesic), then summarized by cluster.
9. **Poster figures:** map layouts exported from ArcGIS Pro at 300 dpi (`fig_clusters.png`, `fig_fire_sa.png`, `fig_ed_sa.png`). Charts (`fig_coverage_curve.png`, `fig_cluster_drive_times.png`) are drawn from the `results/` CSVs by `scripts/make_charts.py`.

## What is in the folder

| Item | Contents |
| --- | --- |
| `data/` | Inputs: cleaned crash GeoPackage (`project1_clean.gpkg`), TIGER roads, station and hospital tables |
| `GES4080_FinalProject.gdb` | Clusters, circles, joined crash layers, `NetworkFD` (roads and network), service area surfaces, result tables |
| `results/` | CSV exports of the result tables (see below) |
| `maps/` | Poster figures (300 dpi PNG): cluster map, fire and emergency department service-area maps, coverage curve, per-cluster drive times |
| `scripts/` | `make_charts.py`, which redraws the two charts from `results/` |
| `poster/` | Poster file |

## Sources

- CSPD Crash Data: https://policedata.coloradosprings.gov/Traffic-Crashes/Crash-Data/bjpt-tkzq (cleaned in GES 4070 Project 1; the raw person-level file is not included here)
- 2023 roads: https://www2.census.gov/geo/tiger/TIGER2023/ROADS/tl_2023_08041_roads.zip
- 2025 place boundary: https://www2.census.gov/geo/tiger/TIGER2025/PLACE/tl_2025_08_place.zip
- Fire stations: [add source]
- Hospital emergency departments: [add source]

## Key results

- 1,038 mapped injury crashes. HDBSCAN: min 10 gives 24 clusters (43.5% noise), min 15 gives 14 (49.6%), min 25 gives 7 (57.8%). Separation to compactness ratio is 1.79, 2.32 and 2.01. Min 15 is used: 523 clustered crashes, largest cluster 155 crashes.
- Service area surfaces (km2), fire stations: 253.6 at 4 min, 385.8 at 6, 472.5 at 8. Adult EDs: 47.9, 103.9, 170.9.
- Clustered crashes inside the surfaces, of 523 (641 people injured):

| Cutoff | Fire stations | Adult EDs |
| --- | --- | --- |
| 4 min | 478 (91.4%), 583 injured | 131 (25.0%), 148 injured |
| 6 min | 523 (100%), 641 injured | 218 (41.7%), 255 injured |
| 8 min | 523 (100%), 641 injured | 372 (71.1%), 458 injured |

- Closest facility from the 14 cluster centers: fire stations average 2.4 min (range 0.2 to 4.1, only cluster 8 is over 4 min). Adult EDs average 6.6 min (range 1.2 to 10.9), with 11 of 14 centers more than 4 min away and 5 more than 8 min away.
- Coverage curve (`results/fire_curve_counts.csv`, `ed_curve_counts.csv`): fire stations reach 49% of the 523 crashes within 2 min, 91% within 4 and 99.6% within 5. Adult EDs reach 8% within 2 min, 42% within 6, 71% within 8, 90% within 10 and 100% within 12.
- Intersections: clustered crashes average 10.1 m from the nearest road intersection versus 18.1 m for noise crashes (Welch p about 0.0006, skewed data, so rough). Medians are 7.0 m for noise and 2.7 to 9.7 m across clusters. The association is weak, and crash points appear to be placed at or near intersections in the source data, so intersections alone do not explain the clusters.
- Sensitivity to speeds scaled 20% down and up (interpolated from the curve): fire at 4 min covers about 76% to 98% (base 91%); fire at 6 min about 98% to 100%; ED at 6 min about 31% to 60% (base 42%); ED at 8 min about 48% to 88% (base 71%). Fire coverage is robust to the assumed speeds, ED coverage is not, and fire stays ahead of the EDs at every cutoff and speed.

## Limits

- Drive times use assumed speeds by road class (primary 55, secondary 40, ramp 35, service drive 20, local 25 mph), with no traffic and no dispatch or turnout time. Sensitivity covers uniform speed changes only (20% up and down); uneven changes by road class are not tested.
- TIGER has no one-way streets or turn restrictions, so every road is two-way.
- Times run from the facility to the crash point.
- Noise crashes (49.6% at min 15) are outside the clusters and are not counted in the overlay.
- Children's Hospital Colorado (pediatric-only ED) is kept on the map but excluded from the adult analysis.
- Counts describe reported crashes, not individual driving risk.
