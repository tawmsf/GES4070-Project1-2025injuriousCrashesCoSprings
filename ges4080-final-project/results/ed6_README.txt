Nov 30, 2026 - emergency department rerun with 6 adult EDs (was 4)

Why: CDPHE Health Facilities lists two more Colorado Springs hospitals with 24/7 EDs open before 2025:
UCHealth Grandview (ED open since 2017) and St. Francis Hospital - Interquest (ED opened July 12, 2023).
Added as Hospitals rows 6 and 7 (coordinates placed at the ED entrances with Google Maps; data\new_hospitals.csv).
Children's Hospital Colorado (pediatric-only) stays excluded. Fire stations unchanged (25).

New files in results\:
  ed6_curve_counts.csv       clustered crashes (of 523) within 2-12 min of the 6 EDs
  ed6_closest_facility.csv   closest-facility drive time from the 14 cluster centers to the 6 EDs
Old 4-hospital files (ed_curve_counts.csv, ed_closest_facility.csv) kept for comparison.
Geodatabase: HospSA6_curve (2-12 min), HospSA6_4_6_8, Crash_HospCurve6, Count_HospCurve6.

Coverage of the 523 clustered crashes (4 EDs -> 6 EDs):
  4 min  131 (25.0%) -> 183 (35.0%)
  6 min  218 (41.7%) -> 268 (51.2%)
  8 min  372 (71.1%) -> 415 (79.3%)
 10 min  471 (90.1%) -> 479 (91.6%)

Cluster-center drive time to nearest ED: mean 6.6 -> 5.5 min (fire stations 2.4).
Changed clusters: 1 (9.0 -> 1.5, Interquest), 3 (10.0 -> 4.8, Grandview), 7 (5.0 -> 2.9, Grandview).
More than 4 min: 11 -> 9 of 14. More than 8 min: 5 -> 3 of 14 (clusters 4, 8, 9).
Speed sensitivity (+/-20%, interpolated): ED @4 min 26-42%, @6 min 42-69%, @8 min 57-90%.

Still to do: re-plot charts 4 and 5 with the ed6 files; ED map in Layout_ServiceAreas;
fire map with station points; cluster ID labels and street names on all three maps;
update poster text (6 EDs, new numbers, Station 24 opened Sept 2025 note, Children's exclusion);
sources: fire stations = CSFD station list, coordinates by author; hospitals = CDPHE Health Facilities (identified), coordinates by author.
