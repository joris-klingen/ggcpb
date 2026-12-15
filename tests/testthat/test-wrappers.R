# test-wrappers.R ----

test_that("cpb_col returns a ggplot with a GeomCol layer and a fill scale", {
  df <- data.frame(
    year  = rep(2021:2022, each = 2),
    group = rep(c("a", "b"), 2),
    value = c(1, 2, 3, 4)
  )
  p <- cpb_col(df, x = year, y = value, fill = group)

  expect_s3_class(p, "ggplot")
  expect_true(any(vapply(p$layers, function(l) inherits(l$geom, "GeomCol"),
                         logical(1))))
  expect_s3_class(p$theme, "theme")
  has_fill_scale <- any(vapply(p$scales$scales,
                               function(s) "fill" %in% s$aesthetics,
                               logical(1)))
  expect_true(has_fill_scale)
})

test_that("cpb_col adds a value-label layer when requested", {
  df <- data.frame(year = 2021:2022, value = c(1, 2))
  p <- cpb_col(df, x = year, y = value, value_labels = value)
  expect_true(any(vapply(p$layers, function(l) inherits(l$geom, "GeomText"),
                         logical(1))))
})

test_that("cpb_col without a fill column adds no colour/fill scale", {
  df <- data.frame(year = 2021:2022, value = c(1, 2))
  p <- cpb_col(df, x = year, y = value)
  has_colour_scale <- any(vapply(p$scales$scales, function(s) {
    any(c("fill", "colour") %in% s$aesthetics)
  }, logical(1)))
  expect_false(has_colour_scale)
})

test_that("cpb_area returns a stacked-area ggplot with a fill scale", {
  df <- data.frame(
    year    = rep(2020:2021, each = 2),
    bron    = rep(c("gas", "elektriciteit"), 2),
    aandeel = c(60, 40, 55, 45)
  )
  p <- cpb_area(df, x = year, y = aandeel, fill = bron)
  expect_s3_class(p, "ggplot")
  expect_true(inherits(p$layers[[1]]$geom, "GeomArea"))
  has_fill_scale <- any(vapply(p$scales$scales,
                               function(s) "fill" %in% s$aesthetics,
                               logical(1)))
  expect_true(has_fill_scale)
})

test_that("cpb_line adds a colour scale only when colour is mapped", {
  df1 <- data.frame(jaar = 2018:2020, waarde = c(1, 2, 3))
  p1 <- cpb_line(df1, x = jaar, y = waarde)
  expect_true(inherits(p1$layers[[1]]$geom, "GeomLine"))
  # the value axis always gets its own flush y scale (see the
  # always-flush test below); only a *colour* scale is conditional
  expect_null(p1$scales$get_scales("colour"))

  df2 <- data.frame(
    jaar   = rep(2018:2019, 2),
    g      = rep(c("a", "b"), each = 2),
    waarde = 1:4
  )
  p2 <- cpb_line(df2, x = jaar, y = waarde, colour = g)
  has_colour_scale <- any(
    vapply(p2$scales$scales, function(s) "colour" %in% s$aesthetics, logical(1))
  )
  expect_true(has_colour_scale)
})

test_that("cpb_box builds an errorbar-plus-boxplot combination", {
  df <- data.frame(
    groep = c("a", "b"),
    p5  = c(-8, -6),
    p25 = c(-4, -3),
    p50 = c(-2, -1),
    p75 = c(0, 1),
    p95 = c(3, 4)
  )
  # data spans zero, so a zero line is drawn underneath the boxes first
  p <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
               p75 = p75, p95 = p95)
  expect_length(p$layers, 3)
  expect_true(inherits(p$layers[[1]]$geom, "GeomHline"))
  expect_true(inherits(p$layers[[2]]$geom, "GeomErrorbar"))
  expect_true(inherits(p$layers[[3]]$geom, "GeomBoxplot"))
})

test_that("cpb_key_errorbar draws a capped bar, not a bare line", {
  key_data <- data.frame(colour = "black", linewidth = 0.4,
                         linetype = 1, alpha = NA)

  glyph_h <- cpb_key_errorbar("horizontal")
  g_h <- glyph_h(key_data, list(), NULL)
  expect_s3_class(g_h, "gTree")
  expect_length(g_h$children, 3) # the bar itself plus a cap at each end

  glyph_v <- cpb_key_errorbar("vertical")
  g_v <- glyph_v(key_data, list(), NULL)
  expect_length(g_v$children, 3)
})

test_that("all wrappers can be built into a gtable without error", {
  df <- data.frame(
    groep = c("a", "b"),
    p5  = c(-8, -6), p25 = c(-4, -3), p50 = c(-2, -1), p75 = c(0, 1),
    p95 = c(3, 4)
  )
  p <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
               p75 = p75, p95 = p95)
  expect_no_error(ggplot2::ggplotGrob(p))
})

test_that("the zero line is drawn automatically per house convention", {
  has_hline <- function(p) {
    any(vapply(p$layers, function(l) inherits(l$geom, "GeomHline"), logical(1)))
  }

  # bars/areas are anchored at zero: always drawn, unless disabled
  df <- data.frame(x = c("a", "b"), y = c(1, 2), g = c("a", "b"))
  expect_true(has_hline(cpb_col(df, x = x, y = y)))
  expect_false(has_hline(cpb_col(df, x = x, y = y, zeroline = FALSE)))
  expect_true(has_hline(cpb_area(df, x = x, y = y, fill = g)))

  # lines and boxes: only when the data spans (or touches) zero
  expect_false(has_hline(cpb_line(df, x = x, y = y)))
  df2 <- data.frame(x = c("a", "b"), y = c(-1, 2))
  expect_true(has_hline(cpb_line(df2, x = x, y = y)))
})

test_that("the zero line layers correctly: over bars, under lines", {
  df <- data.frame(x = c("a", "b"), y = c(-1, 2))
  p <- cpb_col(df, x = x, y = y)
  is_hline <- vapply(p$layers,
                     function(l) inherits(l$geom, "GeomHline"), logical(1))
  expect_equal(p$layers[[which(is_hline)]]$aes_params$colour, "black")
  expect_gt(which(is_hline), which(vapply(p$layers, function(l) {
    inherits(l$geom, "GeomCol")
  }, logical(1))))

  p2 <- cpb_line(df, x = x, y = y)
  is_hline2 <- vapply(p2$layers,
                      function(l) inherits(l$geom, "GeomHline"), logical(1))
  expect_equal(unname(which(is_hline2)), 1L)
})

test_that("wrappers forward the theme knobs to theme_cpb", {
  df <- data.frame(x = c("a", "b"), y = c(1, 2))
  p <- cpb_col(df, x = x, y = y,
               minor = TRUE, ticks = FALSE, axis_text_size = 6,
               grid_colour = "grey50")
  th <- p$theme
  expect_s3_class(th$panel.grid.minor.y, "element_line")
  expect_null(th$axis.ticks.x)
  expect_equal(th$axis.text$size, 6)
  expect_equal(th$panel.grid.major.y$colour, "grey50")
})

test_that("cpb_box errorbars dodge by group without a fill warning", {
  df <- data.frame(
    groep = rep(c("a", "b"), each = 2),
    jaar  = rep(c("2026", "2027"), 2),
    p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5
  )
  expect_no_warning(
    ggplot2::ggplotGrob(
      cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
              p75 = p75, p95 = p95,
              fill = jaar, position = ggplot2::position_dodge(width = 0.75),
              reverse_legend = TRUE)
    )
  )
})

test_that("cpb_line draws a single unmapped series in CPB blue", {
  df <- data.frame(x = 1:3, y = 4:6)
  p <- cpb_line(df, x = x, y = y)
  expect_equal(p$layers[[1]]$aes_params$colour, unname(cpb_cols(6)))
  expect_equal(p$layers[[1]]$aes_params$linewidth, 0.55)
  p2 <- cpb_line(df, x = x, y = y, line_colour = "red")
  expect_equal(p2$layers[[1]]$aes_params$colour, "red")
})

test_that("cpb_line and cpb_area render ylab as the subtitle", {
  df <- data.frame(x = 1:3, y = 4:6, g = "a")
  p <- cpb_line(df, x = x, y = y, ylab = "%")
  expect_equal(p$labels$subtitle, "%")
  p2 <- cpb_area(df, x = x, y = y, fill = g, ylab = "aandeel")
  expect_equal(p2$labels$subtitle, "aandeel")
  # an explicit subtitle keeps ylab on the axis
  p3 <- cpb_line(df, x = x, y = y, ylab = "%", subtitle = "sub")
  expect_equal(p3$labels$subtitle, "sub")
  expect_equal(p3$labels$y, "%")
})

test_that("cpb_box fills unmapped boxes in CPB blue with thin strokes", {
  df <- data.frame(groep = c("a", "b"),
                   p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5)
  p <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
               p75 = p75, p95 = p95)
  box <- p$layers[[2]]
  expect_equal(box$aes_params$fill, unname(cpb_cols(6)))
  expect_equal(box$aes_params$linewidth, 0.25)
})

test_that("the value axis is always flush at both ends via pretty() breaks", {
  df_pos <- data.frame(x = c("a", "b"), y = c(1, 2))
  sc <- cpb_col(df_pos, x = x, y = y)$scales$get_scales("y")
  expect_equal(sc$expand, ggplot2::expansion(mult = c(0, 0)))
  expect_true(sc$limits[1] <= 0 && sc$limits[2] >= 2)

  df_neg <- data.frame(x = c("a", "b"), y = c(-1, -2))
  sc2 <- cpb_col(df_neg, x = x, y = y)$scales$get_scales("y")
  expect_equal(sc2$expand, ggplot2::expansion(mult = c(0, 0)))
  expect_true(sc2$limits[1] <= -2 && sc2$limits[2] >= 0)

  # mixed-sign data is now flush too (axis limits sit exactly on the data)
  df_mix <- data.frame(x = c("a", "b"), y = c(-1, 2))
  sc3 <- cpb_col(df_mix, x = x, y = y)$scales$get_scales("y")
  expect_false(is.null(sc3))
  expect_true(sc3$limits[1] <= -1 && sc3$limits[2] >= 2)
})

test_that("cpb_col value_breaks land on the wrapper-built value scale", {
  df <- data.frame(x = c("a", "b"), y = c(10, 60))
  sc <- cpb_col(df, x = x, y = y, pct_axis = TRUE,
                value_breaks = seq(0, 70, 10))$scales$get_scales("y")
  expect_equal(sc$breaks, seq(0, 70, 10))
  expect_true(is.function(sc$labels))
})

test_that("cpb_line draws the value axis flush via the scale", {
  df <- data.frame(x = c("a", "b", "c"), y = 4:6)
  p <- cpb_line(df, x = x, y = y)
  # coord is left at its default expand so a discrete x axis keeps its
  # normal padding (a blanket coord_cartesian(expand = FALSE) here
  # previously clipped markers/labels at the first or last category);
  # the value axis flush comes from the scale's own limits/expand. (A
  # *numeric* x instead gets its own coord-based flush by default now
  # -- see the x_lim_follow_data tests -- since only that survives a
  # caller's own follow-up scale_x_continuous(); a discrete x cannot
  # use the same trick, for the reason above, so it keeps the
  # scale-based flush and this test's original x = 1:3 case no longer
  # demonstrates it.)
  expect_true(p$coordinates$expand)
  sc <- p$scales$get_scales("y")
  expect_equal(sc$expand, ggplot2::expansion(mult = c(0, 0)))
  expect_true(sc$limits[1] <= 4 && sc$limits[2] >= 6)
})

test_that("cpb_line keeps discrete x padding with points = TRUE on request", {
  df <- data.frame(cat = factor(c("18-25", "26-35", "36-45"),
                                levels = c("18-25", "26-35", "36-45")),
                   y = c(5, 12, 18))
  # x_lim_follow_data defaults to TRUE now (see below), so this only
  # still protects against points = TRUE stripping the padding via
  # some *other*, unintended path when the caller has opted back into
  # ggplot2's normal padded margin
  p <- cpb_line(df, x = cat, y = y, points = TRUE, x_lim_follow_data = FALSE)
  built <- ggplot2::ggplot_build(p)
  xr <- built$layout$panel_params[[1]]$x.range
  # category positions are 1:3; a stripped discrete expansion would
  # make the range exactly c(1, 3) with no padding at either end
  expect_true(xr[1] < 1 && xr[2] > 3)
})

test_that("x_lim_follow_data defaults to TRUE: x axis flush to the data", {
  df <- data.frame(cat = factor(c("18-25", "26-35", "36-45"),
                                levels = c("18-25", "26-35", "36-45")),
                   y = c(5, 12, 18))
  p <- cpb_line(df, x = cat, y = y)
  built <- ggplot2::ggplot_build(p)
  xr <- built$layout$panel_params[[1]]$x.range
  expect_equal(xr, c(1, 3))
})

test_that("a whole-number x axis never gets a fractional break, flush or not", {
  # confirmed empirically to trip ggplot2's own default break algorithm
  # for a plain integer `x` (2010-2022 -> ..., 2012.5, ..., 2022.5)
  df <- data.frame(jaar = 2010:2022, mld = seq_len(13))
  for (follow in c(TRUE, FALSE)) {
    p <- cpb_line(df, x = jaar, y = mld, x_lim_follow_data = follow)
    br <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]$x$breaks
    br <- br[!is.na(br)]
    expect_true(all(br == round(br)), info = paste("follow =", follow))
  }
  # a very short range trips even base pretty() itself
  # (2020-2021 -> 2020, 2020.2, 2020.4, ...)
  df2 <- data.frame(jaar = 2020:2021, mld = c(1, 2))
  p2 <- cpb_line(df2, x = jaar, y = mld, x_lim_follow_data = TRUE)
  br2 <- ggplot2::ggplot_build(p2)$layout$panel_params[[1]]$x$breaks
  br2 <- br2[!is.na(br2)]
  expect_true(all(br2 == round(br2)))
  expect_true(length(br2) >= 2)
})

test_that("titled wrappers reserve the subtitle line when none is given", {
  df <- data.frame(x = c("a", "b"), y = c(1, 2))
  expect_equal(cpb_col(df, x = x, y = y, title = "t")$labels$subtitle, " ")
  expect_equal(cpb_line(df, x = x, y = y, title = "t")$labels$subtitle, " ")
  # no title -> no reserved line; explicit ylab still wins
  expect_null(cpb_col(df, x = x, y = y)$labels$subtitle)
  expect_equal(cpb_col(df, x = x, y = y, title = "t",
                       ylab = "u")$labels$subtitle, "u")
})

test_that("cpb_scatter picks the right colour treatment", {
  df <- data.frame(x = 1:4, y = 5:8, num = c(1, 2, 3, 4),
                   grp = c("a", "b", "a", "b"))

  # no colour mapping: house blue points
  p <- cpb_scatter(df, x = x, y = y)
  expect_true(inherits(p$layers[[1]]$geom, "GeomPoint"))
  expect_equal(p$layers[[1]]$aes_params$colour, unname(cpb_cols(6)))

  # numeric colour column: continuous gradient scale
  p2 <- cpb_scatter(df, x = x, y = y, colour = num)
  sc2 <- p2$scales$get_scales("colour")
  expect_s3_class(sc2, "ScaleContinuous")

  # discrete colour column: discrete CPB scale
  p3 <- cpb_scatter(df, x = x, y = y, colour = grp, colour_index = c(6, 2))
  sc3 <- p3$scales$get_scales("colour")
  expect_s3_class(sc3, "ScaleDiscrete")
})

test_that("cpb_scatter draws the zero line only when y spans zero", {
  has_hline <- function(p) {
    any(vapply(p$layers, function(l) inherits(l$geom, "GeomHline"), logical(1)))
  }
  df <- data.frame(x = 1:3, y = c(1, 2, 3))
  expect_false(has_hline(cpb_scatter(df, x = x, y = y)))
  df2 <- data.frame(x = 1:3, y = c(-1, 0, 2))
  expect_true(has_hline(cpb_scatter(df2, x = x, y = y)))
})

test_that("cpb_hist bins with house-blue bars, white outlines, flush counts", {
  df <- data.frame(waarde = rnorm(200))
  p <- cpb_hist(df, x = waarde, bins = 10)
  bar <- p$layers[[1]]
  expect_s3_class(bar$stat, "StatBin")
  expect_equal(bar$aes_params$fill, unname(cpb_cols(6)))
  expect_equal(bar$aes_params$colour, "white")
  expect_true(any(vapply(p$layers, function(l) inherits(l$geom, "GeomHline"),
                         logical(1))))
  sc <- p$scales$get_scales("y")
  expect_equal(sc$expand, ggplot2::expansion(mult = c(0, 0)))
  expect_no_error(ggplot2::ggplotGrob(p))
})

test_that("cpb_hist bins the same way on ggplot2 3.5 and 4.x", {
  # 4.x anchors the default bins at min(x) - width / 2, 3.5 at width / 2;
  # cpb_hist passes the 4.x binwidth and boundary explicitly
  df <- data.frame(waarde = c(8.6, 9.4, 10.1, 11.7, 12.2, 15.6))
  l <- ggplot2::layer_data(cpb_hist(df, x = waarde, bins = 5), 1)
  width <- diff(range(df$waarde)) / 4
  expect_equal(l$xmin[1], min(df$waarde) - width / 2)
  expect_equal(unique(round(l$xmax - l$xmin, 10)), round(width, 10))
  # an explicit binwidth or boundary is left to ggplot2
  expect_null(cpb_hist_bin_args(df$waarde, 1, NULL, list(), "fixed")$boundary)
  expect_null(cpb_hist_bin_args(df$waarde, NULL, 5, list(boundary = 0),
                                "fixed")$boundary)
  expect_null(cpb_hist_bin_args(df$waarde, NULL, 5, list(), "free_x")$boundary)
})

test_that("cpb_hist maps fill for grouped histograms", {
  df <- data.frame(waarde = rnorm(200), grp = rep(c("a", "b"), 100))
  p <- cpb_hist(df, x = waarde, fill = grp, bins = 10, colour_index = c(6, 2))
  has_fill_scale <- any(vapply(p$scales$scales,
                               function(s) "fill" %in% s$aesthetics,
                               logical(1)))
  expect_true(has_fill_scale)
})

test_that("forecast_from adds the raming window under the data, label on top", {
  df <- data.frame(jaar = 2020:2027, waarde = 1:8)
  p <- cpb_line(df, x = jaar, y = waarde, forecast_from = 2024.5)
  geoms <- vapply(p$layers, geom_class1, character(1))
  expect_true("GeomRect" %in% geoms)
  expect_true("GeomText" %in% geoms)
  # rect underneath the line, label on top
  expect_lt(which(geoms == "GeomRect"), which(geoms == "GeomLine"))
  expect_gt(which(geoms == "GeomText"), which(geoms == "GeomLine"))
  # label centred in the window
  lab <- p$layers[[which(geoms == "GeomText")]]
  expect_equal(lab$data$x[1], (2024.5 + 2027) / 2)
  expect_equal(lab$aes_params$label, "raming")

  # forecast_label = NULL suppresses the label
  p2 <- cpb_line(df, x = jaar, y = waarde, forecast_from = 2024.5,
                 forecast_label = NULL)
  geoms2 <- vapply(p2$layers, geom_class1, character(1))
  expect_false("GeomText" %in% geoms2)

  # also available on columns and areas
  df$grp <- "a"
  for (p3 in list(cpb_col(df, x = jaar, y = waarde, forecast_from = 2024.5),
                  cpb_area(df, x = jaar, y = waarde, fill = grp,
                           forecast_from = 2024.5))) {
    geoms3 <- vapply(p3$layers, geom_class1, character(1))
    expect_true(all(c("GeomRect", "GeomText") %in% geoms3))
  }
})

test_that("cpb_line draws an uncertainty band under the lines", {
  df <- data.frame(jaar = 2020:2025, waarde = 1:6)
  df$lo <- df$waarde - 1
  df$hi <- df$waarde + 1
  p <- cpb_line(df, x = jaar, y = waarde, ymin = lo, ymax = hi)
  geoms <- vapply(p$layers, geom_class1, character(1))
  expect_true("GeomRibbon" %in% geoms)
  expect_lt(which(geoms == "GeomRibbon"), which(geoms == "GeomLine"))

  # grouped bands take the series colours but stay out of the legend
  df2 <- rbind(df, transform(df, waarde = waarde + 3, lo = lo + 3, hi = hi + 3))
  df2$reeks <- rep(c("a", "b"), each = 6)
  p2 <- cpb_line(df2, x = jaar, y = waarde, colour = reeks,
                 ymin = lo, ymax = hi, colour_index = c(6, 2))
  expect_no_error(ggplot2::ggplotGrob(p2))
  expect_identical(p2$guides$guides$fill, "none")
})

test_that("cpb_box box_style = 'james' and 'modern' build the legacy box", {
  df <- data.frame(groep = c("a", "b"),
                   p5 = 0.2, p25 = 0.4, p50 = 0.6, p75 = 0.7, p95 = 0.9)
  for (style in c("james", "modern")) {
    p <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
                 p75 = p75, p95 = p95,
                 box_style = style, orientation = "horizontal")
    geoms <- vapply(p$layers, geom_class1, character(1))
    # two capless whiskers, borderless box, median tick
    expect_equal(sum(geoms == "GeomErrorbar"), 3)
    expect_true("GeomBoxplot" %in% geoms)
    box <- p$layers[[which(geoms == "GeomBoxplot")]]
    expect_true(is.na(box$aes_params$colour))
    # value labels on by default
    expect_true("GeomText" %in% geoms)
    expect_no_error(ggplot2::ggplotGrob(p))
  }

  # style-specific colours: james blue box/black median, modern light
  # blue box/dark blue median
  pj <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
                p75 = p75, p95 = p95,
                box_style = "james")
  gj <- vapply(pj$layers, geom_class1, character(1))
  expect_equal(pj$layers[[which(gj == "GeomBoxplot")]]$aes_params$fill,
               unname(cpb_cols(6)))
  med_j <- pj$layers[[max(which(gj == "GeomErrorbar"))]]
  expect_equal(med_j$aes_params$colour, "black")

  pm <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
                p75 = p75, p95 = p95,
                box_style = "modern")
  gm <- vapply(pm$layers, geom_class1, character(1))
  expect_equal(pm$layers[[which(gm == "GeomBoxplot")]]$aes_params$fill,
               unname(cpb_cols(5)))
  med_m <- pm$layers[[max(which(gm == "GeomErrorbar"))]]
  expect_equal(med_m$aes_params$colour, unname(cpb_cols(6)))

  # modern prints three label layers (median + both quartiles),
  # james one; box_labels = FALSE drops them
  expect_equal(sum(gm == "GeomText"), 3)
  expect_equal(sum(gj == "GeomText"), 1)
  # modern boxes are narrower by default, the other styles keep 0.5
  box_width <- function(pl) {
    ggplot2::ggplot_build(pl)$data[[which(vapply(pl$layers, geom_class1,
      character(1)) == "GeomBoxplot")]]
  }
  wm <- box_width(pm)
  expect_equal(wm$xmax - wm$xmin, rep(0.25, nrow(wm)))
  # horizontal modern boxes are a little wider
  wh <- box_width(cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
                          p75 = p75, p95 = p95, box_style = "modern",
                          orientation = "horizontal"))
  expect_equal(wh$xmax - wh$xmin, rep(0.35, nrow(wh)))
  wj <- box_width(pj)
  expect_equal(wj$xmax - wj$xmin, rep(0.5, nrow(wj)))
  p0 <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
                p75 = p75, p95 = p95,
                box_style = "modern", box_labels = FALSE)
  expect_false("GeomText" %in% vapply(p0$layers, geom_class1, character(1)))
  # box_labels = "median" prints the median label only, in modern and kik
  for (st in c("modern", "kik")) {
    pmed <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
                    p75 = p75, p95 = p95, box_style = st,
                    box_labels = "median")
    expect_equal(sum(vapply(pmed$layers, geom_class1, character(1)) ==
                       "GeomText"), 1)
    expect_null(attr(pmed, "cpb_box_quartile_room"))
  }
  expect_error(
    cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
            p95 = p95, box_style = "modern", box_labels = "quartiles"),
    "TRUE, FALSE or \"median\""
  )
})

test_that("james/modern box styles reject a fill mapping", {
  df <- data.frame(groep = c("a", "b"), g = c("x", "y"),
                   p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5)
  expect_error(
    cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            fill = g, box_style = "modern"),
    "single-colour"
  )
})

# API consistency across wrappers ----

test_that("cpb_col supports an explicit subtitle, ylab is the fallback", {
  df <- data.frame(x = c("a", "b"), y = 1:2)
  p <- cpb_col(df, x = x, y = y, title = "t", subtitle = "sub", ylab = "unit")
  expect_equal(p$labels$subtitle, "sub")
  expect_equal(p$labels$y, "unit")
  # a horizontal chart has ylab under its value axis and xlab, the
  # categories, on the subtitle line
  p2 <- cpb_col(df, x = x, y = y, orientation = "horizontal",
                title = "t", ylab = "mld euro", xlab = "groep")
  expect_equal(p2$labels$subtitle, "groep")
  expect_equal(p2$labels$y, "mld euro")
  # an explicit subtitle takes the subtitle line, and xlab becomes the
  # title of the category axis
  p3 <- cpb_col(df, x = x, y = y, orientation = "horizontal", title = "t",
                subtitle = "sub", ylab = "mld euro", xlab = "groep")
  expect_equal(p3$labels$subtitle, "sub")
  expect_equal(p3$labels$x, "groep")
  expect_equal(p3$labels$y, "mld euro")
})

test_that("value_breaks and value_limits work in area, line and box", {
  num <- data.frame(x = rep(2015:2017, 2), g = rep(c("s1", "s2"), each = 3),
                    y = c(1:3, 2:4))
  box_df <- data.frame(x = c("a", "b"), p5 = 1, p25 = 2, p50 = 3,
                       p75 = 4, p95 = 5)

  # both narrower than the actual (stacked, for cpb_area) data range.
  # value_breaks says where the ticks go, not where the axis stops, so
  # the sequence is extended outward in its own step until it spans the
  # data -- nothing is hidden, and a message says the ticks are extended.
  expect_no_warning(expect_message(
    p_area <- cpb_area(num, x = x, y = y, fill = g, value_breaks = c(0, 2, 4)),
    "runs past `value_breaks`"
  ))
  sc <- p_area$scales$get_scales("y")
  expect_equal(sc$breaks, c(0, 2, 4, 6, 8))
  expect_no_warning(expect_message(
    p_line <- cpb_line(num, x = x, y = y, colour = g, value_breaks = c(1, 3)),
    "runs past `value_breaks`"
  ))
  sc <- p_line$scales$get_scales("y")
  expect_equal(sc$breaks, c(1, 3, 5))
  sc <- cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50,
                p75 = p75, p95 = p95,
                value_breaks = c(1, 3, 5))$scales$get_scales("y")
  expect_equal(sc$breaks, c(1, 3, 5))

  # limits go through the coordinate system (zoom), never dropping data
  p <- cpb_area(num, x = x, y = y, fill = g, value_limits = c(0, 10))
  expect_equal(p$coordinates$limits$y, c(0, 10))
  # cpb_line() still sets the scale's own limits to value_limits too,
  # not just the coord -- but only because (0, 10) here is wider than
  # `num`'s actual y range, so widening it to stay data-safe is a
  # no-op (see cpb_flush_scale_args()); `num`'s x (2015:2017) is
  # numeric, so it also gets its own coord-based flush by default
  # (x_lim_follow_data), which folds expand = FALSE into this same
  # coord_cartesian() call -- safe for the value axis's own
  # already-zero expansion, so both agree on the same (0, 10) either
  # way
  p <- cpb_line(num, x = x, y = y, colour = g, value_limits = c(0, 10))
  expect_equal(p$scales$get_scales("y")$limits, c(0, 10))
  expect_false(p$coordinates$expand)
  p <- cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50,
               p75 = p75, p95 = p95,
               value_limits = c(0, 10))
  expect_equal(p$coordinates$limits$y, c(0, 10))
  # horizontal box: the limits ride along on coord_flip()
  p <- cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50,
               p75 = p75, p95 = p95,
               orientation = "horizontal", value_limits = c(0, 10))
  expect_s3_class(p$coordinates, "CoordFlip")
  expect_equal(p$coordinates$limits$y, c(0, 10))
})

test_that("a value axis narrower than the data is widened, never cropped", {
  # The axis always covers the data. value_breaks says where the ticks
  # go and value_limits the span the axis must at least reach; when the
  # data runs past either, the ticks are extended outward in their own
  # step. So nothing is ever clipped for the value axis, and clip stays
  # "off" -- which is what keeps a p5/p95 marker sitting exactly on the
  # panel edge from being cut in half.
  box_df <- data.frame(x = c("a", "b"), p5 = 1, p25 = 2, p50 = 3,
                       p75 = 4, p95 = 5)
  p_flush <- cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50,
                     p75 = p75, p95 = p95,
                     value_breaks = c(1, 3, 5))
  expect_equal(p_flush$coordinates$clip, "off")
  expect_equal(p_flush$scales$get_scales("y")$breaks, c(1, 3, 5))

  # whiskers at -6.5 / 7.1 run past seq(-6, 6, 2): extended to +/- 8
  wide_df <- data.frame(x = c("a", "b"), p5 = -6.5, p25 = -3, p50 = 0,
                        p75 = 3, p95 = 7.1)
  expect_no_warning(expect_message(
    p_wide <- cpb_box(wide_df, x = x, p5 = p5, p25 = p25, p50 = p50,
                      p75 = p75, p95 = p95, value_breaks = seq(-6, 6, 2)),
    "runs past `value_breaks`"
  ))
  expect_equal(p_wide$scales$get_scales("y")$breaks, seq(-8, 8, 2))
  expect_equal(p_wide$coordinates$clip, "off")

  built <- ggplot2::ggplot_build(p_wide)
  box_data <- built$data[[which(vapply(p_wide$layers, function(l) {
    inherits(l$geom, "GeomErrorbar")
  }, logical(1)))[1]]]
  expect_equal(sort(unique(c(box_data$ymin, box_data$ymax))), c(-6.5, 7.1))
  # and the drawn range really does contain them
  yr <- built$layout$panel_params[[1]]$y.range
  expect_lte(yr[1], -6.5)
  expect_gte(yr[2], 7.1)

  # the same for cpb_line() with value_limits
  line_df <- data.frame(x = 1:5, y = c(1, 8, 3, -4, 2))
  expect_message(
    p_line <- cpb_line(line_df, x = x, y = y, value_limits = c(0, 5)),
    "runs past `value_limits`"
  )
  expect_equal(p_line$coordinates$clip, "off")
  yl <- ggplot2::ggplot_build(p_line)$layout$panel_params[[1]]$y.range
  expect_lte(yl[1], -4)
  expect_gte(yl[2], 8)
})

test_that("breaks that cannot be extended still never drop data", {
  built_y <- function(p) ggplot2::ggplot_build(p)$data[[1]]$y

  # irregular spacing: no single step to extend by, so the breaks stay
  # as given -- but the scale's limits must still reach the data, or it
  # would be censored right back out of the figure
  irr <- function() {
    cpb_col(data.frame(x = 1:3, y = c(1, 5, 41)), x = x, y = y,
            value_breaks = c(0, 1, 10, 40))
  }
  expect_warning(irr(), "could not be extended")
  p_irr <- suppressWarnings(irr())
  expect_equal(p_irr$scales$get_scales("y")$breaks, c(0, 1, 10, 40))
  expect_false(anyNA(built_y(p_irr)))
  expect_gte(max(p_irr$scales$get_scales("y")$limits), 41)

  # a step so fine that covering the data would need hundreds of
  # gridlines is refused too, rather than drawing a wall of them
  fine <- function() {
    cpb_col(data.frame(x = 1:3, y = c(1, 250, 500)), x = x, y = y,
            value_breaks = c(0, 1))
  }
  expect_warning(fine(), "could not be extended")
  p_fine <- suppressWarnings(fine())
  expect_lte(length(p_fine$scales$get_scales("y")$breaks), 25)
  expect_false(anyNA(built_y(p_fine)))
  expect_gte(max(p_fine$scales$get_scales("y")$limits), 500)
})

test_that("a message says when the data runs past value_breaks", {
  d <- data.frame(x = 2018:2022, y = c(1.6, 2.7, 1.1, 2.8, 11.6))
  # the ticks are extended to 12, and the message names the new range
  expect_message(
    cpb_line(d, x = x, y = y, value_breaks = seq(0, 8, 2)),
    "runs past `value_breaks`, so the ticks are extended to 0 to 12"
  )
  # breaks that cover the data stay quiet
  expect_no_message(cpb_line(d, x = x, y = y, value_breaks = seq(0, 12, 2)))
  # past both value_breaks and value_limits: one message, about the limits
  msgs <- character(0)
  withCallingHandlers(
    cpb_line(d, x = x, y = y, value_breaks = seq(0, 8, 2),
             value_limits = c(0, 8)),
    message = function(m) {
      msgs <<- c(msgs, conditionMessage(m))
      invokeRestart("muffleMessage")
    }
  )
  expect_length(msgs, 1)
  expect_match(msgs, "runs past `value_limits`")
})

test_that("extending the value axis never crosses a zero anchor", {
  # columns grow from zero: if nothing is negative the axis must still
  # start at 0, not gain a negative tick just because the top extended
  d <- data.frame(x = 1:3, y = c(10, 25, 41))
  expect_message(
    p <- cpb_col(d, x = x, y = y, value_breaks = seq(0, 40, 10)),
    "runs past `value_breaks`"
  )
  b <- p$scales$get_scales("y")$breaks
  expect_equal(b, seq(0, 50, 10))
  expect_equal(min(b), 0)
})

test_that("pct_axis works in cpb_box", {
  box_df <- data.frame(x = c("a", "b"), p5 = 1, p25 = 2, p50 = 3,
                       p75 = 4, p95 = 5)
  sc <- cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50,
                p75 = p75, p95 = p95,
                pct_axis = TRUE)$scales$get_scales("y")
  expect_equal(sc$labels(c(2.5, 50)), c("2%", "50%"))
})

test_that("reverse_legend reverses the colour guide in line and scatter", {
  num <- data.frame(x = rep(2015:2017, 2), g = rep(c("s1", "s2"), each = 3),
                    y = c(1:3, 2:4))
  p <- cpb_line(num, x = x, y = y, colour = g, reverse_legend = TRUE)
  expect_true(p$guides$guides$colour$params$reverse)
  p <- cpb_scatter(num, x = x, y = y, colour = g, reverse_legend = TRUE)
  expect_true(p$guides$guides$colour$params$reverse)
  # default stays FALSE: no stacking convention for lines/points
  expect_null(cpb_line(num, x = x, y = y, colour = g)$guides$guides$colour)
  # a numeric colour column has an ordinary legend too, not a colour bar
  numc <- transform(num, g = as.numeric(factor(g)))
  p <- cpb_scatter(numc, x = x, y = y, colour = g, reverse_legend = TRUE)
  expect_true(p$guides$guides$colour$params$reverse)
})

test_that("sec_type controls how sec_y is drawn, sharing one legend key", {
  df <- data.frame(jaar = 2018:2020, mld = c(10, 12, 9),
                   heffing = c(1.2, 1.4, 1.1))

  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing)
  classes <- vapply(p$layers, geom_class1, character(1))
  expect_true("GeomLine" %in% classes)

  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing, sec_type = "point")
  classes <- vapply(p$layers, geom_class1, character(1))
  expect_true("GeomPoint" %in% classes)
  expect_false("GeomLine" %in% classes)

  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing, sec_type = "col")
  classes <- vapply(p$layers, geom_class1, character(1))
  # the primary bars plus the secondary ones
  expect_equal(sum(classes == "GeomCol"), 2)
  expect_false("GeomLine" %in% classes)

  # sec_points only takes effect for sec_type = "line"
  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing, sec_type = "col",
               sec_points = TRUE)
  classes <- vapply(p$layers, geom_class1, character(1))
  expect_false("GeomPoint" %in% classes)

  # all three share one legend key (one colour scale), not one per geom
  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing, sec_type = "col")
  n_colour_scales <- sum(
    vapply(p$scales$scales, function(s) "colour" %in% s$aesthetics, logical(1))
  )
  expect_equal(n_colour_scales, 1)
})

test_that("sec_y always gets a legend, even without a fill mapping", {
  df <- data.frame(jaar = 2018:2020, mld = c(10, 12, 9),
                   heffing = c(1.2, 1.4, 1.1))

  # no fill, no sec_y: a single-series bar chart needs no legend at all
  p <- cpb_col(df, x = jaar, y = mld)
  n_fill_scales <- sum(vapply(p$scales$scales,
                              function(s) "fill" %in% s$aesthetics, logical(1)))
  expect_equal(n_fill_scales, 0)

  # no fill, but sec_y present: the primary bars get a one-level dummy
  # fill scale (named after the y column) so both series show up, and
  # -- since two axes now share the legend -- suffixed "(linkeras)" to
  # tell it apart from sec_y's own "(rechteras)" key. Scales must be
  # trained (via ggplot_build()) before get_breaks() reflects the
  # data -- p$scales itself is never mutated in place.
  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing)
  fill_scale <- ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")
  expect_false(is.null(fill_scale))
  expect_equal(fill_scale$get_labels(fill_scale$get_breaks()), "mld (linkeras)")
  colour_scale <- ggplot2::ggplot_build(p)$plot$scales$get_scales("colour")
  expect_match(colour_scale$get_labels(colour_scale$get_breaks()),
               "\\(rechteras\\)$")

  # a real fill mapping still works, every level suffixed the same way
  df2 <- data.frame(jaar = rep(2018:2019, each = 2),
                    soort = rep(c("a", "b"), 2),
                    mld = c(4, 6, 5, 7), heffing = rep(c(1.2, 1.4), each = 2))
  p2 <- cpb_col(df2, x = jaar, y = mld, fill = soort, sec_y = heffing)
  fill_scale2 <- ggplot2::ggplot_build(p2)$plot$scales$get_scales("fill")
  expect_setequal(fill_scale2$get_labels(fill_scale2$get_breaks()),
                  c("a (linkeras)", "b (linkeras)"))

  # without sec_y, labels are never suffixed
  p3 <- cpb_col(df2, x = jaar, y = mld, fill = soort)
  fill_scale3 <- ggplot2::ggplot_build(p3)$plot$scales$get_scales("fill")
  expect_setequal(fill_scale3$get_labels(fill_scale3$get_breaks()), c("a", "b"))
})

test_that("x_lim zooms without dropping data, across all wrappers", {
  yr_df   <- data.frame(x = 2015:2020, y = 1:6)
  box_df  <- data.frame(x = 2015:2020, p5 = 1:6, p25 = 2:7, p50 = 3:8,
                        p75 = 4:9, p95 = 5:10)
  dot_df  <- data.frame(x = 2015:2020, y = 1:6, lower = 0:5, upper = 2:7)
  hist_df <- data.frame(x = 1:100)

  p <- cpb_col(yr_df, x = x, y = y, x_lim = c(2017, 2019))
  b <- ggplot2::ggplot_build(p)
  expect_equal(nrow(b$data[[1]]), 6)
  expect_true(b$layout$panel_params[[1]]$x.range[1] > 2015)

  p <- cpb_line(yr_df, x = x, y = y, x_lim = c(2017, 2019))
  b <- ggplot2::ggplot_build(p)
  expect_equal(nrow(b$data[[1]]), 6)

  p <- cpb_area(yr_df, x = x, y = y, fill = factor("a"), x_lim = c(2017, 2019))
  b <- ggplot2::ggplot_build(p)
  # not nrow(): a single-group geom_area() under ggplot2 3.5.x (not 4.0,
  # where this package is developed) pads each x with two extra
  # near-duplicate neighbours via stat_align(), tripling the row count --
  # an internal rendering detail unrelated to x_lim, which rounding back
  # out sees past
  expect_equal(length(unique(round(b$data[[1]]$x))), 6)

  p <- cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50,
               p75 = p75, p95 = p95,
               x_lim = c(2017, 2019))
  b <- ggplot2::ggplot_build(p)
  expect_equal(nrow(b$data[[2]]), 6)

  p <- cpb_dot(dot_df, x = x, y = y, lower = lower, upper = upper,
               x_lim = c(2017, 2019))
  b <- ggplot2::ggplot_build(p)
  expect_equal(nrow(b$data[[2]]), 6)

  p <- cpb_scatter(yr_df, x = x, y = y, x_lim = c(2017, 2019))
  b <- ggplot2::ggplot_build(p)
  expect_equal(nrow(b$data[[1]]), 6)
  expect_equal(b$layout$panel_params[[1]]$x.range, c(2017, 2019))

  p <- cpb_hist(hist_df, x = x, binwidth = 10, x_lim = c(30, 60))
  b <- ggplot2::ggplot_build(p)
  expect_equal(sum(b$data[[1]]$count), 100)
})

test_that("x_lim_follow_data flushes the x axis to the data, no rounding", {
  yr_df <- data.frame(x = c(2015, 2016, 2019), y = c(1, 2, 3))

  p <- cpb_line(yr_df, x = x, y = y, x_lim_follow_data = TRUE)
  b <- ggplot2::ggplot_build(p)
  expect_equal(b$layout$panel_params[[1]]$x.range, c(2015, 2019))

  p <- cpb_scatter(yr_df, x = x, y = y, x_lim_follow_data = TRUE)
  b <- ggplot2::ggplot_build(p)
  expect_equal(b$layout$panel_params[[1]]$x.range, c(2015, 2019))

  # x_lim (manual) takes priority over x_lim_follow_data when both are set:
  # the panel reflects the c(2010, 2020) zoom, not a flush to 2015-2019
  p <- cpb_line(yr_df, x = x, y = y, x_lim = c(2010, 2020),
                x_lim_follow_data = TRUE)
  b <- ggplot2::ggplot_build(p)
  expect_true(b$layout$panel_params[[1]]$x.range[1] < 2015)
  expect_true(b$layout$panel_params[[1]]$x.range[2] > 2019)
})

test_that("legend_ncol lays the legend out in the requested columns", {
  num <- data.frame(x = rep(2015:2017, 2), g = rep(c("s1", "s2"), each = 3),
                    y = c(1:3, 2:4))
  cat_df <- data.frame(x = c("a", "b"), y = c(1, 2), g = c("s1", "s2"))

  # fill-based wrappers
  p_col <- cpb_col(cat_df, x = x, y = y, fill = g, legend_ncol = 2)
  expect_equal(p_col$guides$guides$fill$params$ncol, 2)
  p_area <- cpb_area(num, x = x, y = y, fill = g, legend_ncol = 2)
  expect_equal(p_area$guides$guides$fill$params$ncol, 2)
  box_df <- data.frame(
    x = c("a", "b"), p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5,
    g = c("s1", "s2")
  )
  expect_equal(cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50,
                       p75 = p75, p95 = p95,
                       fill = g,
                       legend_ncol = 2)$guides$guides$fill$params$ncol, 2)
  expect_equal(cpb_hist(num, x = y, fill = g,
                        legend_ncol = 2)$guides$guides$fill$params$ncol, 2)

  # colour-based wrappers
  p_line <- cpb_line(num, x = x, y = y, colour = g, legend_ncol = 3)
  expect_equal(p_line$guides$guides$colour$params$ncol, 3)
  p_scat <- cpb_scatter(num, x = x, y = y, colour = g, legend_ncol = 3)
  expect_equal(p_scat$guides$guides$colour$params$ncol, 3)
  dot_df <- data.frame(
    x = c("a", "b"), y = c(1, 2), lower = c(0, 1), upper = c(2, 3),
    g = c("s1", "s2")
  )
  expect_equal(cpb_dot(dot_df, x = x, y = y, lower = lower, upper = upper,
                       colour = g,
                       legend_ncol = 3)$guides$guides$colour$params$ncol, 3)

  # a numeric colour column has an ordinary legend too, not a colour bar
  numc <- transform(num, g = as.numeric(factor(g)))
  p_scat_num <- cpb_scatter(numc, x = x, y = y, colour = g, legend_ncol = 2)
  expect_equal(p_scat_num$guides$guides$colour$params$ncol, 2)

  # NULL (default) is a no-op: no guides() call added at all
  expect_null(cpb_col(cat_df, x = x, y = y, fill = g,
                      reverse_legend = FALSE)$guides$guides$fill)

  # reverse_legend and legend_ncol combine in the same guide_legend()
  p <- cpb_col(cat_df, x = x, y = y, fill = g, reverse_legend = TRUE,
               legend_ncol = 2)
  expect_true(p$guides$guides$fill$params$reverse)
  expect_equal(p$guides$guides$fill$params$ncol, 2)

  # cpb_col's secondary-axis layout (order = 1/2) also honours legend_ncol
  sec_df <- data.frame(x = c("a", "b", "c"), y = c(1, 2, 3),
                       s = c(0.5, 1.5, 1.0))
  p_sec <- cpb_col(sec_df, x = x, y = y, sec_y = s, legend_ncol = 2)
  expect_equal(p_sec$guides$guides$fill$params$ncol, 2)
})

test_that("legend_nrow lays the legend out in the requested number of rows", {
  num <- data.frame(x = rep(2015:2017, 2), g = rep(c("s1", "s2"), each = 3),
                    y = c(1:3, 2:4))
  cat_df <- data.frame(x = c("a", "b"), y = c(1, 2), g = c("s1", "s2"))

  # fill-based wrappers
  p_col_row <- cpb_col(cat_df, x = x, y = y, fill = g, legend_nrow = 2)
  expect_equal(p_col_row$guides$guides$fill$params$nrow, 2)
  p_area_row <- cpb_area(num, x = x, y = y, fill = g, legend_nrow = 2)
  expect_equal(p_area_row$guides$guides$fill$params$nrow, 2)
  box_df <- data.frame(
    x = c("a", "b"), p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5,
    g = c("s1", "s2")
  )
  expect_equal(cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50,
                       p75 = p75, p95 = p95,
                       fill = g,
                       legend_nrow = 2)$guides$guides$fill$params$nrow, 2)
  expect_equal(cpb_hist(num, x = y, fill = g,
                        legend_nrow = 2)$guides$guides$fill$params$nrow, 2)

  # colour-based wrappers
  p_line_row <- cpb_line(num, x = x, y = y, colour = g, legend_nrow = 3)
  expect_equal(p_line_row$guides$guides$colour$params$nrow, 3)
  p_scat_row <- cpb_scatter(num, x = x, y = y, colour = g, legend_nrow = 3)
  expect_equal(p_scat_row$guides$guides$colour$params$nrow, 3)
  dot_df <- data.frame(
    x = c("a", "b"), y = c(1, 2), lower = c(0, 1), upper = c(2, 3),
    g = c("s1", "s2")
  )
  expect_equal(cpb_dot(dot_df, x = x, y = y, lower = lower, upper = upper,
                       colour = g,
                       legend_nrow = 3)$guides$guides$colour$params$nrow, 3)

  # cpb_donut() has its own, shorter legend_ncol/legend_nrow docs --
  # still the same underlying guide_legend()
  donut_df <- data.frame(g = c("s1", "s2"), y = c(1, 2))
  p_donut_row <- cpb_donut(donut_df, fill = g, y = y, legend_nrow = 1)
  expect_equal(p_donut_row$guides$guides$fill$params$nrow, 1)

  # legend_ncol and legend_nrow combine to pin both grid dimensions
  both <- cpb_col(cat_df, x = x, y = y, fill = g, legend_ncol = 2,
                  legend_nrow = 1)
  expect_equal(both$guides$guides$fill$params$ncol, 2)
  expect_equal(both$guides$guides$fill$params$nrow, 1)

  # NULL (default) is a no-op: no guides() call added at all
  expect_null(cpb_col(cat_df, x = x, y = y, fill = g,
                      reverse_legend = FALSE)$guides$guides$fill)

  # cpb_col's secondary-axis layout (order = 1/2) also honours legend_nrow
  sec_df <- data.frame(x = c("a", "b", "c"), y = c(1, 2, 3),
                       s = c(0.5, 1.5, 1.0))
  p_sec <- cpb_col(sec_df, x = x, y = y, sec_y = s, legend_nrow = 2)
  expect_equal(p_sec$guides$guides$fill$params$nrow, 2)
})

test_that("cpb_scatter draws the forecast window like cpb_line", {
  num <- data.frame(x = rep(2015:2019, 2), g = rep(c("s1", "s2"), each = 5),
                    y = c(1:5, 2:6))
  p <- cpb_scatter(num, x = x, y = y, colour = g, forecast_from = 2017.5)
  classes <- vapply(p$layers, geom_class1, character(1))
  rect_i  <- which(classes == "GeomRect")
  point_i <- which(classes == "GeomPoint")
  text_i  <- which(classes == "GeomText")
  expect_length(rect_i, 1)
  expect_length(text_i, 1)
  # window underneath the points, label on top
  expect_lt(rect_i, min(point_i))
  expect_gt(text_i, max(point_i))
  expect_equal(p$layers[[text_i]]$aes_params$label, "raming")
})

test_that("every wrapper forwards the shared theme knobs (anti-drift)", {
  df <- data.frame(x = c("a", "b"), y = 1:2)
  num <- data.frame(x = 2015:2016, y = 1:2)
  box_df <- data.frame(x = c("a", "b"), p5 = 1, p25 = 2, p50 = 3,
                       p75 = 4, p95 = 5)
  plots <- list(
    cpb_col(df, x = x, y = y, axis_text_size = 9, legend = "none"),
    cpb_area(df, x = x, y = y, fill = x, axis_text_size = 9, legend = "none"),
    cpb_line(num, x = x, y = y, axis_text_size = 9, legend = "none"),
    cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            axis_text_size = 9, legend = "none"),
    cpb_scatter(num, x = x, y = y, axis_text_size = 9, legend = "none"),
    cpb_hist(df, x = y, bins = 2, axis_text_size = 9, legend = "none")
  )
  for (p in plots) {
    expect_equal(p$theme$axis.text$size, 9)
    expect_equal(p$theme$legend.position, "none")
  }
})

test_that("facet adds bottom-strip house-style facets in every wrapper", {
  df <- data.frame(x = rep(c("a", "b"), 2), y = 1:4,
                   f = rep(c("p1", "p2"), each = 2))
  num <- data.frame(x = rep(2015:2016, 2), y = 1:4,
                    f = rep(c("p1", "p2"), each = 2))
  box_df <- data.frame(x = rep(c("a", "b"), 2), p5 = 1, p25 = 2, p50 = 3,
                       p75 = 4, p95 = 5, f = rep(c("p1", "p2"), each = 2))
  plots <- list(
    cpb_col(df, x = x, y = y, facet = f),
    cpb_area(df, x = x, y = y, fill = x, facet = f),
    cpb_line(num, x = x, y = y, facet = f),
    cpb_box(box_df, x = x, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            facet = f),
    cpb_scatter(num, x = x, y = y, facet = f),
    cpb_hist(df, x = y, bins = 2, facet = f)
  )
  for (p in plots) {
    expect_s3_class(p$facet, "FacetWrap")
    expect_equal(p$facet$params$strip.position, "bottom")
    # every panel is a complete mini-figure with its own axes
    expect_true(all(unlist(p$facet$params$axes)))
    expect_true(all(unlist(p$facet$params$axis.labels)))
  }
  # without facet the plot stays single-panel
  expect_s3_class(cpb_col(df, x = x, y = y)$facet, "FacetNull")
})

test_that("facet_ncol and facet_scales are forwarded", {
  df <- data.frame(x = rep(c("a", "b"), 2), y = 1:4,
                   f = rep(c("p1", "p2"), each = 2))
  p <- cpb_col(df, x = x, y = y, facet = f, facet_ncol = 1,
               facet_scales = "free_y")
  expect_equal(p$facet$params$ncol, 1)
  expect_true(p$facet$params$free$y)
  expect_false(p$facet$params$free$x)
})

test_that("theme_cpb places facet strips outside for bottom captions", {
  th <- theme_cpb()
  expect_equal(th$strip.placement, "outside")
  expect_equal(th$strip.text$face, "bold")
  expect_equal(th$strip.text$hjust, 0)
  expect_equal(th$strip.text$size, 7)
})

# grouped category axes ----

test_that("cpb_col group lays out gapped blocks with bold group labels", {
  df <- data.frame(
    cat = factor(rep(c("jongen", "meisje", "laag", "hoog"), each = 2),
                 levels = c("jongen", "meisje", "laag", "hoog")),
    grp = factor(rep(c("geslacht", "geslacht", "opleiding",
                       "opleiding"), each = 2),
                 levels = c("geslacht", "opleiding")),
    serie = rep(c("a", "b"), 4),
    y = 1:8
  )
  p <- cpb_col(df, x = cat, y = y, fill = serie, group = grp,
               position = "dodge", title = "t")
  # categories at 1,2 then a gap, then 3.8,4.8
  sc <- p$scales$get_scales("x")
  expect_equal(sc$breaks, c(1, 2, 3.8, 4.8))
  expect_equal(sc$labels, c("jongen", "meisje", "laag", "hoog"))
  # the bold group labels are drawn at the group centres, 0.53 cm
  # below the 2.2 pt tick marks
  txt <- unname(utils::tail(p$layers, 2))
  expect_equal(vapply(txt, function(l) l$geom_params$xmin, numeric(1)),
               c(1.5, 4.3))
  grobs <- lapply(txt, function(l) l$geom_params$grob)
  expect_equal(vapply(grobs, function(g) g$label, character(1)),
               c("geslacht", "opleiding"))
  expect_equal(grobs[[1]]$gp$font, c(bold = 2L))
  expect_equal(grid::convertY(grid::unit(0, "npc") - grobs[[1]]$y, "cm",
                              valueOnly = TRUE),
               0.53 + 2.2 * 2.54 / 72.27)
  # clip is off so the labels can render under the panel
  expect_equal(p$coordinates$clip, "off")
  # the axis-title line is reserved for the group labels
  expect_equal(p$labels$x, " ")
})

test_that("cpb_col group validates its input", {
  # the same category may stand in several groups
  df <- data.frame(cat = c("a", "a"), grp = c("g1", "g2"), y = 1:2)
  expect_no_error(cpb_col(df, x = cat, y = y, group = grp))
  df2 <- data.frame(cat = c("a", "b"), grp = c("g1", "g1"), y = 1:2)
  expect_no_error(cpb_col(df2, x = cat, y = y, group = grp,
                          orientation = "horizontal"))
  expect_error(cpb_col(df2, x = cat, y = y, group = grp, forecast_from = 1.5),
               "forecast_from")
})

# the bold group names of a horizontal chart: one text grob per name
heading_grobs <- function(p) {
  out <- list()
  for (l in p$layers) {
    if (inherits(l$geom, "GeomCustomAnn")) out[[length(out) + 1]] <- l$geom_params$grob
  }
  out
}
heading_labels <- function(p) vapply(heading_grobs(p), function(g) g$label, "")

test_that("cpb_box group builds heading rows on the category axis", {
  df <- data.frame(
    cat = factor(c("Alle huishoudens", "1-20%", "21-40%", "Werkenden"),
                 levels = c("Alle huishoudens", "1-20%", "21-40%",
                            "Werkenden")),
    grp = factor(c("Alle huishoudens", "Inkomensgroepen", "Inkomensgroepen",
                   "Inkomensbron"),
                 levels = c("Alle huishoudens", "Inkomensgroepen",
                            "Inkomensbron")),
    p5 = -1, p25 = -0.2, p50 = 0.1, p75 = 0.3, p95 = 1
  )
  p <- cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
               group = grp, orientation = "horizontal", title = "t")
  sc <- p$scales$get_scales("x")
  # the rows with a box are axis breaks, so the house ticks and the dotted
  # line land on them and not on a heading without a box. The collapsed
  # total is one, with its bold name as the only label. Positions descend
  # so the first group reads from the top under coord_flip()
  expect_equal(sc$labels, c("", "1-20%", "21-40%", "Werkenden"))
  expect_true(all(diff(sc$breaks) < 0))
  # the category axis (y under flip) has its line but no ticks
  expect_null(p$theme$axis.ticks.y)
  expect_s3_class(p$theme$axis.line.y, "element_line")
  # the 3 headings (2 group headings + the collapsed "Alle huishoudens"
  # total) are drawn as bold text, each name as it is
  expect_equal(sort(heading_labels(p)),
               sort(c("Alle huishoudens", "Inkomensgroepen", "Inkomensbron")))
  expect_equal(unname(heading_grobs(p)[[1]]$gp$font), 2L) # bold
  # the collapsed total carries its box on the first break
  built <- ggplot2::ggplot_build(p)
  box_data <- built$data[[which(vapply(p$layers, function(l) {
    inherits(l$geom, "GeomBoxplot")
  }, logical(1)))]]
  expect_equal(max(box_data$x), max(sc$breaks))
  # clip is off so the outdented headings can render outside the panel
  expect_equal(p$coordinates$clip, "off")
})

test_that("cpb_box group combines with a fill mapping (dodged boxes)", {
  df <- expand.grid(jaar = factor(c(2026, 2027)),
                    cat  = factor(c("a", "b", "c"), levels = c("a", "b", "c")))
  df$grp <- factor(ifelse(df$cat == "a", "G1", "G2"), levels = c("G1", "G2"))
  df$p5 <- 1
  df$p25 <- 2
  df$p50 <- 3
  df$p75 <- 4
  df$p95 <- 5
  p <- cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
               fill = jaar, group = grp, orientation = "horizontal",
               position = ggplot2::position_dodge(width = 0.6),
               colour_index = c(6, 2), title = "t")
  built <- ggplot2::ggplot_build(p)
  box_data <- built$data[[which(vapply(p$layers, function(l) {
    inherits(l$geom, "GeomBoxplot")
  }, logical(1)))]]
  # 6 boxes (3 categories x 2 years), dodged: two distinct x offsets
  # around every category slot, so 6 unique positions in total
  expect_equal(nrow(box_data), 6)
  expect_length(unique(box_data$x), 6)
  expect_length(unique(box_data$fill), 2)
  # the heading rows are still bold text
  expect_equal(sort(heading_labels(p)), c("G1", "G2"))
})

test_that("vector fill_colour tracks rows in james/modern boxes", {
  df <- data.frame(
    cat = factor(c("a", "b", "c"), levels = c("a", "b", "c")),
    grp = factor(c("G1", "G1", "G2"), levels = c("G1", "G2")),
    p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5
  )
  cols <- c("#87d2ff", "#87d2ff", "#e6006e")
  p <- cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
               group = grp, box_style = "james", orientation = "horizontal",
               fill_colour = cols)
  built <- ggplot2::ggplot_build(p)
  box_i <- which(vapply(p$layers, function(l) {
    inherits(l$geom, "GeomBoxplot")
  }, logical(1)))
  box_data <- built$data[[box_i]]
  # the box on the highest slot (category "a", top of the flipped
  # axis) is light blue; the lowest (category "c") is magenta
  expect_equal(as.character(box_data$fill[which.max(box_data$x)]), "#87d2ff")
  expect_equal(as.character(box_data$fill[which.min(box_data$x)]), "#e6006e")
})

# maps ----

test_that("cpb_nl_geo returns the three bundled levels", {
  for (lvl in c("gemeente", "corop", "provincie")) {
    g <- cpb_nl_geo(lvl)
    expect_true(all(c("code", "name", "part", "ring", "x", "y") %in% names(g)))
    expect_gt(nrow(g), 100)
  }
  expect_length(unique(cpb_nl_geo("provincie")$code), 12)
  expect_length(unique(cpb_nl_geo("corop")$code), 40)
})

test_that("cpb_map joins by code or name and styles the borders", {
  prov <- data.frame(code = unique(cpb_nl_geo("provincie")$code))
  prov$w <- seq_len(nrow(prov))
  p <- cpb_map(prov, region = code, value = w, level = "provincie",
               title = "t", subtitle = "s")
  poly <- p$layers[[1]]
  expect_s3_class(poly$geom, "GeomPolygon")
  # borders: thin background-colour seams, the default
  expect_equal(poly$aes_params$colour, cpb_tokens()$bg)
  expect_equal(poly$aes_params$linewidth, 0.15)
  # legend sits inside the panel at top-left by default
  expect_equal(p$theme$legend.position, "inside")
  expect_equal(p$theme$legend.position.inside, c(0, 0.98))
  expect_equal(p$coordinates$ratio, 1)  # fixed 1:1 aspect (RD metres)
  # numeric values get the continuous CPB scale
  expect_s3_class(p$scales$get_scales("fill"), "ScaleContinuous")
  # map theme: no axes
  expect_s3_class(p$theme$axis.text, "element_blank")
  # tagged with the boundaries' true aspect ratio, for save_cpb() to
  # auto-fit the panel to (see test-save.R)
  geo <- cpb_nl_geo("provincie")
  expect_equal(attr(p, "cpb_map_aspect"),
               diff(range(geo$y)) / diff(range(geo$x)))

  # join by name works too, and a missing region fills as NA
  prov2 <- data.frame(naam = unique(cpb_nl_geo("provincie")$name)[1:11])
  prov2$w <- 1:11
  p2 <- cpb_map(prov2, region = naam, value = w, level = "provincie")
  expect_true(anyNA(p2$data$cpb__value))
  expect_false(anyNA(p2$data$cpb__value[p2$data$name == prov2$naam[1]]))
})

test_that("cpb_map's numeric legend follows style", {
  d <- data.frame(r = unique(cpb_nl_geo("provincie")$name))
  d$w <- seq(0.52, 1.18, length.out = nrow(d))
  labels <- function(...) {
    p <- cpb_map(d, region = r, value = w, level = "provincie", ...)
    sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")
    sc$get_labels(sc$get_breaks())
  }
  expect_equal(labels(), c("0,4", "0,6", "0,8", "1,0", "1,2"))
  expect_equal(labels(style = "english"), c("0.4", "0.6", "0.8", "1.0", "1.2"))
  expect_error(cpb_map(d, region = r, value = w, level = "provincie",
                       style = "french"), "should be one of")
})

test_that("cpb_map warns on unmatched regions and errors on duplicates", {
  df <- data.frame(r = c("Groningen", "Atlantis"), w = 1:2)
  expect_warning(cpb_map(df, region = r, value = w, level = "provincie"),
                 "Atlantis")
  df2 <- data.frame(r = c("Groningen", "Groningen"), w = 1:2)
  expect_error(cpb_map(df2, region = r, value = w, level = "provincie"),
               "one row per region")
})

test_that("cpb_map uses discrete CPB palettes for discrete values", {
  prov <- data.frame(code = unique(cpb_nl_geo("provincie")$code))
  prov$klasse <- factor(rep(c("laag", "hoog"), 6))
  p <- cpb_map(prov, region = code, value = klasse, level = "provincie")
  expect_s3_class(p$scales$get_scales("fill"), "ScaleDiscrete")
})

test_that("cpb_box value_axis = 'top' puts the value scale on top", {
  df <- data.frame(groep = factor(c("a", "b", "c"), levels = c("a", "b", "c")),
                   p5 = -1, p25 = -0.2, p50 = 0.1, p75 = 0.3, p95 = 1)
  p <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
               p75 = p75, p95 = p95,
               orientation = "horizontal", value_axis = "top",
               value_breaks = c(-1, 0, 1))
  sc <- p$scales$get_scales("y")
  # under coord_flip(), the y scale's "right" position renders at the top
  expect_equal(sc$position, "right")
  # bottom (default) leaves the scale in its normal spot
  p2 <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
                p75 = p75, p95 = p95,
                orientation = "horizontal", value_breaks = c(-1, 0, 1))
  expect_false(identical(p2$scales$get_scales("y")$position, "right"))
})

test_that("cpb_box ylab names the values and xlab the categories", {
  # ylab names the values (p5 to p95) and xlab the categories (x), in
  # every orientation, as in cpb_col(). Each caption stands by its own axis.
  df <- data.frame(groep = factor(c("a", "b", "c")),
                   p5 = -1, p25 = -0.2, p50 = 0.1, p75 = 0.3, p95 = 1)
  box <- function(...) {
    cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
            p95 = p95, ylab = "eenheid", xlab = "categorie", ...)
  }

  # vertical: ylab on the subtitle line, xlab under the category axis
  p_v <- box(orientation = "vertical")
  expect_identical(p_v$labels$subtitle, "eenheid")
  expect_identical(p_v$labels$x, "categorie")
  expect_null(p_v$labels$y)
  expect_null(attr(p_v, "cpb_top_left"))

  # horizontal, value axis at the bottom: ylab under the value axis, xlab
  # on the subtitle line
  p_h <- box(orientation = "horizontal")
  expect_identical(p_h$labels$subtitle, "categorie")
  expect_identical(p_h$labels$y, "eenheid")
  expect_null(p_h$labels$x)
  expect_null(attr(p_h, "cpb_ylab_position"))

  # horizontal, value axis at the top or at both edges: ylab at the right
  # of the subtitle line, xlab at its left
  for (side in c("top", "both")) {
    p_t <- box(orientation = "horizontal", value_axis = side)
    expect_identical(p_t$labels$subtitle, "eenheid")
    expect_identical(attr(p_t, "cpb_ylab_position"), "right")
    expect_identical(attr(p_t, "cpb_top_left"), "categorie")
    expect_equal(p_t$theme$plot.subtitle$hjust, 1)
    expect_null(p_t$labels$x)
    expect_null(p_t$labels$y)
  }

  # an explicit subtitle takes the left of the subtitle line, and xlab
  # becomes the title of the category axis
  p_s <- box(orientation = "horizontal", value_axis = "top", title = "t",
             subtitle = "sub")
  expect_identical(p_s$labels$subtitle, "eenheid")
  expect_identical(attr(p_s, "cpb_top_left"), "sub")
  expect_identical(p_s$labels$x, "categorie")

  # without ylab, xlab takes the left of the subtitle line
  p_x <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
                 p95 = p95, orientation = "horizontal", value_axis = "top",
                 xlab = "categorie")
  expect_identical(p_x$labels$subtitle, "categorie")
  expect_null(attr(p_x, "cpb_ylab_position"))
  expect_null(attr(p_x, "cpb_top_left"))
})

test_that("cpb_map seams and legend fall back on request", {
  prov <- data.frame(code = unique(cpb_nl_geo("provincie")$code), w = 1:12)
  p <- cpb_map(prov, region = code, value = w, level = "provincie")
  poly <- p$layers[[1]]
  expect_equal(poly$aes_params$colour, cpb_tokens()$bg)
  expect_equal(poly$aes_params$linewidth, 0.15)
  # legend = "bottom" falls back to the flush bottom-left theme legend
  p2 <- cpb_map(prov, region = code, value = w, level = "provincie",
                legend = "bottom")
  expect_equal(p2$theme$legend.position, "bottom")
  expect_null(p2$theme$legend.position.inside)
  # a passed border_colour overrides the background default (e.g. white)
  p3 <- cpb_map(prov, region = code, value = w, level = "provincie",
                border_colour = "white")
  expect_equal(p3$layers[[1]]$aes_params$colour, "white")
})

test_that("cpb_line(points = TRUE) adds markers and keeps the lines joined", {
  df <- data.frame(
    cat = factor(rep(c("20-30", "30-40", "40-50"), 2),
                 levels = c("20-30", "30-40", "40-50")),
    y = c(1, 2, 3, 4, 5, 6),
    reeks = rep(c("a", "b"), each = 3)
  )
  p <- cpb_line(df, x = cat, y = y, colour = reeks, points = TRUE)
  geoms <- vapply(p$layers, geom_class1, character(1))
  expect_true("GeomPoint" %in% geoms)
  expect_true("GeomLine" %in% geoms)
  # a discrete x would otherwise leave every observation in its own
  # group and drop the lines entirely
  expect_equal(rlang::as_label(p$mapping$group), "reeks")
  expect_equal(nrow(unique(ggplot2::layer_data(p, 2)["group"])), 2)
  # markers are off by default
  p0 <- cpb_line(df, x = cat, y = y, colour = reeks)
  expect_false("GeomPoint" %in%
                 vapply(p0$layers, geom_class1, character(1)))
  # without a colour mapping the single series stays one group
  p1 <- cpb_line(df[df$reeks == "a", ], x = cat, y = y, points = TRUE)
  expect_equal(nrow(unique(ggplot2::layer_data(p1, 1)["group"])), 1)
})

test_that("cpb_box box_style = 'dot' draws markers with a named legend", {
  df <- data.frame(cat = c("a", "b"), p5 = c(0, 1), p25 = c(1, 2),
                   p50 = c(2, 3), p75 = c(3, 4), p95 = c(4, 5),
                   gem = c(2.2, 3.4))
  p <- cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
               p95 = p95, mean = gem, box_style = "dot")
  geoms <- vapply(p$layers, geom_class1, character(1))
  # no box: the style is markers plus ranges only
  expect_false("GeomBoxplot" %in% geoms)
  expect_equal(sum(geoms == "GeomPoint"), 4L)   # p5, p95, median, mean
  # the mean marker is dropped when no mean column is given
  p0 <- cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
                p95 = p95, box_style = "dot")
  expect_equal(
    sum(vapply(p0$layers, geom_class1, character(1)) ==
          "GeomPoint"), 3L
  )
  # every statistic is named in the legend, in the published order
  sc <- p$scales$get_scales("colour")
  expect_s3_class(sc, "ScaleDiscrete")
  expect_equal(sc$breaks, c("5e percentiel", "95e percentiel",
                            "25e-75e percentiel", "mediaan", "gemiddelde"))
  # each layer is tagged with the statistic it draws, so a legend key
  # only ever picks up the glyph of its own layer
  tags <- unlist(lapply(p$layers, function(l) {
    if (is.null(l$mapping$colour)) NULL else rlang::eval_tidy(l$mapping$colour)
  }))
  expect_equal(sort(unname(tags)), sort(sc$breaks))
  # with no mean column the mean is left out of the legend entirely
  expect_false("gemiddelde" %in% p0$scales$get_scales("colour")$breaks)
  # labels are overridable one at a time
  p2 <- cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
                p95 = p95, box_style = "dot", dot_labels = c(p50 = "median"))
  expect_true("median" %in% p2$scales$get_scales("colour")$breaks)
  # the untouched labels keep their defaults
  expect_true("5e percentiel" %in% p2$scales$get_scales("colour")$breaks)
  expect_error(
    cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            box_style = "dot", dot_labels = c(nope = "x")),
    "named character vector"
  )
  # the mean marker belongs to this style alone
  expect_error(
    cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            mean = gem, box_style = "james"),
    "only drawn by"
  )
})

test_that("cpb_dot draws estimates with intervals and a zero line", {
  df <- data.frame(term = c("a", "b", "c"), est = c(1, -2, 0.5),
                   lo = c(0.2, -3, -0.4), hi = c(1.8, -1, 1.4))
  p <- cpb_dot(df, x = term, y = est, lower = lo, upper = hi)
  geoms <- vapply(p$layers, geom_class1, character(1))
  expect_true(all(c("GeomHline", "GeomErrorbar", "GeomPoint") %in% geoms))
  expect_s3_class(p$coordinates, "CoordFlip")
  # the reference line can be turned off
  p0 <- cpb_dot(df, x = term, y = est, lower = lo, upper = hi, zeroline = FALSE)
  expect_false("GeomHline" %in%
                 vapply(p0$layers, geom_class1, character(1)))
  # vertical drops coord_flip()
  pv <- cpb_dot(df, x = term, y = est, lower = lo, upper = hi,
                orientation = "vertical")
  expect_false(inherits(pv$coordinates, "CoordFlip"))
})

test_that("cpb_dot draws the zero line only when zero is on the value axis", {
  has_hline <- function(p) {
    "GeomHline" %in% vapply(p$layers, geom_class1,
                            character(1))
  }
  pos <- data.frame(term = c("a", "b"), est = c(2, 3), lo = c(1, 2),
                    hi = c(3, 4))
  p <- cpb_dot(pos, x = term, y = est, lower = lo, upper = hi)
  expect_false(has_hline(p))
  expect_no_warning(ggplot2::ggplot_build(p))
  # value_limits can bring zero onto the axis
  expect_true(has_hline(cpb_dot(pos, x = term, y = est, lower = lo, upper = hi,
                                value_limits = c(0, 4))))
  expect_true(has_hline(cpb_dot(pos, x = term, y = est, lower = lo, upper = hi,
                                zeroline = TRUE)))

  neg <- data.frame(term = c("a", "b"), est = c(-1, 2), lo = c(-2, 1),
                    hi = c(0, 3))
  p_neg <- cpb_dot(neg, x = term, y = est, lower = lo, upper = hi)
  expect_equal(geom_class1(p_neg$layers[[1]]), "GeomHline")
})

test_that("cpb_dot ylab names the values and xlab the categories", {
  df <- data.frame(term = c("a", "b", "c"), est = c(1, -2, 0.5),
                   lo = c(0.2, -3, -0.4), hi = c(1.8, -1, 1.4))

  # default "horizontal": ylab under the value axis, xlab on the subtitle
  # line
  p_h <- cpb_dot(df, x = term, y = est, lower = lo, upper = hi,
                 orientation = "horizontal", ylab = "eenheid",
                 xlab = "categorie")
  expect_identical(p_h$labels$subtitle, "categorie")
  expect_identical(p_h$labels$y, "eenheid")
  expect_null(p_h$labels$x)

  # "vertical": ylab on the subtitle line, xlab under the category axis
  p_v <- cpb_dot(df, x = term, y = est, lower = lo, upper = hi,
                 orientation = "vertical", ylab = "eenheid", xlab = "categorie")
  expect_identical(p_v$labels$subtitle, "eenheid")
  expect_identical(p_v$labels$x, "categorie")
  expect_null(p_v$labels$y)
})

test_that("cpb_dot lays groups out under bold headings", {
  df <- data.frame(
    term = c("a", "b", "c", "d"), blok = rep(c("een", "twee"), each = 2),
    est = c(1, 2, 3, 4), lo = c(0, 1, 2, 3), hi = c(2, 3, 4, 5)
  )
  p <- cpb_dot(df, x = term, y = est, lower = lo, upper = hi, group = blok)
  # the category axis becomes numeric slots, with the headings drawn as
  # text rather than as axis breaks
  sc <- p$scales$get_scales("x")
  expect_s3_class(sc, "ScaleContinuous")
  expect_equal(length(sc$get_labels()), 4L)
  expect_equal(sort(heading_labels(p)), c("een", "twee"))
  expect_equal(unname(heading_grobs(p)[[1]]$gp$font), 2L) # bold
  expect_equal(p$coordinates$clip, "off")
})

test_that("cpb_col(sec_y) rescales a line onto a secondary axis", {
  df <- data.frame(jaar = rep(2020:2022, 2), v = c(6, 8, 10, 4, 2, 5),
                   soort = rep(c("a", "b"), each = 3),
                   klein = rep(c(0.5, 1, 1.5), 2))
  p <- cpb_col(df, x = jaar, y = v, fill = soort, sec_y = klein,
               position = "stack", sec_limits = c(0, 2),
               sec_legend_label = "klein")
  sc <- p$scales$get_scales("y")
  expect_s3_class(sc$secondary.axis, "AxisSecondary")
  # the primary stack tops out at 15, so the secondary maximum of 2
  # maps onto it and the line's midpoint lands halfway
  line <- Filter(function(l) inherits(l$geom, "GeomLine"), p$layers)[[1]]
  expect_equal(nrow(line$data), 3L)          # one row per x, not per fill
  expect_equal(line$data$cpb__sec, c(3.75, 7.5, 11.25))
  expect_equal(rlang::eval_tidy(line$mapping$colour), "klein")
  # the combination is refused where it cannot be drawn
  expect_error(
    cpb_col(df, x = jaar, y = v, fill = soort, sec_y = klein,
            orientation = "horizontal"),
    "only supported for vertical"
  )
  expect_error(
    cpb_col(df, x = jaar, y = v, fill = soort, sec_y = klein,
            position = "fill"),
    "position = \"fill\""
  )
})

test_that("sec_y's default sec_limits use its own range, not forced to zero", {
  df <- data.frame(jaar = 2018:2020, mld = c(10, 12, 9),
                   tekort = c(-30, -20, -25))

  p_default <- cpb_col(df, x = jaar, y = mld, sec_y = tekort)
  p_explicit <- cpb_col(df, x = jaar, y = mld, sec_y = tekort,
                        sec_limits = range(df$tekort))
  line_default <- Filter(function(l) inherits(l$geom, "GeomLine"),
                         p_default$layers)[[1]]
  line_explicit <- Filter(function(l) inherits(l$geom, "GeomLine"),
                          p_explicit$layers)[[1]]
  # explicit limits are kept: the data range fills the whole axis
  expect_equal(range(line_explicit$data$cpb__sec),
               p_explicit$scales$get_scales("y")$limits)
  expect_false(isTRUE(all.equal(line_default$data$cpb__sec,
                                line_explicit$data$cpb__sec)))

  # forcing 0 into an all-negative series' range is a different,
  # visually much more compressed mapping -- confirms the default
  # actually changed, not just that it matches one particular
  # explicit sec_limits
  p_zero_forced <- cpb_col(df, x = jaar, y = mld, sec_y = tekort,
                           sec_limits = c(-30, 0))
  line_zero_forced <- Filter(function(l) inherits(l$geom, "GeomLine"),
                             p_zero_forced$layers)[[1]]
  expect_false(isTRUE(all.equal(line_default$data$cpb__sec,
                                line_zero_forced$data$cpb__sec)))
})

test_that("sec_limits' non-zero-range check tolerates floating point noise", {
  df <- data.frame(jaar = 2018:2020, mld = c(10, 12, 9),
                   heffing = c(1.2, 1.4, 1.1))

  # representable as unequal doubles, but the same value in every way
  # that matters -- must still be caught, not treated as a valid range
  expect_error(
    cpb_col(df, x = jaar, y = mld, sec_y = heffing,
            sec_limits = c(0.06, 0.06 + 1e-10)),
    "non-zero range"
  )
  # a genuinely narrow range is a different thing and must still work
  expect_no_error(expect_message(
    cpb_col(df, x = jaar, y = mld, sec_y = heffing,
            sec_limits = c(0.02, 0.06)),
    "runs past `sec_limits`"
  ))
})

test_that("cpb_sec_map()'s primary-range check has a float tolerance", {
  # exercised directly: a primary axis with genuinely no data range to
  # map onto is very hard to reach through any wrapper's own public
  # arguments (their value-axis breaks already guard against it), so
  # this is the one sec_y check tested against the shared helper
  # itself rather than through a wrapper
  expect_error(
    cpb_sec_map(c(1, 2), NULL, 5, 5 + 1e-10),
    "no range for `sec_y`"
  )
  expect_no_error(cpb_sec_map(c(1, 2), NULL, 0.02, 0.06))
})

test_that("secondary axis auto-scaling and the sec_* arguments work", {
  prim_breaks <- c(0, 5, 10, 15, 20)
  sec_vals <- c(12, 48)

  # Default auto-scaling produces pretty breaks matching length of primary
  # breaks
  sec_br <- cpb_find_sec_breaks(prim_breaks, sec_vals, sec_scale_auto = TRUE)
  expect_equal(length(sec_br), length(prim_breaks))

  # Explicit sec_at
  sec_at_custom <- c(10, 20, 30, 40, 50)
  sec_br_at <- cpb_find_sec_breaks(prim_breaks, sec_vals,
                                   sec_at = sec_at_custom)
  expect_equal(sec_br_at, sec_at_custom)

  # The wrapper takes sec_scale_auto and sec_limits
  df <- data.frame(jaar = 2018:2022, v = c(10, 15, 12, 18, 14),
                   sec = c(100, 150, 120, 180, 140))
  expect_no_error(cpb_line(df, x = jaar, y = v, sec_y = sec,
                           sec_scale_auto = FALSE))
  expect_no_error(cpb_line(df, x = jaar, y = v, sec_y = sec,
                           sec_limits = c(100, 200)))
})

test_that("cpb_sec_axis() keeps the boundary break, inexact slope", {
  # Primary breaks -4:2 mapped onto a secondary range of 3.4-3.7 forces a
  # slope/intercept division that isn't an exact binary fraction (6 / 0.3).
  # ggplot2 re-derives the secondary axis's own range internally by densely
  # resampling the primary range through the transform and taking its
  # min/max, rather than trusting sec_min/sec_max exactly -- so without the
  # inward nudge in cpb_sec_axis(), that resampled range comes out a hair
  # narrower than [3.4, 3.7] and its own exact boundary break gets silently
  # censored, dropping one label short of the primary axis's break count.
  prim_breaks <- c(-4, -3, -2, -1, 0, 1, 2)
  sec_map <- cpb_sec_map(c(3.4, 3.7), primary_breaks = prim_breaks,
                         sec_limits = c(3.4, 3.7))
  df <- data.frame(x = prim_breaks, y = prim_breaks)
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
    ggplot2::geom_line() +
    ggplot2::scale_y_continuous(
      breaks = prim_breaks,
      limits = range(prim_breaks),
      # zero expansion, matching cpb_flush_scale_args(): with the default
      # expansion the panel's continuous_range would extend past the
      # breaks, landing the resampled secondary range comfortably clear of
      # the boundary and masking exactly the bug this test guards against.
      expand = ggplot2::expansion(mult = c(0, 0)),
      sec.axis = cpb_sec_axis(sec_map, primary_breaks = prim_breaks)
    )
  built <- ggplot2::ggplot_build(p)
  sec_labels <- built$layout$panel_params[[1]]$y.sec$get_labels()
  expect_equal(length(sec_labels), length(prim_breaks))
})

test_that("a high-to-low sec_limits/sec_at reads as low-to-high", {
  # descending, it used to reach cpb_sec_axis() as a descending breaks
  # vector, whose two extreme breaks the inward nudge there then pushed
  # *outward* -- losing both boundary labels, so the rest sat against
  # the wrong gridlines
  expect_message(
    down_breaks <- cpb_find_sec_breaks(c(0, 5, 10, 15, 20), c(12, 48),
                                       sec_limits = c(25, 15)),
    "runs past `sec_limits`"
  )
  expect_message(
    up_breaks <- cpb_find_sec_breaks(c(0, 5, 10, 15, 20), c(12, 48),
                                     sec_limits = c(15, 25)),
    "runs past `sec_limits`"
  )
  expect_equal(down_breaks, up_breaks)
  expect_equal(
    cpb_find_sec_breaks(c(0, 5, 10), c(1, 9), sec_at = c(30, 20, 10)),
    c(10, 20, 30)
  )

  d <- data.frame(jaar = 2018:2027, prim = seq(4, 12, length.out = 10),
                  sec = c(12, 16, 22, 28, 35, 42, 38, 30, 24, 18))
  built <- function(lim) {
    expect_message(
      p <- suppressWarnings(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                                     sec_limits = lim)),
      "runs past `sec_limits`"
    )
    pp <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]
    list(n_prim = length(pp$y$breaks[!is.na(pp$y$breaks)]),
         labels = pp$y.sec$get_labels())
  }
  down <- built(c(25, 15))
  up <- built(c(15, 25))
  # every gridline keeps its own label, either way round, and the axis
  # reads low-to-high in both cases
  expect_equal(length(down$labels), down$n_prim)
  expect_equal(down$labels, up$labels)
})

test_that("a too coarse sec_accuracy for the break spacing is flagged", {
  d <- data.frame(
    jaar = 2018:2027, prim = 1:10,
    sec = c(15.00, 15.04, 15.08, 15.12, 15.16, 15.20, 15.24, 15.28,
            15.32, 15.36)
  )
  # rounds all six breaks to "15": gridlines right, axis unreadable
  expect_warning(
    cpb_line(d, x = jaar, y = prim, sec_y = sec, sec_scale_auto = FALSE,
             sec_accuracy = 1),
    "rounds the secondary axis's breaks"
  )
  # left to itself, label_number_nl() picks a precision that tells them apart
  expect_no_warning(
    cpb_line(d, x = jaar, y = prim, sec_y = sec, sec_scale_auto = FALSE)
  )
  expect_no_warning(
    cpb_line(d, x = jaar, y = prim, sec_y = sec, sec_scale_auto = FALSE,
             sec_accuracy = 0.001)
  )
  # a coarse accuracy is fine when the breaks are far enough apart for it
  wide <- data.frame(jaar = 2018:2024, prim = 1:7,
                     sec = seq(100, 700, length.out = 7))
  expect_no_warning(cpb_line(wide, x = jaar, y = prim, sec_y = sec,
                             sec_accuracy = 1))
})

test_that("a fixed secondary scale caps its label precision at one decimal", {
  sec_labels <- function(p) {
    pp <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]
    pp$y.sec$get_labels()
  }
  d <- data.frame(jaar = 2018:2027, prim = 1:10,
                  sec = c(12, 20, 35, 50, 60, 70, 77, 72, 65, 55))

  # sec_limits divides into arbitrary fractions -> one decimal, not 3-6
  fixed <- cpb_line(d, x = jaar, y = prim, sec_y = sec,
                    sec_limits = c(7, 78), sec_scale_auto = FALSE)
  labs <- sec_labels(fixed)
  expect_true(all(grepl("^-?[0-9]+,[0-9]$", labs)))

  # english style uses a decimal point instead
  fixed_en <- cpb_line(d, x = jaar, y = prim, sec_y = sec,
                       sec_limits = c(7, 78), sec_scale_auto = FALSE,
                       style = "english")
  expect_true(all(grepl("^-?[0-9]+\\.[0-9]$", sec_labels(fixed_en))))

  # steps that land on whole numbers stay integer -- the cap only bites
  # when a decimal is actually needed
  ints <- cpb_line(d, x = jaar, y = prim, sec_y = sec,
                   sec_limits = c(10, 80), sec_scale_auto = FALSE)
  expect_false(any(grepl(",", sec_labels(ints), fixed = TRUE)))

  # an explicit sec_accuracy overrides the cap for callers who want more
  finer <- cpb_line(d, x = jaar, y = prim, sec_y = sec,
                    sec_limits = c(7, 78), sec_scale_auto = FALSE,
                    sec_accuracy = 0.001)
  expect_true(any(grepl("^-?[0-9]+,[0-9]{3}$", sec_labels(finer))))

  # a narrow range keeps the finer precision it needs to stay legible
  expect_message(
    narrow <- cpb_line(d, x = jaar, y = prim, sec_y = sec,
                       sec_limits = c(15, 15.36), sec_scale_auto = FALSE),
    "runs past `sec_limits`"
  )
  expect_equal(anyDuplicated(sec_labels(narrow)), 0L)
})

test_that("cpb_sec_axis() keeps both boundary breaks when given descending", {
  prim <- c(-4, -3, -2, -1, 0, 1, 2)
  sec_map <- cpb_sec_map(c(3.4, 3.7), primary_breaks = prim,
                         sec_limits = c(3.4, 3.7))
  sec_map$sec_breaks <- rev(sec_map$sec_breaks)
  df <- data.frame(x = prim, y = prim)
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
    ggplot2::geom_line() +
    ggplot2::scale_y_continuous(
      breaks = prim, limits = range(prim),
      expand = ggplot2::expansion(mult = c(0, 0)),
      sec.axis = cpb_sec_axis(sec_map, primary_breaks = prim)
    )
  labs <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y.sec$get_labels()
  expect_equal(length(labs), length(prim))
})

# ggplot2 censors any secondary break falling outside the range it
# re-derives by resampling the primary range through the transform, with
# no tolerance -- so a transform whose endpoints do not round-trip
# exactly silently loses the axis's first or last tick label. These are
# the ratios that have actually triggered it, gathered in one place so a
# future ggplot2 (or a change to cpb_sec_interp()) fails loudly here
# rather than quietly dropping a label in a figure.
test_that("no secondary break loses its label, whatever the axis ratio", {
  cases <- list(
    list(prim = -4:2,                     sec = c(3.4, 3.7)),
    list(prim = seq(0, 60, 10),           sec = c(7, 78)),
    list(prim = seq(0, 10, 2),            sec = c(1e9, 1e9 + 50)),
    list(prim = seq(0, 100, 25),          sec = c(0.1, 0.7)),
    list(prim = seq(0, 1, length.out = 7), sec = c(15.00, 15.36)),
    list(prim = seq(2, 9, length.out = 8), sec = c(-1.5, 2.5)),
    list(prim = seq(-5, 10, 5),           sec = c(95, 110))
  )
  for (cs in cases) {
    prim <- cs$prim
    sec_map <- cpb_sec_map(cs$sec, primary_breaks = prim,
                           sec_limits = cs$sec, sec_scale_auto = FALSE)
    df <- data.frame(x = prim, y = prim)
    p <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
      ggplot2::geom_line() +
      ggplot2::scale_y_continuous(
        breaks = prim, limits = range(prim),
        expand = ggplot2::expansion(mult = c(0, 0)),
        sec.axis = cpb_sec_axis(sec_map, primary_breaks = prim)
      )
    labs <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y.sec$get_labels()
    expect_equal(length(labs), length(prim),
                 info = paste0("prim ", prim[1], "-", prim[length(prim)],
                               " sec ", cs$sec[1], "-", cs$sec[2]))
  }
})

# sec_scale_auto only chooses between pretty() breaks and an even split
# when the range is the sec_y data's own. An explicit sec_limits always
# wins, because pretty() would not land on the endpoints the caller
# asked for. Documented on both @param entries; pinned here so it is a
# decision rather than something a later change quietly reverses.
test_that("an explicit sec_limits spaces breaks evenly, any sec_scale_auto", {
  sec_labels <- function(p) {
    ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y.sec$get_labels()
  }
  d <- data.frame(jaar = 2018:2027, prim = 1:10,
                  sec = c(12, 20, 35, 50, 60, 70, 77, 72, 65, 55))

  # no sec_limits: sec_scale_auto is what decides
  pretty_auto <- sec_labels(cpb_line(d, x = jaar, y = prim, sec_y = sec))
  even_auto <- sec_labels(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                                   sec_scale_auto = FALSE))
  expect_false(identical(pretty_auto, even_auto))

  # with sec_limits: both settings give the same, evenly spaced breaks,
  # and both keep the exact endpoints that were asked for
  lim <- c(7, 78)
  with_true <- sec_labels(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                                   sec_limits = lim, sec_scale_auto = TRUE))
  with_false <- sec_labels(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                                    sec_limits = lim, sec_scale_auto = FALSE))
  expect_identical(with_true, with_false)
  expect_equal(as.numeric(sub(",", ".",
                              with_true[c(1, length(with_true))])), lim)
})

# the transform has to round-trip both outermost breaks exactly, which is
# what keeps them inside ggplot2's censoring range in the test above
test_that("cpb_sec_interp() maps both endpoints exactly, in both directions", {
  cases <- list(c(-4, 2, 3.4, 3.7), c(0, 60, 7, 78), c(0, 10, 1e9, 1e9 + 50),
                c(0, 100, 0.1, 0.7), c(0, 1, 15.00, 15.36))
  for (cs in cases) {
    expect_identical(cpb_sec_interp(cs[1], cs[1], cs[2], cs[3], cs[4]), cs[3])
    expect_identical(cpb_sec_interp(cs[2], cs[1], cs[2], cs[3], cs[4]), cs[4])
    expect_identical(cpb_sec_interp(cs[3], cs[3], cs[4], cs[1], cs[2]), cs[1])
    expect_identical(cpb_sec_interp(cs[4], cs[3], cs[4], cs[1], cs[2]), cs[2])
  }
})

test_that("cpb_line honours sec_type/sec_points like cpb_sec_layer() users", {
  d <- data.frame(jaar = 2018:2022, prim = c(5, 6, 7, 8, 9),
                  sec = c(12, 16, 22, 28, 35))
  geoms <- function(p) vapply(p$layers, geom_class1, character(1))

  # sec_type was match.arg()'d and then ignored: "point"/"col" silently
  # drew a line like every other value
  expect_true(
    "GeomPoint" %in% geoms(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                                    sec_type = "point"))
  )
  expect_true(
    "GeomCol" %in% geoms(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                                  sec_type = "col"))
  )
  expect_equal(
    sum(geoms(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                       sec_type = "line")) == "GeomLine"), 2
  )

  # sec_points adds markers to the secondary line on its own ...
  expect_true(
    "GeomPoint" %in% geoms(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                                    sec_points = TRUE))
  )
  # ... and the primary `points` still puts them on both series, as before
  expect_equal(
    sum(geoms(cpb_line(d, x = jaar, y = prim, sec_y = sec,
                       points = TRUE)) == "GeomPoint"), 2
  )

  # cpb_line used to build its value scale twice over -- once for the
  # secondary mapping, once for the axis -- and the two were free to
  # disagree. Built once now: no duplicate-scale warning, and the
  # breaks span the data exactly as in any other wrapper.
  w <- character(0)
  expect_message(
    p <- withCallingHandlers(
      cpb_line(d, x = jaar, y = prim, sec_y = sec, value_breaks = c(0, 2, 4)),
      warning = function(cnd) {
        w <<- c(w, conditionMessage(cnd))
        invokeRestart("muffleWarning")
      }
    ),
    "runs past `value_breaks`"
  )
  expect_equal(sum(grepl("already present", w)), 0)
  brk <- p$scales$get_scales("y")$breaks
  expect_equal(unique(diff(brk)), 2)
  expect_lte(min(brk), min(d$prim))
  expect_gte(max(brk), max(d$prim))
})

test_that("cpb_add_sec_guides() is a no-op without sec_y", {
  p <- ggplot2::ggplot()
  expect_identical(cpb_add_sec_guides(p, FALSE, FALSE, NULL), p)
})

test_that("cpb_add_sec_guides() stacks fill/colour guides with sec_y", {
  p <- ggplot2::ggplot() + ggplot2::geom_blank()
  out <- cpb_add_sec_guides(p, TRUE, reverse_legend = TRUE, legend_ncol = 2,
                            legend_nrow = 1)

  fill_params <- out$guides$guides[["fill"]]$params
  expect_equal(fill_params$reverse, TRUE)
  expect_equal(fill_params$ncol, 2)
  expect_equal(fill_params$nrow, 1)
  expect_equal(fill_params$override.aes, list(colour = NA, shape = NA))
  expect_equal(fill_params$order, 1)
  expect_equal(out$guides$guides[["colour"]]$params$order, 2)
  expect_equal(out$theme$legend.box, "vertical")
  expect_equal(out$theme$legend.box.just, "left")
})

test_that("sec_accuracy rounds the secondary labels apart from the primary", {
  df <- data.frame(jaar = 2018:2020, mld = c(10, 12, 9),
                   heffing = c(1.234, 1.456, 1.789))
  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing, sec_accuracy = 0.01)
  sc <- p$scales$get_scales("y")
  expect_equal(sc$secondary.axis$labels(c(1.234, 1.5)), c("1,23", "1,50"))
})

test_that("sec_symbol_size and sec_col_width replace the old hardcoded sizes", {
  df <- data.frame(jaar = 2018:2020, mld = c(10, 12, 9),
                   heffing = c(1.2, 1.4, 1.1))

  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing, sec_type = "point",
               sec_symbol_size = 3)
  pt <- Filter(function(l) inherits(l$geom, "GeomPoint"), p$layers)[[1]]
  expect_equal(pt$aes_params$size, 3)

  p <- cpb_col(df, x = jaar, y = mld, sec_y = heffing, sec_type = "col",
               sec_col_width = 0.7)
  cols <- Filter(function(l) inherits(l$geom, "GeomCol"), p$layers)
  # a literal width lands in aes_params under ggplot2 4.0, geom_params
  # under 3.5.x -- not a real behaviour difference, just which slot the
  # resolved parameter ends up in; [[1]] is the primary bars
  width2 <- cols[[2]]$aes_params$width
  if (is.null(width2)) width2 <- cols[[2]]$geom_params$width
  expect_equal(width2, 0.7)

  # cpb_dot()'s own sec_symbol_size defaults to its primary `symbol_size`, so a
  # sec_type = "point" series reads as the same kind of mark by default
  df2 <- data.frame(
    term = c("a", "b", "c"), est = c(1, 2, 3), lo = c(0, 1, 2), hi = c(2, 3, 4),
    heffing = c(1.2, 1.4, 1.1)
  )
  p <- cpb_dot(df2, x = term, y = est, lower = lo, upper = hi,
               sec_y = heffing, sec_type = "point", symbol_size = 2.5,
               orientation = "vertical")
  point_sizes <- vapply(
    Filter(function(l) inherits(l$geom, "GeomPoint"), p$layers),
    function(l) l$aes_params$size, numeric(1)
  )
  expect_true(all(point_sizes == 2.5))
})

test_that("cpb_donut returns a ring from GeomCol and coord_polar", {
  df <- data.frame(bron = c("gas", "elektriciteit", "warmte"),
                   share = c(50, 30, 20))
  p <- cpb_donut(df, fill = bron, y = share)

  expect_s3_class(p, "ggplot")
  expect_true(inherits(p$layers[[1]]$geom, "GeomCol"))
  expect_s3_class(p$coordinates, "CoordPolar")
  has_fill_scale <- any(vapply(p$scales$scales,
                               function(s) "fill" %in% s$aesthetics,
                               logical(1)))
  expect_true(has_fill_scale)
  # every wedge stacks onto the same constant x position
  expect_equal(rlang::eval_tidy(p$mapping$x), 1)
})

test_that("cpb_donut draws no axis text, ticks or gridlines", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(60, 40))
  p <- cpb_donut(df, fill = bron, y = share)
  th <- p$theme

  expect_s3_class(th$axis.text, "element_blank")
  expect_s3_class(th$axis.ticks, "element_blank")
  expect_s3_class(th$axis.title, "element_blank")
  expect_s3_class(th$panel.grid, "element_blank")
})

test_that("cpb_donut ring_width sets the hole via xlim, up to a pie at 2", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(60, 40))

  p_ring <- cpb_donut(df, fill = bron, y = share, ring_width = 0.6)
  rng <- p_ring$scales$get_scales("x")$get_limits()
  expect_equal(rng[[1]], 0)
  expect_equal(rng[[2]], 1 + 0.6 / 2 + 0.05)

  # a ring_width of 2 closes the hole completely (inner edge at 0)
  expect_no_error(cpb_donut(df, fill = bron, y = share, ring_width = 2))
  expect_error(cpb_donut(df, fill = bron, y = share, ring_width = 0),
               "ring_width")
  expect_error(cpb_donut(df, fill = bron, y = share, ring_width = 2.5),
               "ring_width")
})

test_that("cpb_donut rejects negative values", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(60, -10))
  expect_error(cpb_donut(df, fill = bron, y = share), "non-negative")
})

test_that("cpb_donut prints a percentage wedge label by default", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(75, 25))
  p <- cpb_donut(df, fill = bron, y = share)

  txt <- Filter(function(l) inherits(l$geom, "GeomText"), p$layers)
  expect_length(txt, 1L)
  expect_equal(p$data[["cpb__wedge_label"]], c("75%", "25%"))
})

test_that("cpb_donut's label column prefixes the auto-computed percentage", {
  df <- data.frame(bron = c("gas", "elektriciteit"),
                   share = c(75, 25), mld = c("7,5 mld", "2,5 mld"))
  p <- cpb_donut(df, fill = bron, y = share, label = mld)
  expect_equal(p$data[["cpb__wedge_label"]],
               c("7,5 mld (75%)", "2,5 mld (25%)"))
})

test_that("cpb_donut's wedge_labels = FALSE omits the text layer", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(75, 25))
  p <- cpb_donut(df, fill = bron, y = share, wedge_labels = FALSE)
  expect_false(any(vapply(p$layers, function(l) inherits(l$geom, "GeomText"),
                          logical(1))))
})

test_that("cpb_donut rejects legend = \"none\" when wedge_labels = FALSE", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(75, 25))
  expect_error(
    cpb_donut(df, fill = bron, y = share, wedge_labels = FALSE,
              legend = "none"),
    "wedge_labels"
  )
})

test_that("cpb_donut's legend_pct suffixes the fill legend with each share", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(75, 25))
  p <- cpb_donut(df, fill = bron, y = share, wedge_labels = FALSE,
                 legend_pct = TRUE)

  sc <- p$scales$get_scales("fill")
  expect_equal(sc$labels(c("gas", "elektriciteit")),
               c("gas (75%)", "elektriciteit (25%)"))
})

test_that("cpb_donut leader labels draw a tick, a fan-out path and text", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(75, 25))
  p <- cpb_donut(df, fill = bron, y = share, label_style = "leader",
                 leader_length = 0.2)

  segs <- Filter(function(l) inherits(l$geom, "GeomSegment"), p$layers)
  expect_length(segs, 1L) # the radial tick, perpendicular to the wedge
  paths <- Filter(function(l) inherits(l$geom, "GeomPath"), p$layers)
  expect_length(paths, 1L) # the straight fan-out run to the label
  txt <- Filter(function(l) inherits(l$geom, "GeomText"), p$layers)
  expect_length(txt, 1L)
  expect_equal(txt[[1]]$data[["wedge_label"]], c("75%", "25%"))
  # with nothing to separate, the tick starts exactly at the ring's
  # own outer edge and ends leader_length further out, for both wedges
  outer_edge <- 1 + 0.6 / 2
  expect_equal(unique(segs[[1]]$data$x_wedge), outer_edge)
  expect_equal(unique(segs[[1]]$data$x_tick), outer_edge + 0.2)
})

test_that("cpb_donut's default wedge labels draw no leader line", {
  df <- data.frame(bron = c("gas", "elektriciteit"), share = c(75, 25))
  p <- cpb_donut(df, fill = bron, y = share)
  expect_false(any(vapply(p$layers, function(l) inherits(l$geom, "GeomSegment"),
                          logical(1))))
  expect_false(any(vapply(p$layers, function(l) inherits(l$geom, "GeomPath"),
                          logical(1))))
})

test_that("cpb_donut leader labels keep apart wedges that are close together", {
  # two wedges tiny and adjacent enough that their labels would land
  # at (near) the same height without the collision-avoidance nudge
  df <- data.frame(bron = c("groot", "klein1", "klein2"), share = c(98, 1, 1))
  p <- cpb_donut(df, fill = bron, y = share, label_style = "leader")

  txt <- Filter(function(l) inherits(l$geom, "GeomText"), p$layers)[[1]]
  # both tiny wedges' labels are on the same side (both near the top);
  # their final y_text values must differ by a real, visible amount --
  # not just fail to be bit-for-bit identical, which a wedge that got
  # clamped straight back to its own unadjusted position would still
  # technically satisfy
  small <- txt$data[txt$data$wedge_label == "1%", ]
  expect_equal(nrow(small), 2L)
  expect_gt(abs(diff(small$y_text)), 0.3)
})

test_that("cpb_label_wrap() breaks a label only at its newline", {
  long <- "Een erg lange categorienaam die nooit helemaal past"
  expect_identical(cpb_label_wrap()(c(long, "kort")), c(long, "kort"))
  # a width in characters breaks a longer line too
  expect_true(grepl("\n", cpb_label_wrap(18)(long), fixed = TRUE))
  # plain text, without the attributes a scale gives its breaks
  breaks <- structure(c("a", "b"), pos = 1:2)
  expect_identical(cpb_label_wrap()(breaks), c("a", "b"))
})

test_that("category labels break only where they have a newline", {
  # the first label stays on one line, the second breaks at its "\n"
  long_cats <- c("Een erg lange categorienaam die nooit helemaal past",
                 "Nog een categorienaam\ndie veel te lang is voor de as")
  as_given <- function(labs) {
    expect_setequal(labs, long_cats)
  }
  get_x_labels <- function(p) {
    ggplot2::ggplot_build(p)$layout$panel_params[[1]]$x$get_labels()
  }
  # coord_flip() (orientation = "horizontal") swaps which built
  # panel_params slot the category axis ends up in: still the "x"
  # aesthetic's own scale, but drawn -- and read back here -- as "y"
  get_category_labels <- function(p) {
    ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y$get_labels()
  }

  # plain discrete x (cpb_x_scale())
  df <- data.frame(cat = long_cats, y = c(1, 2))
  labs <- get_x_labels(cpb_col(df, x = cat, y = y))
  as_given(labs)

  # grouped x (cpb_col()'s own scale_x_continuous(breaks/labels))
  df_grp <- data.frame(cat = long_cats, grp = c("g1", "g1"), y = c(1, 2))
  labs_grp <- get_x_labels(cpb_col(df_grp, x = cat, y = y, group = grp))
  as_given(labs_grp)

  # cpb_box(), horizontal (coord_flip() draws the category axis as "y")
  box_df <- data.frame(cat = long_cats, p5 = 1, p25 = 2, p50 = 3,
                       p75 = 4, p95 = 5)
  labs_box <- get_category_labels(cpb_box(box_df, x = cat, p5 = p5,
                                          p25 = p25, p50 = p50,
                                          p75 = p75, p95 = p95,
                                          orientation = "horizontal"))
  as_given(labs_box)

  # cpb_dot(), default horizontal orientation (category axis as "y" too)
  dot_df <- data.frame(cat = long_cats, y = c(1, 2), lower = c(0, 1),
                       upper = c(2, 3))
  labs_dot <- get_category_labels(cpb_dot(dot_df, x = cat, y = y, lower = lower,
                                          upper = upper))
  as_given(labs_dot)
})

test_that("cpb_donut keeps legend labels single-line but wraps wedge labels", {
  long_cats <- c("Een erg lange categorienaam die nooit helemaal past",
                 "Nog een categorienaam die veel te lang is voor de as")
  df <- data.frame(bron = long_cats, share = c(60, 40))

  # unlike the axis ticks and wedge/leader labels, a legend entry stays
  # exactly one row -- however long the category name runs
  p_legend <- cpb_donut(df, fill = bron, y = share)
  built <- ggplot2::ggplot_build(p_legend)
  fill_scale <- Filter(function(s) "fill" %in% s$aesthetics,
                       built$plot$scales$scales)[[1]]
  legend_labs <- fill_scale$get_labels(fill_scale$get_breaks())
  expect_false(any(grepl("\n", legend_labs, fixed = TRUE)))
  expect_setequal(legend_labs, long_cats)

  p_wedge <- cpb_donut(df, fill = bron, y = share, label = bron,
                       label_style = "wedge")
  wedge_txt <- Filter(function(l) inherits(l$geom, "GeomText"),
                      p_wedge$layers)[[1]]
  expect_true(all(grepl("\n", wedge_txt$data$cpb__wedge_label, fixed = TRUE)))

  # "leader" places labels with its own collision-avoidance math sized
  # for a roughly-bounded label height (see cpb_wrap_capped()'s use in
  # cpb_donut()'s cpb__wedge_label build) -- wraps too, capped at 3 lines
  p_leader <- cpb_donut(df, fill = bron, y = share, label = bron,
                        label_style = "leader")
  leader_txt <- Filter(function(l) inherits(l$geom, "GeomText"),
                       p_leader$layers)[[1]]
  expect_true(all(grepl("\n", leader_txt$data$wedge_label, fixed = TRUE)))
  n_lines <- lengths(strsplit(leader_txt$data$wedge_label, "\n", fixed = TRUE))
  expect_true(all(n_lines <= 3))
})

test_that("cpb_wrap_capped() caps line count, truncates only when needed", {
  short <- "kort"
  long <- "Een erg lange naam die net past"
  xlong <- paste(
    "Deze allereerste categorienaam is opzettelijk absurd lang gemaakt",
    "om te zien wat er gebeurt als een label vele regels zou beslaan"
  )

  expect_identical(cpb_wrap_capped(short, max_lines = 3), short)

  wrapped <- cpb_wrap_capped(long, max_lines = 3)
  expect_false(grepl("...", wrapped, fixed = TRUE))
  expect_lte(length(strsplit(wrapped, "\n", fixed = TRUE)[[1]]), 3)

  capped <- cpb_wrap_capped(xlong, max_lines = 3)
  expect_length(strsplit(capped, "\n", fixed = TRUE)[[1]], 3)
  expect_match(capped, "\\.\\.\\.$")
})

test_that("cpb_label_wrap() and cpb_wrap_capped() respect a manual newline", {
  # a manual break is kept exactly as given, not reflowed back into
  # one line and rewrapped from scratch (which a bare
  # scales::label_wrap() would do)
  manual <- "Noord\nregio"
  expect_identical(cpb_label_wrap()(manual), manual)
  expect_identical(cpb_wrap_capped(manual, max_lines = 3), manual)

  # a category label keeps every line as given, however long
  mixed <- "Noord\nEen erg lange categorienaam die nooit helemaal past"
  expect_identical(cpb_label_wrap()(mixed), mixed)

  # with a width, a manual break with one line still too wide on its
  # own -> that line wraps further, and "Noord" stays line one
  out_lines <- strsplit(cpb_wrap_capped(mixed, max_lines = 9), "\n",
                        fixed = TRUE)[[1]]
  expect_identical(out_lines[[1]], "Noord")
  expect_gt(length(out_lines), 2)

  # max_lines still caps a manually-broken label with too many lines
  four_lines <- "Regel een\nRegel twee\nRegel drie\nRegel vier"
  capped <- cpb_wrap_capped(four_lines, max_lines = 3)
  expect_length(strsplit(capped, "\n", fixed = TRUE)[[1]], 3)
  expect_match(capped, "\\.\\.\\.$")
})

test_that("cpb_dot()'s x-axis tick labels respect a manual '\\n'", {
  manual_cats <- c("Noord\nregio", "Oost\nregio")
  df <- data.frame(cat = factor(manual_cats, levels = manual_cats),
                   y = c(1, 2), lower = c(0, 1), upper = c(2, 3))
  p <- cpb_dot(df, x = cat, y = y, lower = lower, upper = upper,
               orientation = "horizontal")
  labs <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y$get_labels()
  expect_setequal(labs, manual_cats)
})

test_that("cpb_line/cpb_area/cpb_col accept a Date or POSIXct x axis (#49)", {
  d <- data.frame(date = seq(as.Date("2024-01-01"), by = "month",
                             length.out = 12),
                  value = 1:12, grp = "a")
  d$time <- as.POSIXct(d$date, tz = "UTC")

  b <- ggplot2::ggplot_build(cpb_line(d, x = date, y = value))
  expect_s3_class(b$layout$panel_scales_x[[1]], "ScaleContinuousDate")
  # flush to the data range, as for a numeric x
  expect_equal(b$layout$panel_params[[1]]$x.range, as.numeric(range(d$date)))

  b <- ggplot2::ggplot_build(cpb_line(d, x = time, y = value))
  expect_s3_class(b$layout$panel_scales_x[[1]], "ScaleContinuousDatetime")

  if (requireNamespace("data.table", quietly = TRUE)) {
    d$idate <- data.table::as.IDate(d$date)
    b <- ggplot2::ggplot_build(cpb_line(d, x = idate, y = value))
    expect_s3_class(b$layout$panel_scales_x[[1]], "ScaleContinuousDate")
  }

  p_date <- cpb_line(d, x = date, y = value, forecast_from = "2024-09-01")
  expect_no_warning(ggplot2::ggplot_build(p_date))
  p_time <- cpb_line(d, x = time, y = value, forecast_from = "2024-09-01")
  expect_no_warning(ggplot2::ggplot_build(p_time))
  expect_no_error(ggplot2::ggplot_build(cpb_area(d, x = date, y = value,
                                                 fill = grp)))
  expect_no_error(ggplot2::ggplot_build(cpb_col(d, x = date, y = value)))
})

test_that("a numeric colour legend shows even values and both limits", {
  d <- data.frame(x = 1:4, y = 1:4, v = c(0, 37, 61, 100))
  b <- ggplot2::ggplot_build(cpb_scatter(d, x = x, y = y, colour = v))
  sc <- b$plot$scales$get_scales("colour")
  expect_equal(sc$get_breaks(), seq(0, 100, length.out = 6))
  expect_equal(sc$get_labels(), c("0", "20", "40", "60", "80", "100"))
  # drawn as ordinary legend items, not a colour bar
  g <- cpb_figure_bottom(ggplot2::ggplotGrob(b$plot), "bottom")
  expect_true("cpb-legend" %in% g$layout$name)
})

test_that("legend_title is the legend's first row, with at most 2 rows below", {
  d <- data.frame(x = rep(1:2, 5), y = 1:10, g = rep(letters[1:5], each = 2))
  p <- cpb_line(d, x = x, y = y, colour = g, legend_title = "Reeks")
  expect_equal(p$labels$colour, "Reeks")
  g <- cpb_figure_bottom(ggplot2::ggplotGrob(p), "bottom")
  title <- g$grobs[[which(g$layout$name == "cpb-legend-title")]]
  expect_equal(title$label, "Reeks")
  # items start one legend line below the title: 5 items in 2 rows, 3 columns
  items <- g$grobs[[which(g$layout$name == "cpb-legend")]]
  labels <- Filter(function(k) inherits(k, "text"), items$children)
  ys <- unique(vapply(
    labels, function(k) {
      grid::convertY(grid::unit(1, "npc") - k$y, "cm",
                     valueOnly = TRUE)
    },
    numeric(1)
  ))
  expect_length(ys, 2)
  expect_error(cpb_line(d, x = x, y = y, colour = g, legend_title = "Reeks",
                        legend_nrow = 3),
               "at most 2")
})

test_that("cpb_donut uses the fixed legend grid: 3 keys per column", {
  d <- data.frame(g = factor(letters[1:6]), v = 1:6)
  p <- cpb_donut(d, fill = g, y = v, title = "t")
  expect_identical(attr(p, "cpb_legend"), "bottom")
  g <- cpb_figure_bottom(ggplot2::ggplotGrob(p), "bottom")
  legend_grob <- g$grobs[[which(g$layout$name == "cpb-legend")]]
  labels <- Filter(function(k) inherits(k, "text"), legend_grob$children)
  rows <- unique(vapply(labels, function(k) {
    round(grid::convertY(grid::unit(1, "npc") - k$y, "cm", valueOnly = TRUE), 4)
  }, numeric(1)))
  expect_length(labels, 6)
  expect_length(rows, 3)
})

test_that("cpb_donut leader labels of thin top wedges stay in the panel", {
  d <- data.frame(
    g = factor(letters[1:9], levels = letters[1:9]),
    v = c(1, 1, 1, 1, 1, 1, 20, 20, 54)
  )
  p <- cpb_donut(d, fill = g, y = v, label_style = "leader")
  is_text <- vapply(p$layers,
                    function(l) inherits(l$geom, "GeomText"), logical(1))
  labels <- p$layers[[which(is_text)]]$data
  # the six 1% labels are shared out: three left-aligned, three right-aligned
  small <- labels[labels$wedge_label == "1%", ]
  expect_equal(sort(unname(c(table(small$hjust)))), c(3L, 3L))
  # no label is placed beyond the radial scale's own limit, i.e. outside the
  # panel
  x_max <- p$scales$get_scales("x")$limits[2]
  total <- sum(d$v)
  height <- labels$x_text * cos(labels$y_text / total * 2 * pi)
  expect_true(all(abs(height) <= x_max))
  # a line across 12 o'clock is two pieces, never one path round the ring
  is_path <- vapply(
    p$layers,
    function(l) {
      inherits(l$geom, "GeomPath") &&
        !inherits(l$geom, "GeomSegment")
    },
    logical(1)
  )
  paths <- p$layers[[which(is_path)[1]]]$data
  jumps <- tapply(paths$y, paths$grp, function(y) max(abs(diff(y))))
  expect_true(all(jumps < total / 2))
})

test_that("symbol_size and symbol_colour set the symbols", {
  size_of <- function(p) {
    l <- Filter(function(l) inherits(l$geom, "GeomPoint"), p$layers)[[1]]
    l$aes_params$size
  }
  colour_of <- function(p) {
    l <- Filter(function(l) inherits(l$geom, "GeomPoint"), p$layers)[[1]]
    l$aes_params$colour
  }
  d <- data.frame(x = 1:3, y = c(1, 3, 2), lo = c(0, 2, 1), hi = c(2, 4, 3))

  expect_equal(size_of(cpb_scatter(d, x = x, y = y, symbol_size = 2)), 2)
  expect_equal(size_of(cpb_dot(d, x = x, y = y, lower = lo, upper = hi,
                               symbol_size = 2)), 2)
  expect_equal(size_of(cpb_line(d, x = x, y = y, points = TRUE,
                                symbol_size = 2)), 2)
  expect_equal(colour_of(cpb_scatter(d, x = x, y = y,
                                     symbol_colour = "red")), "red")
  expect_equal(colour_of(cpb_dot(d, x = x, y = y, lower = lo, upper = hi,
                                 symbol_colour = "red")), "red")
})

test_that("cpb_scatter has the value axis arguments of the other charts", {
  d <- data.frame(x = 1:4, y = c(2.2, 3.1, 2.7, 4.6))
  y_scale <- function(p) ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y
  y_range <- function(p) y_scale(p)$continuous_range

  # value_limits widens, value_breaks places the ticks
  expect_equal(y_range(cpb_scatter(d, x = x, y = y,
                                   value_limits = c(0, 10))), c(0, 10))
  expect_equal(y_scale(cpb_scatter(d, x = x, y = y,
                                   value_breaks = c(0, 2.5, 5)))$breaks,
               c(0, 2.5, 5))

  # labels follow style, and pct_axis / value_accuracy apply
  labs <- function(...) y_scale(cpb_scatter(d, x = x, y = y, ...))$get_labels()
  expect_equal(labs(value_breaks = c(2, 3, 4, 5)), c("2", "3", "4", "5"))
  expect_equal(labs(value_breaks = 2:5, value_accuracy = 0.1),
               c("2,0", "3,0", "4,0", "5,0"))
  expect_equal(labs(value_breaks = 2:5, value_accuracy = 0.1,
                    style = "english"),
               c("2.0", "3.0", "4.0", "5.0"))
  expect_equal(labs(value_breaks = c(2, 4, 6), pct_axis = TRUE),
               c("2%", "4%", "6%"))

  # data is never cut off
  expect_message(p <- cpb_scatter(d, x = x, y = y, value_limits = c(2, 3)),
                 "runs past")
  expect_gte(y_range(p)[2], 4.6)
})

test_that("cpb_hist has value axis arguments for the histogram axis", {
  d <- data.frame(x = c(rep(1, 3), rep(2, 2), 3))
  y_scale <- function(...) {
    ggplot2::ggplot_build(cpb_hist(d, x = x, binwidth = 1,
                                   ...))$layout$panel_params[[1]]$y
  }

  # default: flush on a labelled round value, as in the other charts
  expect_equal(y_scale()$continuous_range, c(0, 3))
  # the same for value_limits and value_breaks
  expect_equal(y_scale(value_limits = c(0, 10))$continuous_range, c(0, 10))
  expect_equal(y_scale(value_breaks = c(0, 2, 4))$breaks, c(0, 2, 4))
  expect_message(
    sc <- y_scale(value_breaks = c(0, 1)),
    "runs past `value_breaks`"
  )
  expect_equal(max(sc$breaks) >= 3, TRUE)

  # the labels use the Dutch format
  big <- data.frame(x = rep(1, 1500))
  labels <- function(...) {
    b <- ggplot2::ggplot_build(cpb_hist(big, x = x, binwidth = 1, ...))
    b$layout$panel_params[[1]]$y$get_labels()
  }
  expect_true("1.500" %in% labels())
  expect_true("1,500" %in% labels(style = "english"))
})

test_that("cpb_map's classed legend can be reversed and laid out", {
  d <- data.frame(r = unique(cpb_nl_geo("provincie")$name))
  d$k <- factor(rep_len(c("laag", "midden", "hoog"), nrow(d)),
                levels = c("laag", "midden", "hoog"), ordered = TRUE)
  guide <- function(...) {
    p <- cpb_map(d, region = r, value = k, level = "provincie", ...)
    ggplot2::ggplot_build(p)$plot$guides$params[[1]]
  }

  # the keys run from the last class to the first when reversed
  keys <- function(...) {
    p <- cpb_map(d, region = r, value = k, level = "provincie", ...)
    as.vector(
      ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")$get_breaks()
    )
  }
  expect_equal(keys(reverse_legend = FALSE), c("laag", "midden", "hoog"))
  expect_equal(keys(reverse_legend = TRUE), c("hoog", "midden", "laag"))
  expect_equal(keys(), c("hoog", "midden", "laag")) # ramp, vertical legend
  expect_equal(guide(legend_ncol = 2)$ncol, 2)
  expect_equal(guide(legend_nrow = 3)$nrow, 3)

  # a numeric value keeps its colourbar
  d$w <- seq_len(nrow(d))
  p <- cpb_map(d, region = r, value = w, level = "provincie",
               reverse_legend = TRUE)
  expect_s3_class(ggplot2::ggplot_build(p)$plot$guides$guides[[1]],
                  "GuideColourbar")
})

test_that("cpb_axis_ticks() gives equal steps, with the ends labelled", {
  ticks <- function(lo, hi, ...) {
    cpb_axis_ticks(lo, hi,
                   whole = TRUE, ...)$breaks
  }
  expect_equal(ticks(2015, 2024, edge = TRUE), c(2015, 2018, 2021, 2024))
  expect_equal(ticks(2019, 2025, edge = TRUE), 2019:2025)
  expect_equal(ticks(2007, 2022, edge = TRUE), c(2007, 2012, 2017, 2022))
  # no equal step fits 2001-2024: only the two ends, never a year past the data
  expect_equal(ticks(2001, 2024, edge = TRUE), c(2001, 2024))
  expect_equal(ticks(2003, 2017, edge = TRUE), seq(2003, 2017, by = 2))
  # bars: the ticks start at the first bar, and the last may stop short
  expect_equal(ticks(2001, 2024, edge = FALSE), seq(2001, 2021, by = 5))
  # no axis ever runs past the data
  for (span in 1:60) expect_lte(max(ticks(2000, 2000 + span, edge = TRUE)),
                                2000 + span)
  # other data: any equal step
  br <- cpb_axis_ticks(1.3, 7.8)$breaks
  expect_equal(range(br), c(1.3, 7.8))
  expect_equal(length(unique(round(diff(br), 9))), 1)
  # months
  # months: calendar breaks, at most 5 (#75)
  lab <- function(lo, hi,
                  ends = FALSE) {
    cpb_date_labels(cpb_time_ticks(lo, hi,
                                   ends = ends)$breaks)
  }
  d <- data.table::as.IDate(c("2020-01-01", "2024-12-01"))
  expect_equal(lab(d[1], d[2]), as.character(2020:2024))
  expect_equal(lab(as.Date("2024-01-01"), as.Date("2024-12-01")),
               c("2024-01", "2024-04", "2024-07", "2024-10"))
  expect_equal(lab(as.Date("2020-01-01"), as.Date("2021-06-01")),
               c("2020-01", "2020-07", "2021-01"))
  expect_equal(lab(as.Date("2000-01-01"), as.Date("2024-12-01")),
               as.character(seq(2000, 2020, 5)))
  # x_ticks_ends: first and last too, calendar breaks in between
  expect_equal(lab(as.Date("2020-01-01"), as.Date("2021-06-01"), TRUE),
               c("2020-01", "2020-07", "2021-01", "2021-06"))
  expect_equal(lab(d[1], d[2], TRUE), c(paste0(2020:2024, "-01"), "2024-12"))
  expect_equal(lab(as.Date("2020-01-01"), as.Date("2025-01-01"), TRUE),
               as.character(2020:2025))
  # a break too close to an end is dropped
  expect_equal(lab(as.Date("2020-03-01"), as.Date("2021-02-01"), TRUE),
               c("2020-03", "2020-07", "2020-10", "2021-02"))
  d <- as.Date(c("2020-01-01", "2021-01-01"))
  tk <- cpb_time_ticks(d[1], d[2])
  expect_equal(range(tk$breaks), d)
  expect_equal(length(unique(diff(as.integer(format(tk$breaks, "%Y")) * 12 +
                                    as.integer(format(tk$breaks, "%m"))))), 1)
})

test_that("continuous axes and colour bars label first and last value", {
  x_labels <- function(p) {
    pp <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]$x
    pp$get_labels()[!is.na(pp$get_breaks())]
  }
  first_last <- function(x) x[c(1, length(x))]
  yrs <- data.frame(x = 2001:2024, g = "a", y = seq_len(24))

  # no equal step fits 2001-2024: only the two ends, never a year past the data
  expect_equal(x_labels(cpb_line(yrs, x = x, y = y)), c("2001", "2024"))
  expect_equal(x_labels(cpb_area(yrs, x = x, y = y, fill = g)),
               c("2001", "2024"))
  expect_equal(x_labels(cpb_area(yrs, x = x, y = y, fill = g,
                                 x_lim_follow_data = TRUE)),
               c("2001", "2024"))
  # bars start at their first bar
  expect_equal(x_labels(cpb_col(yrs, x = x, y = y))[1], "2001")
  expect_equal(first_last(x_labels(cpb_line(yrs, x = x, y = y,
                                            x_lim = c(2003, 2017)))),
               c("2003", "2017"))
  expect_equal(x_labels(cpb_line(yrs, x = x, y = y, x_lim = c(2001, 2024))),
               c("2001", "2024"))

  mon <- data.frame(x = seq(as.Date("2020-01-01"), by = "month",
                            length.out = 18), y = 1:18)
  # months: calendar breaks (#75); x_ticks_ends adds the first and last
  expect_equal(x_labels(cpb_line(mon, x = x, y = y)),
               c("2020-01", "2020-07", "2021-01"))
  expect_equal(x_labels(cpb_line(mon, x = x, y = y, x_ticks_ends = TRUE)),
               c("2020-01", "2020-07", "2021-01", "2021-06"))
  expect_equal(x_labels(cpb_col(mon, x = x, y = y, x_ticks_ends = TRUE)),
               c("2020-01", "2020-07", "2021-01", "2021-06"))
  expect_equal(x_labels(cpb_area(transform(mon, g = "a"), x = x,
                                 y = y, fill = g,
                                 x_ticks_ends = TRUE)),
               c("2020-01", "2020-07", "2021-01", "2021-06"))

  sc <- data.frame(x = c(1.3, 2.9, 4.1, 7.8), y = c(0.3, 1.4, 0.9, 2.2))
  expect_equal(first_last(x_labels(cpb_scatter(sc, x = x, y = y,
                                               x_lim_follow_data = TRUE))),
               c("1,3", "7,8"))

  set.seed(1)
  h <- ggplot2::ggplot_build(cpb_hist(data.frame(v = rnorm(300, 50,
                                                           12)), x = v))
  hx <- h$layout$panel_params[[1]]$x
  hy <- h$layout$panel_params[[1]]$y
  expect_equal(range(hx$get_breaks(), na.rm = TRUE), hx$continuous_range)
  expect_equal(range(hy$get_breaks(), na.rm = TRUE), hy$continuous_range)

  m <- data.frame(r = unique(cpb_nl_geo("provincie")$name))
  m$w <- seq(0.52, 1.18, length.out = nrow(m))
  map_p <- cpb_map(m, region = r, value = w, level = "provincie")
  bar <- ggplot2::ggplot_build(map_p)$plot$guides$params[[1]]
  expect_equal(first_last(bar$key$.label), c("0,4", "1,2"))
  expect_equal(range(bar$decor$value), c(0.4, 1.2))
})

test_that("value_limits the data fits in are shown exactly, equal steps", {
  scale <- function(d, ...) cpb_flush_scale_args(d, ...)
  a <- scale(c(12, 41), value_limits = c(5, 95))
  expect_equal(a$limits, c(5, 95))
  expect_equal(a$breaks, c(5, 35, 65, 95))
  expect_equal(scale(c(12, 41), value_limits = c(0, 100))$breaks,
               seq(0, 100, 20))
  expect_equal(scale(c(-3, 8), value_limits = c(-5, 10))$breaks,
               c(-5, 0, 5, 10))
  expect_equal(scale(c(0.2, 0.9), value_limits = c(0, 1))$breaks,
               seq(0, 1, 0.2))

  # data past the limits: widened to round values, with the message
  expect_message(b <- scale(c(12, 41), value_limits = c(0, 37)), "runs past")
  expect_equal(b$limits, c(0, 50))
  # an explicit value_breaks wins
  expect_equal(scale(c(12, 41), value_limits = c(5, 95),
                     value_breaks = c(0, 50, 100))$breaks,
               c(0, 50, 100))

  d <- data.frame(x = c("a", "b"), y = c(12, 41))
  p <- cpb_line(data.frame(x = 1:2, y = c(12, 41)), x = x, y = y,
                value_limits = c(5, 95))
  ax <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y
  expect_equal(ax$continuous_range, c(5, 95))
  expect_equal(ax$breaks, c(5, 35, 65, 95))
})

test_that("cpb_scatter x_labels formats ticks and keeps both ends labelled", {
  set.seed(42)
  d <- data.frame(x = round(rlnorm(200, log(2500), 0.35)), y = rnorm(200))
  x_axis <- function(...) {
    pp <- ggplot2::ggplot_build(cpb_scatter(d, x = x, y = y,
                                            ...))$layout$panel_params[[1]]$x
    list(range = pp$continuous_range, labels = pp$get_labels(),
         breaks = pp$get_breaks())
  }

  a <- x_axis(x_labels = label_euro_nl())
  expect_equal(a$range, c(0, 7000))
  expect_equal(a$labels[length(a$labels)], "€7.000")
  expect_equal(a$breaks[length(a$breaks)], a$range[2])
  # the default uses the Dutch number format
  expect_equal(x_axis()$labels[3], "2.000")
  expect_equal(x_axis(style = "english")$labels[3], "2,000")
})

test_that("a tick label names the value its tick sits at", {
  parse_nl <- function(x) {
    as.numeric(gsub(",", ".",
                    gsub(".", "", x, fixed = TRUE),
                    fixed = TRUE))
  }
  error <- function(breaks,
                    labels) {
    max(abs(parse_nl(labels) - breaks)) / diff(range(breaks))
  }

  # the helper: as coarse as the tolerance allows
  expect_equal(cpb_label_accuracy(c(95, 97.142857, 99.285714, 110)), 0.01)
  expect_equal(cpb_label_accuracy(c(0, 20, 40, 60)), 10)
  expect_equal(cpb_label_accuracy(c(0, 25, 50, 75)), 1)
  expect_equal(cpb_label_accuracy(c(1000, 2000, 3000)), 1000)
  expect_null(cpb_label_accuracy(5))

  # secondary axis with given limits: arbitrary fractions, labels stay within
  # 0.1%
  set.seed(11)
  for (i in 1:25) {
    base <- 10^runif(1, -2, 5)
    s <- runif(1, -3, 3) * base + base * runif(7, 0.5, 1.5)
    lim <- signif(range(s) + c(-1, 1) * diff(range(s)) * 0.1, 3)
    d <- data.frame(x = 2019:2025, y = c(2, 6, 4, 8, 5, 3, 7), s = s)
    p_sec <- cpb_line(d, x = x, y = y, sec_y = s, sec_limits = lim)
    ax <- ggplot2::ggplot_build(p_sec)$layout$panel_params[[1]]$y.sec
    true <- seq(lim[1], lim[2], length.out = length(ax$get_labels()))
    expect_lte(error(true, ax$get_labels()), 0.001)
  }

  # the scatter colour legend: equal steps between the data limits, exact labels
  d <- data.frame(x = 1:4, y = c(.1, .5, .3, .9), w = c(0.52, 0.8, 1.0, 1.18))
  p_scat <- cpb_scatter(d, x = x, y = y, colour = w)
  sc <- ggplot2::ggplot_build(p_scat)$plot$scales$get_scales("colour")
  br <- sc$get_breaks(range(d$w))
  expect_equal(range(br), range(d$w))
  expect_equal(sc$get_labels(br),
               c("0,52", "0,63", "0,74", "0,85", "0,96", "1,07", "1,18"))
  expect_equal(length(unique(round(diff(br), 9))), 1)
})

test_that("cpb_box colours james boxes by palette position per group", {
  d <- data.frame(x = factor(c("a", "b", "c", "d"), levels = letters[1:4]),
                  g = factor(c("g1", "g1", "g2", "g3")),
                  p5 = 0, p25 = 1, p50 = 2, p75 = 3, p95 = 4)
  p <- cpb_box(d, x = x, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
               group = g, box_style = "james", colour_index = c(7, 5, 2))
  cols <- unlist(lapply(ggplot2::ggplot_build(p)$data, function(l) {
    c(l$fill, l$colour)
  }))
  expect_true(all(unname(cpb_cols(c(7, 5, 2))) %in% cols))
})

test_that("cpb_box: a palette gives one colour per group in every box style", {
  fills <- function(p) {
    unique(unlist(lapply(ggplot2::ggplot_build(p)$data, function(l) l$fill)))
  }
  for (st in c("ggcpb", "james", "modern")) {
    d <- data.frame(x = factor(letters[1:5], levels = letters[1:5]),
                    g = factor(c("g1", "g1", "g2", "g3", "g4")),
                    p5 = 0, p25 = 1, p50 = 2, p75 = 3, p95 = 4)
    box <- function(...) {
      cpb_box(d, x = x, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
              group = g, box_style = st, ...)
    }
    # no palette: one colour for all boxes
    expect_length(setdiff(fills(box()), NA), 1)
    # 4 groups: the colours of the palette for four series
    expect_setequal(setdiff(fills(box(palette = "qualitative")), NA),
                    cpb_pal("qualitative")(4))
    # fewer than 4 groups: the order of the palette for few series
    d <- d[1:4, ]
    d$g <- factor(c("g1", "g1", "g2", "g3"))
    expect_setequal(setdiff(fills(box(palette = "qualitative")), NA),
                    cpb_pal("qualitative")(3))
  }
})

test_that("an option sets the legend of every figure at once", {
  df <- data.frame(x = rep(2021:2022, each = 2),
                   y = c(1, 2, 3, 4), g = rep(c("a", "b"), 2))
  withr::local_options(ggcpb.legend = "right")

  p <- cpb_col(df, x = x, y = y, fill = g)
  expect_equal(p$theme$legend.position, "right")

  # an argument in the call wins over the option
  p2 <- cpb_col(df, x = x, y = y, fill = g, legend = "bottom")
  expect_equal(p2$theme$legend.position, "bottom")
})

# the order of a figure

abc <- data.frame(x = rep(c("x1", "x2"), each = 3), v = 1:6,
                  g = factor(rep(c("A", "B", "C"), 2)))
# the series of a layer, from the low end of an aesthetic to the high end
series_by <- function(p, at, layer = 1) {
  d <- ggplot2::layer_data(p, layer)
  d <- d[d$x == min(d$x), ]
  levels(abc$g)[match(d$fill, unname(cpb_cols(6, 2, 8)))][order(d[[at]])]
}
x_order <- function(p) {
  ggplot2::ggplot_build(p)$layout$panel_scales_x[[1]]$get_limits()
}

test_that("a stack starts with the first series, the legend is not reversed", {
  for (o in c("vertical", "horizontal")) {
    for (pos in c("stack", "fill")) {
      d <- transform(abc, v = v / 10)
      p <- cpb_col(d, x = x, y = v, fill = g, position = pos, orientation = o)
      expect_equal(series_by(p, "ymin"), c("A", "B", "C"), info = c(o, pos))
      expect_false(isTRUE(p$guides$guides$fill$params$reverse))
    }
  }
  p <- cpb_area(abc, x = v, y = v, fill = g)
  d <- ggplot2::layer_data(p)
  top <- tapply(d$ymax, d$fill, max)
  expect_equal(names(sort(top)), unname(cpb_cols(6, 2, 8)))
})

test_that("horizontal: the first category and series are at the top", {
  p <- cpb_col(abc, x = x, y = v, fill = g, orientation = "horizontal")
  # the highest position is drawn at the top
  expect_equal(x_order(p), c("x2", "x1"))
  d <- ggplot2::layer_data(p)
  first <- d[d$x > 1.5, ] # the category x1
  expect_equal(first$fill[order(-first$x)], unname(cpb_cols(6, 2, 8)))
  # vertical keeps the order from left to right
  v <- cpb_col(abc, x = x, y = v, fill = g)
  expect_equal(as.character(x_order(v)), c("x1", "x2"))
})

test_that("horizontal: value labels stay with their bar", {
  p <- cpb_col(abc, x = x, y = v, fill = g, orientation = "horizontal",
               value_labels = v)
  bars <- ggplot2::layer_data(p, 1)
  labels <- NULL
  for (i in seq_along(p$layers)) {
    d <- ggplot2::layer_data(p, i)
    if ("label" %in% names(d)) labels <- d
  }
  expect_equal(labels$label[order(labels$x)],
               label_number_nl()(bars$y[order(bars$x)]))
})

share_data <- data.frame(
  groep = factor(rep(c("Nederland", "Zweden"), each = 2),
                 levels = c("Nederland", "Zweden")),
  jaar = rep(2023:2024, 2), n = c(172100, 197000, 114400, 124700),
  aandeel = c(2.1, 2.4, 2.6, 2.2)
)
text_layers <- function(p) {
  out <- list()
  for (i in seq_along(p$layers)) {
    if (inherits(p$layers[[i]]$geom, "GeomText")) {
      out[[length(out) + 1]] <- ggplot2::layer_data(p, i)
    }
  }
  out
}

test_that("cpb_col bar_end_label prints another column at the end of the bars", {
  p <- cpb_col(share_data, x = jaar, y = aandeel, bar_end_label = aandeel,
               bar_end_label_symbol = "%", orientation = "horizontal")
  lab <- text_layers(p)[[1]]
  expect_setequal(lab$label, c("2,1%", "2,4%", "2,6%", "2,2%"))
  expect_true(all(lab$y > c(2.1, 2.4, 2.6, 2.2)[match(lab$label,
    c("2,1%", "2,4%", "2,6%", "2,2%"))]))
  p <- cpb_col(share_data, x = jaar, y = aandeel, bar_end_label = n,
               bar_end_label_symbol = "euro")
  expect_true(all(startsWith(text_layers(p)[[1]]$label, "\u20ac")))
  p <- cpb_col(share_data, x = jaar, y = aandeel, bar_end_label = aandeel)
  expect_equal(sort(text_layers(p)[[1]]$label), c("2,1", "2,2", "2,4", "2,6"))
  expect_error(cpb_col(share_data, x = jaar, y = aandeel, bar_end_label = n,
                       position = "stack"), "position = \"dodge\"")
})

test_that("cpb_col bar_end_label stands clear of the bar in both orientations", {
  d <- data.frame(g = factor(c("a", "b")), j = 1:2, y = c(3, -2))
  info <- function(p) {
    for (i in seq_along(p$layers)) {
      if (inherits(p$layers[[i]]$geom, "GeomText")) {
        return(ggplot2::layer_data(p, i))
      }
    }
  }
  v <- info(cpb_col(d, x = j, y = y, fill = g, bar_end_label = y))
  # vertical: lifted by a share of the text height, above or below the bar
  expect_equal(v$y, c(3, -2))
  expect_true(v$vjust[1] < 0 && v$vjust[2] > 1)
  h <- info(cpb_col(d, x = j, y = y, fill = g, bar_end_label = y,
                    orientation = "horizontal"))
  # horizontal: a gap in value units, beyond the end of the bar
  expect_true(any(h$y > 3) && any(h$y < -2))
})

test_that("the gap of a box label to its line is the same length for any number of categories", {
  gap_cm <- function(n) {
    cats <- paste("groep", seq_len(n))
    d <- data.frame(g = factor(cats, levels = cats), p5 = 1, p25 = 2, p50 = 3,
                    p75 = 4, p95 = 5)
    p <- cpb_box(d, x = g, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
                 p95 = p95, box_style = "modern", orientation = "vertical")
    txt <- Filter(function(l) inherits(l$geom, "GeomText"), p$layers)
    nudge <- txt[[1]]$aes_params$nudge_x
    # the offset beyond the end of the median line, in category units, times
    # the length of one category unit in cm
    (nudge - 0.25 * (0.5 + 0.2)) / (n + 0.2) * 6
  }
  expect_equal(gap_cm(3), 0.06)
  expect_equal(gap_cm(10), 0.06)
})

test_that("a variable in the session does not reach the wrapper theme", {
  d <- data.frame(k = c("a", "b"), y = 1:2)
  margin_l <- function(p) {
    grid::convertWidth(p$theme$axis.text.y.left$margin[4], "cm",
                       valueOnly = TRUE)
  }
  plain <- margin_l(cpb_col(d, x = k, y = y, orientation = "horizontal"))
  # a global with the name of an internal variable changes nothing
  assign("heading_overhang_cm", 3, envir = globalenv())
  on.exit(rm("heading_overhang_cm", envir = globalenv()), add = TRUE)
  expect_equal(margin_l(cpb_col(d, x = k, y = y, orientation = "horizontal")),
               plain)
})

test_that("horizontal charts run top down for an expression too", {
  d <- data.frame(k = factor(c("p", "q", "r")), y = 1:3, lo = 0, hi = 4)
  # the labels from the bottom up
  rows <- function(p) {
    ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y$get_labels()
  }
  expect_equal(rows(cpb_col(d, x = factor(k), y = y,
                            orientation = "horizontal")),
               c("r", "q", "p"))
  expect_equal(rows(cpb_dot(d, x = factor(k), y = y, lower = lo, upper = hi,
                            orientation = "horizontal")),
               c("r", "q", "p"))
})

test_that("horizontal charts write numbers and dates as on a continuous axis", {
  rows <- function(d, ...) {
    p <- cpb_col(d, x = x, y = y, orientation = "horizontal", ...)
    ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y$get_labels()
  }
  expect_equal(rows(data.frame(x = as.Date(c("2020-01-01", "2020-07-01")),
                               y = 1:2)),
               c("2020-07", "2020-01"))
  expect_equal(rows(data.frame(x = c(1e6, 2e6), y = 1:2)),
               c("2000000", "1000000"))
  expect_equal(rows(data.frame(x = c(0.5, 1), y = 1:2)), c("1,0", "0,5"))
  expect_equal(rows(data.frame(x = c(0.5, 1), y = 1:2), style = "english"),
               c("1.0", "0.5"))
  expect_equal(rows(data.frame(x = 2023:2024, y = 1:2)), c("2024", "2023"))
})

test_that("grouped bars are one slot wide with one category per group", {
  d <- data.frame(x = c("a", "b", "c"), g = c("G1", "G2", "G3"), y = 1:3)
  for (o in c("horizontal", "vertical")) {
    b <- ggplot2::layer_data(cpb_col(d, x = x, y = y, group = g,
                                     orientation = o), 1)
    expect_equal(nrow(b), 3)
    expect_equal(b$xmax - b$xmin, rep(0.9, 3))
  }
})

test_that("bar_end_label keeps the crop of value_crop and x_lim", {
  d <- data.frame(x = c("a", "b"), y = c(5, 30), sh = c(0.1, 0.2))
  p <- suppressWarnings(cpb_col(d, x = x, y = y, value_limits = c(0, 10),
                                value_crop = TRUE, bar_end_label = sh))
  expect_equal(p$coordinates$clip, "on")
  # without a crop the clip is off, so the label may stand outside the panel
  p <- cpb_col(d, x = x, y = y, bar_end_label = sh)
  expect_equal(p$coordinates$clip, "off")
})

test_that("cpb_col value_labels prints another column inside the bars", {
  p <- cpb_col(share_data, x = jaar, y = aandeel, value_labels = n,
               value_labels_colour = "white")
  lab <- text_layers(p)[[1]]
  expect_setequal(trimws(lab$label),
               c("172.100", "197.000", "114.400", "124.700"))
  expect_equal(unique(lab$colour), "white")
})

test_that("cpb_col value_labels at the base run along the bar", {
  d <- share_data
  lab <- function(...) {
    text_layers(cpb_col(d, x = jaar, y = aandeel, value_labels = aandeel,
                        ...))[[1]]
  }
  # vertical bars: the text is written upwards, from the base
  v <- lab()
  expect_true(all(v$angle == 90))
  expect_true(all(v$hjust == 0))
  # the gap to the base is a share of the value axis, so a label is its text
  expect_false(any(grepl("^ | $", v$label)))
  expect_true(all(v$y > 0))
  # horizontal bars: the text stays level
  h <- lab(orientation = "horizontal")
  expect_true(all(h$angle == 0))
})

test_that("value labels of stack and fill have the size and font of dodge", {
  d <- data.frame(j = rep(c("a", "b"), 2), g = rep(c("p", "q"), each = 2),
                  y = 1:4)
  dodge <- text_layers(cpb_col(d, x = j, y = y, fill = g,
                               value_labels = y))[[1]]
  for (pos in c("stack", "fill")) {
    lab <- text_layers(cpb_col(d, x = j, y = y, fill = g, position = pos,
                               value_labels = y))[[1]]
    expect_equal(unique(lab$size), unique(dodge$size))
    expect_equal(unique(lab$family), unique(dodge$family))
  }
  expect_equal(unique(dodge$size), 7 / ggplot2::.pt)
})

test_that("value_labels is a column and gives no labels when it is left out", {
  d <- data.frame(j = c("a", "b"), y = 1:2)
  expect_length(text_layers(cpb_col(d, x = j, y = y)), 0)
  expect_length(text_layers(cpb_col(d, x = j, y = y, value_labels = y)), 1)
  expect_error(cpb_col(d, x = j, y = y, value_labels = TRUE), "is a column")
  expect_error(cpb_col(d, x = j, y = y, value_labels = FALSE), "is a column")
})

test_that("cpb_col value_labels prints text as it is", {
  d <- share_data
  d$status <- c("realisatie", "raming", "raming", "raming")
  p <- cpb_col(d, x = jaar, y = aandeel, value_labels = status)
  expect_setequal(trimws(text_layers(p)[[1]]$label),
                    c("realisatie", "raming"))
})

test_that("bar_end_label and value_labels follow the style of the figure", {
  p <- cpb_col(share_data, x = jaar, y = aandeel, bar_end_label = aandeel,
               bar_end_label_symbol = "%", value_labels = n,
               style = "english")
  labs <- lapply(text_layers(p), function(l) l$label)
  expect_true(any(vapply(labs, function(l) "2.1%" %in% l, TRUE)))
  expect_true(any(vapply(labs, function(l) "172,100" %in% trimws(l), TRUE)))
  p <- cpb_col(share_data, x = jaar, y = aandeel, bar_end_label = aandeel,
               bar_end_label_symbol = "%", value_labels = n,
               style = "dutch")
  labs <- lapply(text_layers(p), function(l) l$label)
  expect_true(any(vapply(labs, function(l) "2,1%" %in% l, TRUE)))
  expect_true(any(vapply(labs, function(l) "172.100" %in% trimws(l), TRUE)))
})

test_that("cpb_col group works for vertical bars with repeated categories", {
  p <- cpb_col(share_data, x = jaar, y = aandeel, group = groep)
  bars <- ggplot2::layer_data(p, 1)
  expect_equal(nrow(bars), 4)
  expect_length(unique(bars$x), 4)
  # the first group is at the left: its bars have the lower positions
  expect_equal(bars$y[order(bars$x)], c(2.1, 2.4, 2.6, 2.2))
})

test_that("cpb_col group works for horizontal bars with repeated categories", {
  p <- cpb_col(share_data, x = jaar, y = aandeel, group = groep,
               orientation = "horizontal")
  bars <- ggplot2::layer_data(p, 1)
  expect_equal(nrow(bars), 4)
  expect_length(unique(bars$x), 4)
  # the first group is at the top: its bars have the higher positions
  expect_equal(bars$y[order(-bars$x)], c(2.1, 2.4, 2.6, 2.2))
})

test_that("bar_end_label works in params.csv", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "data"))
  writeLines(c("jaar,aandeel", "2023,2.1", "2024,2.4"),
             file.path(dir, "data", "data.csv"))
  writeLines(c("plot_type,col", "x,jaar", "y,aandeel", "bar_end_label,aandeel",
               "bar_end_label_symbol,%"), file.path(dir, "params.csv"))
  utils::capture.output(p <- figures_from_csv(file.path(dir, "params.csv")))
  expect_setequal(text_layers(p)[[1]]$label, c("2,1%", "2,4%"))
})

test_that("horizontal boxes and dots read from the top down", {
  b <- transform(abc, lo = v - 1, hi = v + 1)
  p <- cpb_box(b, x = x, p5 = lo, p25 = lo, p50 = v, p75 = hi, p95 = hi,
               orientation = "horizontal")
  expect_equal(x_order(p), c("x2", "x1"))
  p <- cpb_dot(abc, x = x, y = v, lower = v, upper = v)
  expect_equal(x_order(p), c("x2", "x1"))
  # a numeric category axis too
  n <- data.frame(yr = c(2021, 2022), v = 1:2)
  p <- cpb_col(n, x = yr, y = v, orientation = "horizontal")
  expect_equal(x_order(p), c("2022", "2021"))
})

test_that("reverse_legend still reverses the legend", {
  p <- cpb_col(abc, x = x, y = v, fill = g, reverse_legend = TRUE)
  expect_true(p$guides$guides$fill$params$reverse)
})

test_that("cpb_line: bands keep the colour of their line with sec_y", {
  d <- data.frame(x = rep(1:3, 3), y = 1:9, s = rep(c(2, 3, 4), 3),
                  g = rep(c("a", "b", "c"), each = 3))
  b <- ggplot2::ggplot_build(
    cpb_line(d, x = x, y = y, colour = g, ymin = y, ymax = y, sec_y = s)
  )
  # four series with the second axis: the order of four or more
  expect_equal(unique(b$data[[1]]$fill), unname(cpb_cols(6, 5, 2)))
  expect_equal(unique(b$data[[2]]$colour), unname(cpb_cols(6, 5, 2)))
})

# The colour of the second axis in a built figure: the colour of the layer
# that holds one series next to the primary ones.
sec_hex <- function(p) {
  b <- ggplot2::ggplot_build(p)
  b$plot$scales$get_scales("colour")$map(
    utils::tail(b$plot$scales$get_scales("colour")$get_limits(), 1)
  )
}
sec_data <- data.frame(x = factor(rep(1:3, 4)), y = 1:12,
                       s = rep(c(2, 3, 4), 4),
                       g = rep(c("a", "b", "c", "d"), each = 3))
n_groups <- function(n) droplevels(sec_data[sec_data$g %in% letters[1:n], ])
hex <- function(i) unname(cpb_cols(i))

test_that("the second axis counts as a series and takes the next colour", {
  d <- n_groups(2)
  # two column series and one line: three series, blue, magenta, taupe
  p <- cpb_col(d, x = x, y = y, fill = g, sec_y = s)
  expect_equal(unique(ggplot2::ggplot_build(p)$data[[1]]$fill), hex(c(6, 2)))
  expect_equal(sec_hex(p), hex(8))
  # three and one: four series, the order of four or more
  d <- n_groups(3)
  for (p in list(cpb_col(d, x = x, y = y, fill = g, sec_y = s),
                 cpb_area(d, x = as.integer(x), y = y, fill = g, sec_y = s))) {
    expect_equal(unique(ggplot2::ggplot_build(p)$data[[1]]$fill),
                 hex(c(6, 5, 2)))
    expect_equal(sec_hex(p), hex(1))
  }
})

test_that("one series and a second axis: blue and magenta", {
  d <- n_groups(1)
  expect_equal(sec_hex(cpb_col(d, x = x, y = y, sec_y = s)), hex(2))
  p <- cpb_dot(d, x = x, y = y, lower = y, upper = y, sec_y = s,
               orientation = "vertical")
  expect_equal(sec_hex(p), hex(2))
  # a primary colour of your own is not used twice
  expect_equal(
    sec_hex(cpb_col(d, x = x, y = y, sec_y = s, fill_colour = hex(2))),
    hex(6)
  )
})

test_that("the second axis avoids the colours of colour_index", {
  d <- n_groups(2)
  p <- cpb_col(d, x = x, y = y, fill = g, sec_y = s, colour_index = c(6, 8))
  expect_equal(sec_hex(p), hex(2))
  p <- cpb_col(d, x = x, y = y, fill = g, sec_y = s, colour_index = c(6, 2))
  expect_equal(sec_hex(p), hex(8))
  p <- cpb_col(d, x = x, y = y, fill = g, sec_y = s, sec_colour = "#000000")
  expect_equal(sec_hex(p), "#000000")
})

test_that("cpb_dot: one series is blue", {
  p <- cpb_dot(n_groups(1), x = x, y = y, lower = y, upper = y)
  expect_equal(unique(ggplot2::ggplot_build(p)$data[[2]]$colour), hex(6))
})

test_that("cpb_line: the second axis is the last series", {
  d <- n_groups(3)
  # its name sorts before the series, it still comes last
  p <- cpb_line(d, x = x, y = y, colour = g, sec_y = s,
                sec_legend_label = "A", sec_type = "col")
  sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("colour")
  expect_equal(sc$get_limits(), c("a", "b", "c", "A"))
  expect_equal(sec_hex(p), hex(1))
  b <- ggplot2::ggplot_build(p)
  # the columns of the second axis are drawn first, under the line
  expect_equal(unique(b$data[[1]]$fill), hex(1))
})

test_that("the second axis takes the next colour of every palette", {
  d <- n_groups(2)
  for (pal in c("sequential", "blues", "kansrijk")) {
    p <- cpb_col(d, x = x, y = y, fill = g, sec_y = s, palette = pal)
    three <- toupper(cpb_pal(pal)(3))
    fills <- unique(ggplot2::ggplot_build(p)$data[[1]]$fill)
    expect_equal(toupper(fills), three[1:2], info = pal)
    expect_equal(toupper(sec_hex(p)), three[3], info = pal)
  }
})

test_that("cpb_col position fill keeps every bar of raw values", {
  d <- data.frame(x = rep(c("x1", "x2"), 3), y = c(3, 4, 2, 5, 5, 1),
                  g = rep(c("A", "B", "C"), each = 2))
  for (o in c("vertical", "horizontal")) {
    p <- cpb_col(d, x = x, y = y, fill = g, position = "fill", orientation = o)
    expect_no_warning(b <- ggplot2::layer_data(p))
    expect_false(anyNA(b$ymax), info = o)
    # each bar is its share of the total of its category, and adds up to 1
    expect_equal(as.numeric(tapply(b$ymax - b$ymin, b$x, sum)), c(1, 1))
    expect_equal(sort(b$ymax - b$ymin),
                 sort(c(3 / 10, 2 / 10, 5 / 10, 4 / 10, 5 / 10, 1 / 10)))
  }
  # a value axis of your own still holds
  p <- cpb_col(d, x = x, y = y, fill = g, position = "fill",
               value_limits = c(0, 1), pct_axis = TRUE)
  expect_false(anyNA(ggplot2::layer_data(p)$ymax))
  y_range <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y.range
  expect_equal(y_range, c(0, 1))
})

test_that("cpb_box: whiskers move with their box when fill is mapped", {
  d <- data.frame(x = rep(c("x1", "x2"), 2), g = rep(c("A", "B"), each = 2),
                  lo = 1:4, mid = 2:5, hi = 3:6)
  for (o in c("vertical", "horizontal")) {
    p <- cpb_box(d, x = x, p5 = lo, p25 = lo, p50 = mid, p75 = hi, p95 = hi,
                 fill = g, orientation = o)
    layer <- function(geom) {
      i <- which(vapply(p$layers, function(l) inherits(l$geom, geom), TRUE))
      d <- ggplot2::layer_data(p, i[[1]])
      as.numeric(sort(d$x))
    }
    boxes <- layer("GeomBoxplot")
    expect_equal(layer("GeomErrorbar"), boxes, info = o)
    expect_length(unique(boxes), 4)
    # within a category the first series comes first: left in a vertical
    # chart, at the top (the higher position) in a horizontal one
    i <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomBoxplot"),
                      TRUE))
    b <- ggplot2::layer_data(p, i)
    pair <- b[round(b$x) == 1, ]
    first <- pair$fill[order(pair$x, decreasing = o == "horizontal")][1]
    expect_equal(first, unname(cpb_cols(6)), info = o)
  }
})

test_that("cpb_box: a position of your own moves boxes and whiskers", {
  d <- data.frame(x = rep(c("x1", "x2"), 2), g = rep(c("A", "B"), each = 2),
                  lo = 1:4, mid = 2:5, hi = 3:6)
  p <- cpb_box(d, x = x, p5 = lo, p25 = lo, p50 = mid, p75 = hi, p95 = hi,
               fill = g, position = ggplot2::position_dodge(width = 0.8))
  xs <- lapply(seq_along(p$layers), function(i) {
    d <- ggplot2::layer_data(p, i)
    if ("x" %in% names(d)) as.numeric(sort(d$x))
  })
  xs <- Filter(Negate(is.null), xs)
  expect_equal(xs[[1]], c(0.8, 1.2, 1.8, 2.2))
  expect_equal(xs[[2]], xs[[1]])
})

test_that("cpb_area position fill keeps every value, first series at base", {
  d <- data.frame(n = rep(1:2, 3), y = c(3, 4, 2, 5, 5, 1),
                  g = rep(c("A", "B", "C"), each = 2))
  expect_no_warning({
    p <- cpb_area(d, x = n, y = y, fill = g, position = "fill",
                  pct_axis = TRUE)
    b <- ggplot2::ggplot_build(p)
  })
  area <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomArea"),
                       TRUE))
  a <- ggplot2::layer_data(p, area)
  at1 <- a[a$x == 1, ]
  expect_equal(at1$ymax[order(at1$ymin)], c(0.3, 0.5, 1))
  expect_equal(at1$fill[order(at1$ymin)], unname(cpb_cols(6, 2, 8)))
  expect_equal(b$layout$panel_params[[1]]$y.range, c(0, 1))
  expect_equal(b$layout$panel_params[[1]]$y$get_labels()[c(1, 6)],
               c("0%", "100%"))
})

test_that("cpb_donut: the first series starts at 12 o'clock, clockwise", {
  d <- data.frame(g = factor(c("A", "B", "C", "D")), y = 4:1)
  p <- cpb_donut(d, fill = g, y = y)
  w <- ggplot2::layer_data(p, 1)
  # coord_polar() starts at the top and turns clockwise with a rising y
  expect_equal(p$coordinates$start, 0)
  expect_equal(p$coordinates$direction, 1)
  expect_equal(w$fill[order(w$ymin)], unname(cpb_cols(6, 5, 2, 1)))
  expect_equal(min(w$ymin), 0)
  # every label sits in the middle of its own wedge
  txt <- NULL
  for (i in seq_along(p$layers)) {
    l <- ggplot2::layer_data(p, i)
    if ("label" %in% names(l)) txt <- l
  }
  expect_equal(txt$y, (w$ymin + w$ymax) / 2)
})

line_data <- data.frame(x = rep(c("x1", "x2"), 3), y = c(3, 4, 2, 5, 5, 1),
                        g = rep(c("A", "B", "C"), each = 2),
                        total = rep(c(10, 12), 3))
line_layer <- function(p) {
  i <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomLine"), TRUE))
  ggplot2::layer_data(p, i)
}

test_that("cpb_col extra_y: the line counts as a series on the same axis", {
  p <- cpb_col(line_data, x = x, y = y, fill = g, extra_y = total,
               position = "stack")
  hex <- unname(cpb_cols(6, 5, 2, 1))
  bars <- ggplot2::layer_data(p, 1)
  expect_setequal(bars$fill, hex[1:3])
  line <- line_layer(p)
  expect_equal(unique(line$colour), hex[4])
  expect_equal(line$y, c(10, 12))
  # one value axis, wide enough for the line, and plain legend names
  b <- ggplot2::ggplot_build(p)
  expect_gte(max(b$layout$panel_params[[1]]$y.range), 12)
  expect_s3_class(b$layout$panel_scales_y[[1]]$secondary.axis, "waiver")
  expect_equal(ggplot2::get_guide_data(p, "fill")$.label, c("A", "B", "C"))
  expect_equal(ggplot2::get_guide_data(p, "colour")$.label, "total")
})

test_that("cpb_col extra_y: one column series, own name and colour", {
  d <- line_data[line_data$g == "A", ]
  p <- cpb_col(d, x = x, y = y, extra_y = total, extra_y_legend_label = "som")
  expect_equal(unique(ggplot2::layer_data(p, 1)$fill), unname(cpb_cols(6)))
  expect_equal(unique(line_layer(p)$colour), unname(cpb_cols(2)))
  expect_equal(ggplot2::get_guide_data(p, "colour")$.label, "som")
  p <- cpb_col(d, x = x, y = y, extra_y = total, extra_y_colour = "#000000",
               orientation = "horizontal")
  expect_equal(unique(line_layer(p)$colour), "#000000")
})

test_that("cpb_col extra_y_symbol: line, dot and dot-line", {
  d <- line_data[line_data$g == "A", ]
  geoms <- function(p) {
    vapply(p$layers, function(l) class(l$geom)[1], "")
  }
  p <- cpb_col(d, x = x, y = y, extra_y = total)
  expect_equal(sum(geoms(p) == "GeomLine"), 1)
  expect_equal(sum(geoms(p) == "GeomPoint"), 0)
  p <- cpb_col(d, x = x, y = y, extra_y = total, extra_y_symbol = "dot")
  expect_equal(sum(geoms(p) == "GeomLine"), 0)
  expect_equal(sum(geoms(p) == "GeomPoint"), 1)
  p <- cpb_col(d, x = x, y = y, extra_y = total, extra_y_symbol = "dot-line")
  expect_equal(sum(geoms(p) == "GeomLine"), 1)
  expect_equal(sum(geoms(p) == "GeomPoint"), 1)
  expect_error(cpb_col(d, x = x, y = y, extra_y = total,
                       extra_y_symbol = "square"), "should be one of")
})

test_that("cpb_col extra_y: clear errors", {
  f <- function(...) {
    cpb_col(line_data, x = x, y = y, fill = g, extra_y = total, ...)
  }
  expect_error(f(sec_y = total), "cannot be combined")
  expect_error(f(position = "fill"), "shares")
  expect_error(f(group = g), "cannot be combined")
  d <- transform(line_data, total = seq_along(total))
  expect_error(cpb_col(d, x = x, y = y, fill = g, extra_y = total),
               "one value per `x`")
})

test_that("extra_y works in params.csv", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "data"))
  writeLines(c("jaar,groep,waarde,totaal", "2020,A,2,5", "2020,B,3,5",
               "2021,A,4,9", "2021,B,5,9"),
             file.path(dir, "data", "data.csv"))
  writeLines(c("plot_type,col", "x,jaar", "y,waarde", "fill,groep",
               "extra_y,totaal", "position,stack"),
             file.path(dir, "params.csv"))
  utils::capture.output(p <- figures_from_csv(file.path(dir, "params.csv")))
  expect_equal(line_layer(p)$y, c(5, 9))
  expect_equal(unique(line_layer(p)$colour), unname(cpb_cols(8)))
})

test_that("boxes let the same category stand in several groups", {
  df <- data.frame(
    cat = rep(c("man", "vrouw"), 2),
    grp = rep(c("Bevolkingsaantal", "Bevolkingsdichtheid"), each = 2),
    p5 = c(0, 0, 1, 2), p25 = c(0.5, 1, 2, 3), p50 = c(1, 2, 3, 4),
    p75 = c(1.5, 3, 4, 5), p95 = c(2, 4, 5, 6)
  )
  p <- cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
               p95 = p95, group = grp, orientation = "horizontal", title = "t")
  sc <- p$scales$get_scales("x")
  # one slot per group and category, the labels repeat
  expect_equal(sc$labels, c("man", "vrouw", "man", "vrouw"))
  expect_equal(length(unique(sc$breaks)), 4)
  box <- ggplot2::ggplot_build(p)$data[[which(vapply(p$layers, function(l) {
    inherits(l$geom, "GeomBoxplot")
  }, logical(1)))]]
  # four boxes, each on its own slot and with its own value
  expect_equal(nrow(box), 4)
  expect_equal(length(unique(box$x)), 4)
  expect_equal(box$middle[order(-box$x)], c(1, 2, 3, 4))

  e <- cpb_boxplot_extended(df, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95, group = grp, title = "t")
  esc <- e$scales$get_scales("x")
  expect_equal(esc$labels, c("man", "vrouw", "man", "vrouw"))
  expect_equal(length(unique(esc$breaks)), 4)
})

test_that("boxes refuse a repeated category within one group", {
  df <- data.frame(
    cat = c("man", "man", "vrouw"), grp = "Bevolkingsaantal",
    p5 = 0, p25 = 0.5, p50 = 1, p75 = 1.5, p95 = 2
  )
  expect_error(
    cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            group = grp, title = "t"),
    "`man` occurs more than once in group `Bevolkingsaantal`"
  )
  expect_error(
    cpb_boxplot_extended(df, x = cat, p5 = p5, p25 = p25, p50 = p50,
                         p75 = p75, p95 = p95, group = grp, title = "t"),
    "occurs more than once"
  )
  # different fill levels in the same slot are fine, a repeated level is not
  df$fl <- c("a", "b", "a")
  expect_no_error(
    cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            group = grp, fill = fl, title = "t")
  )
  df$fl <- c("a", "a", "a")
  expect_error(
    cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            group = grp, fill = fl, title = "t"),
    "for fill level `a`"
  )
})

test_that("boxes and dots with group and facet repeat a category per panel", {
  df <- data.frame(
    cat = rep(c("man", "vrouw"), 4),
    grp = rep(rep(c("Aantal", "Dichtheid"), each = 2), 2),
    pnl = rep(c("2024", "2025"), each = 4),
    p5 = 0, p25 = 0.5, p50 = 1, p75 = 1.5, p95 = 2, lo = 0, hi = 2
  )
  for (o in c("horizontal", "vertical")) {
    expect_no_error(ggplot2::ggplot_build(
      cpb_box(df, x = cat, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
              p95 = p95, group = grp, facet = pnl, orientation = o)
    ))
    expect_no_error(ggplot2::ggplot_build(
      cpb_dot(df, x = cat, y = p50, lower = lo, upper = hi, group = grp,
              facet = pnl, orientation = o)
    ))
  }
  expect_error(
    cpb_box(rbind(df, df[1, ]), x = cat, p5 = p5, p25 = p25, p50 = p50,
            p75 = p75, p95 = p95, group = grp, facet = pnl),
    "in group `Aantal` in panel `2024`"
  )
})

test_that("cpb_dot lets the same category stand in several groups", {
  df <- data.frame(
    cat = rep(c("man", "vrouw"), 2),
    grp = rep(c("Bevolkingsaantal", "Bevolkingsdichtheid"), each = 2),
    est = 1:4, lo = 0:3, hi = 2:5
  )
  p <- cpb_dot(df, x = cat, y = est, lower = lo, upper = hi, group = grp,
               title = "t")
  sc <- p$scales$get_scales("x")
  expect_equal(sc$labels, c("man", "vrouw", "man", "vrouw"))
  expect_equal(length(unique(sc$breaks)), 4)
  df$grp <- "Bevolkingsaantal"
  df$cat <- c("man", "man", "vrouw", "vrouw")
  expect_error(
    cpb_dot(df, x = cat, y = est, lower = lo, upper = hi, group = grp,
            title = "t"),
    "occurs more than once"
  )
})

test_that("a group name wider than the category labels gets room on the left", {
  left <- function(p) {
    grid::convertWidth(p$theme$axis.text.y.left$margin[4], "cm",
                       valueOnly = TRUE)
  }
  wide <- data.frame(cat = c("a", "b"), grp = "Bevolkingsdichtheid", y = 1:2)
  narrow <- data.frame(cat = c("Amsterdam", "Rotterdam"), grp = "Stad", y = 1:2)
  for (f in list(
    function(d) cpb_col(d, x = cat, y = y, group = grp,
                        orientation = "horizontal", title = "t"),
    function(d) cpb_box(d, x = cat, p5 = y, p25 = y, p50 = y, p75 = y,
                        p95 = y, group = grp, orientation = "horizontal",
                        title = "t"),
    function(d) cpb_dot(d, x = cat, y = y, lower = y, upper = y, group = grp,
                        title = "t")
  )) {
    # the widest name starts where the title starts, so its overhang is
    # the room that the labels get
    expect_gt(left(f(wide)), 0.5)
    expect_equal(left(f(narrow)), 0)
  }
  # save_cpb() rescales the gap and keeps that room
  p <- cpb_col(wide, x = cat, y = y, group = grp, orientation = "horizontal",
               title = "t")
  expect_equal(left(cpb_scale_y_lab_gap(p, 7.5)), left(p))
})

test_that("the group names have the size of the category labels", {
  d <- data.frame(cat = c("a", "b", "c", "d"), grp = c("G1", "G1", "G2", "G2"),
                  y = 1:4)
  # the font size of the bold group names, from their grob or text layer
  name_pt <- function(p) {
    sizes <- unlist(lapply(p$layers, function(l) {
      grob <- l$geom_params$grob
      if (!is.null(grob) && identical(unname(grob$gp$font), 2L)) {
        grob$gp$fontsize
      } else if (inherits(l$geom, "GeomText") &&
                   identical(l$aes_params$fontface, "bold")) {
        l$aes_params$size * ggplot2::.pt
      }
    }))
    unique(sizes)
  }
  box <- function(...) {
    cpb_box(d, x = cat, p5 = y, p25 = y, p50 = y, p75 = y, p95 = y,
            group = grp, ...)
  }
  for (sz in c(5, 10)) {
    expect_equal(name_pt(cpb_col(d, x = cat, y = y, group = grp,
                                 axis_text_size = sz)), sz)
    expect_equal(name_pt(cpb_col(d, x = cat, y = y, group = grp,
                                 orientation = "horizontal",
                                 axis_text_size = sz)), sz)
    expect_equal(name_pt(box(axis_text_size = sz)), sz)
    expect_equal(name_pt(box(orientation = "horizontal",
                             axis_text_size = sz)), sz)
    expect_equal(name_pt(cpb_dot(d, x = cat, y = y, lower = y, upper = y,
                                 group = grp, axis_text_size = sz)), sz)
  }
  # the room on the left is measured at that size, so a larger size
  # needs more room for the same names
  left <- function(sz) {
    p <- cpb_col(data.frame(cat = c("a", "b"), grp = "Bevolkingsdichtheid",
                            y = 1:2),
                 x = cat, y = y, group = grp, orientation = "horizontal",
                 axis_text_size = sz)
    grid::convertWidth(p$theme$axis.text.y.left$margin[4], "cm",
                       valueOnly = TRUE)
  }
  expect_gt(left(10), left(7))
  expect_gt(left(7), left(5))
})

test_that("cpb_boxplot_extended keeps one colour for the groups by default", {
  df <- data.frame(
    cat = c("a", "b", "c", "d"), grp = c("g1", "g1", "g2", "g2"),
    p5 = 0, p25 = 0.5, p50 = 1, p75 = 1.5, p95 = 2
  )
  fills <- function(p) {
    unique(unlist(lapply(ggplot2::ggplot_build(p)$data, function(d) {
      c(d$fill, d$colour)
    })))
  }
  one <- cpb_boxplot_extended(df, x = cat, group = grp, p5 = p5, p25 = p25,
                              p50 = p50, p75 = p75, p95 = p95, title = "t")
  two <- cpb_boxplot_extended(df, x = cat, group = grp, p5 = p5, p25 = p25,
                              p50 = p50, p75 = p75, p95 = p95, title = "t",
                              palette = "kansrijk")
  # a palette of your own colours the groups, the default does not
  expect_lt(length(fills(one)), length(fills(two)))
})

test_that("the group names of a horizontal chart follow the label gap of the page", {
  d <- data.frame(g = rep(c("Nederland", "Zweden"), each = 2),
                  j = rep(c("2023", "2024"), 2), y = 1:4)
  p <- cpb_col(d, x = j, y = y, group = g, orientation = "horizontal")
  gap <- function(x) {
    grob <- heading_grobs(x)[[1]]
    -grid::convertX(grob$x, "cm", valueOnly = TRUE)
  }
  expect_equal(gap(p), 0.015 * 7.5)
  expect_equal(gap(cpb_scale_y_lab_gap(p, 15.5)), 0.015 * 15.5)
})

test_that("a horizontal grouped chart with text layers draws and saves", {
  d <- data.frame(g = rep(c("Nederland", "Zweden"), each = 2),
                  j = rep(c("2023", "2024"), 2), y = c(2.1, 2.4, 2.6, 2.2),
                  n = c(172100, 197000, 114400, 124700))
  p <- cpb_col(d, x = j, y = y, group = g, orientation = "horizontal",
               bar_end_label = y, value_labels = n)
  q <- cpb_scale_y_lab_gap(p, 7.5)
  # the layers keep their kind and their order
  kind <- function(x) vapply(x$layers, function(l) class(l$geom)[1], "")
  expect_equal(kind(q), kind(p))
  expect_no_error(ggplot2::ggplotGrob(q))
  f <- withr::local_tempfile(fileext = ".png")
  expect_no_error(suppressMessages(save_cpb(f, p)))
  expect_true(file.exists(f))
})

test_that("a fill mapping keeps its fill in the ggcpb box style", {
  d <- data.frame(g = c("a", "b"), c = c("x", "y"), p5 = 1, p25 = 2, p50 = 3,
                  p75 = 4, p95 = 5)
  p <- cpb_box(d, x = g, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
               fill = c, fill_colour = c("red", "green"))
  fills <- unique(unlist(lapply(ggplot2::ggplot_build(p)$data,
                                function(x) x$fill)))
  expect_false(any(c("red", "green") %in% fills))
  expect_true(any(vapply(p$layers, function(l) {
    "fill" %in% names(l$mapping) || "fill" %in% names(p$mapping)
  }, logical(1))))
})
