# The zero of the second axis

test_that("the zeros of both axes sit on the same gridline", {
  a <- c(1, 2, 3, -1, 2, 3, -2, 4, 1, 0)
  breaks <- seq(-10, 10, by = 5)
  aligned <- cpb_sec_zero_breaks(breaks, a)
  expect_equal(length(aligned), length(breaks))
  expect_equal(which(aligned == 0), which(breaks == 0))
  expect_true(min(aligned) <= min(a) && max(aligned) >= max(a))
  # the step is round: 4 / 2 = 2 steps, so 2 per gridline fits -2 to 4
  expect_equal(aligned, c(-4, -2, 0, 2, 4))
})

test_that("no alignment without a zero on the first axis or a second series across zero", {
  expect_null(cpb_sec_zero_breaks(seq(1, 5), c(-1, 2)))
  expect_null(cpb_sec_zero_breaks(seq(-10, 10, by = 5), c(1, 2)))
  expect_null(cpb_sec_zero_breaks(seq(-10, 10, by = 5), c(-2, -1)))
  # zero at the end of the primary axis: nothing to line up
  expect_null(cpb_sec_zero_breaks(seq(0, 10, by = 5), c(-1, 2)))
})

test_that("sec_limits and sec_at keep the axis as given", {
  breaks <- seq(-10, 10, by = 5)
  out <- cpb_find_sec_breaks(breaks, c(-1, 2), sec_limits = c(-3, 6))
  expect_equal(range(out), c(-3, 6))
  out <- cpb_find_sec_breaks(breaks, c(-1, 2), sec_at = c(0, 1, 2, 3, 4))
  expect_equal(out, c(0, 1, 2, 3, 4))
})
