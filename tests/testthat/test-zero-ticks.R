# A zero in the data has a tick, and the ends of the value axis have a
# value. With a second axis that has a zero, both zeros share a gridline.

zt_axes <- function(p) {
  b <- suppressMessages(suppressWarnings(ggplot2::ggplot_build(p)))
  sc <- b$layout$panel_scales_y[[1]]
  list(left = as.numeric(sc$breaks),
       right = if (inherits(sc$secondary.axis, "AxisSecondary")) {
         as.numeric(sc$secondary.axis$breaks)
       })
}

zt_zero <- function(x) which(abs(x) < 1e-9)

zt_data <- function() {
  set.seed(1)
  d <- expand.grid(jaar = 2015:2024, reeks = c("A", "B"))
  d$pos <- round(runif(nrow(d), 1, 4), 1)
  d$kruis <- rep(round(seq(-2, 3.5, length.out = 10), 1), 2)
  d$tweede <- rep(round(seq(-22, 43, length.out = 10)), 2)
  d$tweede_pos <- rep(round(seq(4, 45, length.out = 10)), 2)
  d
}

test_that("value_limits across zero widen to round ticks with zero", {
  expect_equal(cpb_limit_ticks(c(-2.5, 4), widen = TRUE), -3:4)
  expect_equal(cpb_limit_ticks(c(-3.77, 5.8), widen = TRUE),
               seq(-4, 6, by = 2))
})

test_that("value_limits with value_crop keep their ends, with zero", {
  expect_equal(cpb_limit_ticks(c(-2.5, 4), widen = FALSE),
               c(-2.5, -1, 0, 1, 2, 3, 4))
  expect_equal(cpb_limit_ticks(c(-3.77, 5.8), widen = FALSE),
               c(-3.77, -2, 0, 2, 4, 5.8))
})

test_that("a step from zero that reaches both ends keeps the limits", {
  expect_equal(cpb_limit_ticks(c(-3, 4.5), widen = TRUE),
               seq(-3, 4.5, by = 1.5))
  expect_equal(cpb_limit_ticks(c(-3, 4.5), widen = FALSE),
               seq(-3, 4.5, by = 1.5))
})

test_that("value_limits on one side of zero keep the even split", {
  expect_equal(cpb_limit_ticks(c(0, 5)), cpb_axis_ticks(0, 5)$breaks)
  expect_equal(cpb_limit_ticks(c(1.3, 4.7)), cpb_axis_ticks(1.3, 4.7)$breaks)
  expect_equal(cpb_limit_ticks(c(-2, 4)), cpb_axis_ticks(-2, 4)$breaks)
})

test_that("cpb_col and cpb_line give zero a tick within value_limits", {
  d <- data.frame(jaar = 2015:2024, w = seq(-2.2, 3.8, length.out = 10))
  col <- zt_axes(cpb_col(d, jaar, w, value_limits = c(-2.5, 4)))
  expect_equal(col$left, -3:4)
  crop <- zt_axes(cpb_line(d, jaar, w, value_limits = c(-1.5, 3.2),
                           value_crop = TRUE))
  expect_equal(crop$left, c(-1.5, 0, 1, 2, 3.2))
})

test_that("value_breaks without zero stay as given, with a message", {
  d <- data.frame(jaar = 2015:2024, w = seq(-2.2, 3.8, length.out = 10))
  expect_message(
    p <- cpb_line(d, jaar, w, value_breaks = c(-3, -1, 1, 3, 5)),
    "no tick at zero"
  )
  expect_equal(zt_axes(p)$left, c(-3, -1, 1, 3, 5))
  expect_no_message(cpb_line(d, jaar, w, value_breaks = c(-4, -2, 0, 2, 4)))
  up <- data.frame(jaar = 1:5, w = c(2, 3, 4, 5, 6))
  expect_no_message(cpb_line(up, jaar, w, value_breaks = c(2, 4, 6)))
})

test_that("both zeros share a gridline when the left axis starts at zero", {
  d <- zt_data()
  ax <- zt_axes(suppressMessages(cpb_col(d, jaar, pos, fill = reeks,
                                         sec_y = tweede, sec_type = "line")))
  expect_length(zt_zero(ax$left), 1)
  expect_identical(zt_zero(ax$left), zt_zero(ax$right))
  expect_lt(min(ax$left), 0)
  expect_lte(length(ax$left), 8)
})

test_that("both zeros share a gridline with columns on the right axis", {
  d <- zt_data()
  ax <- zt_axes(suppressMessages(cpb_area(d, jaar, pos, fill = reeks,
                                          sec_y = tweede, sec_type = "col")))
  expect_identical(zt_zero(ax$left), zt_zero(ax$right))
  expect_lte(length(ax$left), 8)
})

test_that("both zeros share a gridline when the right series stays positive", {
  d <- zt_data()[1:10, ]
  ax <- zt_axes(cpb_line(d, jaar, kruis, sec_y = tweede_pos))
  expect_length(zt_zero(ax$right), 1)
  expect_identical(zt_zero(ax$left), zt_zero(ax$right))
})

test_that("a right series away from zero gets a zero on the left zero", {
  d <- data.frame(jaar = 2015:2024, w = c(-2, -1, 0, 1, 2, 3, 4, 5, 6, 5),
                  s = c(5, 10, 15, 20, 25, 30, 35, 30, 25, 20))
  ax <- zt_axes(cpb_line(d, jaar, w, sec_y = s))
  expect_length(zt_zero(ax$right), 1)
  expect_identical(zt_zero(ax$left), zt_zero(ax$right))
  # the data fill at least half of the right axis
  expect_gte(diff(range(d$s)), 0.5 * diff(range(ax$right)))
})

test_that("a right series far from zero keeps its own range", {
  d <- data.frame(jaar = 2015:2024, w = c(-2, -1, 0, 1, 2, 3, 4, 5, 6, 5),
                  s = seq(80, 125, 5))
  ax <- zt_axes(cpb_line(d, jaar, w, sec_y = s))
  # a zero would leave the data less than half of the right axis
  expect_length(zt_zero(ax$right), 0)
  expect_gt(min(ax$right), 0)
})

test_that("zeros that already share a gridline stay as they were", {
  d <- zt_data()[1:10, ]
  ax <- zt_axes(cpb_line(d, jaar, kruis, sec_y = tweede))
  expect_equal(ax$left, -2:4)
  expect_identical(zt_zero(ax$left), zt_zero(ax$right))
})

test_that("a right axis across zero has a zero when the left axis has none", {
  d <- data.frame(jaar = 2015:2024, w = seq(1, 4, length.out = 10),
                  s = seq(-30, 40, length.out = 10))
  ax <- zt_axes(cpb_line(d, jaar, w, sec_y = s))
  expect_length(zt_zero(ax$left), 0)
  expect_length(zt_zero(ax$right), 1)
})

test_that("columns on the right axis start at its zero", {
  d <- data.frame(jaar = 2015:2024, w = seq(1, 4, length.out = 10),
                  s = seq(-30, 40, length.out = 10))
  p <- cpb_line(d, jaar, w, sec_y = s, sec_type = "col")
  b <- suppressMessages(suppressWarnings(ggplot2::ggplot_build(p)))
  sc <- b$layout$panel_scales_y[[1]]
  base <- stats::approx(as.numeric(sc$secondary.axis$breaks),
                        as.numeric(sc$breaks), xout = 0)$y
  cols <- b$data[[which(vapply(p$layers, function(l) {
    inherits(l$geom, "GeomCol")
  }, logical(1)))[1]]]
  expect_equal(nrow(cols), 10)
  expect_true(all(abs(pmin(cols$ymin, cols$ymax) - base) < 1e-9 |
                    abs(pmax(cols$ymin, cols$ymax) - base) < 1e-9))
})

test_that("columns on the right axis take zero into the axis", {
  d <- data.frame(jaar = 2015:2024, w = seq(1, 4, length.out = 10),
                  s = seq(20, 40, length.out = 10))
  ax <- zt_axes(cpb_line(d, jaar, w, sec_y = s, sec_type = "col"))
  expect_length(zt_zero(ax$right), 1)
})

test_that("sec_limits without zero under columns give a message", {
  d <- data.frame(jaar = 2015:2024, w = seq(1, 4, length.out = 10),
                  s = seq(20, 40, length.out = 10))
  expect_message(
    cpb_line(d, jaar, w, sec_y = s, sec_type = "col", sec_limits = c(10, 50)),
    "leaves out zero"
  )
})

test_that("the key of the right-axis columns draws only its own colour", {
  key <- cpb_sec_col_key("#E5007D")
  data <- data.frame(colour = "#0058B8", fill = "#0058B8", alpha = NA,
                     linewidth = 0.5, linetype = 1)
  expect_s3_class(key(data, list(), c(1, 1)), "null")
  data$colour <- "#e5007d"
  expect_false(inherits(key(data, list(), c(1, 1)), "null"))
})
