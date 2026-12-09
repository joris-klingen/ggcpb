test_that("cpb_line(points = TRUE) leaves room for the markers", {
  d <- data.frame(x = 1:10,
                  y = c(1.2, 2.4, 1.8, 3.1, 2.2, -0.6, 3.4, 2.9, 1.1, 2.6))

  rng <- function(p) {
    pp <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]
    list(x = pp$x.range, y = pp$y.range)
  }

  # a plain line keeps the tight panel on x (the axis meets the data
  # exactly); y is flush to pretty() breaks instead of the raw data,
  # so its range can run a little past the data on either side
  bare <- rng(cpb_line(d, x = x, y = y))
  expect_equal(bare$x, c(1, 10))
  expect_equal(bare$y, range(pretty(range(d$y))))

  # markers have a radius, so a marker exactly on the panel edge would
  # be cut in half if clipping stayed on -- the panel itself stays
  # pinned to the data range either way (a flush axis with points
  # still reads flush), but clip switches off so that edge marker
  # still draws in full, just past the strict panel boundary
  pts <- rng(cpb_line(d, x = x, y = y, points = TRUE))
  expect_equal(pts$x, c(1, 10))
  built_pts <- ggplot2::ggplot_build(cpb_line(d, x = x, y = y, points = TRUE))
  expect_equal(built_pts$layout$coord$clip, "off")
})

test_that("the point margin (via clip) survives a user-supplied x scale", {
  d <- data.frame(x = 1:10, y = 1:10)
  p <- cpb_line(d, x = x, y = y, points = TRUE) +
    ggplot2::scale_x_continuous(breaks = c(2, 6, 10))
  b <- ggplot2::ggplot_build(p)
  # a follow-up scale_x_continuous() replaces the scale, but clip lives
  # on the coord, a separate plot component, so it survives untouched
  expect_equal(b$layout$coord$clip, "off")
  xr <- b$layout$panel_params[[1]]$x.range
  expect_equal(xr, c(1, 10))
})

test_that("value_limits narrower than the data widen the axis, no cropping", {
  d <- data.frame(x = 1:10,
                  y = c(1.2, 2.4, 1.8, 3.1, 2.2, -0.6, 3.4, 2.9, 1.1, 2.6))
  # value_limits asks for the span the axis must *at least* cover. The
  # data runs past it at both ends, so the breaks are extended outward
  # in their own step rather than the ends being hidden -- nothing is
  # cropped, so clip stays "off" and the markers sitting on the panel
  # edge still draw whole.
  expect_no_warning(expect_message(
    p <- cpb_line(d, x = x, y = y, points = TRUE, value_limits = c(0, 3)),
    "runs past `value_limits`"
  ))
  b <- ggplot2::ggplot_build(p)
  expect_equal(b$layout$coord$clip, "off")

  extra_y <- b$data[[which(vapply(p$layers,
                                 function(l) {
                                   inherits(l$geom,
                                            "GeomLine")
                                 }, TRUE))]]$y
  expect_false(anyNA(extra_y))
  expect_equal(extra_y, d$y)

  yr <- b$layout$panel_params[[1]]$y.range
  expect_lte(yr[1], min(d$y))
  expect_gte(yr[2], max(d$y))
})

test_that("widening the axis past value_limits gives a message", {
  d <- data.frame(x = 1:3, y = c(1, 2, 4))
  expect_message(cpb_line(d, x = x, y = y, value_limits = c(0, 3)),
                 "runs past `value_limits`, so the axis is widened to 0 to 4")
  expect_message(cpb_line(d, x = x, y = y, value_limits = c(0, 3)),
                 "Use `value_crop = TRUE`", fixed = TRUE)
  expect_no_message(cpb_line(d, x = x, y = y, value_limits = c(0, 5)))
  # a rounding error over the limit is not worth a message
  d$y[3] <- 3 + 1e-12
  expect_no_message(cpb_line(d, x = x, y = y, value_limits = c(0, 3)))
})

test_that("a stacked total a rounding error over 100 is drawn, not censored", {
  # these shares sum to exactly 100, but position_stack() adds them in
  # reverse and tops out at 100 + 1e-14
  raw <- c(3.03, 6.10, 8.66)
  shares <- 100 * raw / sum(raw)

  d <- data.frame(
    jaar  = rep(2020:2021, each = 3),
    grp   = factor(rep(c("a", "b", "c"), times = 2)),
    share = rep(shares, times = 2)
  )

  has_na <- function(p) {
    any(vapply(
      ggplot2::ggplot_build(p)$data,
      function(l) if ("y" %in% names(l)) anyNA(l$y) else FALSE,
      logical(1)
    ))
  }

  col <- cpb_col(d, x = jaar, y = share, fill = grp, pct_axis = TRUE,
                 position = "stack")
  expect_false(has_na(col))

  area <- cpb_area(d, x = jaar, y = share, fill = grp, pct_axis = TRUE)
  expect_false(has_na(area))
  # the area has to survive all the way to a grob, not just to build
  expect_no_error(ggplot2::ggplotGrob(area))

  # the axis still reads as 0-100
  lims <- ggplot2::ggplot_build(col)$layout$panel_scales_y[[1]]$get_limits()
  expect_equal(lims, c(0, 100))
})

test_that("the axis covers every stack as ggplot2 draws it", {
  y_lims <- function(p) p$scales$get_scales("y")$limits
  top <- function(p) {
    l <- which(vapply(p$layers,
                      function(l) {
                        inherits(l$geom,
                                 c("GeomCol", "GeomArea"))
                      }, TRUE))
    max(suppressWarnings(ggplot2::layer_data(p, l))$ymax, na.rm = TRUE)
  }

  # an NA segment does not hide the rest of its column
  col_na <- data.frame(x = rep(c("a", "b"), each = 2),
                       s = rep(c("s1", "s2"), 2),
                       y = c(10, 20, 50, NA))
  p <- cpb_col(col_na, x = x, y = y, fill = s)
  expect_gte(y_lims(p)[2], 50)

  # geom_area() fills in the NA (17.5) and stacks the 50 on top of it
  area_na <- data.frame(x = rep(1:3, each = 2), s = rep(c("s1", "s2"), 3),
                        y = c(10, 20, 50, NA, 15, 15))
  p <- cpb_area(area_na, x = x, y = y, fill = s)
  expect_equal(top(p), 67.5)
  expect_gte(y_lims(p)[2], 67.5)

  # facets stack per panel, not across panels
  fac <- data.frame(x = rep(c("a", "b"), 4),
                    s = rep(c("s1", "s1", "s2", "s2"), 2),
                    j = rep(c("2020", "2021"), each = 4), y = rep(c(10, 20), 4))
  stacked <- cpb_col(fac, x = x, y = y, fill = s, facet = j,
                     position = "stack")
  expect_equal(y_lims(stacked)[2], 40)
  expect_equal(y_lims(cpb_area(transform(fac, x = rep(1:2, 4)), x = x, y = y,
                               fill = s, facet = j))[2], 40)
})

test_that("value_crop makes value_limits a window and warns", {
  d <- data.frame(x = c("a", "b", "c"), y = c(1, 2, 4))
  expect_warning(p <- cpb_col(d, x = x, y = y, value_limits = c(0, 3),
                              value_crop = TRUE),
                 "not all data is shown")
  b <- ggplot2::ggplot_build(p)
  expect_equal(b$layout$panel_params[[1]]$y$continuous_range, c(0, 3))
  expect_equal(b$layout$panel_params[[1]]$y$get_breaks(), c(0, 1, 2, 3))
  expect_equal(b$layout$coord$clip, "on")
  # horizontal, line and scatter crop the same way
  expect_warning(cpb_col(d, x = x, y = y, value_limits = c(0, 3),
                         value_crop = TRUE,
                         orientation = "horizontal"), "not all data")
  dl <- data.frame(x = 1:3, y = c(1, 2, 4))
  expect_warning(
    cpb_line(dl, x = x, y = y, value_limits = c(0, 3), value_crop = TRUE),
    "not all data"
  )
  expect_warning(
    cpb_scatter(dl, x = x, y = y, value_limits = c(0, 3), value_crop = TRUE),
    "not all data"
  )
  # nothing outside the window: no warning
  expect_no_warning(cpb_line(dl, x = x, y = y, value_limits = c(0, 5),
                             value_crop = TRUE))
  expect_error(cpb_line(dl, x = x, y = y, value_crop = TRUE),
               "needs `value_limits`")
})

test_that("value_crop works for histograms", {
  d <- data.frame(v = rep(1:5, times = c(30, 5, 3, 2, 1)))
  expect_warning(p <- cpb_hist(d, x = v, value_limits = c(0, 10),
                               value_crop = TRUE),
                 "not all data")
  b <- ggplot2::ggplot_build(p)
  expect_equal(b$layout$panel_params[[1]]$y$continuous_range, c(0, 10))
  expect_equal(b$layout$coord$clip, "on")
})

test_that("value_crop crops cpb_dot and cpb_box, warns and renders", {
  dot_df <- data.frame(x = c("a", "b", "c"), y = c(1, 2, 8),
                       lower = c(0.5, 1.5, 6), upper = c(1.5, 2.5, 10))
  box_df <- data.frame(groep = c("a", "b"), p5 = c(1, 2), p25 = c(2, 3),
                       p50 = c(3, 4), p75 = c(4, 5), p95 = c(5, 9))
  # coord_flip() makes the value axis x in the panel parameters
  value_range <- function(b, orientation) {
    pp <- b$layout$panel_params[[1]]
    (if (orientation == "horizontal") pp$x else pp$y)$continuous_range
  }
  for (orientation in c("vertical", "horizontal")) {
    expect_warning(
      p <- cpb_dot(dot_df, x = x, y = y, lower = lower, upper = upper,
                   value_limits = c(0, 4), value_crop = TRUE,
                   orientation = orientation),
      paste0("shows only 0 to 4, so not all data is shown ",
             "(the data runs from 0.5 to 10)"),
      fixed = TRUE
    )
    b <- ggplot2::ggplot_build(p)
    expect_equal(value_range(b, orientation), c(0, 4))
    expect_equal(b$layout$coord$clip, "on")
    expect_no_error(ggplot2::ggsave(tempfile(fileext = ".png"), p, width = 4,
                                    height = 3))

    expect_warning(
      p <- cpb_box(box_df, x = groep, p5 = p5, p25 = p25, p50 = p50,
                   p75 = p75, p95 = p95,
                   value_limits = c(0, 6), value_crop = TRUE,
                   orientation = orientation),
      "shows only 0 to 6, so not all data is shown (the data runs from 1 to 9)",
      fixed = TRUE
    )
    b <- ggplot2::ggplot_build(p)
    expect_equal(value_range(b, orientation), c(0, 6))
    expect_equal(b$layout$coord$clip, "on")
    expect_no_error(ggplot2::ggsave(tempfile(fileext = ".png"), p, width = 4,
                                    height = 3))
  }
  # data inside the window: no warning
  expect_no_warning(cpb_box(box_df, x = groep, p5 = p5, p25 = p25,
                            p50 = p50, p75 = p75,
                            p95 = p95, value_limits = c(0, 10),
                            value_crop = TRUE))
})
