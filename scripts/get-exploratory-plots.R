#!/usr/bin/env Rscript

# Exploratory Palay figures for framing the Rice Tariffication Law (RTL), 2015-2021.
# Usage: Rscript scripts/get-exploratory-plots.R

suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
})
source("scripts/shared-constants.R")

DATA_PATH <- "data/clean/combined/psa_crops_2015_2021.csv"
SSA2020_PATH <- "data/clean/ssa2020/ssa2020_all.csv"
SSAF2022_PATH <- "data/clean/ssaf2022/ssaf2022_all.csv"
OUT_DIR <- "output/figures/combined"

YEARS <- 2015:2021
OVERLAP_YEARS <- 2017:2019
RTL_YEAR <- 2019L

PALAY_UNITS <- c(
  "Production" = "million mt",
  "Area Harvested" = "million ha",
  "Yield Per Hectare" = "mt"
)
METRIC_LABELS <- c(
  "Production" = "Production",
  "Area Harvested" = "Area harvested",
  "Yield Per Hectare" = "Yield per hectare"
)
CAPTION_RTL <- paste(
  "Exploratory only; no causal claim. RTL took effect March 2019 (2019 is a partial year);",
  "2020-2021 include COVID-19 and weather shocks.",
  sep = "\n"
)
CAPTION_SOURCE_MERGED <- paste(
  "Source: PSA SSA 2020 (2015-2016) and SSAF 2022 (2017-2021 merged);",
  "overlapping years use revised SSAF values (see data/clean/combined/_revisions.csv)."
)
CAPTION_MERGED <- paste(CAPTION_RTL, CAPTION_SOURCE_MERGED, sep = "\n")

PLOT_THEME <- theme_minimal(base_size = 10) +
  theme(
    panel.grid.minor = element_blank(),
    panel.grid.major.x = element_blank(),
    strip.text = element_text(face = "bold", hjust = 0),
    plot.title.position = "plot",
    plot.title = element_text(face = "bold", size = 13),
    plot.subtitle = element_text(colour = "grey30", size = 9),
    plot.caption = element_text(colour = "grey40", size = 8),
    axis.title = element_text(size = 9),
    plot.margin = margin(12, 16, 12, 12),
    legend.position = "bottom"
  )

assert <- function(ok, msg) {
  if (!isTRUE(ok)) stop(msg, call. = FALSE)
  invisible(TRUE)
}

read_tidy <- function(path) {
  assert(file.exists(path), sprintf("Missing clean data: %s", path))
  df <- read.csv(path, check.names = FALSE, stringsAsFactors = FALSE,
    colClasses = c(table_id = "character"))
  required <- c("table_id", "row_group", "item", "column", "value", "unit")
  missing <- setdiff(required, names(df))
  assert(length(missing) == 0,
    sprintf("%s: missing column(s): %s", path, paste(missing, collapse = ", ")))
  year_tables <- c("2.1", "2.2", "2.3", "2.5")
  yr <- rep(NA_integer_, nrow(df))
  has_year <- df$table_id %in% year_tables
  yr[has_year] <- suppressWarnings(as.integer(df$column[has_year]))
  assert(!anyNA(yr[has_year]),
    sprintf("%s: could not parse all year values in year tables", path))
  df$year <- yr
  df
}

validate_years <- function(df, expected_years, ctx) {
  assert(identical(sort(unique(df$year)), sort(expected_years)),
    sprintf("%s: expected years %s, got %s",
      ctx, paste(expected_years, collapse = ", "),
      paste(sort(unique(df$year)), collapse = ", ")))
  invisible(TRUE)
}

validate_palay_top <- function(data) {
  p <- data %>%
    filter(table_id == "2.5", item %in% PALAY_SERIES) %>%
    mutate(year = as.integer(year))

  assert(nrow(p) == length(PALAY_UNITS) * length(PALAY_SERIES) * length(YEARS),
    sprintf("Table 2.5 top-level rows: expected %d, got %d",
      length(PALAY_UNITS) * length(PALAY_SERIES) * length(YEARS), nrow(p)))
  assert(!anyDuplicated(p[c("row_group", "item", "year")]),
    "Table 2.5 top-level has duplicate row_group/item/year rows")
  assert(identical(sort(unique(p$year)), YEARS), "Table 2.5: unexpected year set")
  assert(identical(sort(unique(p$row_group)), sort(names(PALAY_UNITS))),
    "Table 2.5: unexpected row groups")
  assert(identical(sort(unique(p$item)), sort(PALAY_SERIES)),
    "Table 2.5: unexpected top-level Palay items")
  assert(all(is.finite(p$value)), "Table 2.5: missing or non-finite values")

  for (rg in names(PALAY_UNITS)) {
    units <- unique(p$unit[p$row_group == rg])
    assert(identical(units, PALAY_UNITS[[rg]]),
      sprintf("Table 2.5 %s: expected unit '%s', got '%s'",
        rg, PALAY_UNITS[[rg]], paste(units, collapse = ", ")))
  }

  components <- list(c("Irrigated", "Rainfed"), c("January-June", "July-December"))
  for (pair in components) {
    for (rg in c("Production", "Area Harvested")) {
      total <- p %>% filter(row_group == rg, item == "Total") %>%
        select(year, total = value)
      part_a <- p %>% filter(row_group == rg, item == pair[1]) %>%
        select(year, value_a = value)
      part_b <- p %>% filter(row_group == rg, item == pair[2]) %>%
        select(year, value_b = value)
      sums <- total %>%
        inner_join(part_a, by = "year") %>%
        inner_join(part_b, by = "year")
      assert(nrow(sums) == length(YEARS),
        sprintf("Table 2.5 %s: could not check %s + %s", rg, pair[1], pair[2]))
      assert(all(abs(sums$total - (sums$value_a + sums$value_b)) <= 0.02),
        sprintf("Table 2.5 %s: %s + %s does not equal Total",
          rg, pair[1], pair[2]))
    }
  }
  invisible(TRUE)
}

validate_crop_subset <- function(data, table_id, expected_unit) {
  x <- data %>% filter(table_id == !!table_id, item %in% TOP_CROPS)
  assert(nrow(x) == length(TOP_CROPS) * length(YEARS),
    sprintf("Table %s top-five crop rows: expected %d, got %d",
      table_id, length(TOP_CROPS) * length(YEARS), nrow(x)))
  assert(!anyDuplicated(x[c("item", "year")]),
    sprintf("Table %s: duplicate top-five crop/year rows", table_id))
  assert(identical(sort(unique(x$item)), sort(TOP_CROPS)),
    sprintf("Table %s: unexpected top-five crop set", table_id))
  validate_years(x, YEARS, sprintf("Table %s", table_id))
  assert(identical(unique(x$unit), expected_unit),
    sprintf("Table %s: expected unit '%s', got '%s'",
      table_id, expected_unit, paste(unique(x$unit), collapse = ", ")))
  assert(all(is.finite(x$value)) && all(x$value > 0),
    sprintf("Table %s: missing, non-finite, or non-positive values", table_id))
  invisible(TRUE)
}

validate_palay_values <- function(data) {
  for (spec in list(
    list(table_id = "2.1", unit = "'000 mt"),
    list(table_id = "2.2", unit = "'000 has"),
    list(table_id = "2.3", unit = "million pesos, at current prices")
  )) {
    x <- data %>% filter(table_id == spec$table_id, item == "Palay")
    assert(nrow(x) == length(YEARS),
      sprintf("Table %s Palay: expected %d rows, got %d",
        spec$table_id, length(YEARS), nrow(x)))
    validate_years(x, YEARS, sprintf("Table %s Palay", spec$table_id))
    assert(identical(unique(x$unit), spec$unit),
      sprintf("Table %s Palay: expected unit '%s', got '%s'",
        spec$table_id, spec$unit, paste(unique(x$unit), collapse = ", ")))
    assert(all(is.finite(x$value)) && all(x$value > 0),
      sprintf("Table %s Palay: missing, non-finite, or non-positive values",
        spec$table_id))
  }
  invisible(TRUE)
}

rtl_marker <- function() {
  geom_vline(xintercept = RTL_YEAR, linetype = "dashed",
    colour = "grey30", linewidth = 0.4)
}

format_y <- function(x) {
  format(x, big.mark = ",", scientific = FALSE, trim = TRUE, drop0trailing = TRUE)
}

palay_top_data <- function(data) {
  data %>%
    filter(table_id == "2.5", item %in% PALAY_SERIES) %>%
    mutate(year = as.integer(year)) %>%
    select(year, row_group, item, value, unit)
}

make_indexed_trends <- function(palay) {
  d <- palay %>%
    filter(item == "Total", row_group %in% names(METRIC_LABELS))
  base <- d %>% filter(year == min(YEARS)) %>% select(row_group, base = value)
  d <- d %>%
    inner_join(base, by = "row_group") %>%
    mutate(index = 100 * value / base)

  d$metric <- factor(
    unname(METRIC_LABELS[d$row_group]),
    levels = unname(METRIC_LABELS[names(METRIC_LABELS)])
  )
  assert(nrow(d) == length(METRIC_LABELS) * length(YEARS),
    "Indexed trend data: expected 2015-2021 for three metrics")
  assert(all(is.finite(d$index)), "Indexed trend data: non-finite index")

  ggplot(d, aes(x = year, y = index, group = metric, shape = metric, linetype = metric)) +
    geom_hline(yintercept = 100, linetype = "dotted", colour = "grey60", linewidth = 0.4) +
    rtl_marker() +
    geom_line(linewidth = 0.8, colour = "black") +
    geom_point(size = 2, colour = "black") +
    scale_x_continuous(breaks = YEARS) +
    scale_y_continuous(labels = format_y) +
    scale_shape_manual(name = NULL, values = c(16, 17, 15)) +
    scale_linetype_manual(name = NULL, values = c("solid", "dashed", "dotted")) +
    labs(
      title = "Palay production, area, and yield indexed to 2015 = 100",
      subtitle = "Total Palay, Philippines; dotted line marks 2015 = 100; dashed vertical line marks 2019 (RTL effective March 2019)",
      x = "Year",
      y = "Index (2015 = 100)",
      caption = CAPTION_MERGED
    ) +
    PLOT_THEME +
    theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 8)) +
    guides(
      shape = guide_legend(nrow = 1),
      linetype = guide_legend(nrow = 1)
    )
}

make_pre_post_means <- function(palay) {
  d <- palay %>% filter(item == "Total")
  pre <- d %>% filter(year >= 2015, year <= 2018) %>%
    group_by(row_group) %>%
    summarise(pre_mean = mean(value), .groups = "drop")
  post <- d %>% filter(year >= 2020) %>%
    group_by(row_group) %>%
    summarise(post_mean = mean(value), .groups = "drop")
  stats <- pre %>%
    inner_join(post, by = "row_group") %>%
    mutate(pct = 100 * (post_mean / pre_mean - 1))
  assert(nrow(stats) == length(METRIC_LABELS),
    "Pre/post means: expected three Palay metrics")

  panel_labels <- setNames(
    sprintf("%s\npost vs pre mean: %+.1f%%",
      unname(METRIC_LABELS[names(METRIC_LABELS)]),
      stats$pct[match(names(METRIC_LABELS), stats$row_group)]),
    names(METRIC_LABELS)
  )
  stats$panel <- factor(panel_labels[stats$row_group], levels = unname(panel_labels))
  panel_map <- setNames(stats$panel, stats$row_group)

  d$panel <- factor(panel_map[d$row_group], levels = levels(stats$panel))
  d <- d %>% arrange(row_group, year)

  mean_lines <- bind_rows(
    pre %>% transmute(row_group, x = 2015, y = pre_mean,
      kind = "Pre-law mean (2015-2018)"),
    pre %>% transmute(row_group, x = 2018, y = pre_mean,
      kind = "Pre-law mean (2015-2018)"),
    post %>% transmute(row_group, x = 2020, y = post_mean,
      kind = "Post mean (2020-2021)"),
    post %>% transmute(row_group, x = 2021, y = post_mean,
      kind = "Post mean (2020-2021)")
  ) %>% mutate(panel = factor(panel_map[row_group], levels = levels(stats$panel)))

  annual_lines <- d %>%
    transmute(row_group, panel, x = year, y = value, kind = "Annual value")
  line_data <- bind_rows(annual_lines, mean_lines) %>%
    mutate(kind = factor(kind,
      levels = c("Annual value", "Pre-law mean (2015-2018)", "Post mean (2020-2021)")))
  annual_points <- d %>% transmute(panel, x = year, y = value)
  transition <- annual_points %>% filter(x == RTL_YEAR)

  ggplot(line_data, aes(x = x, y = y, group = kind, linetype = kind)) +
    rtl_marker() +
    geom_line(linewidth = 0.8, colour = "black") +
    geom_point(data = annual_points, aes(x = x, y = y),
      inherit.aes = FALSE, shape = 16, size = 1.7, colour = "black") +
    geom_point(data = transition, aes(x = x, y = y),
      inherit.aes = FALSE, shape = 1, size = 3.2, stroke = 1, colour = "black") +
    facet_wrap(~ panel, scales = "free_y", ncol = 3) +
    scale_x_continuous(breaks = YEARS) +
    scale_y_continuous(labels = format_y) +
    scale_linetype_manual(name = NULL, values = c(
      "Annual value" = "solid",
      "Pre-law mean (2015-2018)" = "dashed",
      "Post mean (2020-2021)" = "dotted"
    )) +
    labs(
      title = "Palay pre-law and post-law mean levels",
      subtitle = "Total Palay; pre mean 2015-2018, post mean 2020-2021; 2019 excluded as transition (open circle); dashed vertical line marks 2019 (RTL effective March 2019)",
      x = "Year",
      y = "Value (unit per panel)",
      caption = CAPTION_MERGED
    ) +
    PLOT_THEME +
    theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 8)) +
    guides(linetype = guide_legend(nrow = 1))
}

make_share_plot <- function(palay, pair, title, subtitle) {
  d <- palay %>%
    filter(row_group %in% c("Production", "Area Harvested"),
      item %in% c("Total", pair))
  total <- d %>% filter(item == "Total") %>%
    select(row_group, year, total = value)
  parts <- d %>% filter(item %in% pair) %>%
    inner_join(total, by = c("row_group", "year")) %>%
    mutate(share = 100 * value / total)

  assert(nrow(parts) == 2 * length(YEARS) * 2,
    sprintf("Share data (%s): expected %d rows, got %d",
      title, 2 * length(YEARS) * 2, nrow(parts)))
  assert(all(is.finite(parts$share)) && all(parts$total > 0),
    sprintf("Share data (%s): invalid shares", title))
  assert(all(abs(as.vector(tapply(parts$share, list(parts$row_group, parts$year), sum)) - 100) <= 0.5),
    sprintf("Share data (%s): shares do not sum to ~100", title))

  parts$component <- factor(parts$item, levels = pair)
  parts$panel <- factor(
    ifelse(parts$row_group == "Area Harvested", "Area harvested", "Production"),
    levels = c("Production", "Area harvested")
  )

  ggplot(parts, aes(x = year, y = share, group = component,
    shape = component, linetype = component)) +
    rtl_marker() +
    geom_line(linewidth = 0.8, colour = "black") +
    geom_point(size = 2, colour = "black") +
    facet_wrap(~ panel, ncol = 2) +
    scale_x_continuous(breaks = YEARS) +
    scale_y_continuous(limits = c(0, 100), breaks = seq(0, 100, 20),
      labels = format_y) +
    scale_shape_manual(name = NULL, values = setNames(c(16, 17), pair)) +
    scale_linetype_manual(name = NULL, values = setNames(c("solid", "dashed"), pair)) +
    labs(
      title = title,
      subtitle = subtitle,
      x = "Year",
      y = "Share of national total (%)",
      caption = CAPTION_MERGED
    ) +
    PLOT_THEME +
    theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 8)) +
    guides(
      shape = guide_legend(nrow = 1),
      linetype = guide_legend(nrow = 1)
    )
}

make_implied_unit_value <- function(data) {
  prod <- data %>% filter(table_id == "2.1", item == "Palay") %>%
    select(year, production = value, prod_unit = unit)
  val <- data %>% filter(table_id == "2.3", item == "Palay") %>%
    select(year, value = value, val_unit = unit)
  d <- inner_join(prod, val, by = "year") %>%
    mutate(unit_value = value / production)
  assert(nrow(d) == length(YEARS), "Implied unit value: expected 2015-2021")
  assert(all(d$prod_unit == "'000 mt"), "Implied unit value: unexpected production unit")
  assert(all(d$val_unit == "million pesos, at current prices"),
    "Implied unit value: unexpected value unit")
  assert(all(is.finite(d$unit_value)) && all(d$unit_value > 0),
    "Implied unit value: invalid values")

  ggplot(d, aes(x = year, y = unit_value)) +
    rtl_marker() +
    geom_line(linewidth = 0.9, colour = "black") +
    geom_point(size = 2.2, colour = "black") +
    geom_text(aes(label = sprintf("%.2f", unit_value)), vjust = -0.9,
      size = 2.8, colour = "black") +
    scale_x_continuous(breaks = YEARS) +
    scale_y_continuous(labels = format_y,
      expand = expansion(mult = c(0.06, 0.12))) +
    labs(
      title = "Palay implied nominal unit value",
      subtitle = "Table 2.3 value / Table 2.1 volume = derived nominal PHP/kg proxy; not a farmgate price or inflation-adjusted; dashed line = 2019",
      x = "Year",
      y = "Implied unit value (PHP per kg, current prices)",
      caption = CAPTION_MERGED
    ) +
    PLOT_THEME +
    theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 8))
}

make_crop_change_plot <- function(data) {
  crop_change <- function(table_id, metric_label) {
    x <- data %>% filter(table_id == !!table_id, item %in% TOP_CROPS)
    pre <- x %>% filter(year <= 2018) %>% group_by(item) %>%
      summarise(pre = mean(value), .groups = "drop")
    post <- x %>% filter(year >= 2020) %>% group_by(item) %>%
      summarise(post = mean(value), .groups = "drop")
    pre %>% inner_join(post, by = "item") %>%
      mutate(pct = 100 * (post / pre - 1), metric = metric_label)
  }

  prod <- crop_change("2.1", "Production volume")
  area <- crop_change("2.2", "Area planted/harvested")
  assert(nrow(prod) == length(TOP_CROPS) && nrow(area) == length(TOP_CROPS),
    "Crop change: expected top-five crops")

  crop_order <- prod %>% arrange(pct) %>% pull(item)
  d <- bind_rows(prod, area) %>%
    mutate(crop = factor(item, levels = crop_order),
      metric = factor(metric, levels = c("Production volume", "Area planted/harvested")),
      highlight = factor(ifelse(item == "Palay", "Palay", "Other top-five crops"),
        levels = c("Palay", "Other top-five crops")))

  ggplot(d, aes(x = pct, y = crop)) +
    geom_vline(xintercept = 0, linetype = "dotted", colour = "grey40", linewidth = 0.4) +
    geom_segment(aes(x = 0, xend = pct, y = crop, yend = crop), linewidth = 0.4) +
    geom_point(aes(shape = highlight, size = highlight), colour = "black") +
    facet_wrap(~ metric, ncol = 2, scales = "free_x") +
    scale_shape_manual(name = NULL, values = c(Palay = 17, "Other top-five crops" = 16)) +
    scale_size_manual(name = NULL, values = c(Palay = 3.2, "Other top-five crops" = 2.2)) +
    labs(
      title = "Palay vs other top-five crops: pre-law to post-law change",
      subtitle = "Mean 2020-2021 vs mean 2015-2018; top five crops; Palay highlighted; other crops are context only, not controls; includes COVID-19/weather years",
      x = "Percent change from pre-law mean to post mean",
      y = NULL,
      caption = CAPTION_MERGED
    ) +
    PLOT_THEME +
    theme(legend.position = "bottom")
}

make_vintage_plot <- function(ssa, ssaf) {
  extract <- function(data, table_id, item, row_group = NULL) {
    x <- data %>% filter(table_id == !!table_id, item == !!item)
    if (!is.null(row_group)) x <- x %>% filter(row_group == !!row_group)
    x %>% filter(year %in% OVERLAP_YEARS) %>% select(year, value, unit)
  }

  val_old <- extract(ssa, "2.3", "Palay")
  val_new <- extract(ssaf, "2.3", "Palay")
  prod_old <- extract(ssa, "2.1", "Palay")
  prod_new <- extract(ssaf, "2.1", "Palay")
  assert(nrow(val_old) == 3 && nrow(val_new) == 3 &&
      nrow(prod_old) == 3 && nrow(prod_new) == 3,
    "Vintage plot: expected 2017-2019 Palay rows from both sources")

  uv <- function(val, prod) {
    inner_join(val %>% select(year, value), prod %>% select(year, production = value),
      by = "year") %>%
      mutate(unit_value = value / production)
  }
  uv_old <- uv(val_old, prod_old)
  uv_new <- uv(val_new, prod_new)
  assert(nrow(uv_old) == 3 && nrow(uv_new) == 3,
    "Vintage plot: could not compute implied unit values")

  value_data <- bind_rows(
    val_old %>% transmute(year, value, vintage = "SSA 2020",
      panel = "Value of production\n(million pesos, current prices)"),
    val_new %>% transmute(year, value, vintage = "SSAF 2022",
      panel = "Value of production\n(million pesos, current prices)")
  )
  uv_data <- bind_rows(
    uv_old %>% transmute(year, value = unit_value, vintage = "SSA 2020",
      panel = "Implied unit value\n(PHP per kg, current prices)"),
    uv_new %>% transmute(year, value = unit_value, vintage = "SSAF 2022",
      panel = "Implied unit value\n(PHP per kg, current prices)")
  )
  d <- bind_rows(value_data, uv_data)
  d$vintage <- factor(d$vintage, levels = c("SSA 2020", "SSAF 2022"))
  d$panel <- factor(d$panel, levels = c(
    "Value of production\n(million pesos, current prices)",
    "Implied unit value\n(PHP per kg, current prices)"
  ))

  ggplot(d, aes(x = year, y = value, group = vintage,
    shape = vintage, linetype = vintage)) +
    geom_line(linewidth = 0.8, colour = "black") +
    geom_point(size = 2.2, colour = "black") +
    facet_wrap(~ panel, scales = "free_y", ncol = 2) +
    scale_x_continuous(breaks = OVERLAP_YEARS) +
    scale_y_continuous(labels = format_y) +
    scale_shape_manual(name = NULL, values = c("SSA 2020" = 1, "SSAF 2022" = 17)) +
    scale_linetype_manual(name = NULL, values = c("SSA 2020" = "dashed", "SSAF 2022" = "solid")) +
    labs(
      title = "Palay vintage comparison: SSA 2020 vs SSAF 2022",
      subtitle = "Overlapping 2017-2019; top-level production, area, and yield unchanged; 2019 value and implied unit value revised upward in SSAF 2022",
      x = "Year",
      y = "Value (unit per panel)",
      caption = paste(
        "Source: PSA SSA 2020 and SSAF 2022; revised overlap cells are recorded in data/clean/combined/_revisions.csv.",
        "Exploratory provenance check; no causal claim.",
        sep = "\n"
      )
    ) +
    PLOT_THEME +
    theme(axis.text.x = element_text(angle = 0, hjust = 0.5, size = 8)) +
    guides(
      shape = guide_legend(nrow = 1),
      linetype = guide_legend(nrow = 1)
    )
}

FIGURE_SPECS <- list(
  fig_palay_indexed_trends.png = list(width = 9, height = 5.5),
  fig_palay_pre_post_means.png = list(width = 11, height = 4.8),
  fig_palay_ecosystem_shares.png = list(width = 10, height = 4.8),
  fig_palay_semester_shares.png = list(width = 10, height = 4.8),
  fig_palay_implied_unit_value.png = list(width = 10, height = 5.2),
  fig_palay_vs_crops_change.png = list(width = 10, height = 4.8),
  fig_palay_vintage_revisions.png = list(width = 10, height = 4.8)
)

main <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) > 0) {
    stop(sprintf("Unknown argument(s): %s", paste(args, collapse = " ")), call. = FALSE)
  }

  data <- read_tidy(DATA_PATH)
  ssa <- read_tidy(SSA2020_PATH)
  ssaf <- read_tidy(SSAF2022_PATH)

  validate_palay_top(data)
  validate_crop_subset(data, "2.1", "'000 mt")
  validate_crop_subset(data, "2.2", "'000 has")
  validate_palay_values(data)

  palay <- palay_top_data(data)
  plots <- list(
    fig_palay_indexed_trends.png = make_indexed_trends(palay),
    fig_palay_pre_post_means.png = make_pre_post_means(palay),
    fig_palay_ecosystem_shares.png = make_share_plot(
      palay, c("Irrigated", "Rainfed"),
      "Palay ecosystem shares: irrigated vs rainfed",
      "Shares of national Production and Area harvested; Irrigated + Rainfed = Total; dashed vertical line marks 2019 (RTL effective March 2019)"
    ),
    fig_palay_semester_shares.png = make_share_plot(
      palay, c("January-June", "July-December"),
      "Palay semester shares: January-June vs July-December",
      "Shares of national Production and Area harvested; semesters = Total; dashed vertical line marks 2019 (RTL effective March 2019)"
    ),
    fig_palay_implied_unit_value.png = make_implied_unit_value(data),
    fig_palay_vs_crops_change.png = make_crop_change_plot(data),
    fig_palay_vintage_revisions.png = make_vintage_plot(ssa, ssaf)
  )

  dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)
  for (file in names(plots)) {
    spec <- FIGURE_SPECS[[file]]
    assert(!is.null(spec), sprintf("Missing figure spec: %s", file))
    out_file <- file.path(OUT_DIR, file)
    ggsave(
      filename = out_file,
      plot = plots[[file]],
      width = spec$width,
      height = spec$height,
      units = "in",
      dpi = 300,
      bg = "white"
    )
    cat(sprintf("Wrote %s\n", out_file))
  }
  cat(sprintf("Done: wrote %d exploratory figure(s) to %s\n", length(plots), OUT_DIR))
}

main()
