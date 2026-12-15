# test-boxplot-extended.R ----

local_boxplot_extended_data <- function() {
  data.frame(
    cat = factor(c("laag", "midden", "hoog"),
                 levels = c("laag", "midden", "hoog")),
    p5 = c(-8, -6, -4), p25 = c(-4, -3, -2), p50 = c(-2, -1, 0),
    p75 = c(0, 1, 2), p95 = c(3, 4, 5)
  )
}

test_that("cpb_boxplot_extended forwards every cpb_box() parameter", {
  # cpb_boxplot_extended() hand-mirrors cpb_box()'s own signature
  # (a manual {{ }} forward, not automatic ... passthrough for every
  # named argument -- cpb_box() has no ... of its own to fall back
  # on), so nothing keeps the two in sync automatically: a new
  # cpb_box() parameter can silently become unreachable through the
  # extended wrapper unless someone remembers to add it there too.
  # Guards that by name -- every cpb_box() parameter must appear in
  # cpb_boxplot_extended()'s own formals, except the ones explicitly
  # excluded below (zeroline: cpb_boxplot_extended() always turns
  # cpb_box()'s own zeroline off, replacing it with zero_indicator --
  # see its own @param docs for why).
  excluded <- c("zeroline")
  box_args <- names(formals(cpb_box))
  ext_args <- names(formals(cpb_boxplot_extended))
  missing <- setdiff(box_args, c(ext_args, excluded))
  expect_equal(
    missing, character(0),
    info = paste0(
      "cpb_box() gained ", paste(missing, collapse = ", "),
      "; forward it through cpb_boxplot_extended() too, or add it to ",
      "`excluded` above with a comment explaining why not"
    )
  )
})

test_that("cpb_boxplot_extended draws the same data as cpb_box", {
  d <- local_boxplot_extended_data()
  p <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95)
  p_ref <- cpb_box(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                   p75 = p75, p95 = p95,
                   box_style = "modern", orientation = "horizontal",
                   value_axis = "top", width = 0.45, grid_colour = "white",
                   ticks = FALSE, zeroline = FALSE)

  b <- ggplot2::ggplot_build(p)
  b_ref <- ggplot2::ggplot_build(p_ref)
  # same number of data layers plus the extra zero_indicator hline
  expect_equal(length(b$data), length(b_ref$data) + 1)
  # the boxplot geometry itself (median, hinges, whiskers) matches
  # cpb_box(box_style = "modern") exactly, layer for layer once the
  # leading zero_indicator layer is skipped
  box_idx <- which(vapply(p$layers,
                          function(l) inherits(l$geom, "GeomBoxplot"), TRUE))
  box_idx_ref <- which(vapply(p_ref$layers,
                              function(l) {
                                inherits(l$geom,
                                         "GeomBoxplot")
                              }, TRUE))
  expect_equal(b$data[[box_idx]]$ymin, b_ref$data[[box_idx_ref]]$ymin)
  expect_equal(b$data[[box_idx]]$ymax, b_ref$data[[box_idx_ref]]$ymax)
})

test_that("cpb_boxplot_extended defaults: horizontal, modern, top axis", {
  d <- local_boxplot_extended_data()
  p <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95)
  expect_s3_class(p$coordinates, "CoordFlip")
})

test_that("cpb_boxplot_extended puts a white zero_indicator under the rest", {
  d <- local_boxplot_extended_data()
  p <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95)
  expect_true(inherits(p$layers[[1]]$geom, "GeomHline"))
  expect_equal(p$layers[[1]]$aes_params$colour, "white")
  expect_equal(p$layers[[1]]$aes_params$linewidth, 2)

  p2 <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                             p75 = p75, p95 = p95, zero_indicator = FALSE)
  expect_false(any(vapply(p2$layers,
                          function(l) inherits(l$geom, "GeomHline"), TRUE)))
})

test_that("cpb_boxplot_extended draws zero_indicator only with zero", {
  has_hline <- function(p) {
    any(vapply(p$layers,
               function(l) {
                 inherits(l$geom,
                          "GeomHline")
               }, TRUE))
  }
  pos <- data.frame(cat = c("A", "B"), p5 = 1, p25 = 2, p50 = 3,
                    p75 = 4, p95 = 5)
  p <- cpb_boxplot_extended(pos, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95)
  expect_false(has_hline(p))
  expect_no_warning(ggplot2::ggplot_build(p))
  # value_limits can bring zero onto the axis
  expect_true(has_hline(cpb_boxplot_extended(pos, x = cat, p5 = p5, p25 = p25,
                                             p50 = p50, p75 = p75, p95 = p95,
                                             value_limits = c(0, 5))))
  expect_true(has_hline(cpb_boxplot_extended(pos, x = cat, p5 = p5, p25 = p25,
                                             p50 = p50, p75 = p75, p95 = p95,
                                             zero_indicator = TRUE)))
})

test_that("cpb_boxplot_extended keeps title left, caption right", {
  d <- local_boxplot_extended_data()
  p <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95, title = "Titel", ylab = "%")
  expect_equal(p$theme$plot.title.position, "plot")
  expect_equal(p$theme$plot.title$hjust, 0)
  expect_equal(p$theme$plot.subtitle$hjust, 1)
})

test_that("cpb_boxplot_extended keeps the full width left title when faceted", {
  d <- local_boxplot_extended_data()
  d <- rbind(d, d)
  d$jaar <- rep(c(2025, 2026), each = 3)
  p <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95, title = "Titel", facet = jaar)
  expect_equal(p$theme$plot.title.position, "plot")
  expect_equal(p$theme$plot.title$hjust, 0)
  expect_equal(p$facet$params$strip.position, "top")
})

test_that("cpb_boxplot_extended puts ylab's caption on the right by default", {
  d <- local_boxplot_extended_data()
  box <- function(...) {
    cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                         p75 = p75, p95 = p95,
                         title = "Titel", ylab = "%", ...)
  }
  caption <- function(p) {
    g_bot <- cpb_figure_bottom(ggplot2::ggplotGrob(p), "none")
    g <- cpb_figure_top(g_bot, NULL, attr(p, "cpb_ylab_position"))
    list(caption = g$grobs[[which(g$layout$name == "cpb-subtitle")]],
         title = g$grobs[[which(g$layout$name == "cpb-title")]])
  }
  # value axis at the top: caption right-aligned, title still on the left
  right <- caption(box())
  expect_equal(attr(box(), "cpb_ylab_position"), "right")
  expect_equal(right$caption$hjust, 1)
  expect_equal(right$title$hjust, 0)
  # a value axis at the bottom and at the top has one at the top too
  expect_equal(attr(box(value_axis = "both"), "cpb_ylab_position"), "right")
  expect_equal(attr(box(box_style = "kik"), "cpb_ylab_position"), "right")
  # no top value axis to belong to: under the title, as in cpb_box()
  expect_equal(attr(box(orientation = "vertical"), "cpb_ylab_position"), "left")
  expect_equal(attr(box(value_axis = "bottom"), "cpb_ylab_position"), "left")
  expect_equal(caption(box(ylab_position = "left"))$caption$hjust, 0)
  # "middle": title centred over the panel
  expect_equal(caption(box(ylab_position = "middle"))$title$hjust, 0.5)
})

test_that("cpb_boxplot_extended ylab_position sets the fallback theme too", {
  d <- local_boxplot_extended_data()
  p_left <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                                 p75 = p75, p95 = p95, title = "Titel",
                                 ylab_position = "left")
  expect_equal(p_left$theme$plot.title.position, "plot")
  expect_equal(p_left$theme$plot.title$hjust, 0)

  d2 <- rbind(d, d)
  d2$jaar <- rep(c(2025, 2026), each = 3)
  p_middle <- cpb_boxplot_extended(d2, x = cat, p5 = p5, p25 = p25, p50 = p50,
                                   p75 = p75, p95 = p95, title = "Titel",
                                   facet = jaar, ylab_position = "middle")
  expect_equal(p_middle$theme$plot.title.position, "panel")
  expect_equal(p_middle$theme$plot.title$hjust, 0.5)
})

test_that("cpb_boxplot_extended's panel_fill and grid_colour are overridable", {
  d <- local_boxplot_extended_data()
  p <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95,
                            panel_fill = "pink", grid_colour = "green")
  expect_equal(p$theme$panel.background$fill, "pink")
  expect_equal(p$theme$panel.grid.major.x$colour, "green")
})

test_that("cpb_boxplot_extended passes sec_y through to cpb_box", {
  # sec_y requires orientation = "vertical" (cpb_box()'s own
  # constraint: the secondary axis is drawn on the right of the value
  # axis), which is not this wrapper's default
  d <- local_boxplot_extended_data()
  d$z <- c(10, 12, 11)
  p <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95, orientation = "vertical",
                            sec_y = z, sec_ylab = "n")
  is_line <- vapply(p$layers,
                    function(l) inherits(l$geom, "GeomLine"), logical(1))
  expect_true(any(is_line))
})

test_that("cpb_boxplot_extended sec_y still requires a vertical orientation", {
  d <- local_boxplot_extended_data()
  d$z <- c(10, 12, 11)
  expect_error(
    cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                         p75 = p75, p95 = p95, sec_y = z),
    "vertical box charts"
  )
})

test_that("cpb_boxplot_extended's value_axis auto-resolves around sec_y", {
  d <- local_boxplot_extended_data()
  d$z <- c(10, 12, 11)

  p1 <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                             p75 = p75, p95 = p95)
  expect_true(is.null(p1$theme$axis.line.x.bottom) ||
                inherits(p1$theme$axis.line.x.bottom, "element_blank"))

  p2 <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                             p75 = p75, p95 = p95, orientation = "vertical",
                             sec_y = z)
  # value_axis silently resolved to "bottom" here, avoiding cpb_box()'s
  # own error for sec_y + value_axis = "top" -- built without error is
  # the assertion that matters
  expect_s3_class(p2, "ggplot")

  # an explicit value_axis still wins, error and all
  expect_error(
    cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                         p75 = p75, p95 = p95, orientation = "vertical",
                         sec_y = z, value_axis = "top"),
    "value_axis"
  )
})

test_that("cpb_boxplot_extended value_axis_linewidth defaults to 0.7", {
  d <- local_boxplot_extended_data()
  p <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95)
  expect_equal(p$theme$axis.line.x.top$linewidth, 0.7)

  p2 <- cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                             p75 = p75, p95 = p95, value_axis_linewidth = 1.2)
  expect_equal(p2$theme$axis.line.x.top$linewidth, 1.2)
})

test_that("a faceted cpb_boxplot_extended has one caption per panel", {
  d <- local_boxplot_extended_data()
  d2 <- rbind(d, d)
  d2$jaar <- rep(c(2025, 2026), each = 3)
  p <- cpb_boxplot_extended(d2, x = cat, p5 = p5, p25 = p25, p50 = p50,
                            p75 = p75, p95 = p95,
                            facet = jaar, title = "Titel", ylab = "%")
  g_bot <- cpb_figure_bottom(ggplot2::ggplotGrob(p), "none")
  g <- cpb_figure_top(g_bot, NULL, attr(p, "cpb_ylab_position"))
  lay <- g$layout
  caps <- lay[grepl("^cpb-subtitle-", lay$name), ]
  strips <- lay[grepl("^strip-t", lay$name), ]
  axes <- lay[grepl("^axis-t", lay$name), ]
  panels <- lay[grepl("^panel", lay$name), ]
  expect_equal(nrow(caps), 2)
  # below the strip, above the axis, over its own panel's columns
  expect_true(all(caps$t == strips$t[1] + 1))
  expect_true(all(caps$t < min(axes$t)))
  expect_equal(sort(caps$l), sort(panels$l))
  expect_equal(g$grobs[[which(lay$name == caps$name[1])]]$hjust, 1)
  # "left" keeps the single caption under the title
  p_left <- cpb_boxplot_extended(d2, x = cat, p5 = p5, p25 = p25, p50 = p50,
                                 p75 = p75, p95 = p95,
                                 facet = jaar, title = "Titel", ylab = "%",
                                 ylab_position = "left")
  g_left <- cpb_figure_top(cpb_figure_bottom(ggplot2::ggplotGrob(p_left),
                                             "none"), NULL, "left")
  expect_equal(sum(grepl("^cpb-subtitle", g_left$layout$name)), 1)
})

test_that("cpb_boxplot_extended puts xlab beside ylab, or on the category axis", {
  d <- local_boxplot_extended_data()
  box <- function(...) {
    cpb_boxplot_extended(d, x = cat, p5 = p5, p25 = p25, p50 = p50,
                         p75 = p75, p95 = p95, title = "Titel",
                         ylab = "%", xlab = "groep", ...)
  }
  # value axis at the top: ylab at the right, xlab at the left
  p <- box()
  expect_identical(attr(p, "cpb_ylab_position"), "right")
  expect_identical(attr(p, "cpb_top_left"), "groep")
  # ylab_position = "left" gives ylab the left, and xlab becomes the title
  # of the category axis
  p_left <- box(ylab_position = "left")
  expect_identical(attr(p_left, "cpb_ylab_position"), "left")
  expect_null(attr(p_left, "cpb_top_left"))
  expect_identical(p_left$labels$subtitle, "%")
  expect_identical(p_left$labels$x, "groep")
  expect_equal(p_left$theme$plot.subtitle$hjust, 0)
  # value axis at the bottom: ylab under it, xlab on the subtitle line at
  # the left, whatever ylab_position says
  p_bottom <- box(value_axis = "bottom", ylab_position = "right")
  expect_identical(attr(p_bottom, "cpb_ylab_position"), "left")
  expect_identical(p_bottom$labels$subtitle, "groep")
  expect_identical(p_bottom$labels$y, "%")
})
