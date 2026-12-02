# A small report in the LabVantage layout: two subjects, one with two
# collection events of stool on the same day split into aliquots and DNA,
# and one with a throat swab and two isolates of different species.
fixture_report <- function() {
  data.frame(
    `External Participant ID` = c("A", "A", "A", "A", "B", "B", "B"),
    Participant = paste0("P-", c(1, 1, 1, 1, 2, 2, 2)),
    Study = "ID_TEST",
    Sample = paste0("S", 1:7),
    `Sample Type` = c("Stool", "Stool", "DNA", "Stool", "Throat Swab",
                      "Bacterial Cell Iso", "Bacterial Cell Iso"),
    `Original Sample Type` = c("Stool", "Stool", "Stool", "Stool",
                               "Throat Swab", "Throat Swab", "Throat Swab"),
    `Microbial Species` = c(NA, NA, NA, NA, NA, "Escherichia coli",
                            "Staphylococcus aureus"),
    `Collection Date` = as.POSIXct(c("2025-01-01", "2025-01-01",
                                     "2025-01-01", "2025-01-08",
                                     "2025-02-01", "2025-02-01",
                                     "2025-02-01"), tz = "UTC"),
    Location = paste0("/Box/", 1:7),
    check.names = FALSE
  )
}

# A fake conda (see fake_hrrt/README.md) holding `envs`, each a copy of a
# fake HRRT environment; `db = FALSE` leaves out the database. Returns the
# fake conda's root directory, removed when `env` ends.
local_fake_conda <- function(envs = "hrrt_env", db = TRUE,
                             env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  src <- test_path("fake_hrrt")
  file.copy(file.path(src, "conda"), root)
  dir.create(file.path(root, "template"))
  file.copy(list.files(file.path(src, "env"), full.names = TRUE),
            file.path(root, "template"), recursive = TRUE)
  # (made here: R CMD build drops empty directories)
  dir.create(file.path(root, "template", "share", "sra-human-scrubber-2.2.1",
                       "data"), recursive = TRUE)
  Sys.chmod(c(file.path(root, "conda"),
              list.files(file.path(root, "template", "bin"),
                         full.names = TRUE)), "755")
  dir.create(file.path(root, "envs"))
  for (e in envs) {
    file.copy(file.path(root, "template"), file.path(root, "envs"),
              recursive = TRUE)
    file.rename(file.path(root, "envs", "template"),
                file.path(root, "envs", e))
    if (db) {
      data <- file.path(root, "envs", e, "share",
                        "sra-human-scrubber-2.2.1", "data")
      file.create(file.path(data, "human_filter.db.20250916v2"))
      file.symlink("human_filter.db.20250916v2",
                   file.path(data, "human_filter.db"))
    }
  }
  withr::local_options(lims2sra.conda = file.path(root, "conda"),
                       .local_envir = env)
  withr::local_envvar(FAKE_CONDA_ROOT = root, .local_envir = env)
  root
}

# Write a FASTQ file of `seqs`, one read each, gzipped if `path` ends .gz.
write_fastq <- function(path, seqs, read = 1) {
  lines <- as.vector(rbind(
    sprintf("@spot%d/%d", seq_along(seqs), read), seqs, "+",
    strrep("I", nchar(seqs))
  ))
  con <- if (grepl("\\.gz$", path)) gzfile(path, "w") else file(path, "w")
  on.exit(close(con))
  writeLines(lines, con)
  invisible(path)
}

read_fastq_seqs <- function(path) {
  lines <- readLines(path)
  lines[seq(2, length(lines), by = 4)]
}
