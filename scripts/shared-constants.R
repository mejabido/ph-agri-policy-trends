# Shared crop/Palay definitions, tidy CSV reader, plot helpers, and CLI parser.

TIDY_COLUMNS <- c(
  "table_id", "row_group", "item", "column",
  "value", "value_raw", "flag", "unit", "source_page"
)

CROP_ITEMS <- c(
  "Total", "Palay", "Corn", "Banana", "Coconut", "Mango", "Sugarcane",
  "Pineapple", "Cassava", "Rubber", "Sweet Potato", "Onion", "Eggplant",
  "Coffee", "Tobacco", "Abaca", "Tomato", "Potato", "Ampalaya", "Cabbage",
  "Calamansi", "Mongo", "Cacao", "Other Crops"
)

TOP_CROPS <- c("Sugarcane", "Palay", "Coconut", "Banana", "Corn")
OTHER_CROPS_ITEM <- "Other Crops"
OTHER_CROPS_LABEL <- "Other crops"
MERGED_CROPS <- setdiff(CROP_ITEMS, c("Total", TOP_CROPS, OTHER_CROPS_ITEM))
MERGED_ITEM <- sprintf("Other named crops (%d)", length(MERGED_CROPS))
PALAY_SERIES <- c("Total", "Irrigated", "Rainfed", "January-June", "July-December")

read_tidy_csv <- function(path, missing_hint = NULL) {
  if (!file.exists(path)) {
    msg <- sprintf("Clean data not found: %s", path)
    if (!is.null(missing_hint) && nzchar(missing_hint)) {
      msg <- sprintf("%s (%s)", msg, missing_hint)
    }
    stop(msg, call. = FALSE)
  }
  df <- readr::read_csv(
    path,
    show_col_types = FALSE,
    col_types = readr::cols_only(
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
    stop(sprintf("%s is missing column(s): %s", path, paste(missing_cols, collapse = ", ")),
      call. = FALSE)
  }
  as.data.frame(df[TIDY_COLUMNS])
}

format_axis_number <- function(x) {
  format(x, big.mark = ",", scientific = FALSE, trim = TRUE, drop0trailing = TRUE)
}

plot_theme <- function() {
  ggplot2::theme_minimal(base_size = 10) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major.x = ggplot2::element_blank(),
      strip.text = ggplot2::element_text(face = "bold", hjust = 0),
      plot.title.position = "plot",
      plot.title = ggplot2::element_text(face = "bold", size = 13),
      plot.subtitle = ggplot2::element_text(colour = "grey30", size = 9),
      plot.caption = ggplot2::element_text(colour = "grey40", size = 8),
      axis.title = ggplot2::element_text(size = 9),
      plot.margin = ggplot2::margin(12, 16, 12, 12),
      legend.position = "bottom"
    )
}

parse_source_cli_args <- function(args, valid_sources, default_source,
                                  valid_ids_for_source,
                                  default_ids_for_source = valid_ids_for_source,
                                  id_label = "table id(s)") {
  source <- default_source
  ids <- character()
  i <- 1L
  while (i <= length(args)) {
    arg <- args[[i]]
    if (arg == "--source") {
      if (i == length(args)) {
        stop(sprintf("Option '--source' requires a value (available: %s)",
          paste(valid_sources, collapse = ", ")), call. = FALSE)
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
  if (!source %in% valid_sources) {
    stop(sprintf("Unknown source '%s' (available: %s)",
      source, paste(valid_sources, collapse = ", ")), call. = FALSE)
  }
  valid_ids <- valid_ids_for_source(source)
  selected <- if (length(ids) > 0) unique(ids) else default_ids_for_source(source)
  unknown <- setdiff(selected, valid_ids)
  if (length(unknown) > 0) {
    stop(sprintf("Unknown or unsupported %s for source '%s': %s (available: %s)",
      id_label, source, paste(unknown, collapse = ", "),
      paste(valid_ids, collapse = ", ")), call. = FALSE)
  }
  list(source = source, selected = selected)
}
