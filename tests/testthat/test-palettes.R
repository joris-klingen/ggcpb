# test-palettes.R ----

test_that("cpb_pal follows the series order", {
  # four or more series: the qualitative palette
  nine <- c(
    "#005faf", "#87d2ff", "#e6006e", "#F596AF", "#96827d",
    "#d7c8c8", "#820050", "#193c69", "#64504b"
  )
  qual <- cpb_pal("qualitative")
  expect_equal(qual(9), nine)
  expect_equal(qual(4), nine[1:4])
  expect_equal(qual(6), nine[1:6])
  expect_false("lightgrey" %in% qual(9))
  # fewer than four: the palette "cpb_3", blue, magenta, taupe
  three <- unname(cpb_cols(6, 2, 8))
  expect_equal(qual(3), three)
  expect_equal(qual(2), three[1:2])
  expect_equal(qual(1), three[1])
})

test_that("swatch access stays positional despite the cycling order", {
  # cpb_cols() and `index =` address the raw swatch vector by position,
  # the way CPB source scripts write cpb_colors[c(6, 2)]; reordering the
  # palette cycle must not renumber them
  expect_equal(unname(cpb_cols(1)), "#F596AF")
  expect_equal(unname(cpb_cols(6)), "#005faf")
  expect_equal(unname(cpb_cols(2)), "#e6006e")
})

test_that("cpb_pal reverses the palette when requested", {
  qual <- cpb_pal("qualitative")(3)
  qual_rev <- cpb_pal("qualitative", reverse = TRUE)(3)
  expect_equal(qual_rev, rev(cpb_pal("qualitative")(9))[1:3])
  expect_equal(cpb_pal("qualitative", reverse = TRUE)(5),
               rev(cpb_pal("qualitative")(9))[1:5])
  expect_false(identical(qual, qual_rev))
})

test_that("cpb_pal sequential takes the darkest swatches first (#48)", {
  sw <- unname(cpb_palette_colours("sequential"))
  expect_equal(cpb_pal("sequential")(1), sw[6])
  expect_equal(cpb_pal("sequential")(2), sw[5:6])
  expect_equal(cpb_pal("sequential")(4), sw[3:6])
  # the lightest swatch only once all six are needed
  expect_false(sw[1] %in% cpb_pal("sequential")(5))
  expect_equal(cpb_pal("sequential")(6), sw)
  expect_equal(cpb_pal("sequential", reverse = TRUE)(3), sw[6:4])
})

test_that("cpb_pal interpolates the full sequential ramp beyond six levels", {
  ramp <- cpb_pal("sequential")(8)
  expect_length(ramp, 8)
  expect_equal(tolower(ramp[1]), "#fff1f8")
  expect_equal(tolower(ramp[8]), "#4f0a2a")
})

test_that("cpb_pal recycles qualitative colours with a warning", {
  expect_warning(cols <- cpb_pal("qualitative")(12), "recycling")
  expect_length(cols, 12)
})

test_that("cpb_cols pulls swatches by position from the qualitative palette", {
  out <- cpb_cols(6, 2)
  expect_equal(unname(out), c("#005faf", "#e6006e"))
  expect_equal(names(out), c("6", "2"))
})

test_that("cpb_cols supports other palettes", {
  out <- cpb_cols(1:3, palette = "sequential")
  expect_equal(unname(out), c("#fff1f8", "#fad1e8", "#f08bb8"))
})

test_that("cpb_cols errors on an out-of-range index", {
  expect_error(cpb_cols(99), "out of range")
  expect_error(cpb_cols(0), "out of range")
})

test_that("the extended palette has 20 colours, led by the house nine", {
  withr::local_options(warn = -1) # the extended palette warns, tested below
  ext <- cpb_pal("extended")(20)
  expect_length(ext, 20)
  expect_equal(anyDuplicated(toupper(ext)), 0L)
  expect_equal(cpb_pal("extended")(9), cpb_pal("qualitative")(9))
  expect_equal(cpb_pal("extended")(3), cpb_pal("qualitative")(3))
  # the same colours in the same positions as the qualitative palette
  expect_equal(unname(cpb_cols(1:9, palette = "extended")),
               unname(cpb_cols(1:9)))
  expect_setequal(unname(cpb_cols(palette = "extended")), ext)
})

test_that("cpb_cols() finds extended colours by name", {
  withr::local_options(warn = -1)
  expect_equal(cpb_cols("apple", "sun", palette = "extended"),
               c(apple = "#43B546", sun = "#FBAD1D"))
  expect_error(cpb_cols("nope", palette = "extended"), "unknown colour name")
  # the qualitative palette has names too, but not this one
  expect_error(cpb_cols("apple"), "unknown colour name")
})

test_that("more levels than a palette has: recycling warns", {
  expect_warning(cpb_pal("qualitative")(10), 'palette = "extended"',
                 fixed = TRUE)
  expect_warning(cpb_pal("kansrijk")(9), 'palette = "extended"', fixed = TRUE)
  # extended itself has nothing larger to suggest
  ws <- character(0)
  withCallingHandlers(
    cpb_pal("extended")(21),
    warning = function(w) {
      ws <<- c(ws, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_false(any(grepl("Use palette", ws, fixed = TRUE)))

  d <- data.frame(x = rep(1:3, 12),
                  g = rep(sprintf("s%02d", 1:12), each = 3), y = 1:36)
  build <- function(p) ggplot2::ggplot_build(p)
  expect_warning(build(cpb_line(d, x = x, y = y, colour = g)),
                 'palette = "extended"', fixed = TRUE)
  # 12 series fit in the extended palette: no recycling
  p <- suppressWarnings(
    cpb_line(d, x = x, y = y, colour = g, palette = "extended")
  )
  ws <- character(0)
  b <- withCallingHandlers(
    build(p),
    warning = function(w) {
      ws <<- c(ws, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_false(any(grepl("recycling", ws, fixed = TRUE)))
  expect_length(unique(b$data[[1]]$colour), 12)
  b2 <- suppressWarnings(build(
    cpb_col(d, x = x, y = y, fill = g, colour_index = "extended")
  ))
  expect_length(unique(b2$data[[1]]$fill), 12)
})

test_that("cpb_cols() with no arguments keeps the extended colour names", {
  withr::local_options(warn = -1)
  expect_equal(names(cpb_cols(palette = "extended"))[c(1, 11, 20)],
               c("mauvelous", "apple", "kaitoke_green"))
  expect_equal(names(cpb_cols(1:2, palette = "extended")), c("1", "2"))
})

test_that("any use of the extended palette warns: testing only", {
  msg <- "only for testing, not for publication"
  expect_warning(cpb_pal("extended")(3), msg)
  expect_warning(cpb_cols(1:2, palette = "extended"), msg)
  expect_warning(cpb_cols(palette = "extended"), msg)
  expect_warning(scale_fill_cpb_manual(palette = "extended"), msg)
  expect_warning(scale_colour_cpb_manual(index = 1:3, palette = "extended"),
                 msg)
  d <- data.frame(x = 1:6, y = 1:6, g = rep(c("a", "b"), 3))
  expect_warning(
    cpb_line(d, x = x, y = y, colour = g, palette = "extended"), msg
  )
  expect_warning(
    cpb_col(d, x = x, y = y, fill = g, colour_index = "extended"), msg
  )
})

test_that("the other palettes give no warning", {
  expect_no_warning(cpb_pal("qualitative")(3))
  expect_no_warning(cpb_cols(1:2))
  expect_no_warning(cpb_tokens())
})

test_that("cpb_cols() finds the colours of the qualitative palette by name", {
  expect_equal(cpb_cols("siren", "brown"),
               c(siren = "#820050", brown = "#96827d"))
  expect_equal(unname(cpb_cols("siren", "brown")), unname(cpb_cols(3, 8)))
  expect_equal(cpb_cols("endeavour", reverse = TRUE)[[1]], cpb_cols(6)[[1]])
  expect_error(cpb_cols("apple"), "unknown colour name")
  # without names the output stays as it was
  expect_equal(names(cpb_cols(1:2)), c("1", "2"))
})

test_that("the kansrijk palette is as expected", {
  kans <- c(
    cerulean = "#00aeef", flirt = "#B6006D", sun = "#FBAD1D",
    scarlet_gum = "#401663", apple = "#43B546", leather = "#8B5E4F",
    kaitoke_green = "#00421C", wewak = "#F099C1"
  )
  # no warning, it is not the extended palette
  expect_no_warning(cols <- cpb_cols(palette = "kansrijk"))
  expect_equal(cols, kans)
  # the series keep this order, also with fewer than four
  expect_equal(cpb_pal("kansrijk")(3), unname(kans[1:3]))
  expect_equal(cpb_pal("kansrijk")(8), unname(kans))
  expect_warning(cpb_pal("kansrijk")(9), "recycling")
  expect_equal(cpb_cols("sun", palette = "kansrijk"), kans["sun"])
  # flirt and wewak are only in kansrijk, the others are in extended too
  ext <- suppressWarnings(cpb_cols(palette = "extended"))
  expect_false(any(c("flirt", "wewak") %in% names(ext)))
  shared <- setdiff(names(kans), c("flirt", "wewak"))
  expect_equal(ext[shared], kans[shared])
})

test_that("kansrijk works in a figure, by name and with a second axis", {
  d <- data.frame(x = factor(rep(1:3, 2)), y = 1:6, s = rep(c(2, 3, 4), 2),
                  g = rep(c("a", "b"), each = 3))
  kans <- unname(cpb_cols(palette = "kansrijk"))
  built <- function(...) {
    ggplot2::ggplot_build(cpb_col(d, x = x, y = y, fill = g, ...))
  }
  expect_equal(unique(built(palette = "kansrijk")$data[[1]]$fill), kans[1:2])
  expect_equal(unique(built(colour_index = "kansrijk")$data[[1]]$fill),
               kans[1:2])
  b <- built(palette = "kansrijk", colour_index = c("sun", "apple"))
  expect_equal(unique(b$data[[1]]$fill), kans[c(3, 5)])
  # the second axis takes the next colour
  sc <- built(palette = "kansrijk", sec_y = s)$plot$scales
  expect_equal(unname(sc$get_scales("colour")$map("s")), kans[3])
})

test_that("the palette discr is gone", {
  expect_error(cpb_pal("discr"), "should be one of")
  expect_error(cpb_cols(1, palette = "discr"), "should be one of")
})
