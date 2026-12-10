# The value axis at the bottom and at the top

axis_data <- function() {
  lv <- c("laag", "midden", "hoog", "alle")
  data.frame(
    groep = factor(lv, levels = lv),
    p5  = c(-2.1, -1.4, -0.8, -1.6),
    p25 = c(-0.5, -0.2, 0.3, -0.1),
    p50 = c(0.4, 0.6, 1.0, 0.7),
    p75 = c(1.2, 1.4, 1.9, 1.5),
    p95 = c(2.9, 3.2, 3.8, 3.0)
  )
}
axis_box <- function(...) {
  cpb_box(axis_data(), x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
          p95 = p95, orientation = "horizontal", ...)
}
has_second_axis <- function(p) {
  inherits(p$scales$get_scales("y")$secondary.axis, "AxisSecondary")
}

test_that("value_axis = both gives the value axis a copy at the other side", {
  p <- axis_box(value_axis = "both")
  expect_true(has_second_axis(p))
  expect_false(has_second_axis(axis_box(value_axis = "bottom")))
  expect_false(has_second_axis(axis_box(value_axis = "top")))
  expect_no_error(ggplot2::ggplot_build(p))
})

test_that("value_axis = both cannot be combined with sec_y", {
  d <- axis_data()
  d$s <- c(1, 2, 3, 4)
  expect_error(
    cpb_box(d, x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
            p95 = p95, orientation = "vertical", sec_y = s,
            value_axis = "both"),
    "cannot be combined"
  )
})
