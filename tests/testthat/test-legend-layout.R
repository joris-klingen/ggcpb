# test-legend-layout.R ----
#
# The flush-left bottom legend must sit in one fixed spot, independent
# of chart type, category-label width, legend-label length and the
# number of legend items. The original hand-rolled CPB scripts used
# panel-relative coordinates (legend.position = c(x, y)) and even
# computed a label-length correction ("legend_x = 0.2 - max_label_len *
# 0.027", see references/code/reference_plot_snippets.R) because the
# panel edge moves with the category labels. flush_legend anchors the
# legend to the *plot* edge instead, which nothing inside the panel can
# move. These tests render real PNGs and check the pixels.

# Every plot below maps a series to the CPB primary blue
# (colour 6, #005faf) that ends up as the *first* (top-left) legend entry. The
# legend is the fixed legend grid (see cpb_figure_bottom()): its first row is
# centred 1.3 cm above the figure's bottom edge, further
# entries go below it (3 per column) and then into new columns to the
# right. In-panel marks are always indented past the category/axis
# labels and sit above the legend, while the legend key sits at the
# plot margin, so the leftmost blue pixel in the rendered image IS the
# legend key's left edge, and the lowest blue pixel is that key's
# bottom edge.
legend_key_px <- function(p, width = 4, height = 4, dpi = 96) {
  f <- withr::local_tempfile(fileext = ".png", .local_envir = parent.frame())
  ragg::agg_png(f, width = width, height = height, units = "in", res = dpi)
  print(p)
  grDevices::dev.off()
  img <- png::readPNG(f)
  blue <- img[, , 1] < 0.25 & img[, , 3] > 0.5 & img[, , 3] > img[, , 1] + 0.3
  expect_true(any(blue))  # sanity: the blue key must exist
  bottom <- max(which(apply(blue, 1, any)))
  list(
    left       = min(which(apply(blue, 2, any))),
    bottom     = bottom,
    # distance from the image's bottom edge, comparable across canvas sizes
    bottom_off = nrow(img) - bottom
  )
}

# left plot margin (0.45 cm) and legend key height/width
# (0.25/0.30 cm) in pixels at the 96 dpi the tests render at
margin_px <- 0.45 / 2.54 * 96
key_h_px  <- 0.25 / 2.54 * 96
key_w_px  <- 0.30 / 2.54 * 96
# bottom edge of a first-row rect key: row centre 1.3 cm above the
# figure's bottom edge, key 0.8 x 0.315 cm tall
key_bottom_px <- (1.3 - 0.8 * 0.315 / 2) / 2.54 * 96

test_that("flush legend lands on one pixel across types and labels", {
  skip_if_not_installed("ragg")
  skip_if_not_installed("png")
  skip_if_not_installed("withr")

  short2 <- data.frame(
    x = rep(c("a", "b"), each = 2),
    g = rep(c("s1", "s2"), 2),
    y = c(1, 2, 3, 4)
  )
  # long category labels move the panel edge; long legend labels widen
  # the legend entries; neither may move the key
  long_cats <- data.frame(
    x = rep(c("een hele lange categorienaam (1,4 mln hh)",
              "nog een veel langere categorienaam"), each = 2),
    g = rep(c("een uitzonderlijk lang legenda-label", "kort"), 2),
    y = c(10, 20, 30, 40)
  )
  five <- data.frame(
    x = rep(c("a", "b"), each = 5),
    g = rep(paste("serie", 1:5), 2),
    y = rep(1:5, 2)
  )
  box_df <- data.frame(x = c("a", "b"), g = c("s1", "s2"),
                       p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5)

  # reverse_legend = FALSE keeps the blue first level as the *first*
  # legend entry in every variant, so the lowest blue pixel is comparable
  rect_variants <- list(
    col_vertical   = cpb_col(short2, x = x, y = y, fill = g, position = "dodge",
                             reverse_legend = FALSE, colour_index = c(6, 2),
                             title = "t"),
    col_horizontal = cpb_col(long_cats, x = x, y = y, fill = g,
                             position = "dodge",
                             orientation = "horizontal", reverse_legend = FALSE,
                             colour_index = c(6, 2), title = "t"),
    col_five       = cpb_col(five, x = x, y = y, fill = g, position = "dodge",
                             reverse_legend = FALSE,
                             colour_index = c(6, 2, 3, 4, 5), title = "t"),
    box            = cpb_box(box_df,
                             x = x, p5 = p5, p25 = p25, p50 = p50,
                             p75 = p75, p95 = p95,
                             fill = g, reverse_legend = FALSE,
                             colour_index = c(6, 2), title = "t")
  )
  # line keys draw a stroke centred in the key, so their lowest blue
  # pixel sits ~half a key above the rect variants'; they are compared
  # within their own family
  line_variants <- list(
    line_short = cpb_line(short2, x = as.integer(factor(x)), y = y, colour = g,
                          colour_index = c(6, 2), reverse_legend = FALSE,
                          title = "t"),
    line_long  = cpb_line(long_cats, x = as.integer(factor(x)),
                          y = y, colour = g,
                          colour_index = c(6, 2), reverse_legend = FALSE,
                          title = "t")
  )

  rect_pos <- lapply(rect_variants, legend_key_px)
  line_pos <- lapply(line_variants, legend_key_px)

  rect_lefts <- vapply(rect_pos, `[[`, numeric(1), "left")
  line_lefts <- vapply(line_pos, `[[`, numeric(1), "left")
  rect_bottoms <- vapply(rect_pos, `[[`, numeric(1), "bottom")
  line_bottoms <- vapply(line_pos, `[[`, numeric(1), "bottom")

  # one solid left-justified spot per glyph family: rect keys paint
  # their box edge at the plot margin; line keys are the same anchored
  # box, but the stroke end may antialias up to 2 px further in
  # (the exact offset varies with the ragg/ggplot2 version)
  expect_lte(diff(range(rect_lefts)), 1)
  expect_lte(abs(mean(rect_lefts) - margin_px), 2)
  expect_lte(diff(range(line_lefts)), 1)
  expect_gte(min(line_lefts), min(rect_lefts) - 1)
  expect_lte(max(line_lefts), max(rect_lefts) + 2)

  # one solid spot: the first key row is identical whether the legend
  # holds 2 or 5 items, per glyph family ...
  expect_lte(diff(range(rect_bottoms)), 2)
  expect_lte(abs(mean(vapply(rect_pos,
                             `[[`, numeric(1), "bottom_off")) - key_bottom_px),
             2)
  expect_lte(diff(range(line_bottoms)), 2)
  # ... and the families differ by at most half a key (the stroke
  # centring), i.e. the legend *block* itself is anchored
  expect_lte(abs(mean(rect_bottoms) - mean(line_bottoms)), key_h_px / 2 + 2)
})

test_that("legend key pixel is fixed across label length and item count", {
  skip_if_not_installed("ragg")
  skip_if_not_installed("png")
  skip_if_not_installed("withr")

  # label-length sweep: 1-character labels up to labels longer than the
  # panel is wide, plus a multi-line label (the blue *first* entry
  # keeps a single-line label so its key row stays the reference point)
  lab_sets <- list(
    tiny      = c("a", "b"),
    medium    = c("koopkracht", "inflatie"),
    long      = c("mediane koopkrachtontwikkeling van huishoudens",
                  "gemiddelde contractloonstijging in de marktsector"),
    multiline = c("s1", "een legenda-label\nover twee regels")
  )
  lab_variants <- lapply(lab_sets, function(labs) {
    df <- data.frame(
      x = rep(c("a", "b"), each = 2),
      g = factor(rep(labs, 2), levels = labs),
      y = 1:4
    )
    cpb_col(df, x = x, y = y, fill = g, position = "dodge",
            reverse_legend = FALSE, colour_index = c(6, 2), title = "t")
  })

  # item-count sweep: 1 up to 8 legend entries; blue stays the first
  # level, i.e. the first (top-left) legend entry
  counts <- c(1, 2, 3, 5, 8)
  count_variants <- lapply(counts, function(n) {
    labs <- paste("serie", seq_len(n))
    df <- data.frame(
      x = rep(c("a", "b"), each = n),
      g = factor(rep(labs, 2), levels = labs),
      y = rep(seq_len(n), 2)
    )
    cpb_col(df, x = x, y = y, fill = g, position = "dodge",
            reverse_legend = FALSE,
            colour_index = c(6, 2, 3, 4, 5, 1, 7, 8)[seq_len(n)], title = "t")
  })
  names(count_variants) <- paste0("n", counts)

  pos <- lapply(c(lab_variants, count_variants), legend_key_px)
  lefts   <- vapply(pos, `[[`, numeric(1), "left")
  bottoms <- vapply(pos, `[[`, numeric(1), "bottom_off")

  expect_lte(diff(range(lefts)), 1)
  expect_lte(abs(mean(lefts) - margin_px), 2)
  # the first key row must not move when labels grow or entries are
  # added: added entries go below it (3 per column), then right
  expect_lte(diff(range(bottoms)), 2)
  expect_lte(abs(mean(bottoms) - key_bottom_px), 2)
})

test_that("legend key pixel is invariant to chart type", {
  skip_if_not_installed("ragg")
  skip_if_not_installed("png")
  skip_if_not_installed("withr")

  cat2 <- data.frame(
    x = rep(c("a", "b"), each = 2),
    g = factor(rep(c("s1", "s2"), 2), levels = c("s1", "s2")),
    y = 1:4
  )
  num2 <- data.frame(
    x = rep(2015:2020, each = 2),
    g = factor(rep(c("s1", "s2"), 6), levels = c("s1", "s2")),
    y = c(1, 2, 2, 3, 3, 3, 4, 5, 4, 6, 5, 7)
  )
  hist_df <- data.frame(
    v = rep(c(1, 2, 2, 3, 3, 4, 4, 4, 5, 6), 2),
    g = factor(rep(c("s1", "s2"), each = 10), levels = c("s1", "s2"))
  )
  box_df <- data.frame(x = c("a", "b"), g = c("s1", "s2"),
                       p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5)

  # rect keys: their leftmost/lowest blue pixel is the key's own corner
  rect_variants <- list(
    col_dodge      = cpb_col(cat2, x = x, y = y, fill = g, position = "dodge",
                             reverse_legend = TRUE,
                             colour_index = c(6, 2), title = "t"),
    col_stack      = cpb_col(cat2, x = x, y = y, fill = g, position = "stack",
                             reverse_legend = TRUE,
                             colour_index = c(6, 2), title = "t"),
    col_horizontal = cpb_col(cat2, x = x, y = y, fill = g, position = "dodge",
                             orientation = "horizontal", reverse_legend = TRUE,
                             colour_index = c(6, 2), title = "t"),
    area           = cpb_area(num2, x = x, y = y, fill = g,
                              reverse_legend = TRUE,
                              colour_index = c(6, 2), title = "t"),
    hist           = cpb_hist(hist_df, x = v, fill = g, binwidth = 1,
                              reverse_legend = TRUE,
                              colour_index = c(6, 2), title = "t"),
    box            = cpb_box(box_df,
                             x = x, p5 = p5, p25 = p25, p50 = p50,
                             p75 = p75, p95 = p95,
                             fill = g, reverse_legend = TRUE,
                             colour_index = c(6, 2), title = "t"),
    col_facet      = cpb_col(transform(cat2,
                                       f = rep(c("paneel 1", "paneel 2"), 2)),
                             x = x, y = y, fill = g, position = "dodge",
                             reverse_legend = TRUE,
                             facet = f, colour_index = c(6, 2), title = "t")
  )
  # line keys: stroke centred in the key box, so bottoms sit ~half a
  # key higher than rect bottoms
  line_variants <- list(
    line = cpb_line(num2, x = x, y = y, colour = g,
                    colour_index = c(6, 2), reverse_legend = TRUE, title = "t")
  )
  # point keys: the point is centred in the key box in *both*
  # directions, so neither its left nor its bottom pixel is the box edge
  point_variants <- list(
    scatter = cpb_scatter(num2, x = x, y = y, colour = g,
                          colour_index = c(6, 2), reverse_legend = TRUE,
                          title = "t")
  )

  rect_pos  <- lapply(rect_variants, legend_key_px)
  line_pos  <- lapply(line_variants, legend_key_px)
  point_pos <- lapply(point_variants, legend_key_px)

  rect_lefts <- vapply(rect_pos, `[[`, numeric(1), "left")
  line_left  <- line_pos$line$left
  expect_lte(diff(range(rect_lefts)), 1)
  expect_lte(abs(mean(rect_lefts) - margin_px), 2)
  # line key: same anchored box, stroke-end antialiasing allows 2 px
  expect_gte(line_left, min(rect_lefts) - 1)
  expect_lte(line_left, max(rect_lefts) + 2)

  rect_bottoms <- vapply(rect_pos, `[[`, numeric(1), "bottom_off")
  expect_lte(diff(range(rect_bottoms)), 2)
  # line key: same anchored key box, stroke centring explains the shift
  expect_lte(abs(line_pos$line$bottom_off - mean(rect_bottoms)),
             key_h_px / 2 + 2)

  # scatter key: the point must fall inside the same anchored key box
  expect_gte(point_pos$scatter$left, mean(rect_lefts) - 1)
  expect_lte(point_pos$scatter$left, mean(rect_lefts) + key_w_px + 1)
  expect_gte(point_pos$scatter$bottom_off, mean(rect_bottoms) - 1)
  expect_lte(point_pos$scatter$bottom_off, mean(rect_bottoms) + key_h_px + 1)
})

test_that("legend key pixel is fixed across canvas size and titles", {
  skip_if_not_installed("ragg")
  skip_if_not_installed("png")
  skip_if_not_installed("withr")

  df <- data.frame(
    x = rep(c("a", "b"), each = 2),
    g = factor(rep(c("s1", "s2"), 2), levels = c("s1", "s2")),
    y = 1:4
  )
  mk <- function(...) {
    cpb_col(df, x = x, y = y, fill = g, position = "dodge",
            colour_index = c(6, 2), ...)
  }

  # everything above/around the panel may change, the key may not
  ann_variants <- list(
    plain          = mk(),
    title          = mk(title = "titel"),
    title_ylab = mk(title = "titel", ylab = "mln euro"),
    title_xlab = mk(title = "titel", xlab = "inkomensgroep"),
    everything = mk(title = "een titel die over de volle breedte doorloopt",
                    ylab = "% van het beschikbaar inkomen",
                    xlab = "huishoudtype")
  )
  ann_pos <- lapply(ann_variants, legend_key_px)

  ann_lefts   <- vapply(ann_pos, `[[`, numeric(1), "left")
  ann_bottoms <- vapply(ann_pos, `[[`, numeric(1), "bottom_off")
  expect_lte(diff(range(ann_lefts)), 1)
  expect_lte(abs(mean(ann_lefts) - margin_px), 2)
  expect_lte(diff(range(ann_bottoms)), 2)

  # canvas sizes: the CPB half/full page widths and an off-grid size;
  # margins are absolute, so left and bottom offsets are size-invariant
  sizes <- list(half = c(2.98, 2.98), full = c(5.96, 2.98),
                tall = c(2.98, 4.5), square = c(4, 4))
  size_pos <- lapply(sizes, function(wh) {
    legend_key_px(mk(title = "titel"), width = wh[1], height = wh[2])
  })
  size_lefts   <- vapply(size_pos, `[[`, numeric(1), "left")
  size_bottoms <- vapply(size_pos, `[[`, numeric(1), "bottom_off")
  expect_lte(diff(range(size_lefts)), 1)
  expect_lte(abs(mean(size_lefts) - margin_px), 2)
  expect_lte(diff(range(size_bottoms)), 2)
})

test_that("legend_ncol lays the keys out in columns and keeps reverse_legend", {
  d <- data.frame(x = rep(1:4, 6), y = seq_len(24) / 24,
                  g = rep(letters[1:6], each = 4))
  params <- function(p,
                     aes) {
    ggplot2::ggplot_build(p)$plot$guides$get_params(aes)
  }

  # every wrapper takes the argument, on whichever aesthetic it keys on
  expect_equal(params(cpb_line(d, x, y, colour = g, legend_ncol = 2),
                      "colour")$ncol, 2)
  expect_equal(params(cpb_col(d, x, y, fill = g, legend_ncol = 2),
                      "fill")$ncol, 2)
  expect_equal(params(cpb_area(d, x, y, fill = g, legend_ncol = 3),
                      "fill")$ncol, 3)
  expect_equal(params(cpb_scatter(d, x, y, colour = g, legend_ncol = 2),
                      "colour")$ncol, 2)
  expect_equal(params(cpb_dot(d, x, y, lower = y, upper = y, colour = g,
                              legend_ncol = 2), "colour")$ncol, 2)

  # the default sets no ncol: cpb_figure_bottom() lays it out 3 per column
  expect_null(params(cpb_line(d, x, y, colour = g), "colour")$ncol)

  # the two settings share a guide, so neither drops the other
  both <- params(cpb_col(d, x, y, fill = g, legend_ncol = 2,
                         reverse_legend = TRUE), "fill")
  expect_equal(both$ncol, 2)
  expect_true(both$reverse)

  # a numeric colour draws a colourbar, which takes neither setting
  num <- d
  num$n <- seq_len(24)
  expect_s3_class(cpb_scatter(num, x, y, colour = n, legend_ncol = 2), "ggplot")
})

test_that("a level with no observations still gets a coloured legend glyph", {
  # ggplot2 blanks the key of any level absent from the layer data, which
  # leaves a labelled but swatch-less row once drop = FALSE keeps empty
  # classes in the legend (as binned cpb_cut() classes routinely are).
  lv <- c("z", "a", "b", "c", "d")          # "z" carries no observations
  d <- data.frame(x = rep(1:4, 4), y = runif(16, 1, 4),
                  g = factor(rep(c("a", "b", "c", "d"), each = 4), levels = lv))
  lightest <- cpb_pal("blues")(5)[1]

  drawn <- function(p) {
    f <- withr::local_tempfile(fileext = ".png")
    suppressMessages(ggplot2::ggsave(f, p, width = 4, height = 2.6, dpi = 150,
                                     device = ragg::agg_png))
    im <- png::readPNG(f)[, , 1:3]
    hex <- toupper(apply(im, c(1, 2),
                         function(q) grDevices::rgb(q[1], q[2], q[3])))
    any(hex == toupper(lightest))
  }
  blues <- function(p) {
    suppressMessages(
      p + scale_fill_cpb_d(palette = "blues", drop = FALSE) +
        scale_colour_cpb_d(palette = "blues", drop = FALSE)
    )
  }

  expect_true(drawn(blues(cpb_col(d, x, y, fill = g))))
  expect_true(drawn(blues(cpb_area(d, x, y, fill = g))))
  expect_true(drawn(blues(cpb_line(d, x, y, colour = g))))
  expect_true(drawn(blues(cpb_scatter(d, x, y, colour = g))))
  expect_true(drawn(blues(cpb_dot(d, x, y, lower = y, upper = y, colour = g))))
})

test_that("cpb_col keeps the legend order unless reverse_legend is TRUE", {
  d <- data.frame(x = rep(c("a", "b"), 2), g = rep(c("s1", "s2"), each = 2),
                  y = 1:4)
  rev_of <- function(...) {
    cpb_col(d, x = x, y = y, fill = g, ...)$guides$guides$fill$params$reverse
  }
  expect_false(isTRUE(rev_of()))
  expect_false(isTRUE(rev_of(position = "stack")))
  expect_true(isTRUE(rev_of(position = "stack", reverse_legend = TRUE)))
})

test_that("legend_spacing sets the room below the plot area", {
  skip_if_not_installed("ragg")
  skip_if_not_installed("png")
  skip_if_not_installed("withr")

  mk <- function(n, ...) {
    labs <- paste("serie", seq_len(n))
    df <- data.frame(x = rep(c("a", "b"), each = n),
                     g = factor(rep(labs, 2), levels = labs),
                     y = rep(seq_len(n), 2))
    cpb_col(df, x = x, y = y, fill = g, position = "dodge",
            colour_index = c(6, 2, 3)[seq_len(n)], title = "t", ...)
  }
  off <- function(p) legend_key_px(p)$bottom_off
  # "standard" (default): the fixed 2.3 cm, whatever the
  # number of rows
  expect_lte(abs(off(mk(2)) - key_bottom_px), 2)
  expect_lte(abs(off(mk(3)) - key_bottom_px), 2)
  # "compact": the first row centred 0.8 cm below the plot area, which
  # ends 1.6 cm (1.8 cm for 3 rows) above the bottom edge; keys 0.8 x
  # 0.355 cm
  compact <- function(south) (south - 0.8 - 0.8 * 0.355 / 2) / 2.54 * 96
  expect_lte(abs(off(mk(2, legend_spacing = "compact")) - compact(1.6)), 2)
  expect_lte(abs(off(mk(3, legend_spacing = "compact")) - compact(1.8)), 2)
  expect_error(mk(2, legend_spacing = "wide"))
  expect_warning(mk(3, legend_nrow = 4), "capped at 3")
})

test_that("a compact legend is centred vertically in its room", {
  skip_if_not_installed("ragg")
  skip_if_not_installed("png")
  skip_if_not_installed("withr")

  mk <- function(n, spacing = "compact") {
    labs <- paste("serie", seq_len(n))
    df <- data.frame(x = rep(c("a", "b"), each = n),
                     g = factor(rep(labs, 2), levels = labs),
                     y = rep(seq_len(n), 2))
    cpb_col(df, x = x, y = y, fill = g, position = "dodge",
            colour_index = c(6, 2, 3)[seq_len(n)], title = "t",
            legend_spacing = spacing)
  }
  off <- function(p) legend_key_px(p)$bottom_off
  line_px <- 0.355 / 2.54 * 96
  # one item sits half a row lower than the first of two rows ...
  expect_lte(abs(off(mk(2)) - off(mk(1)) - line_px / 2), 2)
  # ... and one item in the room of 3 rows sits a full row lower
  expect_lte(abs(off(mk(1, 3)) -
                   (off(mk(3)) - line_px)), 2)
})

test_that("group names under the category labels keep clear of the legend", {
  skip_if_not_installed("ragg")
  skip_if_not_installed("png")
  skip_if_not_installed("withr")

  one <- data.frame(cat = c("Leeftijd", "Geslacht", "Hard", "Werk"),
                    grp = rep(c("Achtergrond", "Percepties"), each = 2),
                    y = c(3.5, 0.4, 2.9, -2.0))
  two <- one
  two$cat[1] <- "Leeftijd in\njaren"
  mk <- function(d, ...) {
    cpb_col(d, x = cat, y = y, group = grp, fill = grp,
            colour_index = c(6, 2), title = "t", ...)
  }
  below <- function(p) attr(p, "cpb_legend_grid")$below_cm
  # the vertical chart sets the bottom of its group names, lower for
  # labels of two lines, and the others set none
  expect_gt(below(mk(two)), below(mk(one)))
  expect_equal(below(cpb_col(one, x = cat, y = y)), 0)
  expect_equal(below(mk(one, orientation = "horizontal")), 0)

  # the room below the plot area, in cm
  south_cm <- function(p, below_cm = below(p)) {
    g <- ggplot2::ggplotGrob(p)
    grid <- attr(p, "cpb_legend_grid")
    grid$below_cm <- below_cm
    g <- cpb_figure_bottom(g, attr(p, "cpb_legend"), grid)
    grid::convertHeight(g$heights[nrow(g)], "cm", valueOnly = TRUE)
  }
  # one line at 7 pt leaves room enough, so nothing moves
  expect_equal(south_cm(mk(one)), south_cm(mk(one), 0))
  # two lines push the plot area up, at 10 pt too
  expect_gt(south_cm(mk(two)), south_cm(mk(two), 0))
  p10 <- mk(one, axis_text_size = 10)
  expect_gt(south_cm(p10), south_cm(p10, 0))
  # without a legend or an x-title nothing sits below the names
  p_none <- mk(two, legend = "none")
  expect_equal(south_cm(p_none), south_cm(p_none, 0))

  # the legend keeps its place on the page
  expect_lte(abs(legend_key_px(mk(two))$bottom_off -
                   legend_key_px(mk(one))$bottom_off), 1)
})
