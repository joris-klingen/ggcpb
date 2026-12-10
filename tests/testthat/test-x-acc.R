# The step between the ticks of a numeric x-axis

test_that("x_acc sets the step between the ticks of a numeric x", {
  x <- 1999 + (0:323) / 12
  tk <- cpb_x_ticks(x, min(x), max(x), edge = TRUE, x_acc = 5)
  expect_equal(tk$breaks, seq(2000, 2025, by = 5))
  tk <- cpb_x_ticks(x, min(x), max(x), edge = TRUE, x_acc = 10)
  expect_equal(tk$breaks, c(2000, 2010, 2020))
  # no multiple inside the axis: the usual ticks
  tk <- cpb_x_ticks(c(2001, 2003), 2001, 2003, edge = TRUE, x_acc = 10)
  expect_true(all(tk$breaks >= 2001 & tk$breaks <= 2003))
  expect_error(cpb_x_ticks(x, 1, 2, TRUE, x_acc = -1), "positive number")
})

test_that("x_acc reaches the axis of a figure", {
  d <- data.frame(x = 1999 + (0:323) / 12, y = sin((0:323) / 20))
  p <- cpb_line(d, x = x, y = y, x_acc = 5)
  sc <- ggplot2::ggplot_build(p)$layout$panel_scales_x[[1]]
  expect_equal(sc$get_breaks(), seq(2000, 2025, by = 5))
  p <- cpb_col(d, x = x, y = y, x_acc = 5)
  sc <- ggplot2::ggplot_build(p)$layout$panel_scales_x[[1]]
  expect_equal(sc$get_breaks(), seq(2000, 2025, by = 5))
})

test_that("x_acc is for a numeric x only", {
  d <- data.frame(x = as.Date("2020-01-01") + 0:30, y = 1:31)
  expect_error(cpb_line(d, x = x, y = y, x_acc = 5), "numeric")
})
