# The pink box style and the value axis at both sides

pink_data <- function() {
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
has_second_axis <- function(p) {
  inherits(p$scales$get_scales("y")$secondary.axis, "AxisSecondary")
}
pink_box <- function(...) {
  cpb_box(pink_data(), x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
          p95 = p95, orientation = "horizontal", box_style = "kik", ...)
}
text_colours <- function(p) {
  b <- ggplot2::ggplot_build(p)
  unlist(lapply(seq_along(p$layers), function(i) {
    if (inherits(p$layers[[i]]$geom, "GeomText")) unique(b$data[[i]]$colour)
  }))
}

test_that("the pink box style draws the box in the pink of the palette", {
  p <- pink_box()
  b <- ggplot2::ggplot_build(p)
  boxes <- which(vapply(p$layers, function(l) {
    inherits(l$geom, "GeomBoxplot")
  }, logical(1)))
  expect_equal(unique(b$data[[boxes]]$fill), unname(cpb_cols(1)))
})

test_that("the median line and its value are rose, the quartile values pink", {
  p <- pink_box()
  b <- ggplot2::ggplot_build(p)
  bars <- which(vapply(p$layers, function(l) {
    inherits(l$geom, "GeomErrorbar")
  }, logical(1)))
  median_bar <- b$data[[bars[length(bars)]]]
  expect_equal(unique(median_bar$colour), unname(cpb_cols(2)))
  expect_equal(unique(median_bar$linewidth), 1.3)
  expect_equal(sort(unique(text_colours(p))),
               sort(c(unname(cpb_cols(2)), unname(cpb_cols(1)))))
})

test_that("the pink box style has the shape of the modern one", {
  modern <- cpb_box(pink_data(), x = groep, p5 = p5, p25 = p25, p50 = p50,
                    p75 = p75, p95 = p95, orientation = "horizontal",
                    box_style = "modern")
  pink <- pink_box()
  expect_equal(length(pink$layers), length(modern$layers))
  w <- function(p) {
    b <- ggplot2::ggplot_build(p)
    i <- which(vapply(p$layers, function(l) {
      inherits(l$geom, "GeomBoxplot")
    }, logical(1)))
    unique(round(b$data[[i]]$xmax - b$data[[i]]$xmin, 6))
  }
  expect_equal(w(pink), w(modern))
})

test_that("the extended box plot gives the pink style its own look", {
  p <- cpb_boxplot_extended(pink_data(), x = groep, p5 = p5, p25 = p25,
                            p50 = p50, p75 = p75, p95 = p95,
                            box_style = "kik")
  th <- p$theme
  expect_equal(th$panel.background$fill, cpb_white)
  expect_equal(th$plot.background$fill, cpb_bg)
  expect_equal(th$panel.grid.major.x$colour, cpb_grid)
  expect_equal(th$panel.grid.major.y$colour, cpb_grid_dotted)
  expect_equal(th$panel.grid.major.y$linetype, "dotted")
  expect_s3_class(th$axis.ticks.x, "element_blank")
  expect_true(has_second_axis(p))
  # both value axes have a line in the colour of the gridlines
  expect_equal(th$axis.line.x.top$colour, cpb_grid)
  expect_equal(th$axis.line.x.bottom$colour, cpb_grid)
  expect_equal(th$axis.line.x.top$linewidth, 0.3)
  # the zero line is grey and thin
  line <- p$layers[[1]]
  expect_equal(line$aes_params$colour, cpb_zero)
  expect_equal(line$aes_params$linewidth, 0.6)
})

test_that("the extended box plot keeps what the caller sets in the pink style", {
  p <- cpb_boxplot_extended(pink_data(), x = groep, p5 = p5, p25 = p25,
                            p50 = p50, p75 = p75, p95 = p95,
                            box_style = "kik", panel_fill = "#ffeeee",
                            value_axis = "top")
  expect_equal(p$theme$panel.background$fill, "#ffeeee")
  expect_false(has_second_axis(p))
  # one value axis has one line
  expect_equal(p$theme$axis.line.x.top$colour, cpb_grid)
  expect_s3_class(p$theme$axis.line.x.bottom, "element_blank")
})

test_that("a group of one category has a dotted line, as every category has", {
  d <- data.frame(
    cat = factor(c("Alle huishoudens", "1-20%", "21-40%"),
                 levels = c("Alle huishoudens", "1-20%", "21-40%")),
    grp = factor(c("Alle huishoudens", "Inkomensgroepen", "Inkomensgroepen"),
                 levels = c("Alle huishoudens", "Inkomensgroepen")),
    p5 = -1, p25 = 0, p50 = 0.5, p75 = 1, p95 = 2
  )
  p <- cpb_boxplot_extended(d, x = cat, group = grp, p5 = p5, p25 = p25,
                            p50 = p50, p75 = p75, p95 = p95,
                            box_style = "kik")
  sc <- p$scales$get_scales("x")
  # a break at the row of every box, and none at the heading without a box
  expect_length(sc$get_breaks(), 3)
  # the bold name stands for the row of the group of one, so its break has
  # no label of its own
  expect_equal(sum(sc$get_labels() == ""), 1)
})

test_that("the other extended look is as before", {
  p <- cpb_boxplot_extended(pink_data(), x = groep, p5 = p5, p25 = p25,
                            p50 = p50, p75 = p75, p95 = p95)
  th <- p$theme
  expect_equal(th$panel.background$fill, "#eef8ff")
  expect_equal(th$plot.background$fill, cpb_white)
})

test_that("the pink style can be saved", {
  p <- cpb_boxplot_extended(pink_data(), x = groep, p5 = p5, p25 = p25,
                            p50 = p50, p75 = p75, p95 = p95,
                            box_style = "kik", title = "Totaal basispad")
  path <- withr::local_tempfile(fileext = ".png")
  suppressMessages(save_cpb(path, p, height = 8))
  expect_true(file.exists(path))
})

test_that("the signatures show NULL and the functions resolve it to tokens", {
  f <- formals(cpb_boxplot_extended)
  for (nm in c("panel_fill", "grid_colour", "grid_linewidth",
               "zero_indicator_linewidth")) {
    expect_null(f[[nm]])
  }
  expect_null(formals(cpb_hist)$outline)
  p <- cpb_boxplot_extended(pink_data(), x = groep, p5 = p5, p25 = p25,
                            p50 = p50, p75 = p75, p95 = p95)
  expect_equal(p$theme$panel.background$fill, cpb_bg)
  expect_equal(p$theme$panel.grid.major.x$colour, cpb_white)
  expect_equal(p$theme$panel.grid.major.x$linewidth, 0.8)
})
