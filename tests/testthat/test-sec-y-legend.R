# test-sec-y-legend.R ----
#
# A bare show.legend = TRUE on a layer draws that layer's own key
# glyph into *every* active guide in the plot, not just the aesthetic
# it actually maps -- so cpb_col()/cpb_area()/cpb_box()'s primary fill
# layer, forced on to guarantee a key for a drop = FALSE empty level,
# used to also draw its filled rect glyph in behind sec_y's own
# colour guide, and cpb_dot()'s primary point/errorbar layer (which
# maps neither fill nor colour at all when sec_y replaces colour) used
# to draw its own point/errorbar glyph in there too. Fixed by naming
# show.legend per aesthetic (colour = FALSE) instead of a bare TRUE.

test_that("cpb_col()'s primary fill does not bleed into sec_y's colour guide", {
  d <- data.frame(x = 1:3, g = c("a", "b", "a"), y = 1:3, z = c(5, 6, 7))
  p <- cpb_col(d, x = x, y = y, fill = g, sec_y = z, sec_type = "line")
  expect_equal(p$layers[[1]]$show.legend, c(fill = TRUE, colour = FALSE))
})

test_that("cpb_area()'s fill does not bleed into sec_y's colour guide", {
  d <- data.frame(x = 1:3, g = c("a", "b", "a"), y = 1:3, z = c(5, 6, 7))
  p <- cpb_area(d, x = x, y = y, fill = g, sec_y = z, sec_type = "line")
  expect_equal(p$layers[[1]]$show.legend, c(fill = TRUE, colour = FALSE))
})

test_that("cpb_box()'s primary fill does not bleed into sec_y's colour guide", {
  d <- data.frame(
    x = c("A", "B"), p5 = 1:2, p25 = 2:3, p50 = 3:4, p75 = 4:5, p95 = 5:6,
    fill = c("a", "b"), z = c(5, 6)
  )
  p <- cpb_box(d, x = x, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
               fill = fill, box_style = "ggcpb", sec_y = z, sec_type = "line")
  is_box <- vapply(p$layers, function(l) inherits(l$geom, "GeomBoxplot"), TRUE)
  box_layer <- p$layers[[which(is_box)]]
  expect_equal(box_layer$show.legend, c(fill = TRUE, colour = FALSE))
})

test_that("cpb_dot()'s primary points key on fill only, not sec_y's colour", {
  d <- data.frame(x = c("a", "b"), y = c(1, 2), lo = c(0, 1), hi = c(2, 3),
                  z = c(5, 6))
  p <- cpb_dot(d, x = x, y = y, lower = lo, upper = hi,
               orientation = "vertical",
               sec_y = z, sec_type = "line")
  is_pt <- vapply(p$layers, function(l) inherits(l$geom, "GeomPoint"), TRUE)
  point_layer <- p$layers[[which(is_pt)]]
  expect_equal(point_layer$show.legend, c(fill = TRUE, colour = FALSE))
})

test_that("cpb_dot()'s primary points still get a key when colour is mapped", {
  d <- data.frame(x = c("a", "b"), y = c(1, 2), lo = c(0, 1), hi = c(2, 3),
                  g = c("p", "q"))
  p <- cpb_dot(d, x = x, y = y, lower = lo, upper = hi, colour = g)
  is_pt <- vapply(p$layers, function(l) inherits(l$geom, "GeomPoint"), TRUE)
  point_layer <- p$layers[[which(is_pt)]]
  expect_true(isTRUE(point_layer$show.legend))
})

test_that("with sec_y, every wrapper names both axes in the legend", {
  keys <- function(p, aes) {
    b <- ggplot2::ggplot_build(p)
    b$plot$guides$get_params(aes)$key$.label
  }
  d  <- data.frame(x = 1:3, y = c(1, 2, 3), z = c(5, 6, 7))
  dd <- data.frame(x = c("a", "b"), y = c(1, 2), lo = c(0, 1), hi = c(2, 3),
                   z = c(5, 6))
  db <- data.frame(x = c("A", "B"), p5 = 1:2, p25 = 2:3, p50 = 3:4,
                   p75 = 4:5, p95 = 5:6, z = c(5, 6))

  # fill-primary wrappers: square (fill guide) + line (colour guide)
  for (p in list(
    cpb_col(d, x = x, y = y, sec_y = z, sec_legend_label = "sec"),
    cpb_area(d, x = x, y = y, fill = factor("v"), sec_y = z,
             sec_legend_label = "sec"),
    cpb_box(db, x = x, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            sec_y = z, sec_legend_label = "sec")
  )) {
    expect_match(keys(p, "fill"), "\\(linkeras\\)$", all = TRUE)
    expect_equal(keys(p, "colour"), "sec (rechteras)")
  }

  # cpb_dot: primary keyed on fill (square), sec on colour (line)
  pd <- cpb_dot(dd, x = x, y = y, lower = lo, upper = hi,
                orientation = "vertical",
                sec_y = z, sec_legend_label = "sec")
  expect_match(keys(pd, "fill"), "\\(linkeras\\)$")
  expect_equal(keys(pd, "colour"), "sec (rechteras)")

  # cpb_line: both series share the colour scale
  pl <- cpb_line(d, x = x, y = y, sec_y = z, sec_legend_label = "sec",
                 ylab = "prim")
  expect_setequal(keys(pl, "colour"), c("prim (linkeras)", "sec (rechteras)"))
})

# cpb_add_sec_ylab_grob() (see save.R) places the right-hand unit
# caption on the plot's own subtitle row, so save_cpb() needs that row
# reserved -- previously only guaranteed when a title or an explicit
# ylab/subtitle was also given; without either, the row collapsed to
# nothing and the caption ended up squeezed into the axis tick row
# below it, overlapping the axis's own top value.
test_that("a sec_ylab reserves the subtitle row without title and ylab", {
  d <- data.frame(x = 1:3, y = 1:3, z = c(5, 6, 7))

  p <- cpb_line(d, x = x, y = y, sec_y = z, sec_ylab = "%")
  expect_equal(p$labels$subtitle, " ")

  p <- cpb_col(d, x = x, y = y, sec_y = z, sec_ylab = "%")
  expect_equal(p$labels$subtitle, " ")

  p <- cpb_area(d, x = x, y = y, fill = factor("a"), sec_y = z, sec_ylab = "%")
  expect_equal(p$labels$subtitle, " ")

  dd <- data.frame(x = c("A", "B"), p5 = 1:2, p25 = 2:3, p50 = 3:4,
                   p75 = 4:5, p95 = 5:6, z = c(5, 6))
  p <- cpb_box(dd, x = x, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
               sec_y = z, sec_ylab = "%")
  expect_equal(p$labels$subtitle, " ")

  dd2 <- data.frame(x = c("a", "b"), y = c(1, 2), lo = c(0, 1), hi = c(2, 3),
                    z = c(5, 6))
  p <- cpb_dot(dd2, x = x, y = y, lower = lo, upper = hi,
               orientation = "vertical",
               sec_y = z, sec_ylab = "%")
  expect_equal(p$labels$subtitle, " ")
})

test_that("no sec_ylab leaves the subtitle row alone without title and ylab", {
  d <- data.frame(x = 1:3, y = 1:3)
  p <- cpb_line(d, x = x, y = y)
  expect_null(p$labels$subtitle)
})

test_that("style = english toggles English labels for sec axis and forecast", {
  d <- data.frame(x = 2020:2025, y = 1:6, z = c(10, 20, 30, 40, 50, 60))
  p_nl <- cpb_line(d, x = x, y = y, sec_y = z, forecast_from = 2023,
                   style = "dutch")
  p_en <- cpb_line(d, x = x, y = y, sec_y = z, forecast_from = 2023,
                   style = "english")

  # forecast label text check
  is_text <- function(p) {
    vapply(p$layers,
           function(l) inherits(l$geom, "GeomText"), TRUE)
  }
  forecast_layer_nl <- p_nl$layers[[which(is_text(p_nl))]]
  forecast_layer_en <- p_en$layers[[which(is_text(p_en))]]
  expect_equal(forecast_layer_nl$aes_params$label, "raming")
  expect_equal(forecast_layer_en$aes_params$label, "forecast")
})

test_that("style = 'english' reaches the cpb_scatter forecast label", {
  d <- data.frame(x = 2020:2025, y = 1:6)
  labels_of <- function(p) {
    txt <- Filter(function(l) inherits(l$geom, "GeomText"), p$layers)
    vapply(txt, function(l) l$aes_params$label, "")
  }
  expect_true("raming" %in% labels_of(cpb_scatter(d, x = x, y = y,
                                                  forecast_from = 2023)))
  expect_true("forecast" %in% labels_of(cpb_scatter(d, x = x, y = y,
                                                    forecast_from = 2023,
                                                    style = "english")))
})

test_that("style = 'english' reaches the cpb_box value labels", {
  d <- data.frame(x = c("a", "b"), p5 = 1, p25 = 1.25, p50 = 1.5,
                  p75 = 1.75, p95 = 2)
  box_labels <- function(style) {
    p <- cpb_box(d, x = x, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
                 box_style = "james", style = style)
    b <- ggplot2::ggplot_build(p)
    unlist(lapply(b$data,
                  function(l) if ("label" %in% names(l)) as.character(l$label)))
  }
  expect_true("1,5" %in% box_labels("dutch"))
  expect_true("1.5" %in% box_labels("english"))
  expect_false("1,5" %in% box_labels("english"))
})
