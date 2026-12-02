test_that("lims_heatmap() counts collection events by subject and type", {
  p <- lims_heatmap(fixture_report())
  expect_s3_class(p, "ggplot")
  expect_s3_class(ggplot2::ggplot_build(p), "ggplot_built")
  d <- p$data
  expect_equal(nrow(d), 4)  # 2 subjects x 2 sample types
  a_stool <- d$n[d$row == "A" & d$col == "Stool"]
  expect_equal(a_stool, 2)
  expect_true(is.na(d$n[d$row == "A" & d$col == "Throat Swab"]))
  # subjects run top to bottom by first collection
  expect_equal(levels(d$row), c("B", "A"))
})

test_that("lims_heatmap() counts any unit across any levels", {
  r <- fixture_report()
  d <- lims_heatmap(r, cols = "visit", fill = "aliquot")$data
  expect_equal(d$n[d$row == "A" & d$col == "1"], 3)
  d <- lims_heatmap(r, rows = "sample_type", cols = "study",
                    fill = "subject")$data
  expect_equal(d$n, c(1, 1))
  d <- lims_heatmap(r, rows = "subject", cols = "microbial_species",
                    fill = "aliquot")$data
  expect_true("(missing)" %in% levels(d$col))
  d <- lims_heatmap(r, rows = "collection_event", cols = "aliquot_type",
                    fill = "aliquot")$data
  expect_equal(nlevels(d$row), 3)
  expect_error(lims_heatmap(r, rows = "nope"), "`nope` not found")
})

test_that("lims_heatmap() groups dates and splits into panels", {
  r <- fixture_report()
  d <- lims_heatmap(r, rows = "sample_type", cols = "collection_date",
                    fill = "aliquot", date_unit = "month")$data
  expect_equal(levels(d$col), c("2025-01", "2025-02"))
  d <- lims_heatmap(r, rows = "sample_type", cols = "collection_date",
                    date_unit = "week")$data
  expect_equal(levels(d$col), c("2024-12-30", "2025-01-06", "2025-01-27"))

  p <- lims_heatmap(r, rows = "aliquot_type", cols = "visit",
                    fill = "aliquot", facet = "subject")
  expect_s3_class(ggplot2::ggplot_build(p), "ggplot_built")
  # each panel has only its own rows
  expect_equal(nrow(p$data[p$data$facet == "B", ]), 4)  # 2 types x 2 visits
  p <- lims_heatmap(r, facet = "subject", facet_direction = "horizontal")
  expect_s3_class(ggplot2::ggplot_build(p), "ggplot_built")
  expect_equal(nrow(p$data[p$data$facet == "A", ]), 2)
})

test_that("lims_heatmap() needs species data to show species", {
  r <- fixture_report()
  r$`Microbial Species` <- NULL
  expect_error(lims_heatmap(r, cols = "microbial_species"),
               "No microbial species data")
})

test_that("lims_heatmap() draws the example reports", {
  p <- suppressMessages(lims_heatmap(lims_example(), cols = "visit",
                                     fill = "aliquot", facet = "study"))
  expect_s3_class(ggplot2::ggplot_build(p), "ggplot_built")
  expect_equal(length(p$layers), 2)  # tiles and counts
})
