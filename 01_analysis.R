# GES 4070 Project 1 | 01 analysis (cleaning, tract join, population rates)
# Colorado Springs injury crashes in 2025
# Run with Source (not one line at a time), with the repo folder as the working directory
# (open Project1.Rproj in RStudio, or setwd() to this folder). Run this BEFORE 02_poster_figures.R.
# This uses the sf, dplyr, and ggplot2 methods from Labs 4 and 5.

# Install these once if needed, then leave this line commented out:
# install.packages(c("sf", "dplyr", "ggplot2", "classInt"))
packages <- c("sf", "dplyr", "ggplot2", "classInt")
missing_packages <- packages[!vapply(packages, requireNamespace,
                                    logical(1), quietly = TRUE)]
if (length(missing_packages)) {
  stop("Install these packages first: ", paste(missing_packages, collapse = ", "))
}
library(sf)
library(dplyr)
library(ggplot2)

# 1. Paths and output folders
raw_file <- "data/crash/CSPD_Crash_Data_2025_raw.csv"
place_file <- "data/boundaries/colorado_places_2025/tl_2025_08_place.shp"
tract_file <- "data/boundaries/colorado_tracts_2024_detailed/tl_2024_08_tract.shp"
pop_file <- "data/census/ACS_2024_5yr_B01003_ElPaso_tracts.csv"
if (!all(file.exists(c(raw_file, place_file, tract_file, pop_file)))) {
  stop("Open the Project1 RStudio project first. Its data folder must contain the source files.")
}
dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
dir.create("plot", showWarnings = FALSE)
write_table <- function(x, filename) {
  write.csv(x, file.path("data/processed", filename), row.names = FALSE, na = "")
}

# 2. Keep the raw CSV intact; make one row per crash for analysis.
raw <- read.csv(raw_file, colClasses = "character", check.names = FALSE)
raw$source_row <- seq_len(nrow(raw))
duplicates <- raw %>% group_by(accidentnumber) %>% filter(n() > 1) %>% ungroup()
write_table(duplicates, "duplicate_source_rows.csv")

# Repeated IDs differ only in citation information in this download.
# Keep the crash attributes we actually need and verify that they agree.
event_columns <- c("accidentnumber", "accidentdatetime", "involved_injury_",
                   "numberofinjured", "involved_death_", "numberofkilled",
                   "motorcycle_involved", "bicycle_involved", "pedestrian_involved",
                   "streetaddress", "city", "location_point")
events <- raw %>% select(all_of(event_columns)) %>% distinct()
if (anyDuplicated(events$accidentnumber)) {
  stop("A repeated crash ID has conflicting crash attributes. Inspect the duplicate audit.")
}
stopifnot(all(nzchar(events$accidentnumber)))

# Parse the recorded clock fields without applying a timezone conversion.
# The source is a floating timestamp; recorded hour is not verified timezone data.
events$crash_date <- as.Date(substr(events$accidentdatetime, 1, 10))
events$recorded_hour <- as.integer(substr(events$accidentdatetime, 12, 13))
events$weekday_number <- as.integer(format(events$crash_date, "%u"))
events$weekday <- factor(events$weekday_number, levels = 1:7,
                        labels = c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"))
events$injury <- events$involved_injury_ == "Yes"
events$numberofinjured <- as.integer(events$numberofinjured)
events$numberofkilled <- as.integer(events$numberofkilled)
stopifnot(!anyNA(events$crash_date), !anyNA(events$recorded_hour),
          all(events$recorded_hour %in% 0:23),
          all(format(events$crash_date, "%Y") == "2025"),
          all(events$involved_injury_ %in% c("Yes", "No")))

# Missing geometry is not a zero crash count. Keep an exclusion record.
has_point <- !is.na(events$location_point) & nzchar(trimws(events$location_point))
write_table(events[!has_point, ], "crashes_without_coordinates.csv")

# 3. Read and repair polygons; transform all layers to the same projected CRS.
# NAD83 / UTM zone 13N (EPSG:26913) uses meters in Colorado Springs.
co_place <- st_read(place_file, quiet = TRUE)
city <- co_place %>% filter(NAME == "Colorado Springs") %>%
  st_make_valid() %>% st_transform(26913)
stopifnot(nrow(city) == 1)
co_tract <- st_read(tract_file, quiet = TRUE)
tracts <- co_tract %>% filter(substr(GEOID, 1, 5) == "08041") %>%
  select(GEOID, NAME, ALAND) %>% st_make_valid() %>% st_transform(26913)

# CSPD exports POINT (longitude latitude) text rather than two coordinate columns.
points <- st_as_sf(events[has_point, ], wkt = "location_point", crs = 4326)
xy <- st_coordinates(points)
stopifnot(all(is.finite(xy)), all(abs(xy[, 1]) <= 180), all(abs(xy[, 2]) <= 90))
points <- st_transform(points, st_crs(city))

# Keep points intersecting the study-area polygon, including its boundary.
inside <- lengths(st_intersects(points, city)) > 0
outside <- points[!inside, ]
write_table(st_drop_geometry(outside), "geolocated_crashes_outside_boundary.csv")
mapped <- points[inside, ]

# 4. Spatial join: assign each point to its census tract (Lab 5).
joined <- st_join(mapped, tracts, left = TRUE, join = st_intersects)
multiple <- joined %>% group_by(accidentnumber) %>% filter(n() > 1) %>% ungroup()
write_table(st_drop_geometry(multiple), "multiple_tract_matches.csv")
# Exact boundary points can intersect two tracts. Choose the lowest GEOID once.
joined <- joined %>% arrange(accidentnumber, GEOID) %>%
  distinct(accidentnumber, .keep_all = TRUE)
stopifnot(nrow(joined) == nrow(mapped))
injury_points <- joined %>% filter(injury)

# 5. Aggregate counts by tract; a zero means no mapped crash in that tract.
counts <- joined %>% st_drop_geometry() %>% filter(!is.na(GEOID)) %>%
  group_by(GEOID) %>%
  summarise(total_crashes = n(), injury_crashes = sum(injury), .groups = "drop")
tracts <- left_join(tracts, counts, by = "GEOID")
tracts$total_crashes[is.na(tracts$total_crashes)] <- 0L
tracts$injury_crashes[is.na(tracts$injury_crashes)] <- 0L
stopifnot(sum(tracts$injury_crashes) == sum(injury_points$injury & !is.na(injury_points$GEOID)))

# Join ACS table attributes by ID, as in Lab 4. Retain margins of error.
population <- read.csv(pop_file, colClasses = "character")
population$GEOID <- sub("^1400000US", "", population$GEO_ID)
population$population <- as.numeric(population$B01003_E001)
population$population_moe <- as.numeric(population$B01003_M001)
stopifnot(!anyDuplicated(population$GEOID), all(tracts$GEOID %in% population$GEOID))
tracts <- left_join(tracts, population[c("GEOID", "population", "population_moe")], by = "GEOID")
tracts$full_tract_km2 <- as.numeric(tracts$ALAND) / 1e6
tracts$population_per_km2 <- tracts$population / tracts$full_tract_km2
# Calculate density on FULL tracts first; clipping does not apportion population.
# 5b. Evaluate FULL tracts before clipping. Area shares describe geometry only;
# they are NOT population weights. Do not multiply ACS population by area share.
city_geometry <- st_union(st_geometry(city))
tracts$full_geometry_m2 <- as.numeric(st_area(tracts))
clipped <- suppressWarnings(st_intersection(tracts["GEOID"], city_geometry))
inside_areas <- clipped %>% mutate(inside_city_m2 = as.numeric(st_area(.))) %>%
  st_drop_geometry() %>% group_by(GEOID) %>%
  summarise(inside_city_m2 = sum(inside_city_m2), .groups = "drop")
tracts <- left_join(tracts, inside_areas, by = "GEOID")
tracts$inside_city_m2[is.na(tracts$inside_city_m2)] <- 0
tracts$share_inside_city <- pmin(1, pmax(0, tracts$inside_city_m2 / tracts$full_geometry_m2))
tracts$outside_city_m2 <- pmax(0, tracts$full_geometry_m2 - tracts$inside_city_m2)
# Strict containment includes boundary contact but does not accept partial tracts.
tracts$fully_inside_city <- lengths(st_covered_by(tracts, city_geometry)) > 0
tracts$intersects_city_area <- tracts$inside_city_m2 > 0
tracts$edge_tract <- tracts$intersects_city_area & !tracts$fully_inside_city

# Sensitivity check, NOT an automatic eligibility override. A candidate is almost
# entirely inside and is covered by a city polygon expanded 30 meters. This may
# reflect a boundary sliver, a real enclave, or a change between 2024 and 2025.
tracts$covered_with_30m_buffer <- lengths(st_covered_by(tracts, st_buffer(city_geometry, 30))) > 0
tracts$possible_sliver_review <- tracts$edge_tract & tracts$share_inside_city >= 0.999 &
  tracts$covered_with_30m_buffer
tracts$valid_population <- is.finite(tracts$population) & tracts$population > 0
tracts$rate_eligible <- tracts$fully_inside_city & tracts$valid_population
tracts$injury_crashes_per_1000 <- NA_real_
tracts$injury_crashes_per_1000[tracts$rate_eligible] <-
  1000 * tracts$injury_crashes[tracts$rate_eligible] / tracts$population[tracts$rate_eligible]
tracts$rate_status <- case_when(
  !tracts$intersects_city_area ~ "Outside city",
  tracts$edge_tract ~ "Partial tract: not calculated",
  !tracts$valid_population ~ "Population unavailable or zero",
  TRUE ~ "Calculated: interior tract")
# Retain ACS uncertainty. This flags denominator precision, not a formal rate CI.
tracts$population_moe_pct <- ifelse(tracts$valid_population,
                                   100 * tracts$population_moe / tracts$population, NA_real_)
tracts$population_moe_gt_30pct <- is.finite(tracts$population_moe_pct) &
  tracts$population_moe_pct > 30
stopifnot(all(is.na(tracts$injury_crashes_per_1000[!tracts$rate_eligible])),
          all(is.finite(tracts$injury_crashes_per_1000[tracts$rate_eligible])))
write_table(st_drop_geometry(tracts), "tract_population_standardization.csv")
write_table(st_drop_geometry(tracts[tracts$edge_tract, ]), "edge_tract_review.csv")
write_table(st_drop_geometry(tracts[tracts$possible_sliver_review, ]), "possible_boundary_slivers.csv")
write_table(st_drop_geometry(tracts[tracts$rate_eligible, ]) %>%
              arrange(desc(injury_crashes_per_1000)), "interior_tract_rates.csv")
sensitivity <- data.frame(buffer_m = c(0, 10, 30, 50))
sensitivity$contained_tracts <- vapply(sensitivity$buffer_m, function(m) {
  boundary <- if (m == 0) city_geometry else st_buffer(city_geometry, m)
  sum(lengths(st_covered_by(tracts, boundary)) > 0 & tracts$valid_population)
}, numeric(1))
write_table(sensitivity, "boundary_buffer_sensitivity.csv")
eligibility_audit <- data.frame(
  category = c("Tracts intersecting city by area", "Eligible interior tracts",
               "Partial tracts excluded", "Possible slivers pending review",
               "Mapped injury crashes in eligible tracts", "Mapped injury crashes in excluded tracts"),
  count = c(sum(tracts$intersects_city_area), sum(tracts$rate_eligible), sum(tracts$edge_tract),
            sum(tracts$possible_sliver_review), sum(tracts$injury_crashes[tracts$rate_eligible]),
            sum(tracts$injury_crashes[!tracts$rate_eligible])))
write_table(eligibility_audit, "rate_eligibility_audit.csv")
print(eligibility_audit, row.names = FALSE)
# Check whether changing from simplified to detailed tracts reassigns any points.
previous_csv <- "data/reference/Oct7_city_crashes_2025_clean.csv"
if (file.exists(previous_csv)) {
  previous <- read.csv(previous_csv, colClasses = "character")
  comparison <- st_drop_geometry(joined) %>% select(accidentnumber, GEOID) %>%
    rename(current_GEOID = GEOID) %>%
    left_join(previous[c("accidentnumber", "GEOID")], by = "accidentnumber") %>%
    rename(previous_GEOID = GEOID) %>%
    filter(is.na(current_GEOID) != is.na(previous_GEOID) |
             (!is.na(current_GEOID) & !is.na(previous_GEOID) & current_GEOID != previous_GEOID))
  write_table(comparison, "tract_assignment_changes_from_previous_run.csv")
}
tracts_city <- suppressWarnings(st_intersection(tracts, city_geometry))
tracts_city <- tracts_city[as.numeric(st_area(tracts_city)) > 0, ]
write_table(st_drop_geometry(tracts), "tract_summary.csv")

# Save geometry in GeoPackage, and readable tables in CSV.
gpkg <- "data/processed/project1_clean.gpkg"
if (file.exists(gpkg)) unlink(gpkg)
st_write(city, gpkg, layer = "study_area", quiet = TRUE)
st_write(joined, gpkg, layer = "city_crashes_2025", quiet = TRUE)
st_write(injury_points, gpkg, layer = "city_injury_crashes_2025", quiet = TRUE)
st_write(tracts_city, gpkg, layer = "tracts_city", quiet = TRUE)
st_write(tracts, gpkg, layer = "tracts_full_with_eligibility", quiet = TRUE)
clean_table <- st_drop_geometry(joined)
ll <- st_coordinates(st_transform(joined, 4326))
clean_table$longitude <- ll[, 1]
clean_table$latitude <- ll[, 2]
write_table(clean_table, "city_crashes_2025_clean.csv")

# 6. Audit: each step has its own denominator.
audit <- data.frame(
  step = c("Source rows", "Distinct crash IDs", "Duplicate rows removed",
           "Distinct injury crashes in source", "Crashes lacking coordinates",
           "Injury crashes lacking coordinates", "Geolocated crashes",
           "Geolocated crashes outside boundary", "Crashes inside boundary",
           "Injury crashes inside boundary", "Inside crashes without tract match",
           "Inside crashes with multiple tract matches", "Inside crashes within 100 m of city boundary"),
  count = c(nrow(raw), nrow(events), nrow(raw) - nrow(events), sum(events$injury),
            sum(!has_point), sum(events$injury & !has_point), nrow(points), nrow(outside),
            nrow(joined), nrow(injury_points), sum(is.na(joined$GEOID)),
            length(unique(multiple$accidentnumber)),
            sum(lengths(st_is_within_distance(joined, st_boundary(city), dist = 100)) > 0)))
write_table(audit, "cleaning_audit.csv")
print(audit, row.names = FALSE)

# 7. Time charts use the SAME mapped city injury crashes as the point map.
hour_counts <- data.frame(recorded_hour = 0:23,
                         injury_crashes = tabulate(injury_points$recorded_hour + 1, nbins = 24))
day_counts <- data.frame(weekday = factor(1:7, levels = 1:7,
                              labels = c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")),
                        injury_crashes = tabulate(injury_points$weekday_number, nbins = 7))
write_table(hour_counts, "injury_crashes_by_hour.csv")
write_table(day_counts, "injury_crashes_by_weekday.csv")
stopifnot(sum(hour_counts$injury_crashes) == nrow(injury_points),
          sum(day_counts$injury_crashes) == nrow(injury_points))

# 8. Draft graphics: ggplot2 is used in Lab 5 and keeps maps/charts consistent.
# Plot counts describe occurrence; they are not traffic-exposure-adjusted risk.
navy <- "#17324D"
teal <- "#087D8C"
coral <- "#CC513D"
caption <- "Sources: CSPD 2025 records; Census 2025 city and detailed 2024 tracts. Updated October 13."
chart_theme <- theme_minimal(base_size = 12) +
  theme(plot.title = element_text(face = "bold", colour = navy),
        plot.subtitle = element_text(colour = "#52606D"),
        plot.caption = element_text(size = 8, hjust = 0),
        panel.grid.minor = element_blank(), plot.margin = margin(15, 15, 15, 15))
map_theme <- theme_void(base_size = 12) +
  theme(plot.title = element_text(face = "bold", colour = navy),
        plot.subtitle = element_text(colour = "#52606D"),
        plot.caption = element_text(size = 8, hjust = 0),
        legend.title = element_text(size = 10), plot.margin = margin(15, 15, 15, 15))

# A meter-based scale bar and grid-north arrow, without another package.
bb <- st_bbox(city)
dx <- as.numeric(bb["xmax"] - bb["xmin"])
dy <- as.numeric(bb["ymax"] - bb["ymin"])
sx <- as.numeric(bb["xmin"]) + dx * 0.05
sy <- as.numeric(bb["ymin"]) + dy * 0.04
nx <- as.numeric(bb["xmax"]) - dx * 0.05
ny <- as.numeric(bb["ymax"]) - dy * 0.12
map_elements <- function() {
  list(annotate("segment", x = sx, xend = sx + 5000, y = sy, yend = sy, linewidth = 1),
       annotate("segment", x = c(sx, sx + 5000), xend = c(sx, sx + 5000),
                y = sy - 150, yend = sy + 150, linewidth = 0.6),
       annotate("text", x = sx + 2500, y = sy + dy * 0.025, label = "5 km", size = 3),
       annotate("segment", x = nx, xend = nx, y = ny, yend = ny + dy * 0.05,
                arrow = grid::arrow(length = grid::unit(0.15, "inches")), linewidth = 0.7),
       annotate("text", x = nx, y = ny + dy * 0.075, label = "N", size = 3.5),
       coord_sf(crs = st_crs(city), datum = NA,
                xlim = c(bb["xmin"] - dx * 0.025, bb["xmax"] + dx * 0.025),
                ylim = c(bb["ymin"] - dy * 0.025, bb["ymax"] + dy * 0.025)))
}
save_figure <- function(p, stem, width = 9, height = 8) {
  ggsave(file.path("plot", paste0(stem, ".pdf")), p, width = width, height = height,
         device = grDevices::cairo_pdf)
  ggsave(file.path("plot", paste0(stem, ".png")), p, width = width, height = height,
         dpi = 220, bg = "white")
}

map1 <- ggplot() + geom_sf(data = city, fill = "#F1F4F5", colour = navy, linewidth = 0.45) +
  geom_sf(data = injury_points, colour = coral, alpha = 0.55, size = 0.85) +
  map_elements() + map_theme +
  labs(title = "Reported injury crashes in Colorado Springs",
       subtitle = paste0("2025 | ", nrow(injury_points), " distinct crashes with coordinates inside the study boundary"),
       caption = paste(caption, "\nEach dot is one crash; overlapping locations can obscure dots."))
save_figure(map1, "01_injury_crash_points")

# Symbols are placed inside the clipped tract and scaled by area, not diameter.
centres <- suppressWarnings(st_point_on_surface(tracts_city)) %>% filter(injury_crashes > 0)
map2 <- ggplot() + geom_sf(data = tracts_city, fill = "#EEF2F4", colour = "#BCC8CE", linewidth = 0.2) +
  geom_sf(data = city, fill = NA, colour = navy, linewidth = 0.5) +
  geom_sf(data = centres, aes(size = injury_crashes), colour = coral, alpha = 0.7) +
  scale_size_area(max_size = 10, name = "Injury crashes", breaks = c(5, 15, 30, 50)) +
  map_elements() + map_theme +
  labs(title = "Injury crashes summarized by census tract",
       subtitle = "2025 | Circle area represents the count of mapped injury crashes",
       caption = paste(caption, "\nCircles mark tract totals, not exact crash locations. Counts are not crash risk."))
save_figure(map2, "02_injury_crashes_by_tract")

# Optional Census context map. Density refers to whole tracts, including edge tracts.
breaks <- unique(classInt::classIntervals(tracts_city$population_per_km2,
                                         n = 5, style = "jenks")$brks)
density_labels <- paste0(format(round(head(breaks, -1)), big.mark = ",", trim = TRUE),
                         " - ", format(round(tail(breaks, -1)), big.mark = ",", trim = TRUE))
tracts_city$density_class <- cut(tracts_city$population_per_km2, breaks = breaks,
                                include.lowest = TRUE, labels = density_labels)
map3 <- ggplot() + geom_sf(data = tracts_city, aes(fill = density_class),
                          colour = "white", linewidth = 0.15) +
  geom_sf(data = city, fill = NA, colour = navy, linewidth = 0.5) +
  scale_fill_brewer(palette = "Blues", name = "People / land km2\nFull tract; Jenks classes", drop = FALSE) +
  map_elements() + map_theme +
  labs(title = "Population context for the study area",
       subtitle = "2020-2024 ACS 5-year estimates | Display clipped to the study boundary",
       caption = "Source: Census B01003, detailed 2024 tracts and 2025 city boundary. Updated October 13.\nDensity uses full tract land area; residents are not apportioned to city fragments. Not traffic exposure.")
save_figure(map3, "03_population_context")

chart_hour <- ggplot(hour_counts, aes(recorded_hour, injury_crashes)) +
  geom_col(fill = coral, width = 0.85) + scale_x_continuous(breaks = seq(0, 23, 2)) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.08))) + chart_theme +
  labs(title = "Injury crashes by recorded hour", subtitle = "2025 | Same geolocated city subset as the maps",
       x = "Recorded hour (24-hour clock)", y = "Distinct injury crashes",
       caption = "Source: CSPD. Recorded clock values retained without timezone conversion; timezone to confirm.")
save_figure(chart_hour, "04_injury_crashes_by_hour", 10, 5)
chart_day <- ggplot(day_counts, aes(weekday, injury_crashes)) +
  geom_col(fill = teal, width = 0.7) + geom_text(aes(label = injury_crashes), vjust = -0.5, size = 3.5) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12))) + chart_theme +
  labs(title = "Injury crashes by day of week", subtitle = "2025 | Same geolocated city subset as the maps",
       x = NULL, y = "Distinct injury crashes",
       caption = "Source: CSPD. Counts are not adjusted for traffic volumes or number of each weekday in the year.")
save_figure(chart_day, "05_injury_crashes_by_weekday", 9, 5)

# 9. Instructor-requested standardization. Fixed bins keep legend ranges readable
# and reproducible. Zero is a valid observed count; excluded values remain NA.
rate_breaks <- c(-Inf, 0, 2, 5, 10, Inf)
rate_labels <- c("0", ">0 to 2", ">2 to 5", ">5 to 10", ">10")
tracts_city$rate_class <- cut(tracts_city$injury_crashes_per_1000,
                             breaks = rate_breaks, labels = rate_labels, right = TRUE)
rate_colours <- setNames(c("#F7FBFF", "#C6DBEF", "#6BAED6", "#2171B5", "#08306B"), rate_labels)
interior <- tracts_city[tracts_city$rate_eligible, ]
excluded <- tracts_city[!tracts_city$rate_eligible, ]

# Clip diagonal lines to excluded polygons to make hatching without ggpattern.
# Lines are in projected meters. Hatch is a missing-value symbol, not a rate bin.
hatch_lines <- st_sfc(lapply(seq(as.numeric(bb["xmin"]) - dy,
                                 as.numeric(bb["xmax"]), by = 700), function(x) {
  st_linestring(matrix(c(x, bb["ymin"], x + dy, bb["ymax"]), ncol = 2, byrow = TRUE))
}), crs = st_crs(city))
hatching <- suppressWarnings(st_intersection(hatch_lines, st_union(st_geometry(excluded))))
map_rate <- ggplot() +
  geom_sf(data = interior, aes(fill = rate_class), colour = "white", linewidth = 0.2) +
  geom_sf(data = excluded, aes(fill = "Not calculated"), colour = "#AAAAAA", linewidth = 0.2) +
  geom_sf(data = hatching, colour = "#888888", linewidth = 0.2) +
  geom_sf(data = city, fill = NA, colour = navy, linewidth = 0.5) +
  scale_fill_manual(values = c(rate_colours, "Not calculated" = "#E3E3E3"),
                    breaks = c(rate_labels, "Not calculated"), drop = FALSE,
                    name = "Crashes / 1,000 residents") +
  map_elements() + map_theme +
  labs(title = "Injury crashes per 1,000 residents",
       subtitle = paste0("2025 mapped crashes / 2024 ACS population | ", nrow(interior), " eligible interior tracts"),
       caption = paste0("Hatched gray: partial tracts or unavailable population; no standardized value calculated.\n",
                        "Residential population is not traffic exposure. ACS denominators are estimates.\n",
                        "Sources: CSPD; ACS 2020-2024 B01003; detailed Census boundaries. Updated October 13."))
save_figure(map_rate, "06_injury_crashes_per_1000_residents", 10, 9)

# Diagnostic map makes the exclusions explicit for class discussion.
tracts_city$eligibility_label <- ifelse(tracts_city$rate_eligible, "Interior: calculated",
                                       "Partial / no population: excluded")
map_eligibility <- ggplot() +
  geom_sf(data = tracts_city, aes(fill = eligibility_label), colour = "white", linewidth = 0.2) +
  geom_sf(data = hatching, colour = "#888888", linewidth = 0.2) +
  geom_sf(data = city, fill = NA, colour = navy, linewidth = 0.5) +
  scale_fill_manual(values = c("Interior: calculated" = "#8AC7CB",
                              "Partial / no population: excluded" = "#E3E3E3"), name = NULL) +
  map_elements() + map_theme +
  labs(title = "Which tracts enter the population comparison?",
       subtitle = "Strict full-tract containment; boundary slivers stay excluded pending review",
       caption = "Eligibility tested on full detailed tracts before clipping. City contains internal holes.\nACS population is not apportioned by area. See edge_tract_review.csv and buffer sensitivity audit.")
save_figure(map_eligibility, "07_tract_eligibility", 10, 9)

capture.output(sessionInfo(), file = "data/processed/R_session_info.txt")
message("Done: processed audits/tables in data/processed; seven graphics in plot (PDF + PNG).")
