# GES 4070 Project 1 | 02 poster figures (poster-size text, road labels)
# Colorado Springs injury crashes in 2025
# Run AFTER 01_analysis.R, with the repo folder as the working directory, with Source.
#
# what changed from poster_build.R:
# - every figure is exported at the size it gets placed on the 36x36 poster (1:1),
#   so the font sizes below are roughly what you will see in print
# - no titles/subtitles/captions inside the figures; those are real text boxes on the poster now
# - fonts bumped way up (axis ~22 pt, legends ~20-22 pt)
# - flow diagram is not here anymore, it's built directly in the pptx
# - analysis is untouched, this only reads the files 01_analysis.R already made
#
# output goes to plot/poster_v2/ (png at 300 dpi + pdf)
# tip: close any open PDFs in plot/ before running, a locked file can write 0 bytes

# 1. packages
packages <- c("sf", "dplyr", "ggplot2")
missing_packages <- packages[!vapply(packages, requireNamespace,
                                     logical(1), quietly = TRUE)]
if (length(missing_packages)) {
  stop("Install these packages first: ", paste(missing_packages, collapse = ", "))
}
library(sf)
library(dplyr)
library(ggplot2)

# 2. inputs (all made by 01_analysis.R)
gpkg <- "data/processed/project1_clean.gpkg"
hour_file <- "data/processed/injury_crashes_by_hour.csv"
day_file <- "data/processed/injury_crashes_by_weekday.csv"
required_files <- c(gpkg, hour_file, day_file)
if (!all(file.exists(required_files))) {
  stop("Missing inputs, run 01_analysis.R first: ",
       paste(required_files[!file.exists(required_files)], collapse = ", "))
}

out_dir <- file.path("plot", "poster_v2")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

city <- st_read(gpkg, layer = "study_area", quiet = TRUE)
injury_points <- st_read(gpkg, layer = "city_injury_crashes_2025", quiet = TRUE)
tracts_city <- st_read(gpkg, layer = "tracts_city", quiet = TRUE)
hour_counts <- read.csv(hour_file, stringsAsFactors = FALSE)
day_counts <- read.csv(day_file, stringsAsFactors = FALSE)
day_counts$weekday <- factor(day_counts$weekday,
                             levels = c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"))

# 3. palette (same as before)
ivory <- "#F7F1E3"
charcoal <- "#2B2A28"
rust <- "#C65D2E"
sand <- "#E8D7B7"
plum <- "#5A3D5C"
white <- "#FFFFFF"
light_grey <- "#E5E1D8"
mid_grey <- "#8A8378"

rate_labels <- c("0", ">0 to 2", ">2 to 5", ">5 to 10", ">10")
# "0" class is now a bit darker than the ivory background so zero tracts don't disappear
rate_colours <- setNames(c("#EADFC3", "#EDC982", "#D9984E", "#B85D37", "#5A3D5C"), rate_labels)

# 4. themes. sizes here are real points because figures are exported 1:1
base_text <- element_text(family = "sans", colour = charcoal)

map_theme <- theme_void(base_size = 22) +
  theme(
    text = base_text,
    legend.title = element_text(size = 22, face = "bold"),
    legend.text = element_text(size = 20),
    legend.key.size = unit(0.45, "inches"),
    legend.background = element_rect(fill = ivory, colour = NA),
    plot.background = element_rect(fill = ivory, colour = NA),
    plot.margin = margin(10, 10, 10, 10)
  )

chart_theme <- theme_minimal(base_size = 22) +
  theme(
    text = base_text,
    axis.title = element_text(size = 24, face = "bold"),
    axis.text = element_text(size = 22),
    panel.grid.minor = element_blank(),
    panel.grid.major.x = element_blank(),
    plot.background = element_rect(fill = ivory, colour = NA),
    panel.background = element_rect(fill = ivory, colour = NA),
    plot.margin = margin(10, 14, 10, 10)
  )

save_fig <- function(p, name, width, height, dpi = 300) {
  ggsave(file.path(out_dir, paste0(name, ".png")), p, width = width, height = height,
         units = "in", dpi = dpi, bg = ivory)
  ggsave(file.path(out_dir, paste0(name, ".pdf")), p, width = width, height = height,
         units = "in", device = grDevices::cairo_pdf, bg = ivory)
}

# 5. scale bar + north arrow (text sizes bumped, 1 ggplot size unit is about 2.85 pt)
bb <- st_bbox(city)
dx <- as.numeric(bb["xmax"] - bb["xmin"])
dy <- as.numeric(bb["ymax"] - bb["ymin"])
sx <- as.numeric(bb["xmin"]) + dx * 0.055
sy <- as.numeric(bb["ymin"]) + dy * 0.045
nx <- as.numeric(bb["xmax"]) - dx * 0.055
ny <- as.numeric(bb["ymax"]) - dy * 0.13

map_elements <- function() {
  list(
    annotate("segment", x = sx, xend = sx + 5000, y = sy, yend = sy,
             linewidth = 1.4, colour = charcoal),
    annotate("segment", x = c(sx, sx + 5000), xend = c(sx, sx + 5000),
             y = sy - 200, yend = sy + 200, linewidth = 1.0, colour = charcoal),
    annotate("text", x = sx + 2500, y = sy + dy * 0.034, label = "5 km",
             size = 7.5, colour = charcoal),
    annotate("segment", x = nx, xend = nx, y = ny, yend = ny + dy * 0.055,
             arrow = grid::arrow(length = grid::unit(0.22, "inches")),
             linewidth = 1.1, colour = charcoal),
    annotate("text", x = nx, y = ny + dy * 0.088, label = "N",
             size = 9, fontface = "bold", colour = charcoal),
    coord_sf(crs = st_crs(city), datum = NA,
             xlim = c(bb["xmin"] - dx * 0.02, bb["xmax"] + dx * 0.02),
             ylim = c(bb["ymin"] - dy * 0.02, bb["ymax"] + dy * 0.02),
             expand = FALSE)
  )
}

#### main roads + labels for the four streets named in the findings
# academy and union are S1400 (local) in this roads file, so they are NOT in the main roads filter
roads <- st_read("data/tl_2023_08041_roads/tl_2023_08041_roads.shp", quiet = TRUE) %>%
  st_transform(st_crs(city))
city_union <- st_union(st_geometry(city))

# roads that only touch the city edge come out of st_intersection as single points
# (the gray dots on the boundary), so drop any point features after clipping
drop_pts <- function(x) x[!st_is(x, c("POINT", "MULTIPOINT")), ]

# background roads, primary + secondary only
main_roads <- roads %>% filter(MTFCC %in% c("S1100", "S1200"))
main_roads <- drop_pts(suppressWarnings(st_intersection(main_roads, city_union)))

# tiger only calls highways/state routes "main" (S1100/S1200). most city arterials are S1400,
# so add the big ones by name (edit this list if you want more or fewer)
arterial_names <- c("Woodmen Rd", "Garden of the Gods Rd", "Austin Bluffs Pkwy", "Fillmore St",
                    "Circle Dr", "Platte Ave", "Fountain Blvd", "Research Pkwy", "Briargate Pkwy",
                    "Cimarron St", "Colorado Ave", "Cascade Ave", "Hancock Expy",
                    "Marksheffel Rd", "Drennan Rd")
arterial_pattern <- paste0("^((N|S|E|W|NE|NW|SE|SW) )?(", paste(arterial_names, collapse = "|"), ")$")
arterials <- roads %>% filter(grepl(arterial_pattern, FULLNAME))
arterials <- drop_pts(suppressWarnings(st_intersection(arterials, city_union)))
message("arterial pieces drawn: ", nrow(arterials))   # should be well over 0

# the four named streets, any road class. N/S prefix is fine, ramps/side streets are left out
four_pattern <- "^([NS] )?(Academy Blvd|Powers Blvd|Nevada Ave|Union Blvd)$"
four_roads <- roads %>% filter(grepl(four_pattern, FULLNAME))
four_roads <- drop_pts(suppressWarnings(st_intersection(four_roads, city_union)))
four_roads <- four_roads %>%
  mutate(label = case_when(grepl("Academy", FULLNAME) ~ "Academy",
                           grepl("Powers",  FULLNAME) ~ "Powers",
                           grepl("Nevada",  FULLNAME) ~ "Nevada",
                           grepl("Union",   FULLNAME) ~ "Union"))

# one label point per street (warning about constant attributes is fine)
road_labels <- four_roads %>%
  group_by(label) %>% summarise(do_union = TRUE) %>%
  st_point_on_surface()
road_labels   # should show 4 rows

# smaller labels for the other arterials (strip N/S/E/W and the Rd/St/Blvd ending)
arterial_labels <- arterials %>%
  mutate(label = sub("^(N|S|E|W|NE|NW|SE|SW) ", "", FULLNAME),
         label = sub(" (Rd|St|Ave|Blvd|Pkwy|Dr|Expy)$", "", label)) %>%
  group_by(label) %>% summarise(do_union = TRUE) %>%
  st_point_on_surface()

# highways from the main roads layer
hwy_labels <- main_roads %>%
  filter(FULLNAME %in% c("I- 25", "US Hwy 24")) %>%
  mutate(label = ifelse(FULLNAME == "I- 25", "I-25", "US 24")) %>%
  group_by(label) %>% summarise(do_union = TRUE) %>%
  st_point_on_surface()
message("small labels: ", nrow(arterial_labels), " arterials + ", nrow(hwy_labels), " highways")

# 6. fig 1: crash points (no legend, so a tall narrower canvas)
fig1 <- ggplot() +
  geom_sf(data = tracts_city, fill = ivory, colour = "#D6CEC1", linewidth = 0.25) +
  geom_sf(data = arterials, colour = "#A89F90", linewidth = 0.7) +
  geom_sf(data = main_roads, colour = "#756F63", linewidth = 1.0) +
  geom_sf(data = four_roads, colour = "#4A4741", linewidth = 1.2) +
  geom_sf(data = city, fill = NA, colour = charcoal, linewidth = 1.0) +
  geom_sf(data = injury_points, colour = rust, alpha = 0.55, size = 1.6) +
  # smaller labels for arterials + highways, then the four big ones on top
  geom_sf_text(data = arterial_labels, aes(label = label), colour = "#4A4741",
               fontface = "bold", size = 4.5, check_overlap = TRUE) +
  geom_sf_text(data = hwy_labels, aes(label = label), colour = "#4A4741",
               fontface = "bold", size = 5, check_overlap = TRUE) +
  geom_sf_text(data = road_labels, aes(label = label), colour = charcoal,
               fontface = "bold", size = 7, check_overlap = TRUE) +
  map_elements() + map_theme
save_fig(fig1, "v2_01_injury_crash_points", 9.8, 11.4)

# 7. fig 2: counts by tract (circle area = count)
centres <- suppressWarnings(st_point_on_surface(tracts_city)) %>%
  filter(injury_crashes > 0)

fig2 <- ggplot() +
  geom_sf(data = tracts_city, fill = "#EFE8DC", colour = white, linewidth = 0.35) +
  geom_sf(data = city, fill = NA, colour = charcoal, linewidth = 1.0) +
  geom_sf(data = centres, aes(size = injury_crashes), colour = rust, alpha = 0.72) +
  scale_size_area(max_size = 16, breaks = c(5, 15, 30, 50), name = "Injury\ncrashes") +
  map_elements() + map_theme +
  theme(legend.position = "right")
save_fig(fig2, "v2_02_injury_crashes_by_tract", 10.6, 10.0)

# 8. fig 3: injuries per 1,000 residents (interior tracts only, rest hatched)
rate_breaks <- c(-Inf, 0, 2, 5, 10, Inf)
tracts_city$rate_class <- cut(tracts_city$injury_crashes_per_1000,
                              breaks = rate_breaks, labels = rate_labels, right = TRUE)
interior <- tracts_city[tracts_city$rate_eligible, ]
excluded <- tracts_city[!tracts_city$rate_eligible, ]

hatch_lines <- st_sfc(lapply(seq(as.numeric(bb["xmin"]) - dy, as.numeric(bb["xmax"]), by = 700),
                             function(x) {
                               st_linestring(matrix(c(x, bb["ymin"], x + dy, bb["ymax"]),
                                                    ncol = 2, byrow = TRUE))
                             }), crs = st_crs(city))
hatching <- suppressWarnings(st_intersection(hatch_lines, st_union(st_geometry(excluded))))

fig3 <- ggplot() +
  geom_sf(data = interior, aes(fill = rate_class), colour = white, linewidth = 0.35) +
  geom_sf(data = excluded, fill = light_grey, colour = "#B6AEA3", linewidth = 0.35) +
  geom_sf(data = hatching, colour = mid_grey, linewidth = 0.3) +
  geom_sf(data = city, fill = NA, colour = charcoal, linewidth = 1.0) +
  scale_fill_manual(values = rate_colours, breaks = rate_labels, drop = FALSE,
                    name = "Crashes per\n1,000 residents") +
  map_elements() + map_theme +
  theme(legend.position = "right")
save_fig(fig3, "v2_03_crashes_per_1000_residents", 10.6, 10.0)

# 9. fig 4: by hour (placed 9.4 in wide)
peak_hour <- hour_counts$recorded_hour[which.max(hour_counts$injury_crashes)]
peak_hour_count <- max(hour_counts$injury_crashes)
hour_counts$highlight <- ifelse(hour_counts$recorded_hour == peak_hour, "Peak", "Other")

fig4 <- ggplot(hour_counts, aes(recorded_hour, injury_crashes, fill = highlight)) +
  geom_col(width = 0.82) +
  scale_fill_manual(values = c("Other" = sand, "Peak" = rust), guide = "none") +
  scale_x_continuous(breaks = seq(0, 23, 3), minor_breaks = NULL) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
  annotate("text", x = peak_hour, y = peak_hour_count, label = peak_hour_count,
           vjust = -0.5, size = 8, fontface = "bold", colour = charcoal) +
  chart_theme +
  labs(x = "Recorded hour (24-hour clock)", y = "Injury crashes")
save_fig(fig4, "v2_04_injury_crashes_by_hour", 9.4, 3.9)

# 10. fig 5: by weekday
peak_day <- as.character(day_counts$weekday[which.max(day_counts$injury_crashes)])
day_counts$highlight <- ifelse(as.character(day_counts$weekday) == peak_day, "Peak", "Other")

fig5 <- ggplot(day_counts, aes(weekday, injury_crashes, fill = highlight)) +
  geom_col(width = 0.68) +
  geom_text(aes(label = injury_crashes), vjust = -0.45, size = 8,
            fontface = "bold", colour = charcoal) +
  scale_fill_manual(values = c("Other" = "#B9C1A9", "Peak" = plum), guide = "none") +
  scale_y_continuous(expand = expansion(mult = c(0, 0.16))) +
  chart_theme +
  labs(x = NULL, y = "Injury crashes")
save_fig(fig5, "v2_05_injury_crashes_by_weekday", 9.4, 3.9)

# 11. fig 6: which tracts get a rate
tracts_city$eligibility_label <- ifelse(tracts_city$rate_eligible,
                                        "Interior tract: rate calculated",
                                        "Partial tract: excluded")
fig6 <- ggplot() +
  geom_sf(data = tracts_city, aes(fill = eligibility_label), colour = white, linewidth = 0.35) +
  geom_sf(data = hatching, colour = mid_grey, linewidth = 0.3) +
  geom_sf(data = city, fill = NA, colour = charcoal, linewidth = 1.0) +
  scale_fill_manual(values = c("Interior tract: rate calculated" = "#AAB49A",
                               "Partial tract: excluded" = light_grey), name = NULL) +
  map_elements() + map_theme +
  theme(legend.position = "bottom", legend.direction = "vertical")
save_fig(fig6, "v2_06_rate_eligibility", 8.8, 9.2)

message("Done. Figures saved in ", normalizePath(out_dir, winslash = "/", mustWork = FALSE))
