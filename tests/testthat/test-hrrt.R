# HRRT runs only on Linux x86-64, and these tests use a fake conda and a
# fake aligns_to (see fake_hrrt/README.md), so the platform check is mocked.

skip_if_no_hrrt_fakes <- function() {
  skip_on_os("windows")
  skip_if(!nzchar(Sys.which("python3")), "python3 is not available")
}

human <- "GGGGGGGGGGAC"

# Three specimens' files: S-1 (two spots, the second human in R2), S-10
# (gzipped, Illumina names, the first spot human in R1) and S-2 (no R2).
local_reads <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  write_fastq(file.path(dir, "S-1_R1.fastq"), c("ACGTACGTAC", "ACGTTTTTAC"))
  write_fastq(file.path(dir, "S-1_R2.fastq"), c("TTTTACGTAC", human), 2)
  write_fastq(file.path(dir, "S-10_S5_R1_001.fastq.gz"),
              c(human, "ACACACACAC", "CACACACACA"))
  write_fastq(file.path(dir, "S-10_S5_R2_001.fastq.gz"),
              c("ATATATATAT", "TATATATATA", "AAAAAAAAAA"), 2)
  write_fastq(file.path(dir, "S-2_R1.fastq"), "ACGTACGTAC")
  dir
}

test_that("the platform check accepts only Linux on x86-64", {
  expect_true(hrrt_platform_ok("Linux", "x86_64"))
  expect_false(hrrt_platform_ok("Darwin", "arm64"))
  expect_false(hrrt_platform_ok("Darwin", "x86_64"))
  expect_false(hrrt_platform_ok("Linux", "aarch64"))
  local_mocked_bindings(hrrt_platform_ok = function(...) FALSE)
  expect_error(setup_conda_hrrt(), "only on Linux on x86-64")
  dir <- withr::local_tempdir()
  expect_error(hrrt_local(data.frame(specimen_id = "S-1"), dir,
                          outdir = file.path(dir, "out")),
               "only on Linux on x86-64")
})

test_that("hrrt_local() masks both reads of human spots", {
  skip_if_no_hrrt_fakes()
  local_mocked_bindings(hrrt_platform_ok = function(...) TRUE)
  local_fake_conda()
  reads <- local_reads()
  out <- file.path(withr::local_tempdir(), "scrubbed")
  specimens <- data.frame(specimen_id = c("S-1", "S-10", "S-2"))

  expect_warning(
    expect_warning(
      res <- hrrt_local(specimens, reads, outdir = out, quiet = TRUE),
      "lack an R1 and/or R2"
    ),
    "S-2: no R1/R2 read pair"
  )
  expect_s3_class(res, "tbl_df")
  expect_equal(res$specimen_id, c("S-1", "S-10", "S-2"))
  expect_equal(res$status, c("scrubbed", "scrubbed", "failed"))
  expect_equal(res$spots, c(2, 3, NA))
  expect_equal(res$human_spots, c(1, 1, NA))
  expect_equal(res$pct_human, c(50, 100 / 3, NA))
  expect_equal(res$r1[1:2], file.path(out, c("S-1_R1.fastq.gz",
                                             "S-10_R1.fastq.gz")))
  expect_true(is.na(res$r1[3]))

  # both reads of the human spot are masked, the rest unchanged, in order
  expect_equal(read_fastq_seqs(res$r1[1]), c("ACGTACGTAC", "NNNNNNNNNN"))
  expect_equal(read_fastq_seqs(res$r2[1]), c("TTTTACGTAC", "NNNNNNNNNNNN"))
  expect_equal(read_fastq_seqs(res$r1[2]),
               c("NNNNNNNNNNNN", "ACACACACAC", "CACACACACA"))
  expect_equal(read_fastq_seqs(res$r2[2]),
               c("NNNNNNNNNN", "TATATATATA", "AAAAAAAAAA"))
  # headers and qualities are kept
  lines <- readLines(res$r2[1])
  expect_equal(lines[c(5, 7, 8)], c("@spot2/2", "+", strrep("I", 12)))

  expect_equal(sort(list.files(out)),
               sort(c("S-1_R1.fastq.gz", "S-1_R2.fastq.gz", "S-1_hrrt.tsv",
                      "S-10_R1.fastq.gz", "S-10_R2.fastq.gz",
                      "S-10_hrrt.tsv")))
  expect_length(list.files(out, all.files = TRUE, pattern = "incomplete"), 0)
  # the originals are untouched
  expect_equal(read_fastq_seqs(file.path(reads, "S-1_R2.fastq")),
               c("TTTTACGTAC", human))
})

test_that("hrrt_local() skips finished specimens and can overwrite", {
  skip_if_no_hrrt_fakes()
  local_mocked_bindings(hrrt_platform_ok = function(...) TRUE)
  root <- local_fake_conda()
  reads <- local_reads()
  out <- file.path(withr::local_tempdir(), "scrubbed")
  specimens <- data.frame(specimen_id = c("S-1", "S-10"))
  hrrt_local(specimens, reads, outdir = out, quiet = TRUE)

  expect_message(res <- hrrt_local(specimens, reads, outdir = out),
                 "exist, skipping")
  expect_equal(res$status, c("skipped", "skipped"))
  expect_equal(res$human_spots, c(1, 1))

  # an unfinished output (its marker left behind) is made again
  file.create(file.path(out, ".S-10_R2.fastq.gz.incomplete"))
  res <- hrrt_local(specimens, reads, outdir = out, quiet = TRUE)
  expect_equal(res$status, c("skipped", "scrubbed"))
  expect_false(file.exists(file.path(out, ".S-10_R2.fastq.gz.incomplete")))

  res <- hrrt_local(specimens, reads, outdir = out, quiet = TRUE,
                    overwrite = TRUE)
  expect_equal(res$status, c("scrubbed", "scrubbed"))
})

test_that("hrrt_local() can remove human spots and save them", {
  skip_if_no_hrrt_fakes()
  local_mocked_bindings(hrrt_platform_ok = function(...) TRUE)
  local_fake_conda()
  reads <- local_reads()
  out <- file.path(withr::local_tempdir(), "scrubbed")
  res <- hrrt_local(data.frame(specimen_id = c("S-1", "S-10")), reads,
                    outdir = out, remove = TRUE, save_removed = TRUE,
                    quiet = TRUE, threads = 2)
  expect_equal(read_fastq_seqs(res$r1[1]), "ACGTACGTAC")
  expect_equal(read_fastq_seqs(res$r2[1]), "TTTTACGTAC")
  expect_equal(read_fastq_seqs(res$r1[2]), c("ACACACACAC", "CACACACACA"))
  # the human spot, interleaved and unmasked
  expect_equal(read_fastq_seqs(file.path(out, "S-1_human.fastq.gz")),
               c("ACGTTTTTAC", human))
  expect_equal(res$human_spots, c(1, 1))
})

test_that("hrrt_local() reports failures and keeps going", {
  skip_if_no_hrrt_fakes()
  local_mocked_bindings(hrrt_platform_ok = function(...) TRUE)
  local_fake_conda()
  reads <- local_reads()
  # S-10's R2 is a read short
  write_fastq(file.path(reads, "S-10_S5_R2_001.fastq.gz"),
              c("ATATATATAT", "TATATATATA"), 2)
  out <- file.path(withr::local_tempdir(), "scrubbed")
  expect_warning(
    res <- hrrt_local(data.frame(specimen_id = c("S-10", "S-1")), reads,
                      outdir = out, quiet = TRUE),
    "S-10: HRRT failed"
  )
  expect_equal(res$status, c("failed", "scrubbed"))
  expect_match(res$message[1], "different numbers of reads")
  expect_false(any(file.exists(file.path(out, c("S-10_R1.fastq.gz",
                                                "S-10_hrrt.tsv")))))
})

test_that("hrrt_local() finds the database, or another one", {
  skip_if_no_hrrt_fakes()
  local_mocked_bindings(hrrt_platform_ok = function(...) TRUE)
  local_fake_conda(db = FALSE)
  reads <- local_reads()
  specimens <- data.frame(specimen_id = "S-1")
  out <- file.path(withr::local_tempdir(), "scrubbed")
  expect_error(hrrt_local(specimens, reads, outdir = out),
               "No HRRT database found")
  expect_error(hrrt_local(specimens, reads, outdir = out,
                          database = "nope.db"),
               "HRRT database not found")
  db <- withr::local_tempfile(fileext = ".db")
  file.create(db)
  expect_message(res <- hrrt_local(specimens, reads, outdir = out,
                                   database = db, quiet = TRUE),
                 basename(db))
  expect_equal(res$status, "scrubbed")
})

test_that("hrrt_local() checks its arguments", {
  local_mocked_bindings(hrrt_platform_ok = function(...) TRUE)
  local_fake_conda()
  reads <- withr::local_tempdir()
  out <- file.path(withr::local_tempdir(), "out")
  s <- data.frame(specimen_id = "S-1")
  expect_error(hrrt_local(data.frame(id = 1), reads), "specimen_id")
  expect_error(hrrt_local(data.frame(specimen_id = c("A", "A")), reads),
               "unique")
  expect_error(hrrt_local(data.frame(specimen_id = "a/b"), reads), "'/'")
  expect_error(hrrt_local(s, file.path(reads, "nope")), "existing directory")
  expect_error(hrrt_local(s, reads, outdir = reads), "must not be")
  expect_error(hrrt_local(s, reads, outdir = out, threads = 0), "threads")
  expect_error(hrrt_local(s, reads, outdir = out, tmp_dir = "nope"),
               "tmp_dir")
  expect_error(hrrt_local(s, reads, outdir = out, hrrt_env = "other"),
               "setup_conda_hrrt")
})

test_that("setup_conda_hrrt() creates the environment and database", {
  skip_if_no_hrrt_fakes()
  local_mocked_bindings(hrrt_platform_ok = function(...) TRUE)
  root <- local_fake_conda(envs = character())
  expect_message(setup_conda_hrrt(yes = TRUE), "Downloading")
  calls <- readLines(file.path(root, "calls.log"))
  expect_true(any(grepl(
    "^create -n hrrt_env -c conda-forge -c bioconda sra-human-scrubber --yes$",
    calls
  )))
  expect_true(any(grepl("scrub.sh test$", calls)))
  expect_equal(hrrt_database_version(hrrt_env_database("hrrt_env")),
               "human_filter.db.20250916v2")

  expect_error(setup_conda_hrrt(), "already exists")
  expect_message(setup_conda_hrrt(overwrite = TRUE, download_db = FALSE),
                 "Removing existing")
  expect_true(is.na(hrrt_env_database("hrrt_env")))
})

test_that("document_conda_hrrt() exports the environment", {
  skip_if_no_hrrt_fakes()
  local_fake_conda()
  dir <- withr::local_tempdir()
  expect_message(
    out <- utils::capture.output(
      document_conda_hrrt(write_yml = TRUE, dir = dir)
    ),
    "human_filter.db.20250916v2"
  )
  expect_true(file.exists(file.path(dir, "hrrt_env.yml")))
  expect_match(readLines(file.path(dir, "hrrt_env.yml"))[1],
               "name: hrrt_env")
})

test_that("conda is found from the lims2sra.conda or sra2lab.conda option", {
  exe <- withr::local_tempfile()
  other <- withr::local_tempfile()
  file.create(c(exe, other))
  withr::local_options(lims2sra.conda = NULL, sra2lab.conda = exe)
  expect_equal(conda_bin(), exe)
  withr::local_options(lims2sra.conda = other)
  expect_equal(conda_bin(), other)
  expect_false("conda_bin" %in% getNamespaceExports("lims2sra"))
})

test_that("read files are matched to the right specimen", {
  dir <- withr::local_tempdir()
  file.create(file.path(dir, c(
    "S-1_R1.fastq.gz", "S-1_R2.fastq.gz",
    "S-10_S5_R1_001.fastq.gz", "S-10_S5_R2_001.fastq.gz",
    "S_1_2_S7_R1_001.fq", "S_1_2_S7_R2_001.fq",
    "S-3_R1.fastq", "other_R1.fastq.gz"
  )))
  m <- match_fastq_pairs(c("S-1", "S-10", "S_1", "S_1_2", "S-3"), dir)
  expect_equal(m$r1, c("S-1_R1.fastq.gz", "S-10_S5_R1_001.fastq.gz", NA,
                       "S_1_2_S7_R1_001.fq", "S-3_R1.fastq"))
  expect_equal(m$r2, c("S-1_R2.fastq.gz", "S-10_S5_R2_001.fastq.gz", NA,
                       "S_1_2_S7_R2_001.fq", NA))
  expect_equal(m$id_found, c(TRUE, TRUE, FALSE, TRUE, TRUE))
  expect_equal(sum(m$stem_found), 4)
  expect_length(m$multi, 0)
})
