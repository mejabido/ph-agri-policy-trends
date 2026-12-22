#!/usr/bin/env Rscript

# Merge cleaned PSA crop tables from SSA 2020 (2015-2019) and SSAF 2022 (2017-2021).
# Priority: SSAF 2022 for 2017-2021; SSA 2020 supplies 2015-2016 and its regional
# cross-sections. Overlapping revisions are written to _revisions.csv.
# Usage: Rscript scripts/merge-clean-data.R [table_id ...]

SSA2020_PATH <- "data/clean/ssa2020/ssa2020_all.csv"
SSAF2022_PATH <- "data/clean/ssaf2022/ssaf2022_all.csv"
OUT_DIR <- "data/clean/combined"
COMBINED_FILE <- "psa_crops_2015_2021.csv"
REVISIONS_FILE <- "_revisions.csv"
INDEX_FILE <- "_index.csv"

TIDY_COLUMNS <- c(
  "table_id", "row_group", "item", "column",
  "value", "value_raw", "flag", "unit", "source_page"
)
OUTPUT_COLUMNS <- c(
  "source", "table_id", "row_group", "item", "column", "data_year",
  "value", "value_raw", "flag", "unit", "source_page"
)
REVISION_COLUMNS <- c(
  "table_id", "row_group", "item", "column", "data_year",
  "ssa2020_value", "ssa2020_value_raw", "ssa2020_flag",
  "ssaf2022_value", "ssaf2022_value_raw", "ssaf2022_flag",
  "value_diff", "changed"
)
TABLE_ORDER <- c("2.1", "2.2", "2.3", "2.4", "2.4a", "2.5")
REGION_YEARS <- list(
  ssa2020 = c("2.4" = 2019L, "2.4a" = 2019L),
  ssaf2022 = c("2.4" = 2021L)
)
REQUIRED_TABLES <- list(
  ssa2020 = c("2.1", "2.2", "2.3", "2.4", "2.4a", "2.5"),
  ssaf2022 = c("2.1", "2.2", "2.3", "2.4", "2.5")
)
EXCLUDE_TOTAL_TABLES <- c("2.1", "2.2", "2.3")
EXPECTED_COUNTS <- c(
  "2.1" = 161L, "2.2" = 161L, "2.3" = 161L,
  "2.4" = 240L, "2.4a" = 80L, "2.5" = 189L
)
EXPECTED_OVERLAP_ROWS <- c("2.1" = 69L, "2.2" = 69L, "2.3" = 69L, "2.5" = 81L)
EXPECTED_OVERLAP_CHANGED <- c("2.1" = 0L, "2.2" = 1L, "2.3" = 24L, "2.5" = 1L)
EXPECTED_UNITS <- list(
  "2.1" = "'000 mt",
  "2.2" = "'000 has",
  "2.3" = "million pesos, at current prices",
  "2.4" = c("'000 mt", "%"),
  "2.4a" = c("'000 mt", "%"),
  "2.5" = c("million mt", "million ha", "mt")
)
MERGED_TITLES <- c(
  "2.1" = "Table 2.1 Volume of Production for Selected Crops, Philippines, 2015-2021",
  "2.2" = "Table 2.2 Area Planted/Harvested for Selected Crops, Philippines, 2015-2021",
  "2.3" = "Table 2.3 Value of Crop Production at Current Prices, Philippines, 2015-2021",
  "2.4" = "Table 2.4 Percent Distribution of Major Crops Production by Region, Philippines, 2019 and 2021",
  "2.4a" = "Table 2.4a Major Crops: Percentage Distribution of Production by Region, Philippines, 2019",
  "2.5" = "Table 2.5 Palay: Production, Area Harvested, and Yield Per Hectare, by Ecosystem, and Semester, Philippines, 2015-2021"
)

read_tidy_csv <- function(path) {
  if (!file.exists(path)) {
    stop(sprintf("Clean data not found: %s (run scripts/get-data-from-pdf.R first)", path), call. = FALSE)
  }
  df <- readr::read_csv(
    path,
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
  missing_cols <- setdiff(TIDY_COLUMNS, names(df))
  if (length(missing_cols) > 0) {
    stop(sprintf("%s is missing column(s): %s", path, paste(missing_cols, collapse = ", ")), call. = FALSE)
  }
  as.data.frame(df[TIDY_COLUMNS])
}

prepare_source <- function(df, source) {
  ctx <- sprintf("Source '%s'", source)
  unknown_tables <- setdiff(unique(df$table_id), TABLE_ORDER)
  if (length(unknown_tables) > 0) {
    stop(sprintf("%s: unexpected table id(s): %s", ctx, paste(unknown_tables, collapse = ", ")), call. = FALSE)
  }
  missing_tables <- setdiff(REQUIRED_TABLES[[source]], unique(df$table_id))
  if (length(missing_tables) > 0) {
    stop(sprintf("%s: missing required table(s): %s", ctx, paste(missing_tables, collapse = ", ")), call. = FALSE)
  }

  data_year <- rep(NA_integer_, nrow(df))
  region_tables <- names(REGION_YEARS[[source]])
  for (tb in region_tables) {
    idx <- df$table_id == tb
    if (any(idx)) {
      data_year[idx] <- unname(REGION_YEARS[[source]][[tb]])
    }
  }
  non_region <- !(df$table_id %in% region_tables)
  parsed_year <- suppressWarnings(as.integer(df$column[non_region]))
  if (anyNA(parsed_year)) {
    bad <- unique(df$column[non_region][is.na(parsed_year)])
    stop(sprintf("%s: non-year column value(s) in year tables: %s",
      ctx, paste(bad, collapse = ", ")), call. = FALSE)
  }
  if (any(!parsed_year %in% 2015:2021)) {
    stop(sprintf("%s: data_year outside 2015-2021", ctx), call. = FALSE)
  }
  data_year[non_region] <- parsed_year

  out <- df
  out$source <- source
  out$data_year <- data_year
  out <- out[c("source", TIDY_COLUMNS, "data_year")]

  # Drop the Total rows that SSAF 2022 no longer publishes for 2.1-2.3.
  drop_total <- out$table_id %in% EXCLUDE_TOTAL_TABLES & !is.na(out$item) & out$item == "Total"
  out <- out[!drop_total, , drop = FALSE]
  rownames(out) <- NULL
  out
}

make_key <- function(df) {
  paste(
    df$table_id,
    ifelse(is.na(df$row_group), "", df$row_group),
    df$item,
    df$column,
    df$data_year,
    sep = "\r"
  )
}

build_revisions <- function(old_df, new_df, shared_keys) {
  old_shared <- old_df[match(shared_keys, old_df$key), , drop = FALSE]
  new_shared <- new_df[match(shared_keys, new_df$key), , drop = FALSE]
  both_present <- !is.na(old_shared$value) & !is.na(new_shared$value)
  value_diff <- rep(NA_real_, length(shared_keys))
  value_diff[both_present] <- new_shared$value[both_present] - old_shared$value[both_present]

  old_flag <- ifelse(is.na(old_shared$flag), "", old_shared$flag)
  new_flag <- ifelse(is.na(new_shared$flag), "", new_shared$flag)
  changed <- (is.na(old_shared$value) != is.na(new_shared$value)) |
    (both_present & abs(new_shared$value - old_shared$value) > 1e-8) |
    (old_flag != new_flag)

  out <- data.frame(
    table_id = old_shared$table_id,
    row_group = old_shared$row_group,
    item = old_shared$item,
    column = old_shared$column,
    data_year = old_shared$data_year,
    ssa2020_value = old_shared$value,
    ssa2020_value_raw = old_shared$value_raw,
    ssa2020_flag = old_shared$flag,
    ssaf2022_value = new_shared$value,
    ssaf2022_value_raw = new_shared$value_raw,
    ssaf2022_flag = new_shared$flag,
    value_diff = value_diff,
    changed = changed,
    stringsAsFactors = FALSE
  )
  out[REVISION_COLUMNS]
}

sort_canonical <- function(df) {
  rank_table <- match(df$table_id, TABLE_ORDER)
  row_group_key <- ifelse(is.na(df$row_group), "", df$row_group)
  df[order(rank_table, row_group_key, df$item, df$column, df$data_year), , drop = FALSE]
}

find_row <- function(df, table_id, item, column, data_year, row_group = NA_character_) {
  idx <- df$table_id == table_id &
    df$item == item &
    df$column == column &
    df$data_year == data_year
  if (is.na(row_group)) {
    idx <- idx & is.na(df$row_group)
  } else {
    idx <- idx & !is.na(df$row_group) & df$row_group == row_group
  }
  hit <- which(idx)
  if (length(hit) != 1L) {
    stop(sprintf("Lookup failed for %s / %s / %s / %s / %s: found %d rows",
      table_id, ifelse(is.na(row_group), "NA", row_group), item, column, data_year, length(hit)), call. = FALSE)
  }
  df[hit, , drop = FALSE]
}

find_revision <- function(df, table_id, item, column, data_year, row_group = NA_character_) {
  idx <- df$table_id == table_id &
    df$item == item &
    df$column == column &
    df$data_year == data_year
  if (is.na(row_group)) {
    idx <- idx & is.na(df$row_group)
  } else {
    idx <- idx & !is.na(df$row_group) & df$row_group == row_group
  }
  hit <- which(idx)
  if (length(hit) != 1L) {
    stop(sprintf("Revision lookup failed for %s / %s / %s / %s / %s: found %d rows",
      table_id, ifelse(is.na(row_group), "NA", row_group), item, column, data_year, length(hit)), call. = FALSE)
  }
  df[hit, , drop = FALSE]
}

assert_true <- function(ok, msg) {
  if (!isTRUE(ok)) stop(msg, call. = FALSE)
  invisible(TRUE)
}

assert_value <- function(df, ...) {
  row <- find_row(df, ...)
  invisible(row)
}

validate_merged <- function(canonical, revisions, selected) {
  assert_true(all(OUTPUT_COLUMNS %in% names(canonical)), "Merged data is missing expected columns")
  assert_true(!anyDuplicated(make_key(canonical)), "Merged data has duplicate canonical keys")
  assert_true(all(canonical$source %in% c("ssa2020", "ssaf2022")), "Unexpected source value in merged data")
  assert_true(!anyNA(canonical$data_year), "Missing data_year in merged data")

  for (tb in selected) {
    sub <- canonical[canonical$table_id == tb, , drop = FALSE]
    assert_true(nrow(sub) == EXPECTED_COUNTS[[tb]], sprintf(
      "Table %s: expected %d merged values, got %d", tb, EXPECTED_COUNTS[[tb]], nrow(sub)))
    assert_true(setequal(unique(sub$unit), EXPECTED_UNITS[[tb]]), sprintf(
      "Table %s: units [%s] do not match expected [%s]",
      tb, paste(unique(sub$unit), collapse = ", "), paste(EXPECTED_UNITS[[tb]], collapse = ", ")))
  }

  # Time-series tables have complete 2015-2021 coverage.
  for (tb in intersect(c("2.1", "2.2", "2.3"), selected)) {
    sub <- canonical[canonical$table_id == tb, , drop = FALSE]
    assert_true(setequal(unique(sub$data_year), 2015:2021), sprintf("Table %s: missing years", tb))
    counts_year <- table(sub$data_year)
    assert_true(all(counts_year == 23L), sprintf("Table %s: expected 23 rows per year", tb))
    counts_item <- table(sub$item)
    assert_true(all(counts_item == 7L), sprintf("Table %s: expected 7 years per item", tb))
  }
  if ("2.5" %in% selected) {
    sub <- canonical[canonical$table_id == "2.5", , drop = FALSE]
    assert_true(setequal(unique(sub$data_year), 2015:2021), "Table 2.5: missing years")
    assert_true(all(table(sub$data_year) == 27L), "Table 2.5: expected 27 rows per year")
    assert_true(all(table(interaction(sub$row_group, sub$item, drop = TRUE)) == 7L),
      "Table 2.5: expected 7 years per metric-item series")
    assert_true(sum(sub$item == "Total") == 21L, "Table 2.5: expected Total rows for all 3 metrics and 7 years")
  }
  if ("2.4" %in% selected) {
    sub <- canonical[canonical$table_id == "2.4", , drop = FALSE]
    assert_true(identical(sort(unique(sub$data_year)), c(2019L, 2021L)), "Table 2.4: expected 2019 and 2021")
    assert_true(sum(sub$data_year == 2019L) == 80L, "Table 2.4: expected 80 rows for 2019")
    assert_true(sum(sub$data_year == 2021L) == 160L, "Table 2.4: expected 160 rows for 2021")
    assert_true(length(unique(sub$column[sub$data_year == 2019L])) == 4L,
      "Table 2.4: expected 4 crops for 2019")
    assert_true(length(unique(sub$column[sub$data_year == 2021L])) == 8L,
      "Table 2.4: expected 8 crops for 2021")
  }
  if ("2.4a" %in% selected) {
    sub <- canonical[canonical$table_id == "2.4a", , drop = FALSE]
    assert_true(unique(sub$data_year) == 2019L, "Table 2.4a: expected 2019")
    assert_true(nrow(sub) == 80L, "Table 2.4a: expected 80 rows")
  }

  # Canonical overlap rows must come from the preferred SSAF 2022 vintage.
  overlap_tables <- intersect(names(EXPECTED_OVERLAP_ROWS), selected)
  if (length(overlap_tables) > 0) {
    sub <- canonical[canonical$table_id %in% overlap_tables, , drop = FALSE]
    assert_true(all(sub$source[sub$data_year >= 2017L] == "ssaf2022"),
      "Overlap rows for 2017-2021 should come from ssaf2022")
    if (any(sub$data_year <= 2016L)) {
      assert_true(all(sub$source[sub$data_year <= 2016L] == "ssa2020"),
        "2015-2016 rows should come from ssa2020")
    }
  }
  if ("2.4" %in% selected) {
    sub <- canonical[canonical$table_id == "2.4", , drop = FALSE]
    assert_true(all(sub$source[sub$data_year == 2019L] == "ssa2020"), "Table 2.4 2019 must come from ssa2020")
    assert_true(all(sub$source[sub$data_year == 2021L] == "ssaf2022"), "Table 2.4 2021 must come from ssaf2022")
  }
  if ("2.4a" %in% selected) {
    sub <- canonical[canonical$table_id == "2.4a", , drop = FALSE]
    assert_true(all(sub$source == "ssa2020"), "Table 2.4a must come from ssa2020")
  }

  # Revisions audit checks.
  assert_true(all(REVISION_COLUMNS %in% names(revisions)), "Revisions file is missing expected columns")
  rev_selected <- revisions[revisions$table_id %in% overlap_tables, , drop = FALSE]
  for (tb in overlap_tables) {
    sub <- rev_selected[rev_selected$table_id == tb, , drop = FALSE]
    assert_true(nrow(sub) == EXPECTED_OVERLAP_ROWS[[tb]], sprintf(
      "Table %s: expected %d overlap rows in revisions, got %d", tb, EXPECTED_OVERLAP_ROWS[[tb]], nrow(sub)))
    assert_true(sum(sub$changed) == EXPECTED_OVERLAP_CHANGED[[tb]], sprintf(
      "Table %s: expected %d changed overlap values, got %d", tb, EXPECTED_OVERLAP_CHANGED[[tb]], sum(sub$changed)))
  }
  if (length(overlap_tables) == 0) {
    assert_true(nrow(rev_selected) == 0L, "Unexpected revisions for non-overlapping selection")
  }

  # Known spot checks and vintage precedence.
  check_value <- function(table_id, item, column, data_year, expected, source, row_group = NA_character_) {
    if (!table_id %in% selected) return(invisible(NULL))
    row <- find_row(canonical, table_id, item, column, data_year, row_group)
    assert_true(isTRUE(all.equal(row$value, expected, tolerance = 1e-8)), sprintf(
      "Value check failed: %s %s %s %s expected %s, got %s",
      table_id, item, column, data_year, format(expected), format(row$value)))
    assert_true(identical(row$source, source), sprintf(
      "Source check failed: %s %s %s %s expected %s, got %s",
      table_id, item, column, data_year, source, row$source))
    invisible(NULL)
  }
  check_value("2.1", "Palay", "2015", 2015L, 18149.8, "ssa2020")
  check_value("2.1", "Palay", "2021", 2021L, 19960.2, "ssaf2022")
  check_value("2.2", "Other Crops", "2019", 2019L, 408.6, "ssaf2022")
  check_value("2.3", "Palay", "2019", 2019L, 314445.6, "ssaf2022")
  check_value("2.5", "July-December > Irrigated", "2019", 2019L, 4.45, "ssaf2022", "Yield Per Hectare")
  check_value("2.4", "Philippines", "Palay", 2019L, 18814.8, "ssa2020", "Production")
  check_value("2.4", "Philippines", "Palay", 2021L, 19960.2, "ssaf2022", "Production")
  check_value("2.4a", "Philippines", "Pineapple", 2019L, 2747.9, "ssa2020", "Production")

  if ("2.2" %in% selected) {
    rev <- find_revision(revisions, "2.2", "Other Crops", "2019", 2019L)
    assert_true(isTRUE(all.equal(rev$ssa2020_value, 413.7)) &&
      isTRUE(all.equal(rev$ssaf2022_value, 408.6)) && isTRUE(rev$changed),
      "Revision check failed for 2.2 Other Crops 2019")
  }
  if ("2.3" %in% selected) {
    rev <- find_revision(revisions, "2.3", "Palay", "2019", 2019L)
    assert_true(isTRUE(all.equal(rev$ssa2020_value, 305045.6)) &&
      isTRUE(all.equal(rev$ssaf2022_value, 314445.6)) && isTRUE(rev$changed),
      "Revision check failed for 2.3 Palay 2019")
  }
  if ("2.5" %in% selected) {
    rev <- find_revision(revisions, "2.5", "July-December > Irrigated", "2019", 2019L, "Yield Per Hectare")
    assert_true(isTRUE(all.equal(rev$ssa2020_value, 4.36)) &&
      isTRUE(all.equal(rev$ssaf2022_value, 4.45)) && isTRUE(rev$changed),
      "Revision check failed for 2.5 Yield Per Hectare July-December > Irrigated 2019")
  }

  invisible(TRUE)
}

build_index <- function(canonical, revisions) {
  tables <- TABLE_ORDER[TABLE_ORDER %in% unique(canonical$table_id)]
  rows <- lapply(tables, function(tb) {
    sub <- canonical[canonical$table_id == tb, , drop = FALSE]
    data.frame(
      table_id = tb,
      title = unname(MERGED_TITLES[[tb]]),
      data_years = paste(sort(unique(sub$data_year)), collapse = "; "),
      n_rows = nrow(unique(sub[c("row_group", "item")])),
      n_columns = length(unique(sub$column)),
      n_values = nrow(sub),
      n_flagged = sum(!is.na(sub$flag) & nzchar(sub$flag)),
      units = paste(EXPECTED_UNITS[[tb]], collapse = "; "),
      sources_used = paste(sort(unique(sub$source)), collapse = "; "),
      n_revisions = sum(revisions$changed[revisions$table_id == tb]),
      stringsAsFactors = FALSE
    )
  })
  do.call(rbind, rows)
}

parse_cli_args <- function(args) {
  if (length(args) == 0) {
    return(TABLE_ORDER)
  }
  unknown <- setdiff(args, TABLE_ORDER)
  if (length(unknown) > 0) {
    stop(sprintf("Unknown table id(s): %s (available: %s)",
      paste(unknown, collapse = ", "), paste(TABLE_ORDER, collapse = ", ")), call. = FALSE)
  }
  args
}

main <- function() {
  selected <- parse_cli_args(commandArgs(trailingOnly = TRUE))

  old_df <- prepare_source(read_tidy_csv(SSA2020_PATH), "ssa2020")
  new_df <- prepare_source(read_tidy_csv(SSAF2022_PATH), "ssaf2022")
  old_df$key <- make_key(old_df)
  new_df$key <- make_key(new_df)
  assert_true(!anyDuplicated(old_df$key), "ssa2020 has duplicate canonical keys")
  assert_true(!anyDuplicated(new_df$key), "ssaf2022 has duplicate canonical keys")

  shared_keys <- intersect(old_df$key, new_df$key)
  revisions <- build_revisions(old_df, new_df, shared_keys)

  canonical <- rbind(
    new_df[, OUTPUT_COLUMNS, drop = FALSE],
    old_df[!old_df$key %in% shared_keys, OUTPUT_COLUMNS, drop = FALSE]
  )
  rownames(canonical) <- NULL
  canonical <- sort_canonical(canonical)

  if (!identical(sort(selected), sort(TABLE_ORDER))) {
    canonical <- canonical[canonical$table_id %in% selected, , drop = FALSE]
    revisions <- revisions[revisions$table_id %in% selected, , drop = FALSE]
    rownames(canonical) <- NULL
    rownames(revisions) <- NULL
  }

  validate_merged(canonical, revisions, selected)

  index_df <- build_index(canonical, revisions)

  dir.create(OUT_DIR, recursive = TRUE, showWarnings = FALSE)
  write.csv(canonical, file.path(OUT_DIR, COMBINED_FILE), row.names = FALSE, na = "")
  write.csv(revisions, file.path(OUT_DIR, REVISIONS_FILE), row.names = FALSE, na = "")
  write.csv(index_df, file.path(OUT_DIR, INDEX_FILE), row.names = FALSE, na = "")

  for (tb in unique(index_df$table_id)) {
    row <- index_df[index_df$table_id == tb, , drop = FALSE]
    cat(sprintf("[%s] years: %s | %d values | sources: %s | revisions: %d\n",
      tb, row$data_years, row$n_values, row$sources_used, row$n_revisions))
  }
  cat(sprintf("Merged data: %d values, %d revisions written to %s (%s, %s, %s)\n",
    nrow(canonical), sum(revisions$changed), OUT_DIR, COMBINED_FILE, REVISIONS_FILE, INDEX_FILE))
  cat("Validation checks passed.\n")
  invisible(canonical)
}

main()
