#' Set up a conda environment for human read scrubbing
#'
#' `setup_conda_hrrt()` creates a conda environment holding NCBI's
#' [Human Read Removal Tool](https://github.com/ncbi/sra-human-scrubber)
#' (HRRT, the bioconda package `sra-human-scrubber`), installed from the
#' conda-forge and bioconda channels, for [hrrt_local()]. It then downloads
#' HRRT's human k-mer database into the environment and runs HRRT's own test.
#'
#' HRRT's core program, `aligns_to`, is built only for Linux on x86-64
#' (Intel or AMD) processors. The bioconda package installs on other systems
#' too, but cannot scrub there, so `setup_conda_hrrt()` and [hrrt_local()]
#' stop with an error anywhere else (macOS included): run them on a Linux
#' server or cluster.
#'
#' Before creating anything, `setup_conda_hrrt()` checks (with
#' `conda env list`) whether an environment named `env_name` already exists.
#' If it does, the function stops with an error and leaves that environment
#' untouched, unless `overwrite = TRUE`, in which case the existing
#' environment is removed (`conda env remove`) and created again.
#'
#' @section Finding conda:
#' `conda` is often a shell function rather than a program on the `PATH`, so
#' it may not be visible to R. lims2sra looks for the conda executable, in
#' order, in:
#' \enumerate{
#'   \item the `lims2sra.conda` option, e.g.
#'     `options(lims2sra.conda = "/opt/miniconda3/bin/conda")`;
#'   \item the `sra2lab.conda` option, so that one setting serves both
#'     lims2sra and [sra2lab](https://github.com/bjklab/sra2lab);
#'   \item the Miniconda location `~/miniconda3/bin/conda`;
#'   \item the `CONDA_EXE` environment variable, set by `conda init`;
#'   \item `conda` on the `PATH`.
#' }
#' The same applies to [document_conda_hrrt()] and [hrrt_local()].
#'
#' @section The HRRT database:
#' HRRT identifies human reads with a database of k-mers found in human
#' RefSeq records (and others found in the Eukaryota) but not in any
#' bacterial, archaeal or viral RefSeq record. It is not part of the conda
#' package: with `download_db = TRUE`, HRRT's `init_db.sh` downloads the
#' current version from
#' [NCBI](https://ftp.ncbi.nlm.nih.gov/sra/dbs/human_filter/) (about 1 GB),
#' checks its MD5 sum, and saves it in the environment as
#' `share/sra-human-scrubber-<version>/data/human_filter.db`, where
#' [hrrt_local()] finds it. To update the database later, run `init_db.sh`
#' again from that directory:
#' \preformatted{conda run -n hrrt_env bash -c \\
#'   'cd "$CONDA_PREFIX"/share/sra-human-scrubber-* && init_db.sh'}
#' [document_conda_hrrt()] reports which database version is installed.
#'
#' @param env_name Name of the conda environment to create.
#' @param yes If `TRUE`, pass `--yes` to conda so it runs without asking for
#'   confirmation.
#' @param overwrite If `TRUE` and `env_name` already exists, remove it and
#'   create it again. If `FALSE` (the default), an existing environment
#'   raises an error.
#' @param download_db If `TRUE` (the default), download HRRT's human
#'   database into the environment, and run HRRT's test (`scrub.sh test`).
#'
#' @return The exit status of the last command, invisibly (`0` on success).
#' @seealso [document_conda_hrrt()] to export the environment, and
#'   [hrrt_local()] to scrub reads with it.
#' @export
#' @examples
#' \dontrun{
#' setup_conda_hrrt()
#' setup_conda_hrrt(yes = TRUE)
#'
#' # rebuild an environment that already exists
#' setup_conda_hrrt(overwrite = TRUE)
#' }
setup_conda_hrrt <- function(env_name = "hrrt_env", yes = FALSE,
                             overwrite = FALSE, download_db = TRUE) {
  check_string(env_name, "env_name")
  check_flag(yes, "yes")
  check_flag(overwrite, "overwrite")
  check_flag(download_db, "download_db")
  check_hrrt_platform()

  status <- conda_create(env_name, "sra-human-scrubber", yes = yes,
                         overwrite = overwrite)
  if (status != 0) {
    stop("`conda create` failed for environment '", env_name, "'.",
         call. = FALSE)
  }
  if (!download_db) return(invisible(status))

  message("Downloading the HRRT human database into '", env_name, "' ...")
  status <- run_conda(c("run", "--no-capture-output", "-n", env_name,
                        "bash", "-c", hrrt_init_db_script))
  if (status != 0) {
    stop("Downloading the HRRT database failed (exit status ", status, ").",
         call. = FALSE)
  }
  message("Testing HRRT ...")
  status <- run_conda(c("run", "--no-capture-output", "-n", env_name,
                        "scrub.sh", "test"))
  if (status != 0) {
    stop("HRRT's test (`scrub.sh test`) failed (exit status ", status, ").",
         call. = FALSE)
  }
  invisible(status)
}

#' Document the human read scrubbing conda environment
#'
#' `document_conda_hrrt()` runs `conda env export` for the environment
#' created by [setup_conda_hrrt()], prints the result, and optionally writes
#' it to a YAML file, so the environment can be recreated with
#' `conda env create -f <file>`. A message also names the HRRT database
#' installed in the environment (e.g. `human_filter.db.20250916v2`), which
#' is not part of the export but belongs in a methods section too.
#'
#' @param env_name Name of the conda environment to export.
#' @param write_yml If `TRUE`, write the export to `<dir>/<file>`.
#' @param dir Directory to save the YAML file in when `write_yml` is `TRUE`.
#'   Created if needed. Defaults to `methods/` in the working directory.
#' @param file Name of the YAML file to write in `dir`. Defaults to
#'   `<env_name>.yml`.
#'
#' @return The lines of the environment export, invisibly.
#' @export
#' @examples
#' \dontrun{
#' document_conda_hrrt()
#' # writes methods/hrrt_env.yml
#' document_conda_hrrt(write_yml = TRUE)
#' }
document_conda_hrrt <- function(env_name = "hrrt_env", write_yml = FALSE,
                                dir = "methods",
                                file = paste0(env_name, ".yml")) {
  check_string(env_name, "env_name")
  check_flag(write_yml, "write_yml")
  out <- conda_export(env_name, write_yml = write_yml, dir = dir, file = file)
  db <- hrrt_env_database(env_name)
  if (is.na(db)) {
    message("No HRRT database is installed in '", env_name, "'.")
  } else {
    message("HRRT database: ", hrrt_database_version(db))
  }
  invisible(out)
}

# Locate the conda executable (see "Finding conda" in ?setup_conda_hrrt).
# Internal, so it does not mask sra2lab::conda_bin() when both packages are
# attached (e.g. by kmerverse); it also honours sra2lab's option, so one
# setting serves both.
conda_bin <- function(default = "~/miniconda3/bin/conda") {
  candidates <- c(
    getOption("lims2sra.conda", ""),
    getOption("sra2lab.conda", ""),
    default,
    Sys.getenv("CONDA_EXE"),
    unname(Sys.which("conda"))
  )
  candidates <- path.expand(candidates[nzchar(candidates)])
  found <- candidates[file.exists(candidates)]
  if (length(found) == 0) {
    stop(
      "Could not find conda. Set `options(lims2sra.conda = ",
      "\"/path/to/conda\")` (or sra2lab.conda) or the CONDA_EXE ",
      "environment variable.",
      call. = FALSE
    )
  }
  found[[1]]
}

# Internal helpers ---------------------------------------------------------

conda_channels <- c("conda-forge", "bioconda")

# `stdout` / `stderr`: "" prints to the console, TRUE captures the output as
# a character vector, and a file path writes it to that file.
run_conda <- function(args, intern = FALSE, stdout = if (intern) TRUE else "",
                      stderr = "") {
  system2(conda_bin(), args = shQuote(args), stdout = stdout, stderr = stderr)
}

# Run a conda command, sending its console output to a temporary log when
# `quiet`. Returns the exit status, with the log's last lines (if any) in
# the "log_tail" attribute.
run_conda_logged <- function(args, quiet = FALSE) {
  if (!isTRUE(quiet)) return(run_conda(args))
  logs <- c(tempfile(fileext = ".out"), tempfile(fileext = ".err"))
  on.exit(unlink(logs), add = TRUE)
  status <- run_conda(args, stdout = logs[[1]], stderr = logs[[2]])
  lines <- unlist(lapply(logs[file.exists(logs)], readLines, warn = FALSE))
  lines <- trimws(gsub("\033\\[[0-9;]*[A-Za-z]|.*\r", "", lines))
  attr(status, "log_tail") <- utils::tail(lines[nzchar(lines)], 5)
  status
}

conda_env_names <- function() {
  out <- run_conda(c("env", "list"), intern = TRUE)
  out <- trimws(out[!grepl("^\\s*(#|$)", out)])
  # each line is "<name> [*] <prefix>", or just "<prefix>" for unnamed envs
  fields <- strsplit(out, "\\s+")
  unique(unlist(lapply(fields, function(f) c(f[1], basename(f[length(f)])))))
}

conda_env_exists <- function(env_name) {
  env_name %in% conda_env_names()
}

check_env <- function(env_name, setup) {
  if (!conda_env_exists(env_name)) {
    stop("Conda environment '", env_name, "' does not exist. Create it with ",
         setup, ".", call. = FALSE)
  }
  invisible(env_name)
}

conda_create <- function(env_name, packages, channels = conda_channels,
                         yes = FALSE, overwrite = FALSE) {
  if (conda_env_exists(env_name)) {
    if (!isTRUE(overwrite)) {
      stop(
        "Conda environment '", env_name, "' already exists. ",
        "Choose another `env_name`, or set `overwrite = TRUE` to remove and ",
        "recreate it. To see what it contains, run `conda env export -n ",
        env_name, "` (or the matching document_conda_*() function).",
        call. = FALSE
      )
    }
    message("Removing existing conda environment '", env_name,
            "' before recreating it.")
    status <- run_conda(c("env", "remove", "-n", env_name,
                          if (isTRUE(yes)) "--yes"))
    if (status != 0) {
      stop("`conda env remove` failed for environment '", env_name, "'.",
           call. = FALSE)
    }
  }
  args <- c(
    "create", "-n", env_name,
    as.vector(rbind("-c", channels)),
    packages,
    if (isTRUE(yes)) "--yes"
  )
  invisible(run_conda(args))
}

conda_export <- function(env_name, write_yml = FALSE, dir = "methods",
                         file = paste0(env_name, ".yml")) {
  out <- run_conda(c("env", "export", "-n", env_name), intern = TRUE)
  status <- attr(out, "status")
  if (!is.null(status) && status != 0) {
    stop("`conda env export` failed for environment '", env_name, "'.",
         call. = FALSE)
  }
  if (isTRUE(write_yml)) {
    check_string(dir, "dir")
    check_string(file, "file")
    dir.create(dir, recursive = TRUE, showWarnings = FALSE)
    path <- file.path(dir, file)
    writeLines(out, path)
    message("Wrote ", path)
  }
  cat(out, sep = "\n")
  invisible(out)
}

# HRRT ---------------------------------------------------------------------

# HRRT's aligns_to is only built for Linux on x86-64.
hrrt_platform_ok <- function(sysname = Sys.info()[["sysname"]],
                             machine = Sys.info()[["machine"]]) {
  identical(sysname, "Linux") && machine %in% c("x86_64", "amd64")
}

check_hrrt_platform <- function() {
  if (!hrrt_platform_ok()) {
    info <- Sys.info()
    stop("HRRT runs only on Linux on x86-64 (Intel or AMD) processors: its ",
         "`aligns_to` program is not built for ", info[["sysname"]], " on ",
         info[["machine"]], ". Run this on a Linux server or cluster.",
         call. = FALSE)
  }
  invisible(TRUE)
}

# Run inside the environment: download the database with HRRT's
# init_db.sh, which writes to data/ in the directory it is run from.
hrrt_init_db_script <- paste(
  "set -e",
  "share=$(ls -d \"$CONDA_PREFIX\"/share/sra-human-scrubber-* | head -n 1)",
  "cd \"$share\"",
  "init_db.sh",
  sep = "\n"
)

# The database installed in an environment by setup_conda_hrrt(), or NA.
hrrt_env_database <- function(env_name) {
  out <- suppressWarnings(run_conda(c(
    "run", "-n", env_name, "bash", "-c",
    paste("ls -d \"$CONDA_PREFIX\"/share/sra-human-scrubber-*/data/",
          "human_filter.db 2>/dev/null | head -n 1", sep = "")
  ), intern = TRUE, stderr = FALSE))
  out <- trimws(out[nzchar(trimws(out))])
  if (length(out) == 0 || !file.exists(out[[1]])) return(NA_character_)
  out[[1]]
}

# The file name of the database a human_filter.db link points to, e.g.
# "human_filter.db.20250916v2".
hrrt_database_version <- function(db) {
  target <- Sys.readlink(db)
  basename(if (nzchar(target)) target else db)
}
