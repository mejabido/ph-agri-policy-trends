#!/usr/bin/env Rscript

# Extract cleaned, tidy tables from PSA Selected Statistics on Agriculture PDFs.
# Scope:
#   - ssa2020 (SA 2020): Tables 2.1-2.5 (including 2.4a), 2015-2019.
#   - ssaf2022 (SAF 2022): Tables 2.1-2.5, 2017-2021.
# Usage: Rscript scripts/get-data-from-pdf.R [--source ssa2020|ssaf2022] [table_id ...]
# Full runs write to data/clean/<source>/; subset runs write to
# data/clean/<source>/subsets/<table-ids>/ without touching canonical outputs.

options(java.parameters = "-Xmx256m")
suppressPackageStartupMessages(library(tabulapdf))
source("scripts/shared-constants.R")

PDF_PATH_SSA2020 <- "data/raw/2_SSA2020_final_signed.pdf"
PDF_PATH_SSAF2022 <- "data/raw/%28ons-cleared%29_SSAF%202022%20as%20of%2030082022_ONS-signed.pdf"

VALUE_SYMBOLS <- c("a/", "-", "---", "..", "\u2014", "\u2013")
YEAR_HEADER <- "Item 2015 2016 2017 2018 2019"
YEAR_HEADER_SSAF2022 <- "Item 2017 2018 2019 2020 2021"
TIDY_COLUMNS <- c(
  "table_id", "row_group", "item", "column",
  "value", "value_raw", "flag", "unit", "source_page"
)

REGION_ITEMS <- c(
  "Philippines", "Luzon", "CAR", "Ilocos Region", "Cagayan Valley",
  "Central Luzon", "CALABARZON", "MIMAROPA Region", "Bicol Region",
  "Visayas", "Western Visayas", "Central Visayas", "Eastern Visayas",
  "Mindanao", "Zamboanga Peninsula", "Northern Mindanao", "Davao Region",
  "SOCCSKSARGEN", "Caraga", "BARMM"
)

REGION_GROUPS <- list(
  Luzon = c(
    "CAR", "Ilocos Region", "Cagayan Valley", "Central Luzon",
    "CALABARZON", "MIMAROPA Region", "Bicol Region"
  ),
  Visayas = c("Western Visayas", "Central Visayas", "Eastern Visayas"),
  Mindanao = c(
    "Zamboanga Peninsula", "Northern Mindanao", "Davao Region",
    "SOCCSKSARGEN", "Caraga", "BARMM"
  )
)

REGION_GROUP_ITEMS <- names(REGION_GROUPS)

GROUPED_25_SRC <- c(
  "Total", "Irrigated", "Rainfed",
  "January-June", "Irrigated", "Rainfed",
  "July-December", "Irrigated", "Rainfed"
)

GROUPED_25_ITEMS <- c(
  PALAY_SERIES[1:3],
  PALAY_SERIES[4], "January-June > Irrigated", "January-June > Rainfed",
  PALAY_SERIES[5], "July-December > Irrigated", "July-December > Rainfed"
)

SSA2020_MANIFEST <- list(
  list(
    table_id = "2.1",
    title = "Table 2.1 Crops: Volume of Production, Philippines, 2015-2019",
    section = "Crops Statistics",
    pages = 16L,
    parse_mode = "years",
    columns = c("2015", "2016", "2017", "2018", "2019"),
    header_line = YEAR_HEADER,
    start_pattern = "^Item 2015 2016 2017 2018 2019$",
    end_pattern = "^Source: PSA$",
    expected_items = CROP_ITEMS,
    expected_unit = "'000 mt"
  ),
  list(
    table_id = "2.2",
    title = "Table 2.2 Crops: Area Planted/Harvested, 1/ Philippines, 2015-2019",
    section = "Crops Statistics",
    pages = 17L,
    parse_mode = "years",
    columns = c("2015", "2016", "2017", "2018", "2019"),
    header_line = YEAR_HEADER,
    start_pattern = "^Item 2015 2016 2017 2018 2019$",
    end_pattern = "^Source: PSA$",
    expected_items = CROP_ITEMS,
    expected_unit = "'000 has"
  ),
  list(
    table_id = "2.3",
    title = "Table 2.3 Crops: Value of Production, Philippines, 2015-2019",
    section = "Crops Statistics",
    pages = 18L,
    parse_mode = "years",
    columns = c("2015", "2016", "2017", "2018", "2019"),
    header_line = YEAR_HEADER,
    start_pattern = "^Item 2015 2016 2017 2018 2019$",
    end_pattern = "^Source: PSA$",
    expected_items = CROP_ITEMS,
    expected_unit = "million pesos, at current prices"
  ),
  list(
    table_id = "2.4",
    title = "Table 2.4 Major Crops: Percentage Distribution of Production by Region, Philippines, 2019",
    section = "Crops Statistics",
    pages = 19L,
    parse_mode = "region",
    columns = c("Palay", "Corn", "Coconut", "Sugarcane"),
    header_line = "Region Palay Corn Coconut Sugarcane",
    start_pattern = "^Philippines",
    include_start = TRUE,
    end_pattern = "^Source: PSA$",
    expected_items = REGION_ITEMS,
    expected_units = c("'000 mt", "%"),
    fixups = character()
  ),
  list(
    table_id = "2.4a",
    title = "Table 2.4a Major Crops: Percentage Distribution of Production by Region, Philippines, 2019",
    section = "Crops Statistics",
    pages = 20L,
    parse_mode = "region",
    columns = c("Pineapple", "Banana", "Mango", "Coffee"),
    header_line = "Region Pineapple Banana Mango Coffee",
    start_pattern = "^Philippines",
    include_start = TRUE,
    end_pattern = "^Source: PSA$",
    expected_items = REGION_ITEMS,
    expected_units = c("'000 mt", "%"),
    fixups = c("Minadanao" = "Mindanao")
  ),
  list(
    table_id = "2.5",
    title = "Table 2.5 Palay: Production, Area Harvested and Yield Per Hectare by Ecosystem and Semester, Philippines, 2015-2019",
    section = "Crops Statistics",
    pages = 21L,
    parse_mode = "grouped_years",
    columns = c("2015", "2016", "2017", "2018", "2019"),
    header_line = YEAR_HEADER,
    start_pattern = "^Item 2015 2016 2017 2018 2019$",
    end_pattern = "^Source: PSA$",
    groups = list(
      list(header = "Production (million mt)", name = "Production", unit = "million mt", n_rows = 9L),
      list(header = "Area Harvested (million ha)", name = "Area Harvested", unit = "million ha", n_rows = 9L),
      list(header = "Yield Per Hectare (mt)", name = "Yield Per Hectare", unit = "mt", n_rows = 9L)
    ),
    group_src = GROUPED_25_SRC,
    group_items = GROUPED_25_ITEMS,
    expected_units = c("million mt", "million ha", "mt")
  )
)

SSAF2022_CROP_ITEMS <- CROP_ITEMS[CROP_ITEMS != "Total"]

SSAF2022_MANIFEST <- list(
  list(
    table_id = "2.1",
    title = "Table 2.1 Volume of Production for Selected Crops, Philippines, 2017-2021",
    section = "Crops Statistics",
    pages = 22L,
    parse_mode = "years",
    columns = c("2017", "2018", "2019", "2020", "2021"),
    header_line = "Crop 2017 2018 2019 2020 2021",
    start_pattern = "^Crop 2017 2018 2019 2020 2021$",
    end_pattern = "^Source: PSA$",
    expected_items = SSAF2022_CROP_ITEMS,
    expected_unit = "'000 mt"
  ),
  list(
    table_id = "2.2",
    title = "Table 2.2 Area Planted/Harvested for Selected Crops, 1/ Philippines, 2017-2021",
    section = "Crops Statistics",
    pages = 23L,
    parse_mode = "years",
    columns = c("2017", "2018", "2019", "2020", "2021"),
    header_line = "Crop 2017 2018 2019 2020 2021",
    start_pattern = "^Crop 2017 2018 2019 2020 2021$",
    end_pattern = "^Source: PSA$",
    expected_items = SSAF2022_CROP_ITEMS,
    expected_unit = "'000 has"
  ),
  list(
    table_id = "2.3",
    title = "Table 2.3 Value of Crop Production at Current Prices, Philippines, 2017-2021",
    section = "Crops Statistics",
    pages = 24L,
    parse_mode = "years",
    columns = c("2017", "2018", "2019", "2020", "2021"),
    header_line = "Commodity 2017 2018 2019 2020 2021",
    start_pattern = "^Commodity 2017 2018 2019 2020 2021$",
    end_pattern = "^Source: PSA$",
    expected_items = SSAF2022_CROP_ITEMS,
    expected_unit = "million pesos, at current prices"
  ),
  list(
    table_id = "2.4",
    title = "Table 2.4 Percent Distribution of Major Crops Production by Region, Philippines, 2021",
    section = "Crops Statistics",
    pages = c(25L, 26L),
    parse_mode = "region",
    columns = c(
      "Palay", "Corn", "Coconut", "Sugarcane",
      "Banana", "Pineapple", "Coffee", "Mango"
    ),
    start_pattern = "^Philippines",
    include_start = TRUE,
    end_pattern = "^Source: PSA$",
    expected_items = REGION_ITEMS,
    expected_units = c("'000 mt", "%"),
    fixups = character(),
    fragments = list(
      list(
        page = 25L,
        title = "Table 2.4 Percent Distribution of Major Crops Production by Region, Philippines, 2021",
        header_line = "Region Palay Corn Coconut Sugarcane",
        columns = c("Palay", "Corn", "Coconut", "Sugarcane"),
        line_fixups = c(
          "MIMAROPA Region 6.1 1.4 5.5 - -" = "MIMAROPA Region 6.1 1.4 5.5 -"
        )
      ),
      list(
        page = 26L,
        title = "Table 2.4 Percent Distribution of Major Crops \u2026 (Continued)",
        header_line = "Region Banana Pineapple Coffee Mango",
        columns = c("Banana", "Pineapple", "Coffee", "Mango")
      )
    )
  ),
  list(
    table_id = "2.5",
    title = "Table 2.5 Palay: Production, Area Harvested, and Yield Per Hectare, by Ecosystem, and Semester, Philippines, 2017-2021",
    section = "Crops Statistics",
    pages = 27L,
    parse_mode = "grouped_years",
    columns = c("2017", "2018", "2019", "2020", "2021"),
    header_line = YEAR_HEADER_SSAF2022,
    start_pattern = "^Item 2017 2018 2019 2020 2021$",
    end_pattern = "^Source: PSA$",
    groups = list(
      list(header = "Production (million mt)", name = "Production", unit = "million mt", n_rows = 9L),
      list(header = "Area Harvested (million ha)", name = "Area Harvested", unit = "million ha", n_rows = 9L),
      list(header = "Yield Per Hectare (mt)", name = "Yield Per Hectare", unit = "mt", n_rows = 9L)
    ),
    group_src = GROUPED_25_SRC,
    group_items = GROUPED_25_ITEMS,
    expected_units = c("million mt", "million ha", "mt")
  )
)

normalize_line <- function(x) {
  x <- gsub("\u00a0", " ", x, fixed = TRUE)
  trimws(gsub("[[:space:]]+", " ", x))
}

read_page_lines <- function(pdf, page) {
  txt <- tabulapdf::extract_text(pdf, pages = page)
  lines <- strsplit(txt, "\n", fixed = TRUE)[[1]]
  lines <- normalize_line(lines)
  lines[nzchar(lines)]
}

table_ctx <- function(spec, pages = spec$pages) {
  sprintf("Table %s (p%s)", spec$table_id, paste(pages, collapse = ", "))
}

extract_data_lines <- function(lines, spec) {
  ctx <- table_ctx(spec)
  start <- which(grepl(spec$start_pattern, lines, perl = TRUE))
  if (length(start) != 1) {
    stop(sprintf("%s: expected 1 data start match, found %d",
      ctx, length(start)), call. = FALSE)
  }
  ends <- which(grepl(spec$end_pattern, lines, perl = TRUE) & seq_along(lines) > start)
  if (length(ends) < 1) {
    stop(sprintf("%s: could not find data end pattern '%s'",
      ctx, spec$end_pattern), call. = FALSE)
  }
  first <- if (isTRUE(spec$include_start)) start else start + 1L
  idx <- seq.int(first, ends[1] - 1L)
  dat <- lines[idx]
  # Drop wrapped footnotes such as "1/ ..." and "a/ Less than ...".
  dat <- dat[!grepl("^([0-9]+|[a-zA-Z])/\\s", dat)]
  if (!is.null(spec$line_fixups)) {
    for (old in names(spec$line_fixups)) {
      hit <- which(dat == old)
      if (length(hit) != 1) {
        stop(sprintf("%s: expected 1 line matching fixup target, found %d: '%s'",
          ctx, length(hit), old), call. = FALSE)
      }
      dat[hit] <- unname(spec$line_fixups[[old]])
    }
  }
  dat
}

parse_value <- function(tok, ctx) {
  tok <- trimws(tok)
  if (!nzchar(tok)) {
    return(list(value = NA_real_, flag = "blank"))
  }
  if (tok %in% VALUE_SYMBOLS) {
    return(list(value = NA_real_, flag = tok))
  }
  cleaned <- gsub(",", "", tok, fixed = TRUE)
  if (grepl("^-?[0-9]+(\\.[0-9]+)?$", cleaned)) {
    return(list(value = as.numeric(cleaned), flag = NA_character_))
  }
  stop(sprintf("Unknown value token '%s' in %s", tok, ctx), call. = FALSE)
}

combine_flags <- function(cell_flag, column_flag) {
  parts <- c(cell_flag, column_flag)
  parts <- parts[!is.na(parts) & nzchar(parts)]
  if (length(parts) == 0L) NA_character_ else paste(parts, collapse = "; ")
}

parse_year_tokens <- function(header_line, spec, ctx) {
  tokens <- strsplit(header_line, " ", fixed = TRUE)[[1]][-1]
  years <- sub("^((19|20)[0-9]{2}).*$", "\\1", tokens)
  annotations <- sub("^(19|20)[0-9]{2}", "", tokens)
  annotations[!nzchar(annotations)] <- NA_character_
  if (!identical(unname(years), spec$columns)) {
    stop(sprintf("%s: header years [%s] do not match manifest columns [%s]",
      ctx, paste(years, collapse = ", "), paste(spec$columns, collapse = ", ")), call. = FALSE)
  }
  annotations
}

validate_header <- function(lines, spec) {
  ctx <- table_ctx(spec)
  found <- which(lines == spec$header_line)
  if (length(found) < 1) {
    stop(sprintf("%s: column header line not found: '%s'", ctx, spec$header_line), call. = FALSE)
  }
  if (spec$parse_mode == "years" || spec$parse_mode == "grouped_years") {
    parse_year_tokens(spec$header_line, spec, ctx)
  } else {
    header_cols <- strsplit(spec$header_line, " ", fixed = TRUE)[[1]][-1]
    if (!identical(header_cols, spec$columns)) {
      stop(sprintf("%s: header columns [%s] do not match manifest columns [%s]",
        ctx, paste(header_cols, collapse = ", "), paste(spec$columns, collapse = ", ")), call. = FALSE)
    }
  }
}

make_row <- function(table_id, row_group, item, column, value, value_raw, flag, unit, source_page) {
  data.frame(
    table_id = table_id,
    row_group = row_group,
    item = item,
    column = column,
    value = value,
    value_raw = value_raw,
    flag = flag,
    unit = unit,
    source_page = as.integer(source_page),
    stringsAsFactors = FALSE
  )
}

parse_years_table <- function(lines, spec, page, column_flags = NULL) {
  ctx <- table_ctx(spec, page)
  if (length(lines) != length(spec$expected_items)) {
    stop(sprintf("%s: expected %d data rows, found %d", ctx, length(spec$expected_items), length(lines)), call. = FALSE)
  }
  k <- length(spec$columns)
  if (is.null(column_flags)) column_flags <- rep(NA_character_, k)
  out <- vector("list", length(lines) * k)
  pos <- 0L

  for (i in seq_along(lines)) {
    tokens <- strsplit(lines[i], " ", fixed = TRUE)[[1]]
    if (length(tokens) <= k) {
      stop(sprintf("%s: row %d has too few tokens: '%s'", ctx, i, lines[i]), call. = FALSE)
    }
    vals <- tokens[(length(tokens) - k + 1L):length(tokens)]
    item <- paste(tokens[1:(length(tokens) - k)], collapse = " ")
    if (!identical(item, spec$expected_items[i])) {
      stop(sprintf("%s: row %d expected item '%s', found '%s'",
        ctx, i, spec$expected_items[i], item), call. = FALSE)
    }
    for (j in seq_len(k)) {
      parsed <- parse_value(vals[j], sprintf("%s row '%s' column '%s'", ctx, item, spec$columns[j]))
      pos <- pos + 1L
      out[[pos]] <- make_row(
        spec$table_id, NA_character_, item, spec$columns[j],
        parsed$value, vals[j], combine_flags(parsed$flag, column_flags[j]),
        spec$expected_unit, page
      )
    }
  }
  do.call(rbind, out)
}

parse_region_table <- function(lines, spec, page) {
  ctx <- table_ctx(spec, page)
  if (length(lines) != length(spec$expected_items)) {
    stop(sprintf("%s: expected %d data rows, found %d", ctx, length(spec$expected_items), length(lines)), call. = FALSE)
  }
  k <- length(spec$columns)
  out <- vector("list", length(lines) * k)
  seen <- character()
  pos <- 0L

  for (i in seq_along(lines)) {
    tokens <- strsplit(lines[i], " ", fixed = TRUE)[[1]]
    if (length(tokens) <= k) {
      stop(sprintf("%s: row %d has too few tokens: '%s'", ctx, i, lines[i]), call. = FALSE)
    }
    vals <- tokens[(length(tokens) - k + 1L):length(tokens)]
    label <- paste(tokens[1:(length(tokens) - k)], collapse = " ")

    if (grepl("^Philippines\\s+\\('000 mt\\)$", label)) {
      item <- "Philippines"
      row_group <- "Production"
      unit <- "'000 mt"
    } else if (label %in% REGION_GROUP_ITEMS) {
      item <- label
      row_group <- "Percentage distribution"
      unit <- "%"
    } else if (grepl("\\s+\\(%\\)$", label)) {
      item <- sub("\\s+\\(%\\)$", "", label)
      row_group <- "Percentage distribution"
      unit <- "%"
    } else {
      item <- label
      row_group <- "Percentage distribution"
      unit <- "%"
    }

    if (length(spec$fixups) > 0 && item %in% names(spec$fixups)) {
      item <- unname(spec$fixups[[item]])
    }

    if (!item %in% spec$expected_items) {
      stop(sprintf("%s: unexpected region/item '%s' on line: '%s'", ctx, item, lines[i]), call. = FALSE)
    }
    if (item %in% seen) {
      stop(sprintf("%s: duplicate region/item '%s'", ctx, item), call. = FALSE)
    }
    seen <- c(seen, item)

    for (j in seq_len(k)) {
      parsed <- parse_value(vals[j], sprintf("%s row '%s' column '%s'", ctx, item, spec$columns[j]))
      pos <- pos + 1L
      out[[pos]] <- make_row(
        spec$table_id, row_group, item, spec$columns[j],
        parsed$value, vals[j], parsed$flag, unit, page
      )
    }
  }
  if (!identical(seen, spec$expected_items)) {
    stop(sprintf("%s: region order did not match manifest", ctx), call. = FALSE)
  }
  do.call(rbind, out)
}

parse_grouped_years_table <- function(lines, spec, page, column_flags = NULL) {
  ctx <- table_ctx(spec, page)
  k <- length(spec$columns)
  if (is.null(column_flags)) column_flags <- rep(NA_character_, k)
  group_headers <- vapply(spec$groups, `[[`, character(1), "header")
  out <- list()
  pos <- 0L
  current_group <- NULL
  row_in_group <- 0L
  seen_groups <- character()

  for (line in lines) {
    hdr_idx <- which(group_headers == line)
    if (length(hdr_idx) == 1L) {
      if (!is.null(current_group) && row_in_group != current_group$n_rows) {
        stop(sprintf("%s: group '%s' had %d rows, expected %d",
          ctx, current_group$name, row_in_group, current_group$n_rows), call. = FALSE)
      }
      current_group <- spec$groups[[hdr_idx]]
      seen_groups <- c(seen_groups, current_group$name)
      row_in_group <- 0L
      next
    }
    if (is.null(current_group)) {
      stop(sprintf("%s: data row before first group header: '%s'", ctx, line), call. = FALSE)
    }

    row_in_group <- row_in_group + 1L
    if (row_in_group > current_group$n_rows) {
      stop(sprintf("%s: too many rows in group '%s'", ctx, current_group$name), call. = FALSE)
    }
    tokens <- strsplit(line, " ", fixed = TRUE)[[1]]
    if (length(tokens) <= k) {
      stop(sprintf("%s: too few tokens in line: '%s'", ctx, line), call. = FALSE)
    }
    vals <- tokens[(length(tokens) - k + 1L):length(tokens)]
    src_label <- paste(tokens[1:(length(tokens) - k)], collapse = " ")
    expected_src <- spec$group_src[row_in_group]
    if (!identical(src_label, expected_src)) {
      stop(sprintf("%s: group '%s' row %d expected label '%s', found '%s'",
        ctx, current_group$name, row_in_group, expected_src, src_label), call. = FALSE)
    }
    item <- spec$group_items[row_in_group]

    for (j in seq_len(k)) {
      parsed <- parse_value(vals[j], sprintf("%s row '%s > %s' column '%s'",
        ctx, current_group$name, item, spec$columns[j]))
      row <- make_row(
        spec$table_id, current_group$name, item, spec$columns[j],
        parsed$value, vals[j], combine_flags(parsed$flag, column_flags[j]),
        current_group$unit, page
      )
      pos <- pos + 1L
      out[[pos]] <- row
    }
  }
  if (!is.null(current_group) && row_in_group != current_group$n_rows) {
    stop(sprintf("%s: group '%s' had %d rows, expected %d",
      ctx, current_group$name, row_in_group, current_group$n_rows), call. = FALSE)
  }
  expected_group_names <- vapply(spec$groups, `[[`, character(1), "name")
  if (!identical(seen_groups, expected_group_names)) {
    stop(sprintf("%s: group headers found [%s], expected [%s]",
      ctx, paste(seen_groups, collapse = ", "), paste(expected_group_names, collapse = ", ")), call. = FALSE)
  }
  do.call(rbind, out)
}

parse_single_page_table <- function(pdf, spec) {
  ctx <- table_ctx(spec)
  lines <- read_page_lines(pdf, spec$pages)

  page_text <- paste(lines, collapse = " ")
  if (!grepl(spec$title, page_text, fixed = TRUE)) {
    stop(sprintf("%s: title not found on page: '%s'", ctx, spec$title), call. = FALSE)
  }

  validate_header(lines, spec)
  data_lines <- extract_data_lines(lines, spec)
  column_flags <- NULL
  if (spec$parse_mode %in% c("years", "grouped_years")) {
    column_flags <- parse_year_tokens(spec$header_line, spec, ctx)
  }

  df <- switch(spec$parse_mode,
    years = parse_years_table(data_lines, spec, spec$pages, column_flags),
    region = parse_region_table(data_lines, spec, spec$pages),
    grouped_years = parse_grouped_years_table(data_lines, spec, spec$pages, column_flags),
    stop(sprintf("%s: unknown parse_mode '%s'", ctx, spec$parse_mode), call. = FALSE)
  )
  df <- df[TIDY_COLUMNS]
  rownames(df) <- NULL
  df
}

parse_table <- function(pdf, spec) {
  if (is.null(spec$fragments)) {
    return(parse_single_page_table(pdf, spec))
  }
  parts <- lapply(spec$fragments, function(fragment) {
    frag_spec <- spec
    frag_spec$fragments <- NULL
    for (nm in names(fragment)) {
      frag_spec[[nm]] <- fragment[[nm]]
    }
    frag_spec$pages <- fragment$page
    parse_single_page_table(pdf, frag_spec)
  })
  df <- do.call(rbind, parts)
  rownames(df) <- NULL
  df
}

validate_table <- function(df, spec) {
  ctx <- table_ctx(spec)
  expected_rows <- if (spec$parse_mode == "grouped_years") {
    sum(vapply(spec$groups, `[[`, integer(1), "n_rows"))
  } else {
    length(spec$expected_items)
  }
  expected_values <- expected_rows * length(spec$columns)
  if (nrow(df) != expected_values) {
    stop(sprintf("%s: expected %d values, got %d", ctx, expected_values, nrow(df)), call. = FALSE)
  }
  n_rows <- nrow(unique(df[c("row_group", "item")]))
  if (n_rows != expected_rows) {
    stop(sprintf("%s: expected %d rows, got %d", ctx, expected_rows, n_rows), call. = FALSE)
  }
  if (nrow(unique(df[c("row_group", "item", "column")])) != nrow(df)) {
    stop(sprintf("%s: duplicate table_id/row_group/item/column keys", ctx), call. = FALSE)
  }
  expected_units <- if (!is.null(spec$expected_units)) spec$expected_units else spec$expected_unit
  observed_units <- unique(df$unit)
  if (!all(observed_units %in% expected_units) || !all(expected_units %in% observed_units)) {
    stop(sprintf("%s: units [%s] do not match expected [%s]",
      ctx, paste(observed_units, collapse = ", "), paste(expected_units, collapse = ", ")), call. = FALSE)
  }
  invisible(TRUE)
}

get_cell <- function(df, table_id, row_group, item, column) {
  idx <- df$table_id == table_id & df$item == item & df$column == column
  if (is.na(row_group)) {
    idx <- idx & is.na(df$row_group)
  } else {
    idx <- idx & !is.na(df$row_group) & df$row_group == row_group
  }
  hit <- which(idx)
  if (length(hit) != 1L) {
    stop(sprintf("Validation lookup failed for table %s / %s / %s / %s: found %d rows",
      table_id, ifelse(is.na(row_group), "NA", row_group), item, column, length(hit)), call. = FALSE)
  }
  df[hit, , drop = FALSE]
}

assert_cell <- function(df, table_id, row_group, item, column, expected, flag = NULL) {
  cell <- get_cell(df, table_id, row_group, item, column)
  actual <- cell$value
  if (is.na(expected)) {
    if (!is.na(actual)) {
      stop(sprintf("Known-value assertion failed: table %s %s/%s/%s expected NA, got %s",
        table_id, ifelse(is.na(row_group), "", row_group), item, column, format(actual)), call. = FALSE)
    }
    if (!is.null(flag) && !identical(cell$flag, flag)) {
      stop(sprintf("Flag assertion failed: table %s %s/%s/%s expected flag '%s', got '%s'",
        table_id, ifelse(is.na(row_group), "", row_group), item, column, flag, cell$flag), call. = FALSE)
    }
  } else if (is.na(actual) || !isTRUE(all.equal(actual, expected, tolerance = 1e-8))) {
    stop(sprintf("Known-value assertion failed: table %s %s/%s/%s expected %s, got %s",
      table_id, ifelse(is.na(row_group), "", row_group), item, column,
      format(expected), ifelse(is.na(actual), "NA", format(actual))), call. = FALSE)
  }
  invisible(TRUE)
}

assert_known_values <- function(all_df, checks) {
  present <- unique(all_df$table_id)
  for (chk in checks) {
    if (!chk[[1]] %in% present) next
    assert_cell(all_df, chk[[1]], chk[[2]], chk[[3]], chk[[4]], chk[[5]], chk[[6]])
  }
  invisible(TRUE)
}

assert_region_philippines_matches <- function(all_df, table_ids, year) {
  present <- unique(all_df$table_id)
  for (tbl in table_ids) {
    if (!all(c(tbl, "2.1") %in% present)) next
    crops <- unique(all_df$column[all_df$table_id == tbl])
    for (crop in crops) {
      ph <- get_cell(all_df, tbl, "Production", "Philippines", crop)$value
      ref <- get_cell(all_df, "2.1", NA_character_, crop, year)$value
      if (!isTRUE(all.equal(ph, ref, tolerance = 1e-8))) {
        stop(sprintf("Cross-table check failed: table %s Philippines %s = %s, but Table 2.1 %s %s = %s",
          tbl, crop, format(ph), crop, year, format(ref)), call. = FALSE)
      }
    }
  }
  invisible(TRUE)
}

assert_region_percentage_sums <- function(all_df, table_ids) {
  present <- unique(all_df$table_id)
  for (tbl in table_ids) {
    if (!tbl %in% present) next
    sub <- all_df[
      all_df$table_id == tbl &
        all_df$row_group == "Percentage distribution" &
        !(all_df$item %in% REGION_GROUP_ITEMS),
    ]
    for (col in unique(sub$column)) {
      vals <- sub$value[sub$column == col]
      if (any(!is.na(vals) & (vals < 0 | vals > 100))) {
        stop(sprintf("Percentage bounds check failed: table %s column %s has values outside [0, 100]",
          tbl, col), call. = FALSE)
      }
      total <- sum(vals, na.rm = TRUE)
      if (abs(total - 100) > 0.5) {
        stop(sprintf("Percentage sum check failed: table %s column %s leaf-region sum = %.2f (expected ~100 +/- 0.5)",
          tbl, col, total), call. = FALSE)
      }
      for (grp in names(REGION_GROUPS)) {
        grp_value <- get_cell(all_df, tbl, "Percentage distribution", grp, col)$value
        leaf_values <- sub$value[sub$column == col & sub$item %in% REGION_GROUPS[[grp]]]
        leaf_sum <- sum(leaf_values, na.rm = TRUE)
        if (is.na(grp_value) || abs(grp_value - leaf_sum) > 0.5) {
          stop(sprintf("Region group check failed: table %s column %s %s = %s, leaf sum = %.2f (expected +/- 0.5)",
            tbl, col, grp, format(grp_value), leaf_sum), call. = FALSE)
        }
      }
    }
  }
  invisible(TRUE)
}

run_known_value_checks_ssa2020 <- function(all_df) {
  checks <- list(
    list("2.1", NA_character_, "Total", "2015", 84324.6, NULL),
    list("2.1", NA_character_, "Palay", "2019", 18814.8, NULL),
    list("2.1", NA_character_, "Other Crops", "2019", 3434.6, NULL),
    list("2.2", NA_character_, "Total", "2015", 13229.2, NULL),
    list("2.2", NA_character_, "Palay", "2019", 4651.5, NULL),
    list("2.3", NA_character_, "Total", "2019", 884441.5, NULL),
    list("2.3", NA_character_, "Palay", "2015", 311981.0, NULL),
    list("2.4", "Production", "Philippines", "Palay", 18814.8, NULL),
    list("2.4", "Percentage distribution", "Luzon", "Palay", 60.7, NULL),
    list("2.4", "Percentage distribution", "CAR", "Coconut", NA_real_, "a/"),
    list("2.4", "Percentage distribution", "MIMAROPA Region", "Sugarcane", NA_real_, "-"),
    list("2.4a", "Production", "Philippines", "Pineapple", 2747.9, NULL),
    list("2.4a", "Percentage distribution", "CAR", "Pineapple", NA_real_, "a/"),
    list("2.4a", "Percentage distribution", "BARMM", "Pineapple", NA_real_, "a/"),
    list("2.5", "Production", "Total", "2019", 18.81, NULL),
    list("2.5", "Production", "January-June > Rainfed", "2019", 1.43, NULL),
    list("2.5", "Production", "July-December > Rainfed", "2019", 2.91, NULL),
    list("2.5", "Area Harvested", "Total", "2019", 4.65, NULL),
    list("2.5", "Yield Per Hectare", "Total", "2015", 3.90, NULL)
  )
  assert_known_values(all_df, checks)
  assert_region_philippines_matches(all_df, c("2.4", "2.4a"), "2019")
  assert_region_percentage_sums(all_df, c("2.4", "2.4a"))
  invisible(TRUE)
}

run_known_value_checks_ssaf2022 <- function(all_df) {
  checks <- list(
    list("2.1", NA_character_, "Palay", "2017", 19276.3, NULL),
    list("2.1", NA_character_, "Corn", "2020", 8118.5, NULL),
    list("2.1", NA_character_, "Palay", "2021", 19960.2, NULL),
    list("2.1", NA_character_, "Other Crops", "2021", 3446.4, NULL),
    list("2.2", NA_character_, "Palay", "2021", 4805.1, NULL),
    list("2.2", NA_character_, "Other Crops", "2019", 408.6, NULL),
    list("2.3", NA_character_, "Palay", "2019", 314445.6, NULL),
    list("2.3", NA_character_, "Palay", "2021", 332769.0, NULL),
    list("2.3", NA_character_, "Mango", "2018", 27032.9, NULL),
    list("2.4", "Production", "Philippines", "Palay", 19960.2, NULL),
    list("2.4", "Production", "Philippines", "Corn", 8300.3, NULL),
    list("2.4", "Production", "Philippines", "Coconut", 14717.3, NULL),
    list("2.4", "Production", "Philippines", "Sugarcane", 26277.4, NULL),
    list("2.4", "Production", "Philippines", "Banana", 9091.3, NULL),
    list("2.4", "Production", "Philippines", "Pineapple", 2860.2, NULL),
    list("2.4", "Production", "Philippines", "Coffee", 60.6, NULL),
    list("2.4", "Production", "Philippines", "Mango", 741.7, NULL),
    list("2.4", "Percentage distribution", "MIMAROPA Region", "Sugarcane", NA_real_, "-"),
    list("2.5", "Production", "Total", "2021", 19.96, NULL),
    list("2.5", "Area Harvested", "Total", "2021", 4.81, NULL),
    list("2.5", "Yield Per Hectare", "Total", "2021", 4.15, NULL)
  )
  assert_known_values(all_df, checks)
  assert_region_philippines_matches(all_df, "2.4", "2021")
  assert_region_percentage_sums(all_df, "2.4")
  invisible(TRUE)
}

summarize_table <- function(df, spec) {
  data.frame(
    table_id = spec$table_id,
    title = spec$title,
    section = spec$section,
    source_pages = paste(spec$pages, collapse = ","),
    parse_mode = spec$parse_mode,
    columns = paste(unique(df$column), collapse = "; "),
    n_rows = nrow(unique(df[c("row_group", "item")])),
    n_columns = length(unique(df$column)),
    n_values = nrow(df),
    n_flagged = sum(!is.na(df$flag) & nzchar(df$flag)),
    units = paste(unique(df$unit), collapse = "; "),
    output_file = sprintf("table_%s.csv", spec$table_id),
    stringsAsFactors = FALSE
  )
}

SOURCES <- list(
  ssa2020 = list(
    pdf_path = PDF_PATH_SSA2020,
    out_dir = "data/clean/ssa2020",
    all_file = "ssa2020_all.csv",
    manifest = SSA2020_MANIFEST,
    run_checks = run_known_value_checks_ssa2020
  ),
  ssaf2022 = list(
    pdf_path = PDF_PATH_SSAF2022,
    out_dir = "data/clean/ssaf2022",
    all_file = "ssaf2022_all.csv",
    manifest = SSAF2022_MANIFEST,
    run_checks = run_known_value_checks_ssaf2022
  )
)

parse_cli_args <- function(args) {
  source <- "ssa2020"
  ids <- character()
  i <- 1L
  while (i <= length(args)) {
    arg <- args[[i]]
    if (arg == "--source") {
      if (i == length(args)) {
        stop("Option '--source' requires a value (ssa2020 or ssaf2022)", call. = FALSE)
      }
      source <- args[[i + 1L]]
      i <- i + 2L
    } else if (grepl("^--source=", arg)) {
      source <- sub("^--source=", "", arg)
      i <- i + 1L
    } else if (grepl("^--", arg)) {
      stop(sprintf("Unknown option: %s", arg), call. = FALSE)
    } else {
      ids <- c(ids, arg)
      i <- i + 1L
    }
  }
  if (!source %in% names(SOURCES)) {
    stop(sprintf("Unknown source '%s' (available: %s)",
      source, paste(names(SOURCES), collapse = ", ")), call. = FALSE)
  }
  cfg <- SOURCES[[source]]
  table_ids <- vapply(cfg$manifest, `[[`, character(1), "table_id")
  selected <- if (length(ids) > 0) ids else table_ids
  unknown <- setdiff(selected, table_ids)
  if (length(unknown) > 0) {
    stop(sprintf("Unknown or unimplemented table id(s) for source '%s': %s",
      source, paste(unknown, collapse = ", ")), call. = FALSE)
  }
  list(source = source, cfg = cfg, selected = selected)
}

main <- function() {
  cli <- parse_cli_args(commandArgs(trailingOnly = TRUE))
  cfg <- cli$cfg
  if (!file.exists(cfg$pdf_path)) {
    stop(sprintf("PDF not found: %s (run from the repository root)", cfg$pdf_path), call. = FALSE)
  }
  specs <- Filter(function(s) s$table_id %in% cli$selected, cfg$manifest)
  all_ids <- vapply(cfg$manifest, `[[`, character(1), "table_id")
  is_subset <- !setequal(cli$selected, all_ids)
  out_dir <- if (is_subset) {
    file.path(cfg$out_dir, "subsets", paste(all_ids[all_ids %in% cli$selected], collapse = "_"))
  } else {
    cfg$out_dir
  }

  parsed <- vector("list", length(specs))
  for (i in seq_along(specs)) {
    spec <- specs[[i]]
    df <- parse_table(cfg$pdf_path, spec)
    validate_table(df, spec)
    parsed[[i]] <- df
    cat(sprintf("[%s] p%s: %d rows x %d columns = %d values (%d flagged)\n",
      spec$table_id, paste(spec$pages, collapse = ","),
      nrow(unique(df[c("row_group", "item")])),
      length(unique(df$column)), nrow(df),
      sum(!is.na(df$flag) & nzchar(df$flag))))
  }

  all_df <- do.call(rbind, parsed)
  rownames(all_df) <- NULL

  cfg$run_checks(all_df)
  cat(sprintf("[%s] Known-value, cross-table, and percentage-sum checks passed.\n", cli$source))

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  for (i in seq_along(specs)) {
    spec <- specs[[i]]
    out_file <- file.path(out_dir, sprintf("table_%s.csv", spec$table_id))
    write.csv(parsed[[i]][TIDY_COLUMNS], out_file, row.names = FALSE, na = "")
  }

  index_df <- do.call(rbind, Map(summarize_table, parsed, specs))
  write.csv(index_df, file.path(out_dir, "_index.csv"), row.names = FALSE, na = "")
  write.csv(all_df[TIDY_COLUMNS], file.path(out_dir, cfg$all_file), row.names = FALSE, na = "")

  cat(sprintf("[%s] Wrote %d table CSV(s), _index.csv, and %s to %s\n",
    cli$source, length(specs), cfg$all_file, out_dir))
  if (is_subset) {
    cat(sprintf("[%s] Subset run; canonical outputs in %s left unchanged.\n", cli$source, cfg$out_dir))
  }
  invisible(all_df)
}

main()
