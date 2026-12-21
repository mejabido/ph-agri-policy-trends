#!/usr/bin/env Rscript

# Plot cleaned PSA Selected Statistics on Agriculture 2020 data.
# Figures: Tables 2.1, 2.3, and 2.5 only (PNG output).
# Usage: Rscript scripts/get-plot-from-data.R [2.1 2.3 2.5]

suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
})

ALL_DATA_PATH <- "data/clean/ssa2020/ssa2020_all.csv"
INDEX_PATH <- "data/clean/ssa2020/_index.csv"
OUT_DIR <- "output/figures"

TIDY_COLUMNS <- c(
  "table_id", "row_group", "item", "column",
  "value", "value_raw", "flag", "unit", "source_page"
)
INDEX_COLUMNS <- c("table_id", "title", "units")
PLOT_IDS <- c("2.1", "2.3", "2.5")
PALAY_SERIES <- c("Total", "Irrigated", "Rainfed", "January-June", "July-December")
PALAY_PANELS <- c(
  "Production" = "Production\n(million mt)",
  "Area Harvested" = "Area Harvested\n(million ha)",
  "Yield Per Hectare" = "Yield Per Hectare\n(mt)"
)
TOP_CROPS <- c("Sugarcane", "Palay", "Coconut", "Banana", "Corn")
MERGED_CROPS <- c(
  "Pineapple", "Cassava", "Mango", "Sweet Potato", "Rubber",
  "Eggplant", "Tomato", "Onion", "Cabbage", "Calamansi", "Potato",
  "Ampalaya", "Abaca", "Coffee", "Tobacco", "Mongo", "Cacao"
)
MERGED_ITEM <- sprintf("Other named crops (%d)", length(MERGED_CROPS))
OTHER_CROPS_ITEM <- "Other Crops"
OTHER_CROPS_LABEL <- "Other crops"
SERIES_COLOURS <- setNames(
  c("#d95f02", "#1f78b4", "#33a02c", "#6a3d9a", "#e31a1c", "#7f7f7f", "#000000"),
  c("Palay", "Sugarcane", "Coconut", "Banana", "Corn", MERGED_ITEM, OTHER_CROPS_LABEL)
)

THEME_PLOT <- theme_minimal(base_size = 10) +
  theme(
    panel.grid.minor = element_blank(),
    panel.grid.major.x = element_blank(),
    strip.text = element_text(face = "bold", hjust = 0),
    plot.title.position = "plot",
    plot.title = element_text(face = "bold", size = 13),
    plot.subtitle = element_text(colour = "grey30", size = 9),
    plot.caption = element_text(colour = "grey40", size = 8),
    axis.title = element_text(size = 9),
    plot.margin = margin(12, 16, 12, 12)
  )

read_clean_data <- function() {
  if (!file.exists(ALL_DATA_PATH)) {
    stop(sprintf("Clean data not found: %s (run scripts/get-data-from-pdf.R first)", ALL_DATA_PATH), call. = FALSE)
  }
  if (!file.exists(INDEX_PATH)) {
    stop(sprintf("Table index not found: %s", INDEX_PATH), call. = FALSE)
  }

  data <- readr::read_csv(
    ALL_DATA_PATH,
    show_col_types = FALSE,
    col_types = readr::cols(
      table_id = readr::col_character(),
      row_group = readr::col_character(),
      item = readr::col_character(),
      column = readr::col_character(),
      value = readr::col_double(),
      value_raw = readr::col_character(),
      flag = readr::col_character(),
      unit = readr::col_character(),
      source_page = readr::col_integer()
    )
  )
  index <- readr::read_csv(INDEX_PATH, show_col_types = FALSE)
  list(data = data, index = index)
}

validate_inputs <- function(data, index, needed_tables) {
  missing_cols <- setdiff(TIDY_COLUMNS, names(data))
  if (length(missing_cols) > 0) {
    stop(sprintf("Clean data is missing column(s): %s", paste(missing_cols, collapse = ", ")), call. = FALSE)
  }
  missing_index_cols <- setdiff(INDEX_COLUMNS, names(index))
  if (length(missing_index_cols) > 0) {
    stop(sprintf("Table index is missing column(s): %s", paste(missing_index_cols, collapse = ", ")), call. = FALSE)
  }

  for (tbl in needed_tables) {
    sub <- data[data$table_id == tbl, , drop = FALSE]
    if (nrow(sub) == 0) {
      stop(sprintf("Required table %s not found in clean data", tbl), call. = FALSE)
    }
    if (all(is.na(sub$value))) {
      stop(sprintf("Table %s has no numeric values to plot", tbl), call. = FALSE)
    }
    idx_hit <- which(index$table_id == tbl)
    if (length(idx_hit) != 1) {
      stop(sprintf("Expected 1 metadata row for table %s in _index.csv, found %d", tbl, length(idx_hit)), call. = FALSE)
    }
  }
  invisible(TRUE)
}

table_title <- function(index, table_id) {
  index$title[index$table_id == table_id]
}

year_data <- function(df, ctx) {
  yr <- suppressWarnings(as.integer(df$column))
  if (anyNA(yr)) {
    stop(sprintf("%s: could not parse all year values in column 'column'", ctx), call. = FALSE)
  }
  df$year <- yr
  df
}

y_label_function <- function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE, drop0trailing = TRUE)

make_crop_trend_plot <- function(data, index, table_id, y_label, subtitle) {
  ctx <- sprintf("Table %s", table_id)
  crop_data <- data %>%
    filter(table_id == !!table_id, item != "Total")

  observed_crops <- unique(crop_data$item)
  expected_crops <- c(TOP_CROPS, MERGED_CROPS, OTHER_CROPS_ITEM)
  unknown_crops <- setdiff(observed_crops, expected_crops)
  missing_crops <- setdiff(expected_crops, observed_crops)
  if (length(unknown_crops) > 0 || length(missing_crops) > 0) {
    stop(sprintf(
      "%s: crop set does not match manifest (missing: %s; unexpected: %s)",
      ctx,
      ifelse(length(missing_crops) == 0, "none", paste(missing_crops, collapse = ", ")),
      ifelse(length(unknown_crops) == 0, "none", paste(unknown_crops, collapse = ", "))
    ), call. = FALSE)
  }

  dropped <- crop_data %>% filter(is.na(value))
  if (nrow(dropped) > 0) {
    warning(sprintf("%s: %d missing/flagged value(s) omitted from plot", ctx, nrow(dropped)), call. = FALSE)
  }
  crop_data <- crop_data %>% filter(!is.na(value))
  if (nrow(crop_data) == 0) {
    stop(sprintf("%s: no non-missing crop values to plot", ctx), call. = FALSE)
  }

  crop_data <- year_data(crop_data, ctx)
  top_data <- crop_data %>% filter(item %in% TOP_CROPS)
  minor_data <- crop_data %>% filter(item %in% MERGED_CROPS)
  other_data <- crop_data %>% filter(item == OTHER_CROPS_ITEM)

  minor_counts <- minor_data %>% count(year)
  if (nrow(minor_counts) == 0 || any(minor_counts$n != length(MERGED_CROPS))) {
    stop(sprintf(
      "%s: expected %d minor crop values per year for merged series, found %s",
      ctx, length(MERGED_CROPS), paste(unique(minor_counts$n), collapse = ", ")
    ), call. = FALSE)
  }

  minor_agg <- minor_data %>%
    group_by(year) %>%
    summarise(value = sum(value), .groups = "drop") %>%
    mutate(series = MERGED_ITEM)
  expected_minor <- minor_data %>%
    group_by(year) %>%
    summarise(expected = sum(value), .groups = "drop")
  merged_check <- left_join(minor_agg, expected_minor, by = "year")
  if (nrow(merged_check) != nrow(minor_agg) ||
      anyNA(merged_check$expected) ||
      !isTRUE(all.equal(merged_check$value, merged_check$expected))) {
    stop(sprintf("%s: merged minor-crop series did not match sum of component crops", ctx), call. = FALSE)
  }

  other_counts <- other_data %>% count(year)
  if (nrow(other_counts) == 0 || any(other_counts$n != 1L)) {
    stop(sprintf("%s: expected exactly 1 Other Crops value per year", ctx), call. = FALSE)
  }

  plot_data <- bind_rows(
    top_data %>% mutate(series = item),
    minor_agg,
    other_data %>% mutate(series = OTHER_CROPS_LABEL)
  )

  order_top <- top_data %>%
    filter(year == max(year, na.rm = TRUE)) %>%
    arrange(desc(value)) %>%
    pull(item) %>%
    unique()
  series_levels <- c(order_top, MERGED_ITEM, OTHER_CROPS_LABEL)
  plot_data$series <- factor(plot_data$series, levels = series_levels)
  plot_data <- plot_data %>% arrange(series, year)
  palay_plot_data <- plot_data %>% filter(series == "Palay")

  ggplot(plot_data, aes(x = year, y = value, group = series, colour = series)) +
    geom_line(linewidth = 0.9) +
    geom_point(size = 1.6) +
    geom_line(data = palay_plot_data, linewidth = 1.5, show.legend = FALSE) +
    geom_point(data = palay_plot_data, size = 2.2, show.legend = FALSE) +
    scale_x_continuous(breaks = seq(min(plot_data$year), max(plot_data$year), by = 1)) +
    scale_y_continuous(labels = y_label_function) +
    scale_colour_manual(
      name = NULL,
      values = SERIES_COLOURS,
      breaks = series_levels,
      drop = FALSE
    ) +
    labs(
      title = table_title(index, table_id),
      subtitle = subtitle,
      x = "Year",
      y = y_label,
      caption = "Source: PSA, Selected Statistics on Agriculture 2020."
    ) +
    THEME_PLOT +
    theme(
      legend.position = "bottom",
      axis.text.x = element_text(angle = 45, hjust = 1, size = 8)
    ) +
    guides(colour = guide_legend(nrow = 2))
}

plot_2_1 <- function(data, index) {
  make_crop_trend_plot(
    data, index, "2.1",
    y_label = "Volume of production ('000 mt)",
    subtitle = "Top 5 crops plus Other named crops (17) and Other crops; all series superimposed on one scale; Palay highlighted"
  )
}

plot_2_3 <- function(data, index) {
  make_crop_trend_plot(
    data, index, "2.3",
    y_label = "Value of production (million pesos, at current prices)",
    subtitle = "Top 5 crops plus Other named crops (17) and Other crops; all series superimposed on one scale; Palay highlighted"
  )
}

plot_2_5 <- function(data, index) {
  ctx <- "Table 2.5"
  palay_data <- data %>%
    filter(table_id == "2.5", item %in% PALAY_SERIES)

  dropped <- palay_data %>% filter(is.na(value))
  if (nrow(dropped) > 0) {
    warning(sprintf("%s: %d missing/flagged value(s) omitted from plot", ctx, nrow(dropped)), call. = FALSE)
  }
  palay_data <- palay_data %>% filter(!is.na(value))
  if (nrow(palay_data) == 0) {
    stop(sprintf("%s: no non-missing values to plot", ctx), call. = FALSE)
  }
  missing_series <- setdiff(PALAY_SERIES, unique(palay_data$item))
  if (length(missing_series) > 0) {
    warning(sprintf("%s: missing series omitted: %s", ctx, paste(missing_series, collapse = ", ")), call. = FALSE)
  }
  unknown_groups <- setdiff(unique(palay_data$row_group), names(PALAY_PANELS))
  if (length(unknown_groups) > 0) {
    stop(sprintf("%s: unexpected row_group value(s): %s", ctx, paste(unknown_groups, collapse = ", ")), call. = FALSE)
  }

  palay_data <- year_data(palay_data, ctx)
  palay_data$item <- factor(palay_data$item, levels = PALAY_SERIES)
  palay_data$panel <- factor(
    unname(PALAY_PANELS[palay_data$row_group]),
    levels = unname(PALAY_PANELS)
  )

  ggplot(palay_data, aes(x = year, y = value, colour = item, group = item)) +
    geom_line(linewidth = 0.8) +
    geom_point(size = 1.4) +
    facet_wrap(~ panel, scales = "free_y", ncol = 3) +
    scale_x_continuous(breaks = seq(min(palay_data$year), max(palay_data$year), by = 1)) +
    scale_y_continuous(labels = y_label_function) +
    scale_colour_manual(
      values = c(
        "Total" = "#1b9e77",
        "Irrigated" = "#377eb8",
        "Rainfed" = "#e41a1c",
        "January-June" = "#984ea3",
        "July-December" = "#ff7f00"
      ),
      breaks = PALAY_SERIES,
      drop = TRUE
    ) +
    labs(
      title = table_title(index, "2.5"),
      subtitle = "Top-level series across 2015-2019, Philippines",
      x = "Year",
      y = "Value (unit per panel)",
      colour = NULL,
      caption = "Source: PSA, Selected Statistics on Agriculture 2020."
    ) +
    THEME_PLOT +
    theme(
      legend.position = "bottom",
      axis.text.x = element_text(angle = 45, hjust = 1, size = 8)
    ) +
    guides(colour = guide_legend(nrow = 1))
}

FIGURE_SPECS <- list(
  "2.1" = list(
    file = "fig_2.1_production_volume.png",
    build = plot_2_1,
    width = 10,
    height = 6.5
  ),
  "2.3" = list(
    file = "fig_2.3_value_of_production.png",
    build = plot_2_3,
    width = 10,
    height = 6.5
  ),
  "2.5" = list(
    file = "fig_2.5_palay_ecosystem_semester.png",
    build = plot_2_5,
    width = 13,
    height = 5.5
  )
)

main <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  selected <- if (length(args) > 0) args else PLOT_IDS
  unknown <- setdiff(selected, PLOT_IDS)
  if (length(unknown) > 0) {
    stop(sprintf(
      "Unknown or unsupported plot id(s): %s (available: %s)",
      paste(unknown, collapse = ", "), paste(PLOT_IDS, collapse = ", ")
    ), call. = FALSE)
  }

  inputs <- read_clean_data()
  validate_inputs(inputs$data, inputs$index, needed_tables = selected)
  dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)

  for (id in selected) {
    spec <- FIGURE_SPECS[[id]]
    p <- spec$build(inputs$data, inputs$index)
    out_file <- file.path(OUT_DIR, spec$file)
    ggsave(
      filename = out_file,
      plot = p,
      width = spec$width,
      height = spec$height,
      units = "in",
      dpi = 300,
      bg = "white"
    )
    cat(sprintf("[%s] wrote %s\n", id, out_file))
  }
  cat(sprintf("Done: wrote %d figure(s) to %s\n", length(selected), OUT_DIR))
}

main()
