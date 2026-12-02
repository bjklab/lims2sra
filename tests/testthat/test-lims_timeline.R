test_that("lims_timeline() draws one point per collection event", {
  p <- lims_timeline(fixture_report())
  expect_s3_class(p, "ggplot")
  b <- ggplot2::ggplot_build(p)
  pts <- b$data[[2]]
  expect_equal(nrow(pts), 3)
  # labels count collection events
  expect_true(any(grepl("A<br>\\(2 collection events\\)",
                        p$scales$get_scales("y")$labels)))
})

test_that("lims_timeline() can draw aliquots and colour by species", {
  r <- fixture_report()
  p <- lims_timeline(r, unit = "aliquot")
  expect_equal(nrow(ggplot2::ggplot_build(p)$data[[2]]), 7)
  p <- lims_timeline(r, color_var = "microbial_species")
  pts <- ggplot2::ggplot_build(p)$data[[2]]
  # B's throat swab event yielded two species, and one aliquot had none
  expect_equal(nrow(pts), 5)
  expect_equal(sum(pts$fill == "grey80"), 3)
  r$`Microbial Species` <- NULL
  expect_error(lims_timeline(r, color_var = "microbial_species"),
               "No microbial species data")
})

test_that("lims_timeline() options build", {
  r <- fixture_report()
  for (x in c("subject-day", "study-day", "calendar-day")) {
    p <- lims_timeline(r, x_axis = x)
    expect_s3_class(ggplot2::ggplot_build(p), "ggplot_built")
  }
  p <- lims_timeline(r, shape_var = "aliquot_type", facet_var = "sample_type",
                     size_by_aliquots = TRUE, unit = "collection_event")
  b <- ggplot2::ggplot_build(p)
  expect_true(length(unique(b$data[[2]]$shape)) > 1)
  expect_true(length(unique(b$data[[2]]$size)) > 1)
  p <- lims_timeline(r, color_var = NULL, show_counts = FALSE)
  expect_equal(p$theme$legend.position, "none")
  expect_error(lims_timeline(r, color_var = "nope"), "`nope` not found")
})

test_that("lims_timeline() leaves out aliquots without a date", {
  r <- fixture_report()
  r$`Collection Date`[1] <- NA
  expect_warning(p <- lims_timeline(r, unit = "aliquot"), "1 aliquot")
  expect_equal(nrow(ggplot2::ggplot_build(p)$data[[2]]), 6)
})

test_that("lims_timeline() draws the example reports", {
  p <- suppressMessages(lims_timeline(lims_example(), facet_var = "study"))
  expect_s3_class(ggplot2::ggplot_build(p), "ggplot_built")
})
