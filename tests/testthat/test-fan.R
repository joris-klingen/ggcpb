# test-fan.R ----

local_fan_data <- function() {
  data.frame(
    jaar = 2020:2025,
    inflatie = c(1.1, 2.8, 11.6, 4.1, 3.2, 2.9),
    p5  = c(NA, NA, NA, 4.1, 1.6, 0.6),
    p20 = c(NA, NA, NA, 4.1, 2.4, 1.7),
    p35 = c(NA, NA, NA, 4.1, 2.9, 2.5),
    p65 = c(NA, NA, NA, 4.1, 3.5, 3.3),
    p80 = c(NA, NA, NA, 4.1, 4.0, 4.1),
    p95 = c(NA, NA, NA, 4.1, 4.8, 13.0)
  )
}

breaks_of <- function(p, aesthetic) {
  as.character(
    ggplot2::ggplot_build(p)$plot$scales$get_scales(aesthetic)$get_breaks()
  )
}

layer_of <- function(p, geom) {
  b <- ggplot2::ggplot_build(p)
  i <- which(vapply(p$layers, function(l) inherits(l$geom, geom), logical(1)))
  b$data[[i[1]]]
}

test_that("cpb_fan draws the bands from light to dark and the line on top", {
  d <- local_fan_data()
  p <- cpb_fan(d, x = jaar, y = inflatie)
  geoms <- vapply(p$layers, function(l) class(l$geom)[1], character(1))
  expect_lt(which(geoms == "GeomRibbon"), which(geoms == "GeomLine"))
  ribbon <- layer_of(p, "GeomRibbon")
  expect_equal(unique(ribbon$fill),
               unname(cpb_colors_extended[c("anakiwa", "cerulean",
                                            "endeavour")]))
  expect_equal(unique(layer_of(p, "GeomLine")$colour),
               unname(cpb_colors_extended[["rose"]]))
  # the bands open where their columns have values
  expect_equal(range(ribbon$x[!is.na(ribbon$ymin)]), c(2023, 2025))
})

test_that("cpb_fan names the line and the bands in the legend", {
  d <- local_fan_data()
  p <- cpb_fan(d, x = jaar, y = inflatie)
  expect_equal(breaks_of(p, "fill"), c("5-95ste percentiel", "20-80ste percentiel",
                                       "35-65ste percentiel"))
  p <- cpb_fan(d[setdiff(names(d), c("p35", "p65"))], x = jaar, y = inflatie,
               line_label = "hicp", band_labels = c("5-95", "20-80"))
  expect_equal(breaks_of(p, "fill"), c("5-95", "20-80"))
  expect_equal(breaks_of(p, "colour"), "hicp")
  expect_equal(attr(p, "cpb_legend_grid")$nrow, 2)
})

test_that("the value axis of cpb_fan covers the bands", {
  d <- local_fan_data()
  p <- cpb_fan(d, x = jaar, y = inflatie)
  pp <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]
  expect_gte(max(pp$y.range), 13)
})

test_that("cpb_fan takes the bands that the data holds", {
  d <- local_fan_data()
  fill_of <- function(p) unique(layer_of(p, "GeomRibbon")$fill)
  dark <- unname(cpb_colors_extended[c("anakiwa", "cerulean", "endeavour")])
  # without the outer band the two inner bands remain
  p <- cpb_fan(d[setdiff(names(d), c("p5", "p95"))], x = jaar, y = inflatie)
  expect_equal(breaks_of(p, "fill"), c("20-80ste percentiel", "35-65ste percentiel"))
  expect_equal(fill_of(p), dark[2:3])
  # one band is the darkest blue
  p <- cpb_fan(d[c("jaar", "inflatie", "p20", "p80")], x = jaar, y = inflatie)
  expect_equal(breaks_of(p, "fill"), "20-80ste percentiel")
  expect_equal(fill_of(p), dark[3])
  # a band with one of its columns is an error that names both columns
  expect_error(
    cpb_fan(d[setdiff(names(d), "p80")], x = jaar, y = inflatie),
    "has the column `p20` and lacks `p80`"
  )
  expect_error(
    cpb_fan(d[setdiff(names(d), "p5")], x = jaar, y = inflatie),
    "has the column `p95` and lacks `p5`"
  )
  # no band at all
  expect_error(
    cpb_fan(d[c("jaar", "inflatie")], x = jaar, y = inflatie),
    "at least one band"
  )
})

test_that("the default names of the bands follow the style", {
  d <- local_fan_data()
  p <- cpb_fan(d, x = jaar, y = inflatie, style = "english")
  expect_equal(breaks_of(p, "fill"),
               c("5-95th percentile", "20-80th percentile",
                 "35-65th percentile"))
  p <- cpb_fan(d, x = jaar, y = inflatie, style = "english",
               band_labels = c("a", "b", "c"))
  expect_equal(breaks_of(p, "fill"), c("a", "b", "c"))
})

test_that("cpb_fan checks its labels and colours", {
  d <- local_fan_data()
  expect_error(
    cpb_fan(d, x = jaar, y = inflatie, band_labels = "one"),
    "one name per band"
  )
  expect_error(
    cpb_fan(d, x = jaar, y = inflatie, band_colours = c("grey90", "grey50")),
    "one colour per band"
  )
  expect_no_error(
    cpb_fan(d, x = jaar, y = inflatie,
            band_colours = c("grey90", "grey60", "grey30"))
  )
})

test_that("a fan chart can be built from params.csv", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "data"))
  utils::write.csv(local_fan_data(), file.path(dir, "data", "fan.csv"),
                   row.names = FALSE, na = "")
  writeLines(c(
    "plot_type,fan", "data,fan", "x,jaar", "y,inflatie",
    "band_labels,5-95;20-80;35-65"
  ), file.path(dir, "params.csv"))
  p <- suppressMessages(figures_from_csv(file.path(dir, "params.csv")))
  expect_equal(breaks_of(p, "fill"), c("5-95", "20-80", "35-65"))
  # the columns are the bounds of the bands, outer band first
  ribbon <- layer_of(p, "GeomRibbon")
  d <- local_fan_data()
  last <- ribbon[!is.na(ribbon$ymin) & ribbon$x == max(d$jaar), ]
  last <- last[order(last$group), ]
  expect_equal(last$ymin, unlist(d[nrow(d), c("p5", "p20", "p35")]),
               ignore_attr = TRUE)
  expect_equal(last$ymax, unlist(d[nrow(d), c("p95", "p80", "p65")]),
               ignore_attr = TRUE)
  writeLines(c(
    "plot_type,fan", "data,fan", "x,jaar", "y,inflatie"
  ), file.path(dir, "params.csv"))
  # the labels of the bands are the names of their columns
  p <- suppressMessages(figures_from_csv(file.path(dir, "params.csv")))
  expect_equal(breaks_of(p, "fill"), c("5-95ste percentiel", "20-80ste percentiel",
                                       "35-65ste percentiel"))
})

test_that("cpb_fan takes a legend title, a number of columns and a facet expression", {
  d <- local_fan_data()
  d$land <- rep(c("nl", "de"), 3)
  items <- function(p) {
    g <- ggplot2::ggplotGrob(p)
    cpb_legend_items(g$grobs[[which(g$layout$name == "guide-box-bottom")]])
  }
  mk <- function(...) {
    cpb_fan(d, x = jaar, y = inflatie, ...)
  }
  expect_equal(attr(items(mk(legend_title = "Legenda")), "title")$label,
               "Legenda")
  expect_error(mk(legend_title = "Legenda", legend_nrow = 3), "title")
  # the legend is 2 rows by default and takes a number of columns
  expect_equal(attr(mk(), "cpb_legend_grid")$nrow, 2)
  p <- mk(legend_ncol = 4)
  expect_null(attr(p, "cpb_legend_grid")$nrow)
  expect_equal(attr(p, "cpb_legend_grid")$ncol, 4)
  # an expression as facet is evaluated on the data of every band
  p <- mk(facet = toupper(land))
  ribbon <- ggplot2::ggplot_build(p)$data[[
    which(vapply(p$layers, function(l) inherits(l$geom, "GeomRibbon"),
                 logical(1)))[1]]]
  expect_setequal(unique(ribbon$PANEL), factor(1:2))
  expect_equal(nrow(ribbon[ribbon$PANEL == 1, ]) +
                 nrow(ribbon[ribbon$PANEL == 2, ]), nrow(ribbon))
})

test_that("cpb_fan stops for bands that are not nested or have the same name", {
  d <- local_fan_data()
  wide <- d
  wide$p35 <- wide$p5 - 1
  expect_error(cpb_fan(wide, x = jaar, y = inflatie), "not nested")
  swapped <- d
  swapped$p5 <- d$p95
  swapped$p95 <- d$p5
  expect_error(cpb_fan(swapped, x = jaar, y = inflatie),
               "lower bound lies above")
  expect_error(
    cpb_fan(d, x = jaar, y = inflatie, band_labels = c("a", "a", "b")),
    "different name"
  )
})

test_that("cpb_fan leaves a gap where a band has no value", {
  d <- local_fan_data()
  d$p5[5] <- NA
  d$p95[5] <- NA
  p <- cpb_fan(d, x = jaar, y = inflatie)
  ribbon <- ggplot2::ggplot_build(p)$data[[
    which(vapply(p$layers, function(l) inherits(l$geom, "GeomRibbon"),
                 logical(1)))[1]]]
  # the missing year stays in the data, so the ribbon breaks there
  expect_true(anyNA(ribbon$ymin))
  expect_equal(nrow(ribbon), 3 * nrow(d))
})

test_that("a number as line_label is a name", {
  d <- local_fan_data()
  p <- cpb_fan(d, x = jaar, y = inflatie, line_label = 2024)
  expect_no_error(ggplot2::ggplot_build(p))
  expect_equal(layer_of(p, "GeomLine")$colour[1],
               unname(cpb_colors_extended[["rose"]]))
})
