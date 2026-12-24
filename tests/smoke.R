#!/usr/bin/env Rscript

# Lightweight smoke checks for tracked outputs and CLI behavior.

check <- function(ok, msg) {
  if (!isTRUE(ok)) stop(msg, call. = FALSE)
  invisible(TRUE)
}

read_csv_checked <- function(path, expected_rows, expected_cols) {
  check(file.exists(path), sprintf("Missing file: %s", path))
  df <- read.csv(path, check.names = FALSE, stringsAsFactors = FALSE,
    colClasses = c(table_id = "character"))
  check(
    identical(names(df), expected_cols),
    sprintf("%s: expected columns [%s], got [%s]",
      path, paste(expected_cols, collapse = ", "), paste(names(df), collapse = ", "))
  )
  check(
    nrow(df) == expected_rows,
    sprintf("%s: expected %d rows, got %d", path, expected_rows, nrow(df))
  )
  df
}

run_rscript <- function(args) {
  rscript <- Sys.which("Rscript")
  check(nzchar(rscript), "Rscript not found on PATH")
  status <- system2(rscript, args, stdout = FALSE, stderr = FALSE)
  if (is.null(attr(status, "status"))) status else attr(status, "status")
}

cleanup_subset_dir <- function(path, parent_existed) {
  unlink(path, recursive = TRUE)
  parent <- dirname(path)
  if (!parent_existed && dir.exists(parent) &&
      length(list.files(parent, all.files = TRUE, no.. = TRUE)) == 0L) {
    unlink(parent, recursive = TRUE)
  }
}

main <- function() {
  source_cols <- c(
    "table_id", "row_group", "item", "column",
    "value", "value_raw", "flag", "unit", "source_page"
  )
  combined_cols <- c(
    "source", "table_id", "row_group", "item", "column", "data_year",
    "value", "value_raw", "flag", "unit", "source_page"
  )
  revision_cols <- c(
    "table_id", "row_group", "item", "column", "data_year",
    "ssa2020_value", "ssa2020_value_raw", "ssa2020_flag",
    "ssaf2022_value", "ssaf2022_value_raw", "ssaf2022_flag",
    "value_diff", "changed"
  )

  ssa <- read_csv_checked("data/clean/ssa2020/ssa2020_all.csv", 655L, source_cols)
  ssaf <- read_csv_checked("data/clean/ssaf2022/ssaf2022_all.csv", 640L, source_cols)
  combined <- read_csv_checked("data/clean/combined/psa_crops_2015_2021.csv", 992L, combined_cols)
  revisions <- read_csv_checked("data/clean/combined/_revisions.csv", 288L, revision_cols)

  check(identical(sort(unique(ssa$table_id)), c("2.1", "2.2", "2.3", "2.4", "2.4a", "2.5")),
    "ssa2020: unexpected table IDs")
  check(identical(sort(unique(ssaf$table_id)), c("2.1", "2.2", "2.3", "2.4", "2.5")),
    "ssaf2022: unexpected table IDs")

  expected_counts <- c("2.1" = 161L, "2.2" = 161L, "2.3" = 161L, "2.4" = 240L, "2.4a" = 80L, "2.5" = 189L)
  observed_counts <- as.integer(table(combined$table_id)[names(expected_counts)])
  check(identical(observed_counts, unname(expected_counts)),
    "combined: unexpected value counts per table")
  check(sum(revisions$changed) == 26L, "revisions: expected 26 changed values")
  check(all(table(revisions$table_id) == c("2.1" = 69L, "2.2" = 69L, "2.3" = 69L, "2.5" = 81L)),
    "revisions: unexpected overlap row counts")

  index <- read.csv("data/clean/combined/_index.csv", check.names = FALSE,
    stringsAsFactors = FALSE, colClasses = c(table_id = "character"))
  check(nrow(index) == 6L, "combined index: expected 6 rows")
  check(sum(index$n_values) == 992L, "combined index: expected 992 total values")
  check(sum(index$n_revisions) == 26L, "combined index: expected 26 revisions")

  check(run_rscript(c("scripts/get-data-from-pdf.R", "--source", "not-a-source")) != 0L,
    "get-data CLI accepted unknown source")
  check(run_rscript(c("scripts/merge-clean-data.R", "not-a-table")) != 0L,
    "merge CLI accepted unknown table ID")
  check(run_rscript(c("scripts/get-plot-from-data.R", "--source", "not-a-source")) != 0L,
    "plot CLI accepted unknown source")
  check(run_rscript(c("scripts/get-exploratory-plots.R", "unexpected")) != 0L,
    "exploratory plot CLI accepted unknown argument")
  exploratory_files <- c(
    "fig_palay_indexed_trends.png",
    "fig_palay_pre_post_means.png",
    "fig_palay_ecosystem_shares.png",
    "fig_palay_semester_shares.png",
    "fig_palay_implied_unit_value.png",
    "fig_palay_vs_crops_change.png",
    "fig_palay_vintage_revisions.png"
  )
  exploratory_paths <- file.path("output/figures/combined", exploratory_files)
  backup_dir <- tempfile("smoke-figures-")
  dir.create(backup_dir)
  had_figures <- file.exists(exploratory_paths)
  if (any(had_figures)) {
    file.copy(
      exploratory_paths[had_figures],
      file.path(backup_dir, basename(exploratory_paths[had_figures])),
      overwrite = TRUE
    )
  }
  on.exit({
    if (any(had_figures)) {
      file.copy(
        file.path(backup_dir, basename(exploratory_paths[had_figures])),
        exploratory_paths[had_figures],
        overwrite = TRUE
      )
    }
    if (any(!had_figures)) unlink(exploratory_paths[!had_figures])
    unlink(backup_dir, recursive = TRUE)
  }, add = TRUE)

  check(run_rscript(c("scripts/get-exploratory-plots.R")) == 0L,
    "exploratory plot script failed")
  for (file in exploratory_files) {
    path <- file.path("output/figures/combined", file)
    check(file.exists(path) && file.info(path)$size > 0,
      sprintf("exploratory figure missing or empty: %s", path))
  }

  canonical_paths <- c(
    "data/clean/combined/psa_crops_2015_2021.csv",
    "data/clean/combined/_revisions.csv",
    "data/clean/combined/_index.csv"
  )
  canonical_hashes <- tools::md5sum(canonical_paths)
  subset_dir <- "data/clean/combined/subsets/2.1_2.5"
  if (dir.exists(subset_dir)) {
    stop(sprintf("Remove stale subset directory before smoke checks: %s", subset_dir), call. = FALSE)
  }
  subset_parent_existed <- dir.exists(dirname(subset_dir))
  on.exit(cleanup_subset_dir(subset_dir, subset_parent_existed), add = TRUE)
  check(run_rscript(c("scripts/merge-clean-data.R", "2.1", "2.5")) == 0L,
    "merge subset CLI failed")
  check(file.exists(file.path(subset_dir, "psa_crops_2015_2021.csv")),
    "merge subset output missing")
  subset_data <- read.csv(file.path(subset_dir, "psa_crops_2015_2021.csv"),
    check.names = FALSE, stringsAsFactors = FALSE, colClasses = c(table_id = "character"))
  check(nrow(subset_data) == 350L && setequal(unique(subset_data$table_id), c("2.1", "2.5")),
    "merge subset: unexpected rows or tables")
  subset_revisions <- read.csv(file.path(subset_dir, "_revisions.csv"),
    check.names = FALSE, stringsAsFactors = FALSE, colClasses = c(table_id = "character"))
  check(nrow(subset_revisions) == 150L && sum(subset_revisions$changed) == 1L,
    "merge subset: unexpected revisions")
  check(identical(tools::md5sum(canonical_paths), canonical_hashes),
    "merge subset modified canonical outputs")

  pdf_path <- "data/raw/%28ons-cleared%29_SSAF%202022%20as%20of%2030082022_ONS-signed.pdf"
  extraction_subset_dir <- "data/clean/ssaf2022/subsets/2.5"
  if (!file.exists(pdf_path)) {
    message("Skipping extraction subset smoke check: raw PDF not available")
  } else {
    if (dir.exists(extraction_subset_dir)) {
      stop(sprintf("Remove stale subset directory before smoke checks: %s", extraction_subset_dir), call. = FALSE)
    }
    extraction_parent_existed <- dir.exists(dirname(extraction_subset_dir))
    on.exit(cleanup_subset_dir(extraction_subset_dir, extraction_parent_existed), add = TRUE)
    check(run_rscript(c("scripts/get-data-from-pdf.R", "--source", "ssaf2022", "2.5")) == 0L,
      "extraction subset CLI failed")
    check(file.exists(file.path(extraction_subset_dir, "table_2.5.csv")),
      "extraction subset output missing")
  }

  cat("Smoke checks passed.\n")
  invisible(TRUE)
}

main()
