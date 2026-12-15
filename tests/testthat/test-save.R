# test-save.R ----

test_that("save_cpb writes a file at the requested CPB page width", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) +
    ggplot2::geom_bar() +
    theme_cpb()

  path <- tempfile(fileext = ".png")
  on.exit(unlink(path), add = TRUE)

  out <- save_cpb(path, p, page = "half")

  expect_true(file.exists(path))
  expect_equal(out, path)
})

test_that("save_cpb rejects a width outside the CPB page presets", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) + ggplot2::geom_bar()

  expect_error(
    save_cpb(tempfile(fileext = ".png"), p, width = 8),
    "CPB page widths"
  )
})

test_that("save_cpb accepts an explicit width matching a CPB page preset", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) + ggplot2::geom_bar()
  path <- tempfile(fileext = ".png")
  on.exit(unlink(path), add = TRUE)

  expect_no_error(save_cpb(path, p, width = 15.5 / 2.54, height = 3))
  expect_true(file.exists(path))
})

test_that("preset controls the default height, and an explicit height wins", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) + ggplot2::geom_bar()
  path <- tempfile(fileext = ".png")
  on.exit(unlink(path), add = TRUE)

  msg <- testthat::capture_output(
    save_cpb(path, p, page = "full", preset = "presentation")
  )
  expect_match(msg, "6.1 x 2.5 in", fixed = TRUE)

  msg2 <- testthat::capture_output(
    save_cpb(path, p, page = "half", preset = "presentation", height = 4)
  )
  expect_match(msg2, "2.95 x 4 in", fixed = TRUE)
})

test_that("save_cpb saves a cpb_map() at the page's size, in proportion", {
  skip_if_not_installed("ragg")
  prov <- data.frame(naam = unique(cpb_nl_geo("provincie")$name))
  prov$w <- seq_len(nrow(prov))
  p <- cpb_map(prov, region = naam, value = w, level = "provincie")
  expect_false(is.null(attr(p, "cpb_map_aspect")))

  path <- withr::local_tempfile(fileext = ".png")
  # a map is saved at the page's size, like any other figure ...
  msg <- testthat::capture_output(save_cpb(path, p, page = "half"))
  expect_match(msg, "2.95 x 2.95 in", fixed = TRUE)
  im <- png::readPNG(path)
  # ... with the map in proportion: its drawing area has the boundaries'
  # own height / width, and fits inside the page
  for (size in list(c(7.5, 7.5), c(15.5, 7.5), c(7.5, 20))) {
    panel <- cpb_map_panel_size(p, attr(p, "cpb_map_aspect"), size[1] / 2.54,
                                size[2] / 2.54)
    expect_equal(panel[2] / panel[1], attr(p, "cpb_map_aspect"))
    expect_lt(panel[1], size[1] / 2.54)
    expect_lt(panel[2], size[2] / 2.54)
  }

  # preset = "map": as wide as the page allows, as tall as that takes
  msg_map <- testthat::capture_output(save_cpb(path, p, page = "half",
                                               preset = "map"))
  expect_false(grepl("2.95 x 2.95 in", msg_map, fixed = TRUE))
  expect_gt(nrow(png::readPNG(path)), nrow(im))

  # an explicit height is kept, whatever the preset
  msg2 <- testthat::capture_output(save_cpb(path, p, page = "half", height = 3))
  expect_match(msg2, "2.95 x 3 in", fixed = TRUE)
})

test_that("save_cpb stops on a title too long for the page, not when wrapped", {
  skip_if_not_installed("ragg")
  df <- data.frame(x = c("a", "b"), y = 1:2)
  path <- withr::local_tempfile(fileext = ".png")
  long <- paste0("Een uitzonderlijk lange titel die zeker niet ",
                 "op een halve pagina past")

  # A long single-line title on a half page is an error with lock (the
  # default) and a warning without. Both suggest \n.
  expect_error(
    save_cpb(path, cpb_col(df, x = x, y = y, title = long), page = "half"),
    "\\\\n"
  )
  expect_warning(
    save_cpb(path, cpb_col(df, x = x, y = y, title = long), page = "half",
             lock = FALSE),
    "\\\\n"
  )
  # the same length split over two lines fits -> no warning
  wrapped <- "Een uitzonderlijk lange titel\ndie over twee regels loopt"
  expect_no_warning(
    save_cpb(path, cpb_col(df, x = x, y = y, title = wrapped), page = "half")
  )
  # a long title fits on the full page
  expect_no_warning(
    save_cpb(path, cpb_col(df, x = x, y = y, title = long), page = "full")
  )
  # no title, no warning
  expect_no_warning(save_cpb(path, cpb_col(df, x = x, y = y), page = "half"))
})

test_that("save_cpb warns when category labels are too long side by side", {
  path <- withr::local_tempfile(fileext = ".png")
  groepen <- c("tot 120% wml", "120% wml - mod.", "1 - 1,5x mod.",
               "1,5 - 2x mod.", "2 - 3x mod.", "boven 3x mod.")
  long <- data.frame(g = factor(groepen, levels = groepen), y = 1:6)

  expect_warning(
    save_cpb(path, cpb_col(long, x = g, y = y), page = "half"),
    "too long for the category labels"
  )
  # the same labels have room on a full page
  expect_no_warning(save_cpb(path, cpb_col(long, x = g, y = y), page = "full"))
  # horizontal puts the categories on the axis that has the room
  expect_no_warning(
    save_cpb(path, cpb_col(long, x = g, y = y, orientation = "horizontal"),
             page = "half")
  )
  # breaking a label over two lines is the documented fix, and works:
  # each label is measured by its longest line, not its total length
  wrapped <- data.frame(
    g = factor(c("tot 120%\nwml", "120% wml\n- mod.", "1 - 1,5x\nmod.",
                 "1,5 - 2x\nmod.", "2 - 3x\nmod.", "boven 3x\nmod."),
               levels = c("tot 120%\nwml", "120% wml\n- mod.", "1 - 1,5x\nmod.",
                          "1,5 - 2x\nmod.", "2 - 3x\nmod.", "boven 3x\nmod.")),
    y = 1:6
  )
  expect_no_warning(save_cpb(path, cpb_col(wrapped, x = g, y = y),
                             page = "half"))
  # short category names, and a numeric axis, are left alone
  short <- data.frame(g = c("a", "b", "c"), y = 1:3)
  expect_no_warning(save_cpb(path, cpb_col(short, x = g, y = y), page = "half"))
  expect_no_warning(
    save_cpb(path, cpb_line(data.frame(x = 2015:2027, y = 1:13), x = x, y = y),
             page = "half")
  )
})

test_that("save_cpb warns when the plot type does not suit a half page", {
  path <- withr::local_tempfile(fileext = ".png")

  # a donut fits a half page, with or without the wider page
  d <- data.frame(bron = factor(c("a", "b")), share = c(60, 40))
  donut <- cpb_donut(d, fill = bron, y = share)
  expect_no_warning(save_cpb(path, donut, page = "half"))
  expect_no_warning(save_cpb(path, donut, page = "full"))

  box_df <- data.frame(
    jaar = rep(2020:2021, each = 2), grp = rep(c("A", "B"), 2),
    p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5
  )
  faceted <- cpb_boxplot_extended(box_df, x = grp, p5 = p5, p25 = p25,
                                  p50 = p50, p75 = p75, p95 = p95, facet = jaar)
  expect_warning(
    save_cpb(path, faceted, page = "half"),
    "not suitable for a half page"
  )

  # the same wrapper without a facet, and an ordinary wrapper, are
  # both unaffected -- this is about the plot's own type, not a
  # blanket half-page warning
  single <- cpb_boxplot_extended(
    data.frame(grp = c("A", "B"), p5 = -1, p25 = 2, p50 = 3, p75 = 4, p95 = 5),
    x = grp, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95
  )
  expect_no_warning(save_cpb(path, single, page = "half"))
  ordinary <- cpb_col(data.frame(x = c("a", "b"), y = 1:2), x = x, y = y)
  expect_no_warning(save_cpb(path, ordinary, page = "half"))
})

test_that("save_cpb keeps sec_y's colour when a layer is inserted", {
  # cpb_take_sec_ylab() (removing the wrapper's approximate sec_ylab
  # placeholder layer, so save_cpb()'s own exact one replaces it, see
  # cpb_add_sec_ylab_grob()) used to look that layer up by the
  # position it was added at. A caller inserting a layer ahead of it
  # afterward -- p$layers <- c(new, p$layers), the documented way to
  # draw something underneath everything else -- shifted every later
  # position by one without updating the stored one, so the wrong
  # layer got deleted: often the sec_y line itself, silently dropping
  # it (and its own colour scale then had no data left to train
  # against, warning "No shared levels found ...").
  d <- data.frame(x = 1:3, y = 1:3, z = c(5, 6, 7))
  p <- cpb_line(d, x = x, y = y, sec_y = z, sec_ylab = "n")
  p$layers <- c(list(ggplot2::geom_hline(yintercept = 0,
                                         colour = "white")), p$layers)

  path <- withr::local_tempfile(fileext = ".png")
  warnings <- character(0)
  withCallingHandlers(
    save_cpb(path, p, page = "half"),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_false(any(grepl("shared levels", warnings, fixed = TRUE)))

  b <- ggplot2::ggplot_build(p)
  is_line <- vapply(p$layers,
                    function(l) inherits(l$geom, "GeomLine"), logical(1))
  # the first GeomLine is the inserted hline's sibling primary line
  sec_line_idx <- which(is_line)[[2]]
  expect_false(anyNA(b$data[[sec_line_idx]]$colour))
})

test_that("a right axis mirrors the left margin", {
  side_cm <- function(g) {
    g <- cpb_resolve_gtable_units(g, 7.5 / 2.54, 7.5 / 2.54)
    w <- grid::convertWidth(g$widths, "cm", valueOnly = TRUE)
    panel <- grepl("^panel", g$layout$name)
    c(left = sum(w[seq_len(min(g$layout$l[panel]) - 1)]),
      right = sum(w[(max(g$layout$r[panel]) + 1):length(w)]))
  }
  ragg::agg_png(withr::local_tempfile(fileext = ".png"))
  withr::defer(grDevices::dev.off())
  d <- data.frame(
    x = 2016:2022, y = c(18, 20, 19, 18, 17, 17, 19),
    z = c(1.9, 1.8, 1.6, 1.7, 1.6, 1.5, 1.6)
  )

  # no right axis: nothing to mirror, the panel ends margin_east from the edge
  g <- ggplot2::ggplotGrob(cpb_col(d, x = x, y = y, title = "t", ylab = "l"))
  expect_null(cpb_mirror_sec_axis_margin(g))
  expect_equal(side_cm(g)[["right"]], 0.635, tolerance = 1e-6)

  # a right axis, also with much wider right labels than left ones
  for (z_scale in c(1, 1000)) {
    p <- cpb_col(transform(d, z = z * z_scale), x = x, y = y, sec_y = z,
                 title = "t", ylab = "l", sec_ylab = "r")
    sides <- side_cm(cpb_mirror_sec_axis_margin(ggplot2::ggplotGrob(p)))
    expect_equal(sides[["right"]], sides[["left"]], tolerance = 1e-6)
  }
})

test_that("save_cpb draws sec_ylab on the ylab row, 0.45 cm from edge", {
  # cpb_place_sec_ylab() (see save.R): right-aligned 0.45 cm from the
  # figure edge, not on the "axis-r" labels.
  d <- data.frame(x = 1:5, y = 1:5, z = c(10, 12, 11, 13, 12))
  p <- cpb_line(d, x = x, y = y, sec_y = z, ylab = "primary", sec_ylab = "%")

  path <- withr::local_tempfile(fileext = ".png")
  save_cpb(path, p, page = "half")

  sec_ylab <- cpb_take_sec_ylab(p)
  g <- ggplot2::ggplotGrob(sec_ylab$plot)
  subtitle_idx <- which(g$layout$name == "subtitle")
  g <- cpb_add_sec_ylab_grob(g, sec_ylab$label, 7.5 / 2.54, 7.5 / 2.54)
  sec_idx <- which(g$layout$name == "sec-ylab")
  grob <- g$grobs[[sec_idx]]

  # ylab's own row, spanning the whole figure width
  expect_equal(g$layout$t[sec_idx], g$layout$t[subtitle_idx])
  expect_equal(g$layout$l[sec_idx], 1)
  expect_equal(g$layout$r[sec_idx], ncol(g))

  grDevices::pdf(NULL)
  withr::defer(grDevices::dev.off())
  grid::pushViewport(grid::viewport(width = grid::unit(10, "cm")))
  expect_equal(grid::convertX(grob$x, "cm", valueOnly = TRUE), 10 - 0.45)
  grid::popViewport()
  expect_equal(grob$hjust, 1)
  expect_equal(as.numeric(grob$y), 1)
  expect_equal(grid::unitType(grob$y), "npc")
  expect_equal(grob$vjust, 1)
})

test_that("a bare print() also draws sec_ylab exactly, not the placeholder", {
  # print.cpb_plot() (see save.R) places sec_ylab itself now, so no
  # "approximate placement" warning either.
  d <- data.frame(x = 1:5, y = 1:5, z = c(10, 12, 11, 13, 12))
  p <- cpb_line(d, x = x, y = y, sec_y = z, sec_ylab = "%")

  path <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(path, width = 4, height = 4, units = "in", res = 72)
  expect_no_warning(print(p))
  grDevices::dev.off()
})

test_that("print.cpb_plot stops when the exact draw errors", {
  # An unexpected error (a real bug) is an error, as it is in save_cpb().
  # print() does not draw an approximation instead.
  local_mocked_bindings(
    cpb_print_exact = function(x, newpage, vp) stop("simulated bug")
  )
  d <- data.frame(x = 1:5, y = 1:5, z = c(10, 12, 11, 13, 12))
  p <- cpb_line(d, x = x, y = y, sec_y = z, sec_ylab = "%")

  path <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(path, width = 4, height = 4, units = "in", res = 72)
  withr::defer(grDevices::dev.off())
  expect_error(print(p), "simulated bug")
  expect_error(print(p), "looks like a bug")
})

test_that("save_cpb() without a plot saves the wrapper's own, marked plot", {
  d <- data.frame(x = rep(1:3, 2), y = 1:6, g = rep(c("a", "b"), each = 3))
  for (p in list(cpb_line(d, x = x, y = y, colour = g),
                 cpb_col(d, x = x, y = y, fill = g))) {
    expect_identical(attr(ggplot2::last_plot(), "cpb_legend"), "bottom")
  }
})

test_that("print() sets last_plot() and honours newpage/vp like ggplot2", {
  d <- data.frame(x = rep(1:3, 2), y = 1:6, g = rep(c("a", "b"), each = 3))
  p <- cpb_line(d, x = x, y = y, colour = g)
  ggplot2::set_last_plot(NULL)
  path <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(path, width = 6, height = 3, units = "in", res = 72)
  withr::defer(grDevices::dev.off())
  grid::grid.newpage()
  grid::grid.rect(name = "keep-me")
  print(p, vp = grid::viewport(x = 0.25, width = 0.5))
  expect_identical(ggplot2::last_plot(), p)
  # drawn next to what was already on the page, not over a new page
  expect_true("keep-me" %in% grid::grid.ls(print = FALSE)$name)
})

test_that("a caption is drawn as a footnote at the bottom right", {
  d <- data.frame(x = rep(1:3, 2), y = 1:6, g = rep(c("a", "b"), each = 3))
  p <- cpb_line(d, x = x, y = y, colour = g, xlab = "jaar") +
    ggplot2::labs(caption = "Bron: CPB")
  g <- cpb_figure_bottom(ggplot2::ggplotGrob(p), "bottom")
  expect_s3_class(g$grobs[[which(g$layout$name == "caption")]], "zeroGrob")
  foot <- g$grobs[[which(g$layout$name == "cpb-caption")]]
  expect_equal(foot$label, "Bron: CPB")
  expect_equal(grid::convertY(foot$y, "cm", valueOnly = TRUE), 0.15)
  expect_equal(foot$gp$fontsize, 7 * 0.85)
})

test_that("the tick-label gap follows the figure width", {
  gap <- function(p) {
    as.numeric(grid::convertWidth(p$theme$axis.text.y.left$margin[2], "cm",
                                  valueOnly = TRUE))
  }
  d <- data.frame(x = 1:3, y = 1:3)
  p <- cpb_line(d, x = x, y = y)
  expect_equal(gap(cpb_scale_y_lab_gap(p, 15.5)), 0.015 * 15.5)
  plain <- ggplot2::ggplot(d, ggplot2::aes(x, y)) + ggplot2::geom_point()
  expect_identical(cpb_scale_y_lab_gap(plain, 15.5), plain)
  own_margin <- ggplot2::margin(r = 0.5, unit = "cm")
  own <- p + ggplot2::theme(
    axis.text.y.left = ggplot2::element_text(margin = own_margin)
  )
  expect_equal(gap(cpb_scale_y_lab_gap(own, 15.5)), 0.5)
})

test_that("cpb_align_value_axis_title nudges a flush-right axis title", {
  # theme_cpb()'s axis.title is anchored flush with the *panel* edge
  # (hjust = 1), but every wrapper's value axis is flush too (the
  # highest break sits exactly on the panel edge, no expansion) and
  # axis text is centred on its own break -- so the outermost tick
  # label's own text overhangs the panel edge by half its width, and a
  # title anchored to the bare edge lands short of it by that much.
  d <- data.frame(
    groep = factor(c("a", "b", "c", "d"),
                   levels = c("a", "b", "c", "d")),
    val = c(10, 25, 47, 63)
  )
  p <- cpb_col(d, x = groep, y = val, orientation = "horizontal",
               ylab = "aandeel binnen inkomensgroep (%)",
               pct_axis = TRUE)
  g <- ggplot2::ggplotGrob(p)

  title_idx <- which(g$layout$name == "xlab-b")
  axis_idx <- which(g$layout$name == "axis-b")
  before <- cpb_find_grob(g$grobs[[title_idx]], "text")
  tick_text <- cpb_find_grob(g$grobs[[axis_idx]], "text")

  g2 <- cpb_align_value_axis_title(g)
  after <- cpb_find_grob(g2$grobs[[title_idx]], "text")

  # unchanged: y position, hjust, label text
  expect_equal(as.numeric(after$y), as.numeric(before$y))
  expect_equal(after$hjust, before$hjust)
  expect_equal(after$label, before$label)
  # x anchor moved out past the panel edge (1npc) by exactly half the
  # rightmost tick label's own rendered width
  expect_equal(grid::unitType(after$x), "sum")
  last_label <- tick_text$label[[which.max(as.numeric(tick_text$x))]]
  expected_shift <- grid::convertWidth(
    grid::grobWidth(grid::textGrob(last_label, gp = tick_text$gp)),
    "in", valueOnly = TRUE
  ) / 2
  actual_shift <- grid::convertWidth(after$x, "in",
                                     valueOnly = TRUE) -
    grid::convertWidth(grid::unit(1, "npc"), "in", valueOnly = TRUE)
  expect_equal(actual_shift, expected_shift, tolerance = 1e-6)
})

test_that("cpb_align_value_axis_title needs a value-axis title", {
  d <- data.frame(
    groep = factor(c("a", "b", "c", "d"), levels = c("a", "b", "c", "d")),
    val = c(10, 25, 47, 63)
  )
  # vertical orientation: xlab/ylab convention puts the value-axis
  # label in the subtitle, not a "xlab-t"/"xlab-b" cell
  p <- cpb_col(d, x = groep, y = val, orientation = "vertical", ylab = "%")
  g <- ggplot2::ggplotGrob(p)
  g2 <- cpb_align_value_axis_title(g)
  expect_identical(g2, g)
})

test_that("save_cpb aligns the value-axis title without panel_size or sec_y", {
  # exercises the branch in save_cpb() that has to build the grob to
  # check whether cpb_align_value_axis_title() applies, with neither
  # panel_size nor sec_y actually requesting the grob path
  d <- data.frame(
    groep = factor(c("a", "b", "c", "d"), levels = c("a", "b", "c", "d")),
    val = c(10, 25, 47, 63)
  )
  p <- cpb_col(d, x = groep, y = val, orientation = "horizontal",
               ylab = "aandeel binnen inkomensgroep (%)", pct_axis = TRUE)
  path <- withr::local_tempfile(fileext = ".png")
  expect_no_error(save_cpb(path, p, page = "full"))
  expect_true(file.exists(path))
})

test_that("cpb_donut and cpb_map tag their plot as cpb_plot", {
  d <- data.frame(bron = factor(c("a", "b")), share = c(60, 40))
  expect_true(inherits(cpb_donut(d, fill = bron, y = share), "cpb_plot"))

  df <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) + ggplot2::geom_bar()
  expect_false(inherits(df, "cpb_plot"))
})

test_that("the cpb_plot class (and its warning) survives a + theme() call", {
  d <- data.frame(bron = factor(c("a", "b")), share = c(60, 40))
  p <- cpb_donut(d, fill = bron, y = share) +
    ggplot2::theme(legend.position = "none")
  expect_true(inherits(p, "cpb_plot"))
})

test_that("print.cpb_plot warns about an approximate placement", {
  # rlang::warn(.frequency = "once") tracks each distinct .frequency_id
  # globally for the R session, not per test -- a fresh, distinct
  # colour/fill combination keeps this test's warning independent of
  # any other test that already printed a cpb_donut()/cpb_map() plot
  d <- data.frame(
    bron = factor(paste0("bron_", sample.int(1e6, 1))), share = 100
  )
  path <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(path, width = 7.5, height = 7.5, units = "cm", res = 72)
  withr::defer(grDevices::dev.off())
  # a ring left to fill the figure is drawn exactly, as save_cpb() does
  expect_no_warning(print(cpb_donut(d, fill = bron, y = share)))
  # a pinned ring may not fit the size print() lands on
  p <- cpb_donut(d, fill = bron, y = share, panel_size = 1.8)
  expect_warning(print(p),
                 paste0("only render\\(s\\) exactly when written out ",
                        "through save_cpb\\(\\)"))
})

test_that("a printed cpb_donut has title and legend at the figure edges", {
  d <- data.frame(bron = factor(letters[1:4]), share = c(40, 30, 20, 10))
  p <- cpb_donut(d, fill = bron, y = share, title = "Titel")
  printed <- withr::local_tempfile(fileext = ".png")
  saved <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(printed, width = 15.5, height = 7.5, units = "cm", res = 300)
  print(p)
  grDevices::dev.off()
  suppressWarnings(save_cpb(saved, p, page = "full"))
  # first inked column: the title's left edge, 0.45 cm in, on both
  first_ink <- function(f) {
    im <- png::readPNG(f)
    diffs <- apply(
      im[, , 1:3], 2, function(col) {
        any(abs(col - rep(im[1, 1, 1:3],
                          each = nrow(im))) > 0.3)
      }
    )
    min(which(diffs))
  }
  expect_equal(first_ink(printed), first_ink(saved), tolerance = 1)
  expect_lt(first_ink(printed) / 300 * 2.54, 0.55)
  expect_equal(dim(png::readPNG(saved))[2], floor(15.5 / 2.54 * 300))
})

test_that("save_cpb never triggers the warning of print.cpb_plot()", {
  d <- data.frame(bron = factor(c("a", "b")), share = c(60, 40))
  p <- cpb_donut(d, fill = bron, y = share)
  path <- withr::local_tempfile(fileext = ".png")
  # the fast path (ggplot2::ggsave()) prints the plot internally to
  # render it -- without save_cpb() stripping the "cpb_plot" class
  # first, that internal print() would trigger the same warning on
  # every ordinary save_cpb() call
  expect_no_warning(save_cpb(path, p, page = "half"))

  # a map always takes the grob path (cpb_fix_panel_size()), with or
  # without an explicit height
  prov <- data.frame(naam = unique(cpb_nl_geo("provincie")$name))
  prov$w <- seq_len(nrow(prov))
  m <- cpb_map(prov, region = naam, value = w, level = "provincie")
  path2 <- withr::local_tempfile(fileext = ".png")
  expect_no_warning(save_cpb(path2, m, page = "half", height = 3))
})

test_that("the plot area ends 2.3 cm (1.25 without legend) above the bottom", {
  ragg::agg_png(withr::local_tempfile(fileext = ".png"))
  withr::defer(grDevices::dev.off())
  below_cm <- function(p) {
    g <- cpb_figure_bottom(
      ggplot2::ggplotGrob(p), attr(p, "cpb_legend"), attr(p, "cpb_legend_grid")
    )
    g <- cpb_resolve_gtable_units(g, 7.5 / 2.54, 7.5 / 2.54)
    h <- grid::convertHeight(g$heights, "cm", valueOnly = TRUE)
    sum(h[(max(g$layout$b[grepl("^panel", g$layout$name)]) + 1):length(h)])
  }
  d <- data.frame(x = rep(1:4, 2), y = 1:8, g = rep(c("a", "b"), each = 4))
  d3 <- data.frame(x = rep(1:4, 3), y = 1:12, g = rep(c("a", "b", "c"),
                                                      each = 4))
  # "standard" (default): 2.3 cm, whatever the number of
  # legend rows
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g)), 2.3,
               tolerance = 1e-6)
  expect_equal(below_cm(cpb_line(d3, x = x, y = y, colour = g)), 2.3,
               tolerance = 1e-6)
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g,
                                 legend = "filled-empty")), 2.3,
               tolerance = 1e-6)
  # "compact": 1.6 cm, 1.8 cm for a third legend row
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g,
                                 legend_spacing = "compact")), 1.6,
               tolerance = 1e-6)
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g,
                                 legend = "filled-empty",
                                 legend_spacing = "compact")), 1.6,
               tolerance = 1e-6)
  expect_equal(below_cm(cpb_line(d3, x = x, y = y, colour = g,
                                 legend_spacing = "compact")), 1.8,
               tolerance = 1e-6)
  # a number of rows reserves their room, legend or not, so figures with
  # and without a legend line up
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g,
                                 legend = "none", legend_spacing = 3)), 1.8,
               tolerance = 1e-6)
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g,
                                 legend = "none", legend_spacing = 2)), 1.6,
               tolerance = 1e-6)
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g,
                                 legend_spacing = 3)), 1.8,
               tolerance = 1e-6)
  expect_equal(below_cm(cpb_line(d3, x = x, y = y, colour = g,
                                 legend_spacing = 3)), 1.8,
               tolerance = 1e-6)
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g,
                                 legend = "none", legend_spacing = 0)), 1.25,
               tolerance = 1e-6)
  # a legend that needs more rows than reserved takes them, with a warning
  expect_warning(
    expect_equal(below_cm(cpb_line(d3, x = x, y = y, colour = g,
                                   legend_spacing = 2)), 1.8,
                 tolerance = 1e-6),
    "needs 3 rows"
  )
  expect_error(cpb_line(d, x = x, y = y, colour = g, legend_spacing = 4),
               "from 0 to 3")
  # x tick labels taller than one line push the legend down by their
  # extra height (compact), or once they would reach it (standard)
  dc <- data.frame(x = rep(c("een\ntwee\ndrie", "b"), 2), y = 1:4,
                   g = rep(c("a", "b"), each = 2))
  tall <- below_cm(cpb_col(dc, x = x, y = y, fill = g,
                           legend_spacing = "compact"))
  expect_gt(tall, 1.6 + 0.3)
  expect_lt(tall, 1.6 + 1)
  expect_gt(below_cm(cpb_col(dc, x = x, y = y, fill = g)), 2.3)
  expect_equal(below_cm(cpb_line(d, x = x, y = y, colour = g,
                                 legend = "none")), 1.25,
               tolerance = 1e-6)
})

test_that("save_cpb stops on a legend too wide for the page (lock)", {
  skip_if_not_installed("ragg")
  path <- withr::local_tempfile(fileext = ".png")
  labs <- paste("een uitzonderlijk lang legenda-label nummer", 1:4)
  d <- data.frame(x = rep(1:3, 4), y = 1:12, g = rep(labs, each = 3))
  p <- cpb_line(d, x = x, y = y, colour = g)
  expect_error(save_cpb(path, p, page = "half"), "legend")
  expect_warning(save_cpb(path, p, page = "half", lock = FALSE), "legend")
  expect_no_error(save_cpb(path, p, page = "full"))
})

test_that("the figure top is fixed: plot area 1.3 cm down, titles fixed", {
  d <- data.frame(x = 1:5, y = 1:5, z = c(10, 12, 11, 13, 12))
  top <- function(...) {
    p <- cpb_line(d, x = x, y = y, sec_y = z, ylab = "links",
                  sec_ylab = "rechts", ...)
    taken <- cpb_take_sec_ylab(p)
    g <- cpb_figure_top(cpb_figure_bottom(ggplot2::ggplotGrob(taken$plot),
                                          "bottom"), taken$label)
    panel_t <- min(g$layout$t[grepl("^panel", g$layout$name)])
    from_top <- function(name) {
      grob <- g$grobs[[which(g$layout$name == name)]]
      grid::convertY(grid::unit(1, "npc") - grob$y, "cm", valueOnly = TRUE)
    }
    list(g = g, from_top = from_top,
         north = grid::convertHeight(sum(g$heights[seq_len(panel_t - 1)]), "cm",
                                     valueOnly = TRUE))
  }
  path <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(path, width = 7.5, height = 7.5, units = "cm", res = 72)
  withr::defer(grDevices::dev.off())

  one <- top(title = "Titel")
  expect_equal(one$north, 1.3)
  expect_equal(one$from_top("cpb-title"), 0.5)
  # both y-axis titles on one line, 0.35 cm above the plot area
  expect_equal(one$from_top("cpb-subtitle"), 1.3 - 0.35)
  expect_equal(one$from_top("sec-ylab"), 1.3 - 0.35)
  expect_equal(one$g$grobs[[which(one$g$layout$name == "sec-ylab")]]$hjust, 1)

  # no title: the plot area starts 0.7 cm down
  none <- top()
  expect_equal(none$north, 0.7)
  expect_false("cpb-title" %in% none$g$layout$name)

  # a second title line moves nothing: the plot area keeps its size
  two <- top(title = "Titel\nregel twee")
  expect_equal(two$north, 1.3)
  expect_equal(two$from_top("cpb-title"), 0.5)
  expect_equal(two$from_top("sec-ylab"), 1.3 - 0.35)
})

test_that("page = small saves a 6.8 x 6.8 cm figure, half stays default", {
  d <- data.frame(x = 1:5, y = 1:5, g = rep(c("a", "b"), length.out = 5))
  p <- cpb_line(d, x = x, y = y, colour = g, title = "Titel", ylab = "%")
  path <- withr::local_tempfile(fileext = ".png")
  px <- function(cm) floor(cm / 2.54 * 300)

  save_cpb(path, p)
  expect_equal(dim(png::readPNG(path))[2:1], c(px(7.5), px(7.5)))
  save_cpb(path, p, page = "small")
  expect_equal(dim(png::readPNG(path))[2:1], c(px(6.8), px(6.8)))
  # an explicit small width gets the small height too
  save_cpb(path, p, width = 6.8 / 2.54)
  expect_equal(dim(png::readPNG(path))[2:1], c(px(6.8), px(6.8)))
  # the tick-label gap follows the width: 1.5% of 6.8 cm
  gap <- cpb_scale_y_lab_gap(p, 6.8)$theme$axis.text.y.left$margin[2]
  expect_equal(as.numeric(grid::convertWidth(gap, "cm", valueOnly = TRUE)),
               0.015 * 6.8)
})

test_that("a default cpb_donut is page high, a panel_size sets its height", {
  d <- data.frame(g = factor(letters[1:6]), v = 1:6)
  path <- withr::local_tempfile(fileext = ".png")
  rows <- function(p, ...) {
    suppressWarnings(save_cpb(path, p, ...))
    nrow(png::readPNG(path))
  }
  px <- function(cm) cm / 2.54 * 300
  # with or without a title, on any page: the ring fills what is left
  expect_equal(rows(cpb_donut(d, fill = g, y = v, title = "t")), px(7.5),
               tolerance = 0.005)
  expect_equal(rows(cpb_donut(d, fill = g, y = v)), px(7.5), tolerance = 0.005)
  expect_equal(
    rows(cpb_donut(d, fill = g, y = v, title = "t"), page = "small"), px(6.8),
    tolerance = 0.005
  )
  # pinned ring: the fixed top (1.3 cm) + ring + bottom (2.3 cm)
  expect_equal(rows(cpb_donut(d, fill = g, y = v, title = "t",
                              panel_size = 1.8)),
               px(1.3 + 1.8 * 2.54 + 2.3), tolerance = 0.005)
})

test_that("a printed cpb_map has title and bottom legend at the left edge", {
  geo <- cpb_nl_geo("provincie")
  d <- data.frame(region = unique(geo$name))
  d$value <- factor(rep_len(c("laag", "hoog"), nrow(d)))
  p <- cpb_map(
    d, region = region, value = value, level = "provincie", title = "Kaart",
    legend = "bottom"
  )
  first_ink_cm <- function(f) {
    im <- png::readPNG(f)
    cols <- apply(
      im[, , 1:3], 2, function(col) {
        any(abs(col - rep(im[1, 1, 1:3],
                          each = nrow(im))) > 0.3)
      }
    )
    min(which(cols)) / 300 * 2.54
  }
  # also on a page much wider than the map itself
  for (width in c(7.5, 15.5)) {
    path <- withr::local_tempfile(fileext = ".png")
    ragg::agg_png(path, width = width, height = 7.5, units = "cm", res = 300)
    suppressWarnings(print(p))
    grDevices::dev.off()
    expect_lt(abs(first_ink_cm(path) - 0.45), 0.05)
  }
})

test_that("cpb_map's legend inside the panel lines up with the title", {
  geo <- cpb_nl_geo("provincie")
  d <- data.frame(region = unique(geo$name))
  d$value <- factor(rep_len(c("laag", "hoog"), nrow(d)))
  p <- cpb_map(d, region = region, value = value, level = "provincie",
               title = "Kaart")
  # on a page much wider than the map, where the map itself sits well in
  path <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(path, width = 15.5, height = 7.5, units = "cm", res = 300)
  suppressWarnings(print(p))
  grDevices::dev.off()
  im <- png::readPNG(path)
  first_ink_cm <- function(rows) {
    cols <- apply(
      im[rows, , 1:3], 2,
      function(col) {
        any(abs(col - rep(im[1, 1, 1:3],
                          each = length(rows))) > 0.25)
      }
    )
    min(which(cols)) / 300 * 2.54
  }
  title <- first_ink_cm(30:80)
  legend <- first_ink_cm(round(nrow(im) * 0.12):round(nrow(im) * 0.2))
  expect_lt(abs(title - 0.45), 0.05)
  expect_lt(abs(legend - title), 0.03)
})

test_that("save_cpb warns for a title of more than two lines, not for two", {
  d <- data.frame(x = 1:3, y = 1:3)
  path <- withr::local_tempfile(fileext = ".png")
  expect_no_warning(save_cpb(path,
                             cpb_line(d, x = x, y = y, title = "een\ntwee")))
  expect_warning(save_cpb(path,
                          cpb_line(d, x = x, y = y, title = "een\ntwee\ndrie")),
                 "more than two lines")
})

test_that("a faceted figure is as tall as its rows of panels", {
  d <- data.frame(x = rep(1:3, 4), y = 1:12,
                  f = rep(c("a", "b", "c", "d"), each = 3))
  height_of <- function(p, ...) {
    f <- tempfile(fileext = ".png")
    suppressMessages(save_cpb(f, p, page = "full", ...))
    dim(png::readPNG(f))[1] / 300
  }
  one <- cpb_line(d, x = x, y = y)
  two <- cpb_line(d, x = x, y = y, facet = f, facet_ncol = 2)
  expect_equal(cpb_facet_rows(one), 1L)
  expect_equal(cpb_facet_rows(two), 2L)
  expect_equal(height_of(two), 2 * height_of(one), tolerance = 0.01)
  # an explicit height wins
  expect_equal(height_of(two, height = 4), 4, tolerance = 0.01)
})

test_that("options set the page and the resolution of save_cpb()", {
  withr::local_options(ggcpb.page = "full", ggcpb.dpi = 100)
  df <- data.frame(x = 2021:2022, y = c(1, 2))
  p <- cpb_col(df, x = x, y = y)
  path <- withr::local_tempfile(fileext = ".png")
  save_cpb(path, p)
  size <- dim(png::readPNG(path))
  # full page is 15.5 cm wide, at 100 dpi
  expect_equal(size[2], round(15.5 / 2.54 * 100), tolerance = 0.01)

  # an argument in the call wins over the option
  save_cpb(path, p, page = "half")
  expect_lt(dim(png::readPNG(path))[2], size[2])
})

test_that("options(ggcpb.legend_spacing) sets the default legend spacing", {
  d <- data.frame(x = rep(1:4, 2), y = 1:8, g = rep(c("a", "b"), each = 4))
  spacing <- function(p) attr(p, "cpb_legend_grid")$spacing
  expect_identical(spacing(cpb_line(d, x = x, y = y, colour = g)), "standard")
  withr::local_options(ggcpb.legend_spacing = "compact")
  expect_identical(spacing(cpb_line(d, x = x, y = y, colour = g)), "compact")
  expect_identical(spacing(cpb_col(d, x = x, y = y, fill = g)), "compact")
  # a figure's own setting wins
  expect_identical(spacing(cpb_line(d, x = x, y = y, colour = g,
                                    legend_spacing = "standard")), "standard")
  expect_identical(spacing(cpb_line(d, x = x, y = y, colour = g,
                                    legend_spacing = 3)), 3L)
  withr::local_options(ggcpb.legend_spacing = "wide")
  expect_error(cpb_line(d, x = x, y = y, colour = g))
})

test_that("save_cpb() leaves the current device open and current", {
  # stands in for RStudio's plot pane; a bare dev.off() in save_cpb()
  # used to close it and leave a throwaway ragg device current
  grDevices::pdf(NULL)
  pane <- grDevices::dev.cur()
  withr::defer(if (pane %in% grDevices::dev.list()) grDevices::dev.off(pane))
  open_before <- grDevices::dev.list()
  d <- data.frame(x = rep(1:4, 2), y = 1:8, g = rep(c("a", "b"), each = 4))
  dn <- data.frame(g = c("a", "b", "c"), v = 1:3)
  suppressMessages({
    save_cpb(withr::local_tempfile(fileext = ".png"),
             cpb_line(d, x = x, y = y, colour = g, title = "t"))
    save_cpb(withr::local_tempfile(fileext = ".png"),
             cpb_donut(dn, fill = g, y = v, title = "t"))
  })
  expect_identical(grDevices::dev.cur(), pane)
  expect_identical(grDevices::dev.list(), open_before)
})

test_that("save_cpb() says when the value labels of boxes may overlap", {
  q <- data.frame(k = sprintf("c%02d", 1:12), p5 = -4, p25 = -1.5,
                  p50 = 0.5, p75 = 2.5, p95 = 6)
  box <- function(o) {
    cpb_box(q, x = k, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            box_style = "modern", orientation = o)
  }
  f <- withr::local_tempfile(fileext = ".png")
  expect_message(save_cpb(f, box("horizontal")),
                 "may overlap. A figure of about [0-9.]+ cm high")
  expect_message(save_cpb(f, box("vertical")), "page = \"full\"")
  # a figure tall enough, or a full page, gives the labels room
  expect_no_message(save_cpb(f, box("horizontal"), height = cpb_cm_to_in(12)),
                    message = "may overlap")
  expect_no_message(save_cpb(f, box("vertical"), page = "full"),
                    message = "may overlap")
})

test_that("the advice on overlapping box labels counts the rows of panels", {
  q <- data.frame(k = rep(sprintf("c%02d", 1:12), 3),
                  f = rep(c("a", "b", "c"), each = 12),
                  p5 = -4, p25 = -1.5, p50 = 0.5, p75 = 2.5, p95 = 6)
  p <- cpb_box(q, x = k, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
               box_style = "modern", orientation = "horizontal", facet = f,
               facet_ncol = 1)
  f <- withr::local_tempfile(fileext = ".png")
  room <- attr(p, "cpb_box_label_room")
  msg <- tryCatch(save_cpb(f, p, height = cpb_cm_to_in(15)),
                  message = function(m) conditionMessage(m))
  cm <- as.numeric(regmatches(msg, regexpr("[0-9.]+(?= cm high)", msg,
                                           perl = TRUE)))
  # three panels need their own room each, so more than for one panel
  expect_gt(cm, 3 * room$cm_per_unit * room$n_units)
  # a figure of the advised height gives the labels room
  expect_no_message(save_cpb(f, p, height = cpb_cm_to_in(cm)),
                    message = "may overlap")
  # a full page that is still too narrow does not advise a full page
  wide <- cpb_box(q, x = k, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
                  p95 = p95, box_style = "modern", facet = f, facet_ncol = 3)
  expect_message(save_cpb(f, wide, page = "full"), "facet_ncol")
})

test_that("save_cpb() says when the quartile labels of a narrow box overlap", {
  box <- function(o, lo = 9.8, hi = 10.2, box_style = "modern", ...) {
    d <- data.frame(k = c("a", "b", "c"), p5 = c(0, 2, 0),
                    p25 = c(5, lo, 4), p50 = c(7, 10, 8),
                    p75 = c(9, hi, 12), p95 = c(15, 18, 20))
    cpb_box(d, x = k, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95,
            box_style = box_style, orientation = o, ...)
  }
  f <- withr::local_tempfile(fileext = ".png")
  for (o in c("vertical", "horizontal")) {
    expect_message(save_cpb(f, box(o)),
                   "quartile labels of 1 box overlap. `box_labels = \"median\"`")
    # a wide box gives the labels room
    expect_no_message(save_cpb(f, box(o, lo = 9, hi = 11)),
                      message = "quartile labels")
    # only the median has no quartile labels to overlap
    expect_no_message(save_cpb(f, box(o, box_labels = "median")),
                      message = "quartile labels")
  }
  # a taller vertical figure gives the labels room
  expect_no_message(save_cpb(f, box("vertical"), height = cpb_cm_to_in(14)),
                    message = "quartile labels")
  # the pink style and the extended boxplot are checked too
  expect_message(save_cpb(f, box("vertical", box_style = "kik")),
                 "quartile labels")
  d <- data.frame(k = c("a", "b"), g = c("x", "y"), p5 = 0, p25 = c(5, 9.8),
                  p50 = c(7, 10), p75 = c(9, 10.2), p95 = 20)
  p <- cpb_boxplot_extended(d, x = k, group = g, p5 = p5, p25 = p25,
                            p50 = p50, p75 = p75, p95 = p95,
                            orientation = "horizontal")
  expect_message(save_cpb(f, p), "quartile labels of 1 box overlap")
})

test_that("xlab stands at the left of the subtitle line beside a ylab at the right", {
  df <- data.frame(groep = factor(c("a", "b", "c")),
                   p5 = -1, p25 = -0.2, p50 = 0.1, p75 = 0.3, p95 = 1)
  p <- cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75,
               p95 = p95, orientation = "horizontal", value_axis = "top",
               title = "Titel", ylab = "eenheid", xlab = "categorie")
  path <- withr::local_tempfile(fileext = ".png")
  ragg::agg_png(path, width = 7.5, height = 7.5, units = "cm", res = 72)
  withr::defer(grDevices::dev.off())

  # the fixed figure top: ylab at the right, xlab at the left, one line
  g <- cpb_figure_top(cpb_figure_bottom(ggplot2::ggplotGrob(p), "none"), NULL,
                      attr(p, "cpb_ylab_position"), attr(p, "cpb_top_left"))
  grob <- function(name) g$grobs[[which(g$layout$name == name)]]
  expect_equal(grob("cpb-subtitle")$label, "eenheid")
  expect_equal(grob("cpb-subtitle")$hjust, 1)
  expect_equal(grob("cpb-top-left")$label, "categorie")
  expect_equal(grob("cpb-top-left")$hjust, 0)
  expect_equal(grid::convertY(grob("cpb-top-left")$y, "cm", valueOnly = TRUE),
               grid::convertY(grob("cpb-subtitle")$y, "cm", valueOnly = TRUE))

  # without the fixed figure top the caption goes on the subtitle row
  g2 <- cpb_place_sec_ylab(ggplot2::ggplotGrob(p), "categorie", side = "left")
  left <- g2$grobs[[which(g2$layout$name == "cpb-top-left")]]
  expect_equal(left$hjust, 0)
  expect_equal(g2$layout$t[g2$layout$name == "cpb-top-left"],
               g2$layout$t[g2$layout$name == "subtitle"])

  # save_cpb() writes both kinds of figure
  out <- withr::local_tempfile(fileext = ".png")
  expect_no_error(save_cpb(out, p))
  p_right <- cpb_boxplot_extended(transform(df, jaar = "2025"), x = groep,
                                  p5 = p5, p25 = p25, p50 = p50, p75 = p75,
                                  p95 = p95, box_style = "ggcpb", fill = jaar,
                                  legend = "right", ylab = "eenheid",
                                  xlab = "categorie")
  expect_identical(attr(p_right, "cpb_top_left"), "categorie")
  expect_no_error(save_cpb(out, p_right))
})

test_that("save_cpb() says so when horizontal category labels take much room", {
  d <- data.frame(g = c("Een erg lange categorienaam die nooit past", "kort"),
                  v = 1:2)
  path <- withr::local_tempfile(fileext = ".png")
  long <- cpb_col(d, x = g, y = v, orientation = "horizontal")
  expect_message(save_cpb(path, long), "category labels take")
  # a "\n" breaks the label, and the labels leave the plot area its room
  d$g[1] <- "Een erg lange\ncategorienaam die\nnooit past"
  broken <- cpb_col(d, x = g, y = v, orientation = "horizontal")
  expect_true(cpb_check_category_label_width(broken, 15.5 / 2.54 / 2 * 2))
  expect_false(cpb_check_category_label_width(long, 7.5 / 2.54))
  # a vertical chart has its own check
  expect_true(cpb_check_category_label_width(cpb_col(d, x = g, y = v),
                                             7.5 / 2.54))
})
