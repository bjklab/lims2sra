test_that("a report is read into one row per aliquot", {
  a <- lims_aggregate(fixture_report())
  expect_s3_class(a, "tbl_df")
  expect_equal(nrow(a), 7)
  expect_equal(names(a)[1:12],
               c("specimen_id", "study", "subject_id", "sample_type",
                 "aliquot_type", "parent_id", "collection_date",
                 "microbial_species", "collection_event", "visit", "subject_day", "report"))
  expect_s3_class(a$collection_date, "Date")
  expect_true(all(c("participant", "location") %in% names(a)))
  expect_false(any(startsWith(names(a), ".")))
  # DNA from a stool sample is a stool aliquot of the same event
  dna <- a[a$specimen_id == "S3", ]
  expect_equal(dna$sample_type, "Stool")
  expect_equal(dna$aliquot_type, "DNA")
  expect_equal(dna$collection_event, "A | Stool | 2025-01-01")
  expect_equal(a$visit[a$specimen_id == "S4"], 2L)
  expect_equal(a$subject_day[a$specimen_id == "S4"], 7)
})

test_that("use_original_type = FALSE keeps the report's sample type", {
  a <- lims_aggregate(fixture_report(), use_original_type = FALSE)
  expect_equal(a$sample_type[a$specimen_id == "S3"], "DNA")
  e <- lims_aggregate(fixture_report(), by = "collection_event",
                      use_original_type = FALSE)
  expect_equal(nrow(e), 5)
})

test_that("reports are summarized at each level", {
  r <- fixture_report()
  e <- lims_aggregate(r, by = "collection_event")
  expect_equal(nrow(e), 3)
  expect_equal(e$n_aliquots, c(3, 1, 3))
  expect_true(all(e$n_collection_events == 1))

  s <- lims_aggregate(r, by = "subject")
  expect_equal(s$subject_id, c("A", "B"))
  expect_equal(s$study, c("ID_TEST", "ID_TEST"))
  expect_equal(s$n_aliquots, c(4, 3))
  expect_equal(s$n_collection_events, c(2, 1))
  expect_equal(s$n_collection_dates, c(2, 1))
  expect_equal(s$first_collection_date, as.Date(c("2025-01-01",
                                                  "2025-02-01")))
  expect_equal(s$last_collection_date, as.Date(c("2025-01-08",
                                                 "2025-02-01")))

  t <- lims_aggregate(r, by = "sample_type")
  expect_equal(t$sample_type, c("Stool", "Throat Swab"))
  expect_equal(t$n_subjects, c(1, 1))

  d <- lims_aggregate(r, by = "collection_date")
  expect_equal(nrow(d), 3)

  st <- lims_aggregate(r, by = "study")
  expect_equal(st$n_subjects, 2)
  expect_equal(st$n_microbial_species, 2)

  sp <- lims_aggregate(r, by = "microbial_species")
  expect_equal(sp$microbial_species, c("Escherichia coli",
                                       "Staphylococcus aureus", NA))
  expect_equal(sp$n_aliquots, c(1, 1, 5))

  both <- lims_aggregate(r, by = c("subject", "sample_type"))
  expect_equal(nrow(both), 2)
  expect_equal(names(both)[1:3], c("study", "subject_id", "sample_type"))

  # any column of the aliquot table
  at <- lims_aggregate(r, by = "aliquot_type")
  expect_equal(sort(at$aliquot_type),
               c("Bacterial Cell Iso", "DNA", "Stool", "Throat Swab"))
  expect_equal(nrow(lims_aggregate(r, by = "visit")), 2)
})

test_that("aggregating by species needs species data", {
  r <- fixture_report()
  r$`Microbial Species` <- NA
  expect_error(lims_aggregate(r, by = "microbial_species"),
               "no microbial species data")
  r$`Microbial Species` <- NULL
  expect_error(lims_aggregate(r, by = "microbial_species"),
               "no microbial species data")
  expect_false("n_microbial_species" %in%
                 names(lims_aggregate(r, by = "subject")))
})

test_that("bad `by` values are refused", {
  expect_error(lims_aggregate(fixture_report(), by = "nope"),
               "not found: `nope`")
  expect_message(a <- lims_aggregate(fixture_report(),
                                     by = c("aliquot", "subject")),
                 "finest level")
  expect_equal(nrow(a), 7)
})

test_that("several reports are combined, counting shared aliquots once", {
  r <- fixture_report()
  one <- r[1:4, ]
  two <- r[4:7, ]
  expect_message(a <- lims_aggregate(list(first = one, second = two)),
                 "1 aliquot\\(s\\) listed more than once")
  expect_equal(nrow(a), 7)
  expect_equal(a$report[a$specimen_id == "S4"], "first")
  expect_equal(sort(unique(a$report)), c("first", "second"))

  two$`Sample Type`[1] <- "Feces"
  two$`Original Sample Type`[1] <- "Feces"
  expect_warning(lims_aggregate(list(one, two)), "different details")
})

test_that("files of each format and directories are read", {
  dir <- tempfile("lims2sra-")
  dir.create(dir)
  r <- fixture_report()
  writexl::write_xlsx(r[1:3, ], file.path(dir, "a.xlsx"))
  csv <- r[4:5, ]
  csv$`Collection Date` <- format(csv$`Collection Date`, "%m/%d/%Y")
  utils::write.csv(csv, file.path(dir, "b.csv"), row.names = FALSE)
  utils::write.table(r[6:7, ], file.path(dir, "c.tsv"), sep = "\t",
                     row.names = FALSE)
  from_dir <- lims_aggregate(dir)
  expect_equal(nrow(from_dir), 7)
  expect_equal(sort(unique(from_dir$report)), c("a.xlsx", "b.csv", "c.tsv"))
  expect_false(anyNA(from_dir$collection_date))
  files <- file.path(dir, c("a.xlsx", "b.csv", "c.tsv"))
  expect_equal(lims_aggregate(files)$specimen_id, from_dir$specimen_id)
  expect_error(lims_aggregate(file.path(dir, "nope.xlsx")), "not found")
})

test_that("column names can be changed and missing columns are NA", {
  r <- fixture_report()
  names(r)[names(r) == "Sample"] <- "Barcode"
  expect_error(lims_aggregate(r), "no `Sample` column")
  a <- lims_aggregate(r, specimen_col = "Barcode",
                      subject_col = "Participant")
  expect_equal(unique(a$subject_id), c("P-1", "P-2"))
  r$Study <- NULL
  s <- lims_aggregate(r, specimen_col = "Barcode", by = "subject")
  expect_false("study" %in% names(s))
  expect_true(all(is.na(lims_aggregate(r, specimen_col = "Barcode")$study)))
})

test_that("the aliquot table can be read back in", {
  a <- lims_aggregate(fixture_report())
  expect_equal(lims_aggregate(a), a)
  expect_equal(lims_aggregate(a, by = "subject"),
               lims_aggregate(fixture_report(), by = "subject"))
})

test_that("unreadable dates are warned about", {
  r <- fixture_report()
  r$`Collection Date` <- c("2025-01-01", "soon", "2025-01-01",
                           "2025-01-08", "2025-02-01", "2025-02-01",
                           "2025-02-01")
  expect_warning(a <- lims_aggregate(r), "could not be read")
  expect_true(is.na(a$collection_event[a$specimen_id == "S2"]))
})

test_that("the example reports are installed", {
  paths <- lims_example()
  expect_named(paths, c("gol", "facemdro"))
  expect_true(all(file.exists(paths)))
  a <- lims_aggregate(paths)
  expect_equal(nrow(a), 2135)
  expect_equal(length(unique(a$subject_id)), 17)
  s <- lims_aggregate(paths, by = "study")
  expect_equal(s$n_aliquots, c(1699, 436))
  expect_equal(s$n_subjects, c(5, 12))
  expect_error(lims_aggregate(paths[["gol"]], by = "microbial_species"),
               "no microbial species data")
})

test_that("sparse columns in Excel reports are read in full", {
  # the first species is well past readxl's default 1000 rows guessed
  a <- lims_aggregate(lims_example("facemdro"))
  expect_equal(sum(!is.na(a$microbial_species)), 16)
})

test_that("derivatives take the sample type of their source specimen", {
  r <- fixture_report()
  # S8, an isolate subcultured from isolate S6
  r <- rbind(r, r[6, ])
  r$Sample[8] <- "S8"
  r$`Original Sample Type`[8] <- "Bacterial Cell Iso"
  r$`Immediate Parent` <- c(NA, NA, "S1", NA, NA, "S5", "S5", "S6")
  a <- lims_aggregate(r)
  expect_equal(a$sample_type[a$specimen_id == "S8"], "Throat Swab")
  expect_equal(a$parent_id[a$specimen_id == "S8"], "S6")
  expect_equal(nrow(lims_aggregate(r, by = "collection_event")), 3)
  # without the parent, it is its own sample type
  b <- lims_aggregate(r[-6, ])
  expect_equal(b$sample_type[b$specimen_id == "S8"], "Bacterial Cell Iso")
  # use_original_type = FALSE uses the report's sample type throughout
  c <- lims_aggregate(r, use_original_type = FALSE)
  expect_equal(c$sample_type[c$specimen_id == "S8"], "Bacterial Cell Iso")
})
