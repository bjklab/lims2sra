#' Plot a heatmap of LIMS counts across two levels
#'
#' Counts the distinct aliquots, collection events, subjects (or other
#' units) in every combination of two levels of a LIMS report, and draws
#' the counts as a heatmap with [ggplot2::geom_tile()]: for example, the
#' number of collection events of each sample type (columns) for each
#' subject (rows), or the number of aliquots each subject has at each visit.
#'
#' `rows`, `cols`, `fill` and `facet` take the levels of
#' [lims_aggregate()]:
#' \describe{
#'   \item{`"aliquot"`}{the aliquot barcode (`specimen_id`).}
#'   \item{`"collection_event"`}{a collection event: one subject, sample type
#'     and collection date.}
#'   \item{`"subject"`}{the subject, ordered by first collection date.}
#'   \item{`"sample_type"`, `"collection_date"`, `"microbial_species"`,
#'     `"study"`}{as in [lims_aggregate()].}
#'   \item{`"visit"`}{the subject's 1st, 2nd, ... collection date, to line
#'     subjects up by visit rather than by calendar date.}
#'   \item{`"subject_day"`}{days since the subject's first collection date.}
#' }
#' or any other column of the aliquot table (e.g. `"aliquot_type"`).
#' `fill` sets what is counted in each cell: the number of distinct
#' aliquots, collection events, subjects, sample types, ... (any level or
#' column; missing values are not counted). Cells with nothing in them are
#' drawn in light grey.
#'
#' With `facet`, the heatmap is split into panels, stacked (`facet_direction
#' = "vertical"`, the default, sharing the columns) or side by side
#' (`"horizontal"`, sharing the rows), each showing only its own rows (or
#' columns). For example, `facet = "study"` separates the studies, and
#' `rows = "collection_event", facet = "subject"` gives each subject a
#' panel of its own collection events.
#'
#' Levels are ordered sensibly: subjects by their first collection date,
#' dates and visits in time, collection events by subject and date, factor
#' columns by their levels, and other values alphabetically, with missing
#' values last as "(missing)".
#'
#' @param data LIMS report(s), in any form [lims_aggregate()] reads (paths,
#'   a directory, data frames), or the aliquot-level output of
#'   [lims_aggregate()].
#' @param rows,cols The levels (or columns) for the heatmap's rows and
#'   columns. Default: subjects by sample type.
#' @param fill What to count in each cell. Default: collection events.
#' @param facet Optional level (or column) to split the heatmap into
#'   panels.
#' @param facet_direction `"vertical"` or `"horizontal"`; see Details.
#' @param date_unit Unit to group collection dates into, when
#'   `"collection_date"` is used for `rows`, `cols` or `facet`: `"day"` (the
#'   default), `"week"` (labelled by its Monday), `"month"`, `"quarter"` or
#'   `"year"`.
#' @param show_counts Write the count in each cell? `NULL` (the default)
#'   writes them when there are at most 400 cells.
#' @param palette A viridis palette option (`"viridis"`, `"magma"`,
#'   `"turbo"`, ...) for the fill scale.
#' @param ... Column arguments passed to [lims_aggregate()] when `data` is
#'   a report, e.g. `subject_col = "Participant"`.
#'
#' @return A ggplot object, whose `data` holds the counts (one row per
#'   cell: `facet`, `row`, `col` and `n`).
#' @seealso [lims_aggregate()] for the counts as a table, and
#'   [lims_timeline()].
#' @export
#' @examples
#' reports <- lims_example()
#'
#' # collection events of each sample type, per subject
#' lims_heatmap(reports)
#'
#' # aliquots per subject at each visit, one panel per study
#' lims_heatmap(reports, cols = "visit", fill = "aliquot", facet = "study")
#'
#' # subjects sampled each month, by sample type
#' lims_heatmap(reports, rows = "sample_type", cols = "collection_date",
#'              fill = "subject", date_unit = "month")
#'
#' # what each specimen type was processed into, per subject
#' lims_heatmap(lims_example("facemdro"), rows = "sample_type",
#'              cols = "aliquot_type", fill = "aliquot", facet = "subject")
lims_heatmap <- function(data, rows = "subject", cols = "sample_type",
                         fill = "collection_event", facet = NULL,
                         facet_direction = c("vertical", "horizontal"),
                         date_unit = c("day", "week", "month", "quarter",
                                       "year"),
                         show_counts = NULL, palette = "viridis", ...) {
  check_string(rows, "rows")
  check_string(cols, "cols")
  check_string(fill, "fill")
  check_string(facet, "facet", null_ok = TRUE)
  facet_direction <- match.arg(facet_direction)
  date_unit <- match.arg(date_unit)
  check_flag(show_counts, "show_counts", null_ok = TRUE)
  check_string(palette, "palette")

  d <- lims_aliquots(data, ...)
  used <- c(rows, cols, facet, fill)
  if ("microbial_species" %in% used && all(is.na(d$microbial_species))) {
    stop("No microbial species data in the report(s) (the report has no ",
         "`Microbial Species`, or it is empty; set `species_col`).",
         call. = FALSE)
  }

  row_f <- level_factor(d, rows, "rows", date_unit)
  col_f <- level_factor(d, cols, "cols", date_unit)
  facet_f <- if (is.null(facet)) factor(rep("all", nrow(d))) else
    level_factor(d, facet, "facet", date_unit)
  unit <- count_key(d, fill)

  cells <- data.frame(facet = facet_f, row = row_f, col = col_f,
                      unit = unit)
  counts <- stats::aggregate(
    list(n = cells$unit),
    by = list(facet = cells$facet, row = cells$row, col = cells$col),
    FUN = function(x) length(unique(x[!is.na(x)]))
  )
  # every row x column of each panel, empty cells as NA
  grid <- do.call(rbind, lapply(levels(facet_f), function(f) {
    here <- cells[cells$facet == f, ]
    if (nrow(here) == 0) return(NULL)
    r <- if (is.null(facet) || facet_direction == "vertical")
      unique(here$row) else levels(row_f)
    k <- if (is.null(facet) || facet_direction == "horizontal")
      unique(here$col) else levels(col_f)
    if (is.null(facet)) {
      r <- levels(row_f)
      k <- levels(col_f)
    }
    expand.grid(facet = f, row = as.character(r), col = as.character(k),
                stringsAsFactors = FALSE)
  }))
  counts[] <- lapply(counts, function(x) if (is.factor(x)) as.character(x)
                     else x)
  heat <- merge(grid, counts, by = c("facet", "row", "col"), all.x = TRUE)
  heat$n[!is.na(heat$n) & heat$n == 0] <- NA
  heat$facet <- factor(heat$facet, levels = levels(facet_f))
  heat$row <- factor(heat$row, levels = rev(levels(row_f)))
  heat$col <- factor(heat$col, levels = levels(col_f))
  heat <- tibble::as_tibble(heat[order(heat$facet, heat$row, heat$col), ])

  show_counts <- show_counts %||% (nrow(heat) <= 400)
  max_n <- max(heat$n, na.rm = TRUE)
  heat$text_colour <- ifelse(!is.na(heat$n) & heat$n > max_n / 2 &
                               palette %in% c("viridis", "magma", "inferno",
                                              "plasma", "cividis", "A", "B",
                                              "C", "D", "E"),
                             "black", "white")

  p <- ggplot2::ggplot(heat, ggplot2::aes(x = .data$col, y = .data$row,
                                          fill = .data$n)) +
    ggplot2::geom_tile(colour = "white", linewidth = 0.5) +
    ggplot2::scale_fill_viridis_c(
      option = palette, na.value = "grey92",
      breaks = function(lims) {
        b <- pretty(lims)
        unique(round(b[b == round(b) & b >= lims[1] & b <= lims[2]]))
      }
    ) +
    ggplot2::scale_x_discrete(expand = c(0, 0)) +
    ggplot2::scale_y_discrete(expand = c(0, 0))
  if (show_counts) {
    p <- p + ggplot2::geom_text(
      data = heat[!is.na(heat$n), ],
      ggplot2::aes(label = .data$n, colour = .data$text_colour),
      size = 3
    ) +
      ggplot2::scale_colour_identity()
  }
  if (!is.null(facet)) {
    p <- p + if (facet_direction == "vertical") {
      ggplot2::facet_grid(rows = ggplot2::vars(.data$facet),
                          scales = "free_y", space = "free_y",
                          labeller = ggplot2::label_wrap_gen(width = 15))
    } else {
      ggplot2::facet_grid(cols = ggplot2::vars(.data$facet),
                          scales = "free_x", space = "free_x",
                          labeller = ggplot2::label_wrap_gen(width = 10))
    }
  }
  long_x <- max(nchar(levels(heat$col))) > 3 || nlevels(heat$col) > 12
  p +
    ggplot2::labs(x = level_title(cols, date_unit),
                  y = level_title(rows, date_unit),
                  fill = count_title(fill)) +
    ggplot2::theme_bw() +
    ggplot2::theme(
      panel.grid = ggplot2::element_blank(),
      panel.border = ggplot2::element_blank(),
      axis.ticks = ggplot2::element_blank(),
      axis.text = ggplot2::element_text(colour = "black"),
      axis.text.x = if (long_x) {
        ggplot2::element_text(angle = 45, hjust = 1, vjust = 1,
                              colour = "black")
      } else {
        ggplot2::element_text(colour = "black")
      },
      strip.background = ggplot2::element_blank(),
      strip.text = ggplot2::element_text(colour = "black", face = "bold"),
      strip.clip = "off",
      strip.text.y = ggplot2::element_text(angle = 0, hjust = 0,
                                           colour = "black", face = "bold"),
      legend.position = "right"
    )
}

# Internal helpers -----------------------------------------------------------

level_aliases <- c(aliquot = "specimen_id", subject = "subject_id")

# The aliquot-table column for a level or column name.
level_column <- function(d, level, arg) {
  col <- if (level %in% names(level_aliases)) level_aliases[[level]] else
    level
  if (startsWith(col, ".") || !col %in% names(d)) {
    stop("`", arg, "` must be a level (\"aliquot\", \"collection_event\", ",
         "\"subject\", \"sample_type\", \"collection_date\", ",
         "\"microbial_species\", \"study\", \"visit\", \"subject_day\") or ",
         "a column of the aliquot table; `", level, "` not found.",
         call. = FALSE)
  }
  col
}

# One factor value per aliquot for a level, in a sensible order.
level_factor <- function(d, level, arg, date_unit = "day") {
  col <- level_column(d, level, arg)
  if (col == "subject_id") {
    first <- tapply(as.numeric(d$collection_date), d$.subject_label,
                    function(x) if (all(is.na(x))) Inf else
                      min(x, na.rm = TRUE))
    lev <- names(first)[order(first, names(first))]
    return(order_factor(factor(d$.subject_label, levels = lev)))
  }
  if (col == "collection_event") {
    ord <- order(level_factor(d, "subject", arg), d$collection_date,
                 d$sample_type)
    lev <- unique(d$collection_event[ord])
    return(order_factor(factor(d$collection_event,
                               levels = lev[!is.na(lev)])))
  }
  if (col == "collection_date") {
    return(order_factor(bin_dates(d$collection_date, date_unit)))
  }
  x <- d[[col]]
  if (inherits(x, c("Date", "POSIXt"))) x <- as_date(x)
  order_factor(x)
}

# Dates grouped into units, as an ordered factor of labels.
bin_dates <- function(x, unit) {
  if (unit == "day") {
    start <- x
    label <- format(x)
  } else if (unit == "week") {
    start <- x - (as.integer(format(x, "%u")) - 1)
    label <- format(start)
  } else if (unit == "month") {
    start <- as.Date(format(x, "%Y-%m-01"))
    label <- format(x, "%Y-%m")
  } else if (unit == "quarter") {
    q <- (as.integer(format(x, "%m")) - 1) %/% 3
    start <- as.Date(sprintf("%s-%02d-01", format(x, "%Y"), q * 3 + 1))
    label <- paste0(format(x, "%Y"), " Q", q + 1)
  } else {
    start <- as.Date(format(x, "%Y-01-01"))
    label <- format(x, "%Y")
  }
  lev <- unique(label[order(start)])
  factor(label, levels = lev[!is.na(lev)])
}

# What `fill` counts: one key per aliquot (NA is not counted).
count_key <- function(d, fill) {
  switch(fill,
    aliquot = d$specimen_id,
    collection_event = d$.event_key,
    subject = d$.subject_key,
    {
      col <- level_column(d, fill, "fill")
      as.character(d[[col]])
    }
  )
}

level_title <- function(level, date_unit = "day") {
  switch(level,
    aliquot = "Aliquot",
    subject = "Subject",
    collection_event = "Collection event",
    collection_date = if (date_unit == "day") "Collection date" else
      paste0("Collection ", date_unit),
    subject_day = "Days since subject's first collection",
    pretty_name(level)
  )
}

count_title <- function(fill) {
  switch(fill,
    aliquot = "Aliquots",
    collection_event = "Collection\nevents",
    subject = "Subjects",
    sample_type = "Sample\ntypes",
    collection_date = "Collection\ndates",
    microbial_species = "Species",
    visit = "Visits",
    paste0(pretty_name(fill), "\n(distinct)")
  )
}
