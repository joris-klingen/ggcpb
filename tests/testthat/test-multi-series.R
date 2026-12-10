# Several series on the second axis

multi_data <- function() {
  data.frame(
    x = 2010:2019,
    y = c(-4, 2, 6, -8, 3, 5, -2, 7, 1, -5),
    a = c(1, 2, 3, -1, 2, 3, -2, 4, 1, 0),
    b = c(5, 4, 6, 3, 7, 6, 5, 8, 6, 5)
  )
}
layer_geoms <- function(p) {
  vapply(p$layers, function(l) class(l$geom)[1], character(1))
}

test_that("sec_y takes several columns: one line each, one legend entry each", {
  d <- multi_data()
  p <- cpb_col(d, x = x, y = y, sec_y = c(a, b))
  expect_equal(sum(layer_geoms(p) == "GeomLine"), 2)
  sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("colour")
  expect_equal(sc$get_limits(), c("a", "b"))
  colours <- unname(sc$palette(2))
  expect_equal(length(unique(colours)), 2)
})

test_that("sec_type, sec_colour and sec_legend_label take one value per series", {
  d <- multi_data()
  p <- cpb_col(d, x = x, y = y, sec_y = c(a, b),
               sec_type = c("point", "line"), sec_colour = c("#112233", "#445566"),
               sec_legend_label = c("first", "second"))
  expect_equal(sum(layer_geoms(p) == "GeomPoint"), 1)
  expect_equal(sum(layer_geoms(p) == "GeomLine"), 1)
  sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("colour")
  expect_equal(sc$get_limits(), c("first", "second"))
  expect_equal(unname(sc$palette(2)), c("#112233", "#445566"))
})

test_that("a single value of sec_type holds for every series", {
  p <- cpb_col(multi_data(), x = x, y = y, sec_y = c(a, b), sec_type = "point")
  expect_equal(sum(layer_geoms(p) == "GeomPoint"), 2)
})

test_that("the settings of the series must match their number", {
  expect_error(
    cpb_col(multi_data(), x = x, y = y, sec_y = c(a, b),
            sec_colour = c("red", "blue", "green")),
    "one value per series"
  )
  expect_error(
    cpb_col(multi_data(), x = x, y = y, sec_y = c(a, b), sec_type = "square"),
    "should be one of"
  )
})

test_that("columns of the second axis are drawn under its lines", {
  p <- cpb_line(multi_data(), x = x, y = y, sec_y = c(a, b),
                sec_type = c("col", "line"))
  geoms <- layer_geoms(p)
  expect_equal(geoms[[1]], "GeomCol")
  expect_equal(sum(geoms == "GeomLine"), 2)
  sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("colour")
  expect_equal(sc$get_limits(), c("y", "a", "b"))
})

test_that("cpb_line, cpb_dot and cpb_area take several sec_y columns", {
  d <- multi_data()
  expect_no_error(ggplot2::ggplot_build(
    cpb_line(d, x = x, y = y, sec_y = c(a, b))))
  expect_no_error(ggplot2::ggplot_build(
    cpb_dot(d, x = x, y = y, lower = y - 1, upper = y + 1,
            sec_y = c(a, b), orientation = "vertical")))
  d$f <- rep(c("p", "q"), each = 5)
  expect_no_error(ggplot2::ggplot_build(
    cpb_area(d, x = x, y = a, fill = f, sec_y = c(y, b))))
})

test_that("extra_y takes several columns: a line each", {
  d <- multi_data()
  p <- cpb_col(d, x = x, y = y, extra_y = c(a, b))
  expect_equal(sum(layer_geoms(p) == "GeomLine"), 2)
  sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("colour")
  expect_equal(sc$get_limits(), c("a", "b"))
  p <- cpb_col(d, x = x, y = y, extra_y = c(a, b),
               extra_y_symbol = c("line", "dot"),
               extra_y_legend_label = c("one", "two"))
  expect_equal(sum(layer_geoms(p) == "GeomLine"), 1)
  expect_equal(sum(layer_geoms(p) == "GeomPoint"), 1)
  sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("colour")
  expect_equal(sc$get_limits(), c("one", "two"))
})

test_that("extra_y and sec_y still cannot be combined", {
  expect_error(
    cpb_col(multi_data(), x = x, y = y, extra_y = a, sec_y = b),
    "cannot be combined"
  )
})

test_that("a CSV gives sec_y several columns with a;b", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "data"))
  utils::write.csv(multi_data(), file.path(dir, "data", "d.csv"),
                   row.names = FALSE)
  writeLines(c(
    "plot_type,col", "data,d", "x,x", "y,y", "sec_y,a;b",
    "sec_type,col;line"
  ), file.path(dir, "params.csv"))
  p <- suppressMessages(figures_from_csv(file.path(dir, "params.csv")))
  expect_s3_class(p, "ggplot")
  geoms <- layer_geoms(p)
  expect_equal(sum(geoms == "GeomLine"), 1)
  writeLines(c(
    "plot_type,col", "data,d", "x,x", "y,y", "sec_y,a;nothere"
  ), file.path(dir, "params.csv"))
  res <- suppressMessages(suppressWarnings(
    try(figures_from_csv(file.path(dir, "params.csv")), silent = TRUE)))
  log <- paste(readLines(file.path(dir, "params_log.txt")), collapse = "\n")
  expect_match(log, "nothere")
})
