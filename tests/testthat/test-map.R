# test-map.R ----

test_that("cpb_map: no na_fill leaves missing regions unfilled, no key", {
  d <- data.frame(prov = c("Groningen", "Fryslân"), v = c("a", "b"))
  sc <- cpb_map(d, region = prov, value = v, level = "provincie")$scales$
    get_scales("fill")
  expect_true(is.na(sc$na.value))
  expect_false(sc$na.translate)
})

test_that("cpb_map: na_fill fills them and names the legend key", {
  d <- data.frame(prov = c("Groningen", "Fryslân"), v = c("a", "b"))
  sc_of <- function(na, ...) {
    cpb_map(d, region = prov, value = v, level = "provincie", na_fill = na,
            ...)$scales$get_scales("fill")
  }
  # a palette position, the same as the string and a plain colour
  expect_equal(unname(sc_of(4)$na.value), unname(cpb_cols(4)))
  expect_equal(unname(sc_of("4")$na.value), unname(cpb_cols(4)))
  expect_equal(unname(sc_of("#bfbfbf")$na.value), "#bfbfbf")
  labels_of <- function(...) {
    p <- cpb_map(d, region = prov, value = v, level = "provincie",
                 na_fill = 4, ...)
    ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")$get_labels()
  }
  # categories keep their order
  expect_equal(labels_of(), c("a", "b", "Geen gegevens"))
  expect_equal(labels_of(style = "english"), c("a", "b", "No data"))
  # on a ramp the classes are reversed, the key for no data stays last
  expect_equal(labels_of(palette = "sequential"),
               c("b", "a", "Geen gegevens"))
})

test_that("reverse_legend NULL: high classes on top in a vertical ramp", {
  lev <- c("laag", "midden", "hoog")
  d <- data.frame(prov = c("Groningen", "Fryslân", "Drenthe"),
                  v = factor(lev, levels = lev, ordered = TRUE))
  keys <- function(...) {
    p <- cpb_map(d, region = prov, value = v, level = "provincie", ...)
    as.vector(
      ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")$get_breaks()
    )
  }
  # a ramp palette in a vertical legend: the classes from high to low
  expect_equal(keys(palette = "blues"), rev(lev))
  expect_equal(keys(), rev(lev)) # ordered classes default to sequential
  expect_equal(keys(palette = "blues", legend = "right"), rev(lev))
  # a legend along the bottom reads left to right: the order of the classes
  expect_equal(keys(palette = "blues", legend = "bottom"), lev)
  # categories have no high or low
  expect_equal(keys(palette = "qualitative"), lev)
  # an explicit value always wins
  expect_equal(keys(palette = "blues", reverse_legend = FALSE), lev)
  expect_equal(keys(palette = "qualitative", reverse_legend = TRUE), rev(lev))
})

test_that("reversing the legend keeps the colours with their class", {
  lev <- c("laag", "midden", "hoog")
  d <- data.frame(prov = c("Groningen", "Fryslân", "Drenthe"),
                  v = factor(lev, levels = lev))
  fill_of <- function(...) {
    p <- cpb_map(d, region = prov, value = v, level = "provincie",
                 palette = "blues", ...)
    sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")
    stats::setNames(sc$map(lev), lev)
  }
  expect_equal(fill_of(), fill_of(reverse_legend = FALSE))
})

test_that("the key for regions without data stays last when reversed", {
  d <- data.frame(prov = c("Groningen", "Fryslân"),
                  v = factor(c("laag", "hoog"), levels = c("laag", "hoog")))
  p <- cpb_map(d, region = prov, value = v, level = "provincie",
               palette = "blues", na_fill = 4)
  sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")
  expect_equal(as.vector(sc$get_breaks()), c("hoog", "laag", NA))
  expect_true(sc$na.translate)
})

test_that("cpb_map: categories get the house colours, ordered classes a ramp", {
  d <- data.frame(prov = c("Groningen", "Drenthe", "Utrecht", "Zeeland"),
                  v = c("a", "b", "c", "d"), n = c(1, 25, 45, 65))
  fills <- function(p) {
    sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")
    toupper(unname(sc$map(sort(sc$get_limits()))))
  }
  hex <- function(...) toupper(unname(cpb_cols(...)))
  two <- cpb_map(d[1:2, ], region = prov, value = v, level = "provincie")
  expect_equal(fills(two), hex(6, 2))
  four <- cpb_map(d, region = prov, value = v, level = "provincie")
  expect_equal(fills(four), hex(6, 5, 2, 1))
  # the classes of cpb_cut() are ordered and keep the ramp
  classes <- cpb_cut(d$n, c(0, 20, 40, 60, Inf))
  p <- cpb_map(d, region = prov, value = classes, level = "provincie")
  sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")
  expect_equal(toupper(unname(sc$map(levels(classes)))),
               toupper(cpb_pal("sequential")(4)))
  # a palette of your own still wins
  p <- cpb_map(d, region = prov, value = v, level = "provincie",
               palette = "blues")
  expect_equal(fills(p), toupper(cpb_pal("blues")(4)))
  # numbers get the colourbar of the ramp, as before
  p <- cpb_map(d, region = prov, value = n, level = "provincie")
  q <- cpb_map(d, region = prov, value = n, level = "provincie",
               palette = "sequential")
  expect_equal(ggplot2::layer_data(p)$fill, ggplot2::layer_data(q)$fill)
})

test_that("cut in params.csv keeps the ramp, text gets the house colours", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "data"))
  writeLines(c("prov,klasse,n", "Groningen,hoog,45", "Drenthe,laag,5"),
             file.path(dir, "data", "data.csv"))
  writeLines(c("plot_type,map,map", "id,tekst,klassen", "region,prov,prov",
               "level,provincie,provincie", "value,klasse,n",
               "cut,,0;20;Inf"), file.path(dir, "params.csv"))
  utils::capture.output(f <- figures_from_csv(file.path(dir, "params.csv"),
                                              simplify = FALSE))
  fills <- function(p) {
    sc <- ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")
    toupper(unname(sc$map(sc$get_limits())))
  }
  expect_setequal(fills(f[[1]]), toupper(unname(cpb_cols(6, 2))))
  expect_setequal(fills(f[[2]]), toupper(cpb_pal("sequential")(2)))
})
