#' Plot a cohort's sampling timeline from LIMS reports
#'
#' Draws one row per subject and one point per collection event (or per
#' aliquot), placed at its collection date, so you can see at a glance how
#' often and how regularly each subject was sampled, which sample types were
#' collected, and when. Each row is labelled with the subject and its
#' number of collection events (or aliquots).
#'
#' `data` is read with [lims_aggregate()], so it can be one or more LIMS
#' reports (paths, a directory or data frames) or the aliquot-level output
#' of [lims_aggregate()]; aliquots listed in more than one report count
#' once.
#'
#' **Points.** With `unit = "collection_event"` (the default), each point is
#' a collection event: one subject, sample type and collection date,
#' however many aliquots it was split into. `size_by_aliquots = TRUE`
#' scales each point by its number of aliquots. With `unit = "aliquot"`,
#' each aliquot is its own point. A collection event whose aliquots differ
#' in the variable shown by colour, shape or panel (for example a swab from
#' which two species were cultured, with `color_var = "microbial_species"`)
#' is drawn as one point for each value. Points from the same subject and
#' day are spread out vertically so that none is hidden.
#'
#' **Colours, shapes and panels.** `color_var`, `shape_var` and `facet_var`
#' take a level or column of the aliquot table: `"sample_type"`,
#' `"aliquot_type"` (e.g. the specimen itself, its DNA, or an isolate),
#' `"microbial_species"` (isolates coloured by species, aliquots without a
#' species in grey), `"study"`, or any other column, such as a subject
#' feature you have joined to the report (treatment arm, outcome). Numeric
#' columns get a continuous colour scale. With a facet, a subject has a row
#' in each panel it has points in.
#'
#' Aliquots whose subject or collection date is missing are left out, with
#' a warning.
#'
#' @param data LIMS report(s), in any form [lims_aggregate()] reads, or the
#'   aliquot-level output of [lims_aggregate()].
#' @param unit `"collection_event"` (the default) or `"aliquot"`: what each
#'   point is, and what each subject's label counts.
#' @param color_var What the point colours show: a level or column (see
#'   Details); `"sample_type"` by default. `NULL` gives each subject its own
#'   colour, with no legend.
#' @param color_label Legend title for the colours. Defaults to the column
#'   name, tidied (`"sample_type"` becomes "Sample type").
#' @param shape_var Optional level or column shown by point shape (at most
#'   five values), e.g. `"aliquot_type"`.
#' @param facet_var Optional level or column to split the timeline into
#'   panels, one above the other, e.g. `"study"` or `"sample_type"`. Each
#'   panel shows only its own subjects, and its height follows their number.
#' @param x_axis What the x axis shows:
#'   \describe{
#'     \item{`"subject-day"` (the default)}{days since each subject's first
#'       collection, so every subject starts at day 0.}
#'     \item{`"study-day"`}{days since the first collection in `data`,
#'       across all subjects, so each subject starts on the day they
#'       entered.}
#'     \item{`"calendar-day"`}{calendar dates.}
#'   }
#'   Can be abbreviated, e.g. `"study"`.
#' @param show_counts If `TRUE` (the default), each subject's label includes
#'   its number of collection events (or aliquots).
#' @param size_by_aliquots If `TRUE`, point size shows each point's number
#'   of aliquots.
#' @param point_size Size of the points (the largest size, with
#'   `size_by_aliquots = TRUE`).
#' @param palette A viridis palette option (`"turbo"`, `"viridis"`,
#'   `"magma"`, ...) for the point colours.
#' @param ... Column arguments passed to [lims_aggregate()] when `data` is
#'   a report, e.g. `subject_col = "Participant"`.
#'
#' @return A ggplot object. Add to or modify it as usual, and save it with
#'   [ggplot2::ggsave()].
#' @seealso [lims_aggregate()], [lims_heatmap()].
#' @export
#' @examples
#' # collection events, coloured by sample type
#' lims_timeline(lims_example("gol"))
#'
#' # both studies, one panel each, on the calendar
#' lims_timeline(lims_example(), facet_var = "study",
#'               x_axis = "calendar-day")
#'
#' # sized by number of aliquots
#' lims_timeline(lims_example("facemdro"), size_by_aliquots = TRUE)
#'
#' # isolates with a species, coloured by species
#' fac <- lims_aggregate(lims_example("facemdro"))
#' lims_timeline(fac[!is.na(fac$microbial_species), ], unit = "aliquot",
#'               color_var = "microbial_species")
lims_timeline <- function(data, unit = c("collection_event", "aliquot"),
                          color_var = "sample_type", color_label = NULL,
                          shape_var = NULL, facet_var = NULL,
                          x_axis = c("subject-day", "study-day",
                                     "calendar-day"),
                          show_counts = TRUE, size_by_aliquots = FALSE,
                          point_size = 3, palette = "turbo", ...) {
  unit <- match.arg(unit)
  x_axis <- match.arg(x_axis)
  check_string(color_var, "color_var", null_ok = TRUE)
  check_string(color_label, "color_label", null_ok = TRUE)
  check_string(shape_var, "shape_var", null_ok = TRUE)
  check_string(facet_var, "facet_var", null_ok = TRUE)
  check_flag(show_counts, "show_counts")
  check_flag(size_by_aliquots, "size_by_aliquots")
  check_string(palette, "palette")

  a <- lims_aliquots(data, ...)
  used <- c(color_var, shape_var, facet_var)
  if ("microbial_species" %in% used && all(is.na(a$microbial_species))) {
    stop("No microbial species data in the report(s) (the report has no ",
         "`Microbial Species`, or it is empty; set `species_col`).",
         call. = FALSE)
  }
  dropped <- is.na(a$.subject_key) | is.na(a$collection_date)
  if (any(dropped)) {
    warning(sum(dropped), " aliquot(s) with a missing subject or ",
            "collection date were left out.", call. = FALSE)
    a <- a[!dropped, ]
  }
  if (nrow(a) == 0) {
    stop("No aliquots with both a subject and a collection date.",
         call. = FALSE)
  }
  timeline_values <- function(var, arg) {
    if (is.null(var)) return(rep(NA, nrow(a)))
    col <- level_column(a, var, arg)
    x <- a[[col]]
    if (inherits(x, c("Date", "POSIXt"))) x <- format(as_date(x))
    x
  }
  d <- tibble::tibble(
    subject = a$.subject_key,
    label = a$.subject_label,
    date = a$collection_date,
    unit = if (unit == "aliquot") a$specimen_id else a$.event_key,
    specimen = a$specimen_id,
    colour = timeline_values(color_var, "color_var"),
    shape = timeline_values(shape_var, "shape_var"),
    facet = if (is.null(facet_var)) "all" else
      timeline_values(facet_var, "facet_var")
  )
  d$facet <- order_factor(d$facet)
  if (!is.null(shape_var)) {
    d$shape <- order_factor(d$shape)
    if (nlevels(d$shape) > 5) {
      stop("`shape_var` has ", nlevels(d$shape), " values; shapes can show ",
           "at most 5. Use `color_var` or `facet_var` instead.",
           call. = FALSE)
    }
  }

  # one point per unit and colour, shape and panel value
  pts <- dplyr::summarise(
    d,
    n_aliquots = dplyr::n_distinct(.data$specimen),
    .by = c("subject", "label", "date", "unit", "colour", "shape", "facet")
  )
  pts <- dplyr::mutate(
    pts,
    first = min(.data$date),
    day = as.numeric(.data$date - .data$first),
    .by = "subject"
  )
  pts <- dplyr::mutate(pts, n = dplyr::n_distinct(.data$unit),
                       .by = c("subject", "facet"))
  noun <- if (unit == "aliquot") "aliquots" else "collection events"
  pts$row_label <- if (show_counts) {
    paste0(pts$label, "<br>(", pts$n, " ", plural_noun(pts$n, noun), ")")
  } else {
    pts$label
  }
  pts$x <- switch(x_axis,
    "subject-day" = pts$day,
    "study-day" = as.numeric(pts$date - min(pts$date)),
    "calendar-day" = pts$date
  )

  # One row per subject and panel, numbered from the bottom of the last
  # panel up, so that within each panel subjects run top to bottom by first
  # collection, then name.
  rows <- dplyr::distinct(pts, .data$facet, .data$row_label, .data$first,
                          .data$label, .data$subject)
  rows <- rows[order(rows$facet, rows$first, rows$label), ]
  rows$row <- rev(seq_len(nrow(rows)))
  pts <- dplyr::left_join(pts, rows[c("facet", "subject", "row")],
                          by = c("facet", "subject"))
  # spread points from the same subject and day vertically
  pts <- pts[order(-pts$row, pts$x, as.character(pts$colour),
                   as.character(pts$shape), pts$unit), ]
  pts <- dplyr::mutate(
    pts,
    y = .data$row +
      (dplyr::row_number() - (dplyr::n() + 1) / 2) *
      min(0.15, 0.6 / dplyr::n()),
    .by = c("row", "x")
  )
  bounds <- tibble::tibble(
    facet = rep(rows$facet, 2),
    y = c(rows$row - 0.5, rows$row + 0.5)
  )

  colour_by <- if (is.null(color_var)) "subject" else "colour"
  species <- identical(color_var, "microbial_species")
  if (colour_by == "colour" && !is.numeric(pts$colour)) {
    pts$colour <- if (species) as.character(pts$colour) else
      order_factor(pts$colour)
  }
  aes_point <- ggplot2::aes(fill = .data[[colour_by]])
  if (!is.null(shape_var)) aes_point$shape <- quote(.data$shape)
  if (size_by_aliquots) aes_point$size <- quote(.data$n_aliquots)

  p <- ggplot2::ggplot(pts, ggplot2::aes(x = .data$x, y = .data$y)) +
    ggplot2::geom_blank(data = bounds, ggplot2::aes(y = .data$y),
                        inherit.aes = FALSE) +
    ggplot2::scale_y_continuous(breaks = rows$row, labels = rows$row_label,
                                expand = c(0, 0))
  point_args <- list(mapping = aes_point, colour = "black")
  if (is.null(shape_var)) point_args$shape <- 21
  if (!size_by_aliquots) point_args$size <- point_size
  p <- p + do.call(ggplot2::geom_point, point_args)
  if (!is.null(shape_var)) {
    p <- p + ggplot2::scale_shape_manual(
      values = stats::setNames(c(21, 24, 22, 23, 25)[seq_len(
        nlevels(pts$shape))], levels(pts$shape))
    )
  }
  if (size_by_aliquots) {
    p <- p + ggplot2::scale_size_area(
      max_size = point_size * 1.6,
      breaks = function(lims) unique(pmax(1, round(pretty(lims, n = 3))))
    )
  }
  if (!is.null(facet_var)) {
    p <- p + facet_rows()
  }
  p <- p + if (colour_by == "subject") {
    subjects <- sort(unique(pts$subject))
    ggplot2::scale_fill_manual(
      values = stats::setNames(scales_viridis(length(subjects), palette),
                               subjects),
      guide = "none"
    )
  } else if (species) {
    species_scale(pts$colour, palette)
  } else if (is.numeric(pts$colour)) {
    ggplot2::scale_fill_viridis_c(option = palette, end = 0.9,
                                  na.value = "grey60")
  } else {
    ggplot2::scale_fill_viridis_d(option = palette, end = 0.9,
                                  na.value = "grey60")
  }
  if (colour_by != "subject") {
    n_fill <- length(unique(pts$colour))
    p <- p + ggplot2::guides(
      fill = if (is.numeric(pts$colour)) {
        ggplot2::guide_colourbar(order = 1)
      } else {
        ggplot2::guide_legend(override.aes = list(shape = 21, size = 3),
                              order = 1,
                              nrow = if (n_fill > 4) ceiling(n_fill / 3))
      }
    )
  }
  has_legend <- colour_by != "subject" || !is.null(shape_var) ||
    size_by_aliquots
  p +
    ggplot2::labs(
      x = switch(x_axis,
        "subject-day" = "Days since subject's first collection",
        "study-day" = "Days since study's first collection",
        "calendar-day" = "Collection date"
      ),
      y = NULL,
      fill = if (colour_by == "subject") NULL else
        color_label %||% if (species) "Microbial species" else
          pretty_name(color_var),
      shape = if (!is.null(shape_var)) pretty_name(shape_var),
      size = if (size_by_aliquots) "Aliquots"
    ) +
    ggplot2::theme_bw() +
    ggplot2::theme(
      legend.position = if (has_legend) "bottom" else "none",
      # room for a date label at the right end of the axis
      plot.margin = ggplot2::margin(5.5, 20, 5.5, 5.5),
      legend.box = "vertical",
      legend.title.position = "top",
      legend.text = ggtext::element_markdown(),
      panel.grid.major.y = ggplot2::element_line(linewidth = 1,
                                                 colour = "grey"),
      panel.grid.minor.y = ggplot2::element_blank(),
      panel.grid.major.x = ggplot2::element_blank(),
      panel.grid.minor.x = ggplot2::element_blank(),
      panel.border = ggplot2::element_blank(),
      axis.line.x = ggplot2::element_line(linewidth = 0.5, colour = "black"),
      axis.ticks.x = ggplot2::element_line(linewidth = 0.5, colour = "black"),
      axis.ticks.y = ggplot2::element_blank(),
      axis.text.x = ggplot2::element_text(colour = "black"),
      axis.text.y = ggtext::element_markdown(colour = "black"),
      strip.background = ggplot2::element_blank(),
      strip.text = ggplot2::element_text(colour = "black", hjust = 0,
                                         face = "bold")
    )
}

# Internal helpers -----------------------------------------------------------

# Fill scale for species: viridis colours for the species (in italics),
# grey for aliquots without one.
species_scale <- function(species, palette) {
  sp <- sort(unique(species[!is.na(species)]))
  values <- scales_viridis(max(1, length(sp)), palette)[seq_along(sp)]
  names(values) <- sp
  ggplot2::scale_fill_manual(
    values = values, na.value = "grey80", na.translate = TRUE,
    breaks = c(sp, NA),
    labels = function(x) ifelse(is.na(x), "No species", md_italic(x))
  )
}

# One column of panels, with free y scales. Where ggplot2 supports it
# (>= 3.5.2), panel heights follow their number of rows.
facet_rows <- function() {
  args <- list(facets = ggplot2::vars(.data$facet), ncol = 1,
               scales = "free_y")
  if ("space" %in% names(formals(ggplot2::facet_wrap))) {
    args$space <- "free_y"
  }
  do.call(ggplot2::facet_wrap, args)
}
