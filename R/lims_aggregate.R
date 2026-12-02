#' Combine and summarize LIMS sample reports
#'
#' Reads one or more LIMS sample reports (e.g. `IDSampleByStudy_*.xlsx`
#' exports), combines them into one table with one row per aliquot, and
#' optionally summarizes them at a coarser level: collection events,
#' subjects, sample types, collection dates or microbial species, or any
#' combination of these.
#'
#' **Levels.** A LIMS gives each physical aliquot its own barcode
#' (`"Sample"`) and its own report row, so the report's own level is the
#' aliquot. The levels `lims_aggregate()` knows are:
#' \describe{
#'   \item{`"aliquot"` (the default)}{one row per barcode (`specimen_id`):
#'     the combined, cleaned report.}
#'   \item{`"collection_event"`}{one row per unique combination of subject,
#'     sample type and collection date: one specimen collected from one
#'     subject on one day, however many aliquots, extracts or isolates it
#'     was split into.}
#'   \item{`"subject"`}{one row per subject (within study).}
#'   \item{`"sample_type"`}{one row per sample type.}
#'   \item{`"collection_date"`}{one row per collection date.}
#'   \item{`"microbial_species"`}{one row per microbial species, for reports
#'     that record one (e.g. cultured isolates). An error if no report has
#'     any species.}
#'   \item{`"study"`}{one row per study.}
#' }
#' `by` can combine levels, e.g. `by = c("subject", "sample_type")` gives
#' one row for each sample type collected from each subject, and can also
#' name any other column of the aliquot table (e.g. `"aliquot_type"` or
#' `"visit"`).
#'
#' Each summary row counts the distinct aliquots (`n_aliquots`), collection
#' events (`n_collection_events`), subjects (`n_subjects`), sample types
#' (`n_sample_types`), collection dates (`n_collection_dates`) and, when the
#' reports record them, microbial species (`n_microbial_species`) in that
#' row, with its first and last collection dates. Missing values (e.g.
#' aliquots with no species) form their own group, and are not counted as
#' a distinct value.
#'
#' **Sample type.** Laboratory derivatives (DNA, cell lysates, cultured
#' isolates such as "Bacterial Cell Iso") record the specimen they came from
#' in "Original Sample Type". By default (`use_original_type = TRUE`),
#' `sample_type` is that original type where it is filled in, so DNA
#' extracted from a stool sample, and bacteria cultured from it, belong to
#' the same stool collection event as the stool aliquots themselves. The
#' report's own "Sample Type" is kept as `aliquot_type`, and its "Immediate
#' Parent" as `parent_id`. When an aliquot's parent is also in the reports,
#' the aliquot takes its parent's sample type, following the chain back to
#' the specimen: an isolate subcultured from another isolate (whose
#' "Original Sample Type" is itself "Bacterial Cell Iso") then belongs to
#' the swab the first isolate was cultured from.
#'
#' **Several reports.** Reports are stacked; the `report` column records
#' which one each aliquot came from. An aliquot (barcode) listed in more
#' than one report is kept once, with a message, or with a warning if the
#' reports disagree about it.
#'
#' @param reports The LIMS report(s): a path to an `.xlsx`, `.xls`, `.csv`,
#'   `.tsv` or `.txt` file, a vector of paths, a directory (every such file
#'   in it is read), a data frame (e.g. from [readxl::read_excel()]), or a
#'   list of paths and data frames. A list's names, or else the file names,
#'   identify the reports in the `report` column.
#' @param by The level(s) to summarize at; see Details. `"aliquot"` (the
#'   default) returns one row per aliquot.
#' @param specimen_col,subject_col,study_col,type_col,original_type_col,date_col,species_col,parent_col
#'   Report columns holding the aliquot barcode, the subject, the study,
#'   the sample type, the original (parent specimen's) sample type, the
#'   collection date, the microbial species and the barcode of the aliquot
#'   it was derived from. The defaults are the
#'   LabVantage column names. Only `specimen_col` is required; the others
#'   are left missing (`NA`) when a report does not have them. For
#'   `subject_col`, the internal `"Participant"` ID also works.
#' @param use_original_type Use "Original Sample Type", where it is filled
#'   in, as each aliquot's `sample_type`? See Details.
#'
#' @return A tibble. With `by = "aliquot"`, one row per aliquot with the
#'   columns `specimen_id`, `study`, `subject_id`, `sample_type`,
#'   `aliquot_type`, `collection_date` (a `Date`), `microbial_species`,
#'   `collection_event` (a label, "subject | sample type | date"), `visit`
#'   (the subject's 1st, 2nd, ... collection date), `subject_day` (days
#'   since the subject's first collection date) and `report`, followed by
#'   the reports' other columns with snake_case names. Otherwise, one row
#'   per group, with the grouping columns and the counts described in
#'   Details.
#'
#' @seealso [lims_timeline()] and [lims_heatmap()] to plot the result;
#'   [lims_example()] for example reports.
#' @export
#' @examples
#' reports <- lims_example()
#' aliquots <- lims_aggregate(reports)
#' aliquots
#'
#' # one row per collection event: subject, sample type and date
#' lims_aggregate(reports, by = "collection_event")
#'
#' # per subject, and per subject and sample type
#' lims_aggregate(reports, by = "subject")
#' lims_aggregate(reports, by = c("subject", "sample_type"))
#'
#' # isolates by species
#' lims_aggregate(lims_example("facemdro"), by = "microbial_species")
lims_aggregate <- function(reports,
                           by = "aliquot",
                           specimen_col = "Sample",
                           subject_col = "External Participant ID",
                           study_col = "Study",
                           type_col = "Sample Type",
                           original_type_col = "Original Sample Type",
                           date_col = "Collection Date",
                           species_col = "Microbial Species",
                           parent_col = "Immediate Parent",
                           use_original_type = TRUE) {
  if (!is.character(by) || length(by) == 0 || anyNA(by)) {
    stop("`by` must be a character vector of levels or column names.",
         call. = FALSE)
  }
  check_flag(use_original_type, "use_original_type")
  cols <- report_cols(specimen_col, subject_col, study_col, type_col,
                      original_type_col, date_col, species_col, parent_col)

  aliquots <- read_aliquots(reports, cols, use_original_type)

  if ("aliquot" %in% by) {
    if (length(by) > 1) {
      message("`by` includes \"aliquot\", the finest level: returning one ",
              "row per aliquot.")
    }
    return(strip_keys(aliquots))
  }
  summarize_aliquots(aliquots, by)
}

#' Paths to the example LIMS reports installed with lims2sra
#'
#' lims2sra ships subsets of two LabVantage "IDSampleByStudy" exports, from
#' two studies of the Kelly lab:
#' \describe{
#'   \item{`"gol"`}{`ID_GOL_Microbiome`: axilla, groin, perirectal and
#'     stool swabs from the 12 subjects with the most collection dates (436
#'     aliquots, 2 to 9 collection dates each). A study of primary
#'     specimens only.}
#'   \item{`"facemdro"`}{`ID_FACEMDRO`: patients with a history of
#'     multidrug-resistant organism (MDRO) infection and their hospital
#'     rooms. Stool, rectal, perirectal, throat and saliva swabs and
#'     environmental swabs; the bacterial cultures grown from them; and
#'     bacterial isolates, some with their species in "Microbial Species".
#'     Five subjects (1,699 aliquots): four patients and one
#'     environment-only subject. Derivatives record their source in
#'     "Original Sample Type" and "Immediate Parent".}
#' }
#' All aliquots of the chosen subjects are kept. The internal
#' "Participant" ID, "Custodian" and freezer "Location" columns were
#' removed, and collection date-times reduced to dates. The script that made
#' the subsets is in the package's GitHub repository, under `data-raw/`.
#'
#' @param which `"all"` (the default) for both reports, or `"gol"` or
#'   `"facemdro"` for one.
#' @return The file path(s), named by report.
#' @export
#' @examples
#' lims_example()
#' lims_example("facemdro")
lims_example <- function(which = c("all", "gol", "facemdro")) {
  which <- match.arg(which)
  files <- c(gol = "IDSampleByStudy_GOL_Microbiome_subset.xlsx",
             facemdro = "IDSampleByStudy_FACEMDRO_subset.xlsx")
  if (which != "all") files <- files[which]
  vapply(files, function(f) {
    system.file("extdata", f, package = "lims2sra", mustWork = TRUE)
  }, character(1))
}

# Internal helpers -----------------------------------------------------------

# Rows readxl looks at to guess column types (its default is 1000).
excel_guess_max <- 1e6

report_pattern <- "\\.(xlsx|xls|csv|tsv|txt)$"

# A named list of report inputs (paths or data frames).
lims_inputs <- function(reports) {
  if (is.data.frame(reports)) {
    return(list(report = reports))
  }
  if (is.character(reports)) {
    reports <- as.list(reports)
  }
  if (!is.list(reports) || length(reports) == 0) {
    stop("`reports` must be a path, a vector of paths, a directory, a data ",
         "frame, or a list of paths and data frames.", call. = FALSE)
  }
  out <- list()
  for (i in seq_along(reports)) {
    x <- reports[[i]]
    nm <- names(reports)[i]
    if (is.data.frame(x)) {
      out[[length(out) + 1]] <- x
      names(out)[length(out)] <- if (!is.null(nm) && nzchar(nm)) nm else
        paste0("report", i)
      next
    }
    if (!is.character(x) || length(x) != 1 || is.na(x)) {
      stop("Each element of `reports` must be a path or a data frame.",
           call. = FALSE)
    }
    if (dir.exists(x)) {
      files <- list.files(x, pattern = report_pattern, full.names = TRUE,
                          ignore.case = TRUE)
      files <- files[!startsWith(basename(files), "~$")]  # Excel lock files
      if (length(files) == 0) {
        stop("No .xlsx, .xls, .csv, .tsv or .txt files in `", x, "`.",
             call. = FALSE)
      }
      for (f in files) {
        out[[length(out) + 1]] <- f
        names(out)[length(out)] <- basename(f)
      }
      next
    }
    if (!file.exists(x)) {
      stop("File not found: `", x, "`.", call. = FALSE)
    }
    out[[length(out) + 1]] <- x
    names(out)[length(out)] <- if (!is.null(nm) && nzchar(nm)) nm else
      basename(x)
  }
  if (anyDuplicated(names(out))) {
    names(out) <- make.unique(names(out), sep = "_")
  }
  out
}

read_report <- function(x) {
  if (is.data.frame(x)) return(as.data.frame(x, check.names = FALSE))
  if (grepl("\\.xlsx?$", x, ignore.case = TRUE)) {
    # guess column types from every row: sparse columns such as "Microbial
    # Species" may be empty in the first 1000 rows
    out <- readxl::read_excel(x, guess_max = excel_guess_max)
  } else if (grepl("\\.csv$", x, ignore.case = TRUE)) {
    out <- utils::read.csv(x, check.names = FALSE, na.strings = c("", "NA"),
                           colClasses = "character")
  } else if (grepl("\\.(tsv|txt)$", x, ignore.case = TRUE)) {
    out <- utils::read.delim(x, check.names = FALSE,
                             na.strings = c("", "NA"),
                             colClasses = "character")
  } else {
    stop("Cannot read `", x, "`: use an .xlsx, .xls, .csv, .tsv or .txt ",
         "file.", call. = FALSE)
  }
  as.data.frame(out, check.names = FALSE)
}

standard_cols <- c("specimen_id", "study", "subject_id", "sample_type",
                   "aliquot_type", "parent_id", "collection_date", "microbial_species",
                   "collection_event", "visit", "subject_day", "report")

# One report in the standard layout.
standardize_report <- function(x, name, cols, use_original_type) {
  if (!cols$specimen %in% names(x)) {
    # already a lims_aggregate() aliquot table?
    if (all(c("specimen_id", "sample_type", "collection_date") %in%
            names(x))) {
      x <- x[setdiff(names(x), c("collection_event", "visit",
                                 "subject_day"))]
      x <- x[!startsWith(names(x), ".")]
      x$collection_date <- as_date(x$collection_date)
      for (col in c("study", "subject_id", "aliquot_type", "parent_id",
                    "microbial_species")) {
        if (!col %in% names(x)) x[[col]] <- NA_character_
      }
      if (!"report" %in% names(x)) x$report <- name
      return(x)
    }
    stop("Report `", name, "` has no `", cols$specimen, "` column (the ",
         "aliquot barcode; set `specimen_col`).", call. = FALSE)
  }
  get <- function(col) {
    if (is.null(col) || !col %in% names(x)) return(rep(NA, nrow(x)))
    x[[col]]
  }
  text <- function(v) {
    v <- trimws(as.character(v))
    v[!is.na(v) & !nzchar(v)] <- NA_character_
    v
  }
  type <- text(get(cols$type))
  original <- text(get(cols$original_type))
  sample_type <- if (use_original_type) ifelse(is.na(original), type,
                                               original) else type
  out <- data.frame(
    specimen_id = text(get(cols$specimen)),
    study = text(get(cols$study)),
    subject_id = text(get(cols$subject)),
    sample_type = sample_type,
    aliquot_type = type,
    parent_id = text(get(cols$parent)),
    collection_date = as_date(get(cols$date)),
    microbial_species = text(get(cols$species)),
    report = name,
    stringsAsFactors = FALSE
  )
  bad_dates <- !is.na(get(cols$date)) & is.na(out$collection_date)
  if (any(bad_dates)) {
    warning(sum(bad_dates), " collection date(s) in report `", name,
            "` could not be read and were set to NA.", call. = FALSE)
  }
  if (anyNA(out$specimen_id)) {
    warning(sum(is.na(out$specimen_id)), " row(s) of report `", name,
            "` have no `", cols$specimen, "` and were left out.",
            call. = FALSE)
  }
  used <- unlist(cols[!vapply(cols, is.null, logical(1))])
  rest <- x[setdiff(names(x), used)]
  nn <- snake_case(names(rest))
  clash <- nn %in% standard_cols | !nzchar(nn)
  nn[clash] <- paste0(nn[clash], "_lims")
  names(rest) <- make.unique(nn, sep = "_")
  rest[] <- lapply(rest, function(v) {
    if (inherits(v, "POSIXt")) as_date(v) else v
  })
  out <- cbind(out, rest)
  out[!is.na(out$specimen_id), , drop = FALSE]
}

# Stack the reports, keeping each aliquot once.
combine_reports <- function(tables) {
  all_cols <- unique(unlist(lapply(tables, names)))
  tables <- lapply(tables, function(t) {
    for (col in setdiff(all_cols, names(t))) t[[col]] <- NA
    t[all_cols]
  })
  # columns that are text in one report and numbers in another become text
  for (col in all_cols) {
    classes <- unique(vapply(tables, function(t) class(t[[col]])[1],
                             character(1)))
    if (length(setdiff(classes, "logical")) > 1) {
      tables <- lapply(tables, function(t) {
        t[[col]] <- as.character(t[[col]])
        t
      })
    }
  }
  d <- do.call(rbind, tables)
  rownames(d) <- NULL
  dup <- duplicated(d$specimen_id)
  if (any(dup)) {
    ids <- unique(d$specimen_id[dup])
    key_cols <- c("study", "subject_id", "sample_type", "aliquot_type",
                  "collection_date", "microbial_species")
    first <- d[!dup, , drop = FALSE]
    later <- d[dup, , drop = FALSE]
    ref <- first[match(later$specimen_id, first$specimen_id), key_cols]
    same <- vapply(seq_len(nrow(later)), function(i) {
      identical(lapply(ref[i, ], as.character),
                lapply(later[i, key_cols], as.character))
    }, logical(1))
    conflicting <- unique(later$specimen_id[!same])
    if (length(conflicting) > 0) {
      warning(length(conflicting), " aliquot(s) are listed more than once ",
              "with different details (",
              paste(utils::head(conflicting, 5), collapse = ", "),
              if (length(conflicting) > 5) ", ...",
              "); the first listing of each was kept.", call. = FALSE)
    }
    if (length(ids) > length(conflicting)) {
      message(length(ids) - length(conflicting), " aliquot(s) listed more ",
              "than once were counted once.")
    }
    d <- first
  }
  d
}

# Collection events, visits and subject days, plus internal keys.
add_derived_columns <- function(d) {
  study <- ifelse(is.na(d$study), "", d$study)
  d$.subject_key <- ifelse(is.na(d$subject_id), NA_character_,
                           paste(study, d$subject_id, sep = "\r"))
  d$.event_key <- ifelse(
    is.na(d$subject_id) | is.na(d$collection_date), NA_character_,
    paste(d$.subject_key, d$sample_type, d$collection_date, sep = "\r")
  )
  # a subject ID used in more than one study is labelled with its study
  ambiguous <- tapply(study, d$subject_id, function(s) {
    length(unique(s)) > 1
  })
  label <- d$subject_id
  amb <- !is.na(label) & label %in% names(ambiguous)[ambiguous]
  label[amb] <- paste0(d$study[amb], ": ", label[amb])
  d$.subject_label <- label
  d$collection_event <- ifelse(
    is.na(d$.event_key), NA_character_,
    paste(label, ifelse(is.na(d$sample_type), "(missing type)",
                        d$sample_type),
          format(d$collection_date), sep = " | ")
  )
  first <- stats::ave(as.numeric(d$collection_date),
                      ifelse(is.na(d$.subject_key), "", d$.subject_key),
                      FUN = function(x) {
                        if (all(is.na(x))) NA_real_ else
                          min(x, na.rm = TRUE)
                      })
  d$subject_day <- ifelse(is.na(d$.subject_key), NA_real_,
                          as.numeric(d$collection_date) - first)
  d$visit <- NA_integer_
  ok <- !is.na(d$.subject_key) & !is.na(d$collection_date)
  if (any(ok)) {
    d$visit[ok] <- stats::ave(as.numeric(d$collection_date[ok]),
                              d$.subject_key[ok],
                              FUN = function(x) {
                                match(x, sort(unique(x)))
                              })
  }
  d$visit <- as.integer(d$visit)
  front <- c(standard_cols, ".subject_key", ".event_key", ".subject_label")
  d <- d[c(front, setdiff(names(d), front))]
  d <- d[order(d$.subject_label, d$collection_date, d$sample_type,
               d$aliquot_type, d$specimen_id, na.last = TRUE), ]
  rownames(d) <- NULL
  tibble::as_tibble(d)
}

strip_keys <- function(d) d[!startsWith(names(d), ".")]

# The aliquot-level columns that make up each level.
level_columns <- function(level, d) {
  has_study <- !all(is.na(d$study))
  switch(level,
    collection_event = c(if (has_study) "study", "subject_id", "sample_type",
                         "collection_date", "collection_event"),
    subject = c(if (has_study) "study", "subject_id"),
    sample_type = "sample_type",
    collection_date = "collection_date",
    microbial_species = "microbial_species",
    study = "study",
    level
  )
}

summarize_aliquots <- function(d, by) {
  levels_known <- c("collection_event", "subject", "sample_type",
                    "collection_date", "microbial_species", "study")
  unknown <- setdiff(by, c(levels_known, names(strip_keys(d))))
  if (length(unknown) > 0) {
    stop("`by` must name levels (", paste0("\"", c("aliquot", levels_known),
                                           "\"", collapse = ", "),
         ") or columns of the aliquot table; not found: ",
         paste0("`", unknown, "`", collapse = ", "), ".", call. = FALSE)
  }
  check_level_data(d, by)
  group <- unique(unlist(lapply(by, level_columns, d = d)))
  has_species <- !all(is.na(d$microbial_species))
  out <- dplyr::summarise(
    d,
    n_aliquots = dplyr::n_distinct(.data$specimen_id),
    n_collection_events = dplyr::n_distinct(.data$.event_key, na.rm = TRUE),
    n_subjects = dplyr::n_distinct(.data$.subject_key, na.rm = TRUE),
    n_sample_types = dplyr::n_distinct(.data$sample_type, na.rm = TRUE),
    n_collection_dates = dplyr::n_distinct(.data$collection_date,
                                           na.rm = TRUE),
    n_microbial_species = dplyr::n_distinct(.data$microbial_species,
                                            na.rm = TRUE),
    first_collection_date = min_date(.data$collection_date),
    last_collection_date = max_date(.data$collection_date),
    .by = dplyr::all_of(group)
  )
  if (!has_species) out$n_microbial_species <- NULL
  ord <- do.call(order, c(unname(as.list(out[group])), na.last = TRUE))
  out[ord, , drop = FALSE]
}

check_level_data <- function(d, by) {
  need <- c(collection_event = "subject_id", subject = "subject_id",
            sample_type = "sample_type", collection_date = "collection_date",
            microbial_species = "microbial_species", study = "study")
  for (level in intersect(by, names(need))) {
    col <- need[[level]]
    if (all(is.na(d[[col]]))) {
      what <- switch(level,
        microbial_species = "microbial species data (the report has no `Microbial Species`, or it is empty; set `species_col`)",
        collection_event = "subject IDs (set `subject_col`)",
        subject = "subject IDs (set `subject_col`)",
        paste0(gsub("_", " ", col), " data")
      )
      stop("Cannot aggregate by \"", level, "\": no ", what, ".",
           call. = FALSE)
    }
  }
  if ("collection_event" %in% by && all(is.na(d$collection_date))) {
    stop("Cannot aggregate by \"collection_event\": no collection dates.",
         call. = FALSE)
  }
  invisible()
}

min_date <- function(x) {
  if (all(is.na(x))) as.Date(NA) else min(x, na.rm = TRUE)
}
max_date <- function(x) {
  if (all(is.na(x))) as.Date(NA) else max(x, na.rm = TRUE)
}

report_cols <- function(specimen_col = "Sample",
                        subject_col = "External Participant ID",
                        study_col = "Study", type_col = "Sample Type",
                        original_type_col = "Original Sample Type",
                        date_col = "Collection Date",
                        species_col = "Microbial Species",
                        parent_col = "Immediate Parent") {
  cols <- list(specimen = specimen_col, subject = subject_col,
               study = study_col, type = type_col,
               original_type = original_type_col, date = date_col,
               species = species_col, parent = parent_col)
  for (nm in names(cols)) {
    check_string(cols[[nm]], paste0(nm, "_col"), null_ok = nm != "specimen")
  }
  cols
}

# The aliquot table, with internal keys.
read_aliquots <- function(reports, cols, use_original_type) {
  inputs <- lims_inputs(reports)
  tables <- lapply(seq_along(inputs), function(i) {
    standardize_report(read_report(inputs[[i]]), names(inputs)[i], cols,
                       use_original_type)
  })
  d <- combine_reports(tables)
  if (use_original_type) d <- resolve_lineage(d)
  add_derived_columns(d)
}

# An aliquot whose parent (e.g. the isolate it was subcultured from, or the
# swab it was cultured from) is in the reports takes its parent's sample
# type, so a chain of derivatives leads back to the specimen collected.
resolve_lineage <- function(d) {
  parent <- match(d$parent_id, d$specimen_id)
  for (i in seq_len(50)) {
    from_parent <- d$sample_type[parent]
    new <- ifelse(is.na(parent) | is.na(from_parent), d$sample_type,
                  from_parent)
    if (identical(new, d$sample_type)) break
    d$sample_type <- new
  }
  d
}

# The aliquot table, with internal keys, from anything lims_aggregate()
# reads (reports, or its own aliquot-level output). `...` takes
# lims_aggregate()'s column arguments and `use_original_type`.
lims_aliquots <- function(data, ..., use_original_type = TRUE) {
  check_flag(use_original_type, "use_original_type")
  d <- read_aliquots(data, report_cols(...), use_original_type)
  if (nrow(d) == 0) stop("The report(s) have no aliquots.", call. = FALSE)
  d
}
