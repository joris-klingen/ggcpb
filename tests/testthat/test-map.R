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
  # the default reverses the classes, the key for no data stays last
  expect_equal(labels_of(), c("b", "a", "Geen gegevens"))
  expect_equal(labels_of(style = "english"), c("b", "a", "No data"))
  expect_equal(labels_of(reverse_legend = FALSE), c("a", "b", "Geen gegevens"))
})

test_that("reverse_legend NULL: high classes on top in a vertical ramp", {
  lev <- c("laag", "midden", "hoog")
  d <- data.frame(prov = c("Groningen", "Fryslân", "Drenthe"),
                  v = factor(lev, levels = lev))
  keys <- function(...) {
    p <- cpb_map(d, region = prov, value = v, level = "provincie", ...)
    as.vector(
      ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")$get_breaks()
    )
  }
  # a ramp palette in a vertical legend: the classes from high to low
  expect_equal(keys(palette = "blues"), rev(lev))
  expect_equal(keys(), rev(lev))                # sequential is the default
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
