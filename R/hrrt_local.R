#' Scrub human reads from local paired-end FASTQ files
#'
#' `hrrt_local()` masks (or removes) human reads in each specimen's paired
#' FASTQ files with NCBI's
#' [Human Read Removal Tool](https://github.com/ncbi/sra-human-scrubber)
#' (HRRT), the tool SRA itself uses to screen human reads in submissions.
#' Scrub metagenomic reads from human specimens before uploading them to
#' SRA. It needs the conda environment made by [setup_conda_hrrt()], and so,
#' like HRRT, runs only on Linux on x86-64 processors.
#'
#' For each specimen, `hrrt_local()`:
#' \enumerate{
#'   \item finds its R1 and R2 files in `local_files`, as
#'     [prepare_sra_metadata()] does (see "Finding read files");
#'   \item interleaves them, so each spot (read pair) is its R1 read followed
#'     by its R2 read;
#'   \item identifies the spots with human k-mers (HRRT's `aligns_to`);
#'   \item masks both reads of each human spot, replacing their bases with
#'     `N` (HRRT's default), or with `remove = TRUE` removes the spot;
#'   \item splits the spots back into `<outdir>/<specimen_id>_R1.fastq.gz`
#'     and `<specimen_id>_R2.fastq.gz`, and writes the counts to
#'     `<specimen_id>_hrrt.tsv`.
#' }
#' Steps 2 to 4 are HRRT's `scrub.sh -s`, run directly (see
#' `system.file("bash", "hrrt_pair.sh", package = "lims2sra")`), because
#' the bioconda build of `scrub.sh` 2.2.1 numbers the spots inconsistently
#' with `-s` and would mask the wrong reads.
#'
#' Masking keeps every read, in the same order, so R1 and R2 stay paired and
#' the read counts match the original files; SRA accepts masked reads. The
#' scrubbed files are named as [prepare_sra_metadata()] expects, so pass
#' `outdir` to its `fastq_dir`. The original files are never changed.
#'
#' @section Finding read files:
#' Files in `local_files` (not its subdirectories) are recognized by their
#' R1/R2 designator, `_R1` or `_R2`, optionally followed by `_001`, then
#' `.fastq` or `.fq`, optionally gzipped (e.g.
#' `S-240926-01587_S294_R1_001.fastq.gz` or `S-01_R2.fq`). A file belongs to
#' a specimen when the text before `_R1`/`_R2` is the specimen ID, alone or
#' followed by `_` and anything else (`_S294`, `_S572_L001`). The `_` keeps
#' specimen `S-1` from claiming the files of `S-10`, and a file goes to the
#' longest specimen ID it matches. Matching is case-sensitive and
#' character-exact, so `-` and `_` are not interchangeable. A message
#' reports how many specimens had files found. Specimens without both an R1
#' and an R2 file are recorded as `"failed"`, with a warning; the others are
#' still scrubbed.
#'
#' @section Reruns and failures:
#' A specimen whose outputs all exist is skipped (its counts are read back
#' from `<specimen_id>_hrrt.tsv`) unless `overwrite = TRUE`. Outputs left
#' unfinished by an interrupted, killed or crashed R session are made again:
#' before a specimen is scrubbed, a hidden marker file is written beside each
#' output and removed when it is finished. A specimen that fails is reported
#' with a warning and its outputs are removed; run the same call again to
#' retry only the failed specimens.
#'
#' @section Disk space:
#' Each pair is uncompressed into `tmp_dir` while it is scrubbed, and needs
#' about three times the size of its uncompressed reads there at the peak.
#' The default, R's [tempdir()], may be on a small disk: point `tmp_dir` at
#' scratch space for large metagenomes. HRRT also loads its database (about
#' 1 GB) into memory.
#'
#' @param specimens A data frame with a `specimen_id` column, such as the
#'   output of [lims_aggregate()] (filtered to the sequenced aliquots). The
#'   IDs are used in the output file names, so they must be unique and must
#'   not contain `/` or `\`. Other columns are ignored.
#' @param local_files Directory holding the specimens' paired FASTQ files.
#' @param outdir Directory for the scrubbed files. Created if needed. Must
#'   not be `local_files`. Defaults to `data/scrubbed`.
#' @param remove If `FALSE` (the default), mask human spots by replacing
#'   their bases with `N`. If `TRUE`, remove them, so the scrubbed files have
#'   fewer reads than the originals.
#' @param save_removed If `TRUE`, also write the human spots, unmasked and
#'   interleaved, to `<outdir>/<specimen_id>_human.fastq.gz`, e.g. to check
#'   what was flagged. These are human reads: store them accordingly.
#' @param database Path to an HRRT database (`human_filter.db`). If `NULL`
#'   (the default), the database downloaded into `hrrt_env` by
#'   [setup_conda_hrrt()].
#' @param threads Number of threads for HRRT's `aligns_to`.
#' @param tmp_dir Directory for the temporary files (see "Disk space").
#' @param quiet If `TRUE`, hide HRRT's console output. Defaults to `FALSE`.
#' @param overwrite If `TRUE`, scrub specimens whose outputs already exist.
#'   If `FALSE` (the default), skip them.
#' @param hrrt_env Conda environment with HRRT (see [setup_conda_hrrt()]).
#'
#' @return A tibble, invisibly, with one row per specimen:
#'   \describe{
#'     \item{`specimen_id`}{The specimen.}
#'     \item{`r1`, `r2`}{The scrubbed files (`NA` if it failed).}
#'     \item{`spots`}{The number of spots (read pairs).}
#'     \item{`human_spots`}{The number of spots masked or removed.}
#'     \item{`pct_human`}{`human_spots` as a percentage of `spots`.}
#'     \item{`status`}{`"scrubbed"`, `"skipped"` (already done) or
#'       `"failed"`.}
#'     \item{`message`}{Why it failed.}
#'   }
#'   The database used is given in a message.
#' @seealso [setup_conda_hrrt()], [document_conda_hrrt()], and
#'   [prepare_sra_metadata()] for the SRA metadata of the scrubbed files.
#' @export
#' @examples
#' \dontrun{
#' specimens <- tibble::tibble(specimen_id = c("S-01", "S-02"))
#'
#' # data/scrubbed/S-01_R1.fastq.gz, S-01_R2.fastq.gz, S-01_hrrt.tsv, ...
#' scrubbed <- hrrt_local(specimens, "fastq", threads = 16,
#'                        tmp_dir = "/scratch/hrrt")
#'
#' # then the SRA metadata for the scrubbed files
#' prepare_sra_metadata("IDSampleByStudy.xlsx", fastq_dir = "data/scrubbed",
#'                      geo_loc_name = "USA: Pennsylvania, Philadelphia",
#'                      lat_lon = "39.95 N 75.19 W")
#' }
hrrt_local <- function(specimens, local_files,
                       outdir = file.path("data", "scrubbed"),
                       remove = FALSE, save_removed = FALSE,
                       database = NULL, threads = 6, tmp_dir = tempdir(),
                       quiet = FALSE, overwrite = FALSE,
                       hrrt_env = "hrrt_env") {
  ids <- check_specimens(specimens)
  check_local_files(local_files)
  check_string(outdir, "outdir")
  check_flag(remove, "remove")
  check_flag(save_removed, "save_removed")
  check_string(database, "database", null_ok = TRUE)
  check_threads(threads)
  check_string(tmp_dir, "tmp_dir")
  check_flag(quiet, "quiet")
  check_flag(overwrite, "overwrite")
  check_string(hrrt_env, "hrrt_env")
  if (!dir.exists(tmp_dir)) {
    stop("`tmp_dir` must be an existing directory.", call. = FALSE)
  }
  dir.create(outdir, recursive = TRUE, showWarnings = FALSE)
  if (normalizePath(outdir) == normalizePath(local_files)) {
    stop("`outdir` must not be `local_files`: the scrubbed files could ",
         "replace the originals.", call. = FALSE)
  }
  check_hrrt_platform()
  check_env(hrrt_env, "setup_conda_hrrt()")
  database <- hrrt_database(database, hrrt_env)
  message("HRRT database: ", hrrt_database_version(database))

  pairs <- match_fastq_pairs(ids, local_files)
  message("Specimen matches with ", local_files, ":\n",
          "  specimens with files found: ", count_pct(pairs$id_found), "\n",
          "  file stems matching a specimen: ", count_pct(pairs$stem_found))
  if (length(pairs$multi)) {
    warning(length(pairs$multi), " specimen(s) match more than one pair of ",
            "FASTQ files in ", local_files, "; only one pair is used for ",
            "each: ", head_list(pairs$multi), call. = FALSE)
  }
  incomplete <- is.na(pairs$r1) | is.na(pairs$r2)
  if (any(incomplete)) {
    warning(sum(incomplete), " specimen(s) lack an R1 and/or R2 file in ",
            local_files, " and will be marked failed: ",
            head_list(ids[incomplete]), call. = FALSE)
  }

  script <- system.file("bash", "hrrt_pair.sh", package = "lims2sra",
                        mustWork = TRUE)
  n <- length(ids)
  rows <- lapply(seq_len(n), function(i) {
    hrrt_specimen(
      id = ids[[i]], label = sprintf("[%d/%d] %s", i, n, ids[[i]]),
      r1 = if (is.na(pairs$r1[[i]])) NA else
        file.path(local_files, pairs$r1[[i]]),
      r2 = if (is.na(pairs$r2[[i]])) NA else
        file.path(local_files, pairs$r2[[i]]),
      outdir = outdir, script = script, database = database,
      threads = threads, remove = remove, save_removed = save_removed,
      tmp_dir = tmp_dir, quiet = quiet, overwrite = overwrite,
      hrrt_env = hrrt_env
    )
  })
  result <- if (n) do.call(rbind, rows) else hrrt_row(character(), NA, NA)
  result <- tibble::as_tibble(result)

  n_failed <- sum(result$status == "failed")
  message(sprintf("Done: %d scrubbed, %d skipped, %d failed.%s",
                  sum(result$status == "scrubbed"),
                  sum(result$status == "skipped"), n_failed,
                  if (n_failed) paste(
                    " See the `message` column for why; run the same call",
                    "again to retry only the failed specimens."
                  ) else ""))
  invisible(result)
}

# Scrub one specimen; returns its row of the result.
hrrt_specimen <- function(id, label, r1, r2, outdir, script, database,
                          threads, remove, save_removed, tmp_dir, quiet,
                          overwrite, hrrt_env) {
  outs <- hrrt_outputs(outdir, id, save_removed)
  if (is.na(r1) || is.na(r2)) {
    return(hrrt_failed(id, label, outs, "no R1/R2 read pair found"))
  }
  markers <- incomplete_markers(outs)
  if (!overwrite && all(file.exists(outs)) && !any(file.exists(markers))) {
    counts <- read_hrrt_summary(outs[["summary"]])
    message(label, ": ", outs[["r1"]], " and ", outs[["r2"]],
            " exist, skipping.")
    return(hrrt_row(id, outs[["r1"]], outs[["r2"]], counts, "skipped"))
  }

  mark_incomplete(outs)
  message(label, ": scrubbing ", basename(r1), " + ", basename(r2), " ...")
  problem <- tryCatch({
    status <- run_conda_logged(c(
      "run", "--no-capture-output", "-n", hrrt_env,
      "bash", script, r1, r2, outs[["r1"]], outs[["r2"]], outs[["summary"]],
      database, as.character(threads), if (remove) "remove" else "mask",
      if (save_removed) outs[["removed"]] else "", tmp_dir
    ), quiet = quiet)
    if (status != 0 || !all(file.exists(outs))) step_error("HRRT", status)
    NA_character_
  }, error = function(e) {
    conditionMessage(e)
  }, interrupt = function(i) {
    unlink(c(outs, markers))
    stop(label, ": interrupted. Its unfinished outputs were removed; run ",
         "the same call again to scrub it.", call. = FALSE)
  })
  unlink(markers)
  if (!is.na(problem)) return(hrrt_failed(id, label, outs, problem))

  counts <- read_hrrt_summary(outs[["summary"]])
  message(label, ": ", counts$human_spots, " of ", counts$spots,
          " spots ", if (remove) "removed" else "masked", "; wrote ",
          outs[["r1"]], ", ", outs[["r2"]])
  hrrt_row(id, outs[["r1"]], outs[["r2"]], counts, "scrubbed")
}

hrrt_outputs <- function(outdir, id, save_removed) {
  outs <- c(
    r1 = file.path(outdir, paste0(id, "_R1.fastq.gz")),
    r2 = file.path(outdir, paste0(id, "_R2.fastq.gz")),
    summary = file.path(outdir, paste0(id, "_hrrt.tsv"))
  )
  if (save_removed) {
    outs[["removed"]] <- file.path(outdir, paste0(id, "_human.fastq.gz"))
  }
  outs
}

hrrt_failed <- function(id, label, outs, problem) {
  unlink(c(outs, incomplete_markers(outs)))
  # a message now, as well as the warning, which R shows only once the whole
  # call has finished
  message(label, ": FAILED: ", problem)
  warning(label, ": ", problem, call. = FALSE)
  hrrt_row(id, NA, NA, status = "failed", message = problem)
}

hrrt_row <- function(id, r1, r2, counts = list(spots = NA, human_spots = NA),
                     status = character(), message = NA_character_) {
  spots <- as.numeric(counts$spots)
  human <- as.numeric(counts$human_spots)
  data.frame(
    specimen_id = id,
    r1 = rep(as.character(r1), length(id)),
    r2 = rep(as.character(r2), length(id)),
    spots = rep(spots, length(id)),
    human_spots = rep(human, length(id)),
    pct_human = rep(ifelse(spots > 0, 100 * human / spots, NA_real_),
                    length(id)),
    status = rep(status, length.out = length(id)),
    message = rep(as.character(message), length(id)),
    stringsAsFactors = FALSE
  )
}

read_hrrt_summary <- function(path) {
  x <- tryCatch(utils::read.delim(path, colClasses = "numeric"),
                error = function(e) NULL)
  if (is.null(x) || nrow(x) != 1 ||
      !all(c("spots", "human_spots") %in% names(x))) {
    return(list(spots = NA, human_spots = NA))
  }
  list(spots = x$spots, human_spots = x$human_spots)
}

# The database to use: `database` if given, or the one in the environment.
hrrt_database <- function(database, env_name) {
  if (!is.null(database)) {
    if (!file.exists(database)) {
      stop("HRRT database not found: ", database, call. = FALSE)
    }
    return(normalizePath(database))
  }
  db <- hrrt_env_database(env_name)
  if (is.na(db)) {
    stop("No HRRT database found in conda environment '", env_name, "'. ",
         "Download it with setup_conda_hrrt(), or give its path as ",
         "`database`.", call. = FALSE)
  }
  db
}

# Validate a specimens table; returns its specimen IDs. The IDs are used in
# output file names, so they must be unique and free of path separators.
check_specimens <- function(specimens) {
  if (!is.data.frame(specimens) || !"specimen_id" %in% names(specimens)) {
    stop("`specimens` must be a data frame with a `specimen_id` column.",
         call. = FALSE)
  }
  ids <- as.character(specimens$specimen_id)
  bad <- is.na(ids) | !nzchar(ids) | grepl("[/\\\\]", ids)
  if (any(bad)) {
    stop("`specimen_id` values must be non-empty and contain no '/' or ",
         "'\\': ", head_list(unique(ids[bad]), 5), call. = FALSE)
  }
  dup <- unique(ids[duplicated(ids)])
  if (length(dup)) {
    stop("`specimen_id` values must be unique; duplicated: ",
         head_list(dup, 5), call. = FALSE)
  }
  ids
}

check_local_files <- function(local_files) {
  if (!is.character(local_files) || length(local_files) != 1 ||
      is.na(local_files) || !dir.exists(local_files)) {
    stop("`local_files` must be an existing directory of FASTQ files.",
         call. = FALSE)
  }
  invisible(local_files)
}

check_threads <- function(threads) {
  if (!is.numeric(threads) || length(threads) != 1 || is.na(threads) ||
      threads != round(threads) || threads < 1) {
    stop("`threads` must be a whole number >= 1.", call. = FALSE)
  }
  invisible(threads)
}

# Error message for a failed step, with the log's last lines when quiet.
step_error <- function(step, status) {
  tail_lines <- attr(status, "log_tail")
  stop(step, " failed (exit status ", as.integer(status), ").",
       if (length(tail_lines)) paste0(" Last output:\n",
                                      paste(tail_lines, collapse = "\n")),
       call. = FALSE)
}

# The marker files that flag outputs as unfinished: a hidden, empty file
# beside each output, e.g. data/scrubbed/.S-01_R1.fastq.gz.incomplete.
incomplete_markers <- function(outs) {
  file.path(dirname(outs), paste0(".", basename(outs), ".incomplete"))
}

mark_incomplete <- function(outs) {
  markers <- incomplete_markers(outs)
  file.create(markers)
  invisible(markers)
}
