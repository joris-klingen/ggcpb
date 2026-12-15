# save.R ----
#
# Figure export helper. Width is strict and tied to the CPB page format
# (half or full page); height defaults to the CPB report height but has
# a "presentation" preset and can always be overridden explicitly.

# Draws a wrapper's plot the way save_cpb() lays it out (see
# cpb_print_exact()). Three things are exact only in a saved file. Two of
# them set the size of the figure itself: a cpb_donut() ring pinned with
# panel_size, and the height of a cpb_map(). The third is the caption of
# the secondary axis (sec_ylab), which print() places approximately when
# the figure has no row for it (see cpb_print_exact()). For these a warning
# says the printed figure is an approximation.
#
# The warning is given once per session for each such feature, because
# every donut and map carries these attributes.
#' @export
print.cpb_plot <- function(x, newpage = is.null(vp), vp = NULL, ...) {
  draw_error <- NULL
  drawn <- isTRUE(tryCatch(
    cpb_print_exact(x, newpage, vp),
    error = function(e) {
      draw_error <<- conditionMessage(e)
      FALSE
    }
  ))

  features <- c(
    # A ring that fills the figure is drawn exactly. A pinned ring may
    # not fit the size print() happens to land on.
    if (is.numeric(attr(x, "cpb_panel_size"))) {
      "a fixed panel size (cpb_donut())"
    },
    if (!drawn && !is.null(attr(x, "cpb_sec_ylab"))) {
      "a secondary-axis caption (sec_ylab)"
    },
    if (!is.null(attr(x, "cpb_map_aspect"))) {
      "a geographic aspect fit (cpb_map())"
    }
  )
  if (length(features)) {
    rlang::warn(
      paste0(
        "ggcpb: this plot has ", paste(features, collapse = " and "),
        ", which only render(s) exactly when written out through ",
        "save_cpb() -- a bare print() (this one included) shows an ",
        "approximate placement instead."
      ),
      .frequency = "once",
      .frequency_id = paste("cpb_plot_approx_print",
                            paste(features, collapse = "|"))
    )
  }
  # An error here means print() and save_cpb() disagree. print() does not
  # draw an approximation instead, as that hides the bug
  if (!is.null(draw_error)) {
    stop(
      "ggcpb: drawing this plot's fixed figure layout failed (", draw_error,
      "). This looks like a bug, please report it.", call. = FALSE
    )
  }
  cpb_check_house_font(x, once = TRUE)
  if (drawn) {
    ggplot2::set_last_plot(x)
    return(invisible(x))
  }
  NextMethod()
}

# The number of rows of panels of a faceted plot, 1 without facets.
# @noRd
cpb_facet_rows <- function(plot) {
  if (inherits(plot$facet, "FacetNull")) return(1L)
  rows <- tryCatch(
    max(ggplot2::ggplot_build(plot)$layout$layout$ROW),
    error = function(e) 1L
  )
  if (!is.finite(rows) || rows < 1) 1L else as.integer(rows)
}

# Draws x the way save_cpb() does (tick-label gap, right axis margin,
# fixed figure top and bottom, sec_ylab), at whatever size print()
# lands on. `newpage` and `vp` work as in ggplot2's print().
# @return TRUE if drawn. FALSE if sec_ylab had no row to go on, in
#   which case the caller falls back to the approximate placeholder.
# @noRd
cpb_print_exact <- function(x, newpage = TRUE, vp = NULL) {
  if (newpage) grid::grid.newpage()
  if (!is.null(vp)) {
    if (is.character(vp)) grid::seekViewport(vp) else grid::pushViewport(vp)
    on.exit(grid::upViewport())
  }
  x <- cpb_scale_y_lab_gap(x,
                           grid::convertWidth(grid::unit(1, "npc"), "cm",
                                              valueOnly = TRUE))
  taken <- cpb_take_sec_ylab(x)
  # cpb_donut()'s square panel, sized as save_cpb() does: left to
  # ggplot2, the title and legend would be centred around it instead
  # of sitting at the figure's edges
  panel_size <- attr(x, "cpb_panel_size")
  fill_panel <- identical(panel_size, "fill")
  size_in <- c(grid::convertWidth(grid::unit(1, "npc"), "in", valueOnly = TRUE),
               grid::convertHeight(grid::unit(1, "npc"), "in",
                                   valueOnly = TRUE))
  # cpb_map()'s panel has a fixed shape too
  map_aspect <- attr(x, "cpb_map_aspect")
  if (is.null(panel_size) && !is.null(map_aspect)) {
    panel_size <- cpb_map_panel_size(taken$plot, map_aspect,
                                     size_in[1], size_in[2])
  }
  g <- if (is.null(panel_size)) {
    ggplot2::ggplotGrob(taken$plot)
  } else {
    cpb_fix_panel_size(taken$plot, if (fill_panel) 1.8 else panel_size,
                       size_in[1], size_in[2])
  }
  if (!is.null(map_aspect)) g <- cpb_map_legend_left(g)
  mirrored <- cpb_mirror_sec_axis_margin(g)
  if (!is.null(mirrored)) g <- mirrored
  bottom <- cpb_figure_bottom(g, attr(x, "cpb_legend"),
                              attr(x, "cpb_legend_grid"))
  if (!is.null(bottom)) {
    # the fixed top places sec_ylab itself
    g <- cpb_figure_top(bottom, taken$label, attr(x, "cpb_ylab_position"),
                        attr(x, "cpb_top_left"))
    if (fill_panel) g <- cpb_fill_panel(g, size_in[2])
  } else {
    if (!is.null(taken$label)) {
      g <- cpb_place_sec_ylab(g, taken$label)
      if (is.null(g)) return(FALSE)
    }
    if (!is.null(attr(x, "cpb_top_left"))) {
      g <- cpb_place_sec_ylab(g, attr(x, "cpb_top_left"), side = "left")
      if (is.null(g)) return(FALSE)
    }
  }
  grid::grid.draw(g)
  TRUE
}

# The tick-label gap is 1.5% of the figure width. theme_cpb() sets the
# half-page gap. It is rescaled to `width_cm` only on a plot that still
# has that gap, so a plot without theme_cpb() keeps its own.
# @noRd
cpb_scale_y_lab_gap <- function(plot, width_cm) {
  el <- plot$theme$axis.text.y.left
  if (!inherits(el, "element_text") || length(el$margin) != 4) return(plot)
  have <- grid::convertWidth(el$margin[2], "cm", valueOnly = TRUE)
  half <- cpb_page_width_cm[["half"]]
  if (!isTRUE(all.equal(have, cpb_y_lab_gap_cm(half)))) return(plot)
  gap_cm <- cpb_y_lab_gap_cm(width_cm)
  # room kept for a group name wider than the category labels
  left_cm <- grid::convertWidth(el$margin[4], "cm", valueOnly = TRUE)
  # the bold group names of a horizontal chart end where the labels do. Each
  # name is a new layer with the same place and a grob with the new gap
  for (k in seq_along(plot$layers)) {
    layer <- plot$layers[[k]]
    grob <- layer$geom_params$grob
    if (inherits(layer$geom, "GeomCustomAnn") && isTRUE(attr(grob, "cpb_heading"))) {
      grob$x <- grid::unit(0, "npc") - grid::unit(gap_cm, "cm")
      attr(grob, "cpb_heading") <- TRUE
      new_layer <- ggplot2::annotation_custom(
        grob, xmin = layer$geom_params$xmin, xmax = layer$geom_params$xmax,
        ymin = layer$geom_params$ymin, ymax = layer$geom_params$ymax
      )
      # a name that stands in some panels only keeps its data with the panels
      if (is.data.frame(layer$data) && ncol(layer$data) > 1L) {
        new_layer$data <- layer$data
      }
      plot$layers[[k]] <- new_layer
    }
  }
  plot + ggplot2::theme(
    axis.text.y.left  = ggplot2::element_text(
      margin = ggplot2::margin(r = gap_cm, l = left_cm, unit = "cm"),
      inherit.blank = TRUE
    ),
    axis.text.y.right = ggplot2::element_text(
      margin = ggplot2::margin(l = gap_cm, unit = "cm"), inherit.blank = TRUE
    )
  )
}

# ggplot2 sizes the panel from whatever room is left after title and
# legend take what they need -- usually right, but it makes the data
# area grow or shrink with title/legend length. cpb_donut() instead
# wants its ring pinned to a fixed size regardless, with chrome that
# doesn't fit overflowing rather than shrinking it.
#
# The panel is the only "null" (elastic) cell in the plot's gtable --
# the grid of rows/columns ggplot2 lays a plot out into; every other
# cell is already an absolute size via theme_cpb(). A "null" unit only
# resolves to a real number against a specific grid.layout() at a given
# size -- read alone it's just zero. So this pushes the same viewport
# save_cpb() would render into, then reads each column/row back one at
# a time (all at once would resolve them against each other, not the
# viewport), freezing title/legend at their normal size before the
# panel cell gets overridden.
#
# @param plot A ggplot object.
# @param size Panel size in inches: a single number for a square panel
#   (coord_polar() is aspect-locked, so this is what cpb_donut() uses),
#   or `c(width, height)`.
# @param page_width,page_height The size (inches) the plot would
#   otherwise have been saved at -- what every other cell's size gets
#   resolved against.
# @return A gtable with its panel cell(s) fixed to `size`, and every
#   other cell frozen to what it would be at `page_width`/`page_height`.
# @noRd
# Closes the device just opened -- by its number, not whichever device
# is current by then -- and makes `prev` current again. A bare dev.off()
# could close the RStudio plot pane instead and leave a throwaway file
# device current, so later plots vanish into it.
# @return A function to call (from on.exit()) that does so.
# @noRd
cpb_device_closer <- function(prev) {
  opened <- grDevices::dev.cur()
  function() {
    if (opened %in% grDevices::dev.list()) grDevices::dev.off(opened)
    if (prev %in% grDevices::dev.list()) grDevices::dev.set(prev)
    invisible(NULL)
  }
}

cpb_resolve_gtable_units <- function(g, page_width, page_height) {
  tmp <- tempfile(fileext = ".png")
  on.exit(unlink(tmp))
  prev <- grDevices::dev.cur()
  ragg::agg_png(tmp, width = page_width, height = page_height,
                units = "in", res = 72)
  close_device <- cpb_device_closer(prev)
  on.exit(close_device(), add = TRUE)

  grid::pushViewport(grid::viewport(
    layout = grid::grid.layout(
      nrow = nrow(g), ncol = ncol(g), widths = g$widths, heights = g$heights
    )
  ))
  g$widths <- grid::unit(vapply(seq_len(ncol(g)), function(i) {
    grid::pushViewport(grid::viewport(layout.pos.row = 1, layout.pos.col = i))
    on.exit(grid::popViewport())
    grid::convertWidth(grid::unit(1, "npc"), "in", valueOnly = TRUE)
  }, numeric(1)), "in")
  g$heights <- grid::unit(vapply(seq_len(nrow(g)), function(i) {
    grid::pushViewport(grid::viewport(layout.pos.row = i, layout.pos.col = 1))
    on.exit(grid::popViewport())
    grid::convertHeight(grid::unit(1, "npc"), "in", valueOnly = TRUE)
  }, numeric(1)), "in")
  grid::popViewport()
  # the measuring device is a whole number of pixels, a fraction short
  # of the page: the panel (the elastic cell) takes that back, so the
  # table is exactly page-sized again
  panel <- which(grepl("^panel", g$layout$name))[1]
  if (!is.na(panel)) {
    inches <- function(u, convert) convert(u, "in", valueOnly = TRUE)
    col <- g$layout$l[panel]
    row <- g$layout$t[panel]
    g$widths[col] <- g$widths[col] +
      grid::unit(page_width - sum(inches(g$widths, grid::convertWidth)), "in")
    g$heights[row] <- g$heights[row] +
      grid::unit(page_height - sum(inches(g$heights,
                                          grid::convertHeight)), "in")
  }
  g
}

cpb_fix_panel_size <- function(plot, size, page_width, page_height) {
  size <- rep_len(size, 2)
  g <- ggplot2::ggplotGrob(plot)
  g <- cpb_resolve_gtable_units(g, page_width, page_height)

  panel <- which(g$layout$name == "panel")
  if (length(panel) == 0) {
    stop("save_cpb(): `panel_size` was given but no \"panel\" cell was ",
      "found in the plot's layout.",
      call. = FALSE
    )
  }
  panel_col <- unique(g$layout$l[panel])
  panel_row <- unique(g$layout$t[panel])
  old_w <- grid::convertWidth(g$widths[panel_col], "in", valueOnly = TRUE)
  old_h <- grid::convertHeight(g$heights[panel_row], "in", valueOnly = TRUE)

  g$widths[panel_col] <- grid::unit(size[[1]], "in")
  g$heights[panel_row] <- grid::unit(size[[2]], "in")

  # Title/subtitle/legend span the plot's full width (theme_cpb() sets
  # plot.title.position = "plot"), so resizing the panel's own
  # column/row directly would narrow them too. Instead the size
  # difference is split between the axis gutter cells flanking the
  # panel (normally near-empty, since a donut turns its axes off) --
  # this centres the fixed-size panel without touching anyone else's
  # span. If the panel needs to grow and there's no gutter left to take
  # from, cpb_ggsave_grob() reports the extra room needed.
  cpb_grow_flank <- function(units, idx, delta, convert) {
    if (length(idx) != 1) return(units)
    cur <- convert(units[idx], "in", valueOnly = TRUE)
    units[idx] <- grid::unit(max(cur + delta, 0), "in")
    units
  }
  g$widths <- cpb_grow_flank(
    g$widths, g$layout$l[g$layout$name == "axis-l"],
    (old_w - size[[1]]) / 2, grid::convertWidth
  )
  g$widths <- cpb_grow_flank(
    g$widths, g$layout$l[g$layout$name == "axis-r"],
    (old_w - size[[1]]) / 2, grid::convertWidth
  )
  g$heights <- cpb_grow_flank(
    g$heights, g$layout$t[g$layout$name == "axis-t"],
    (old_h - size[[2]]) / 2, grid::convertHeight
  )
  g$heights <- cpb_grow_flank(
    g$heights, g$layout$t[g$layout$name == "axis-b"],
    (old_h - size[[2]]) / 2, grid::convertHeight
  )
  g
}

# sec_ylab (see cpb_add_sec_ylab() in wrappers.R) is drawn twice: once
# approximately, as an annotate() layer, so a bare print()/knitr
# display still shows *something*; here save_cpb() lifts that
# placeholder back out and draws an exact replacement
# (cpb_add_sec_ylab_grob()) against the plot's actual rendered gtable
# instead of a build-time guess.
# @return A list with the (possibly unchanged) `plot` and the `label`
#   to re-draw exactly, or `label = NULL` when there was nothing to do.
# @noRd
cpb_take_sec_ylab <- function(plot) {
  info <- attr(plot, "cpb_sec_ylab")
  if (is.null(info)) {
    return(list(plot = plot, label = NULL))
  }
  # matched by identity, not stored position -- a caller who reorders
  # plot$layers afterward (e.g. to draw something underneath
  # everything) would otherwise delete the wrong layer instead of this
  # caption's own placeholder (see cpb_add_sec_ylab() in wrappers.R)
  idx <- which(vapply(plot$layers, identical, logical(1), y = info$layer_obj))
  if (length(idx) == 1) {
    plot$layers[[idx]] <- NULL
  }
  list(plot = plot, label = info$label)
}

# Places sec_ylab on a plot without the fixed figure top, which is a
# plot whose legend is not at the bottom (cpb_figure_top() places it
# otherwise). It goes on the subtitle row, the row of ylab's caption,
# right-aligned 0.45 cm from the figure's right edge and top-anchored
# like theme_cpb()'s plot.subtitle. With side = "left" it places the
# caption at the left of that row instead, 0.45 cm from the left edge.
#
# It spans the whole table, so it works before the gtable's elastic
# units are resolved to an output size.
# @return The gtable with the caption added, or NULL if there's no
#   "subtitle" row.
# @noRd
cpb_place_sec_ylab <- function(g, label, side = "right") {
  subtitle_idx <- which(g$layout$name == "subtitle")
  if (length(subtitle_idx) != 1) return(NULL)
  row <- g$layout$t[subtitle_idx]
  # styled like the subtitle (ylab's caption) it sits next to
  subtitle <- cpb_find_grob(g$grobs[[subtitle_idx]], "text")
  if (is.null(subtitle)) return(NULL)

  margin <- grid::unit(cpb_labels_margin_cm, "cm")
  left <- side == "left"
  grob <- grid::textGrob(
    label, x = if (left) margin else grid::unit(1, "npc") - margin,
    y = grid::unit(1, "npc"), hjust = if (left) 0 else 1, vjust = 1,
    gp = subtitle$gp
  )
  gtable::gtable_add_grob(g, grob, t = row, l = 1, r = ncol(g), clip = "off",
                          name = if (left) "cpb-top-left" else "sec-ylab")
}

# With a right axis the right margin is as wide as the left one, so the
# panel ends as far from the right edge as it starts from the left,
# whatever width the right tick labels need (wider ones run into the
# 0.45 cm edge margin).
# @return The gtable with its outer right margin set to mirror the left
#   side, or NULL when it has no right axis.
# @noRd
cpb_mirror_sec_axis_margin <- function(g) {
  is_axis_r <- grepl("^axis-r", g$layout$name) &
    !vapply(g$grobs, inherits, logical(1), what = "zeroGrob")
  if (!any(is_axis_r)) return(NULL)
  is_panel <- grepl("^panel", g$layout$name)
  first <- min(g$layout$l[is_panel])
  last <- max(g$layout$r[is_panel])
  n <- ncol(g)
  right <- sum(g$widths[(last + 1):(n - 1)])
  g$widths[n] <- sum(g$widths[seq_len(first - 1)]) - right
  g
}

# The keys and label texts of a bottom guide box, in legend order (guides
# top to bottom, keys column by column), as one list. A right axis's
# item goes in the same list as the left axis's. A legend title
# (legend_title) comes back as attribute "title". NULL when there is no
# legend. NA when it can't be read as plain key/label pairs (a colour
# bar, two titles), which then keeps ggplot2's own layout.
# @noRd
cpb_legend_items <- function(guide_box) {
  if (!inherits(guide_box, "gtable")) return(NULL)
  is_guide <- guide_box$layout$name == "guides" &
    !vapply(guide_box$grobs, inherits, logical(1), what = "zeroGrob")
  if (!any(is_guide)) return(NULL)
  ord <- order(guide_box$layout$t[is_guide], guide_box$layout$l[is_guide])
  items <- list()
  title <- NULL
  for (gd in guide_box$grobs[is_guide][ord]) {
    if (!inherits(gd, "gtable")) return(NA)
    lay <- gd$layout
    nonzero <- !vapply(gd$grobs, inherits, logical(1), what = "zeroGrob")
    title_i <- which(grepl("^title", lay$name) & nonzero)
    if (length(title_i)) {
      if (!is.null(title)) return(NA)
      title <- cpb_find_grob(gd$grobs[[title_i[1]]], "text")
      if (is.null(title)) return(NA)
    }
    is_key <- grepl("^key-", lay$name)
    is_label <- grepl("^label-", lay$name)
    if (!any(is_key) || !any(is_label)) return(NA)
    cells <- unique(lay[is_key, c("t", "l")])
    cells <- cells[order(cells$l, cells$t), , drop = FALSE]
    for (i in seq_len(nrow(cells))) {
      in_cell <- which(is_key & lay$t == cells$t[i] & lay$l == cells$l[i])
      label_i <- which(is_label & lay$t == cells$t[i] & lay$l > cells$l[i])
      if (!length(label_i)) return(NA)
      text <- cpb_find_grob(gd$grobs[[label_i[which.min(lay$l[label_i])]]],
                            "text")
      if (is.null(text)) return(NA)
      items[[length(items) + 1]] <- list(
        key = grid::gTree(
          children = do.call(grid::gList,
                             gd$grobs[in_cell[order(lay$z[in_cell])]])
        ),
        label = text$label, gp = text$gp
      )
    }
  }
  if (!is.null(title)) attr(items, "title") <- list(label = title$label,
                                                    gp = title$gp)
  items
}

# The legend grid: `rows` items per column, filled column by column, from the
# top-left corner (`x`, `y`): symbol, a gap, the label, and a fixed gap before
# the next column. `line` is one row's height. Returns the grob with its
# total width as attribute "cpb_width".
# @noRd
cpb_legend_grid <- function(items, rows, x, y,
                            line = cpb_legend_spacings$compact$line) {
  cm <- function(v) grid::unit(v, "cm")
  sym <- cpb_legend_symbol_cm(line)
  col_of <- (seq_along(items) - 1) %/% rows
  label_w <- lapply(items,
                    function(it) {
                      grid::grobWidth(grid::textGrob(it$label,
                                                     gp = it$gp))
                    })
  col_w <- lapply(sort(unique(col_of)), function(k) {
    cm(sym[["width"]] + cpb_legend_symbol_txt_cm) +
      max(do.call(grid::unit.c, label_w[col_of == k]))
  })
  col_x <- list(x)
  for (k in seq_along(col_w)[-1]) {
    col_x[[k]] <- col_x[[k - 1]] + col_w[[k - 1]] + cm(cpb_legend_column_cm)
  }
  children <- list()
  for (i in seq_along(items)) {
    cx <- col_x[[col_of[i] + 1]]
    cy <- y - cm(((i - 1) %% rows + 0.5) * line)
    children <- c(children, list(
      grid::gTree(
        children = grid::gList(items[[i]]$key),
        vp = grid::viewport(
          x = cx, y = cy, width = cm(sym[["width"]]),
          height = cm(sym[["height"]]),
          just = c("left", "centre")
        )
      ),
      grid::textGrob(items[[i]]$label, x = cx +
                       cm(sym[["width"]] + cpb_legend_symbol_txt_cm),
                     y = cy, hjust = 0, vjust = 0.5, gp = items[[i]]$gp)
    ))
  }
  grob <- grid::gTree(children = do.call(grid::gList, children),
                      name = "cpb-legend")
  attr(grob, "cpb_width") <- sum(do.call(grid::unit.c, col_w)) +
    cm((length(col_w) - 1) * cpb_legend_column_cm)
  grob
}

# The fixed figure bottom. The plot area ends a fixed distance above the
# figure's bottom edge, whatever sits below it: 1.25 cm without a
# legend, otherwise as set by the legend spacing (cpb_legend_spacings,
# picked by `legend_grid$spacing`): by default 2.3 cm ("compact": 1.6
# cm, or 1.8 cm for a legend of 3 rows). The x-title is centred 0.6 cm
# below the plot area and right-aligned 0.45 cm from the figure's right
# edge. The legend is laid out on the legend grid (cpb_legend_grid()),
# its first row centred 1.3 cm above the bottom edge by default (0.8 cm
# below the plot area with "compact"). A caption is drawn as a
# footnote, bottom right. X tick labels taller than one line (wrapped
# or rotated) push the x-title down, and the legend as far as needed to
# keep it 0.18 cm below them. The group names under the labels
# (`legend_grid$below_cm`) do the same. The legend keeps its place on the
# page and the plot area moves up.
# `legend` is the wrapper's legend argument: "bottom", "none", or
# "filled-empty" (the legend's space kept, but empty). Facet strips
# below the plot area push all of it down by their own height. NULL for
# any other legend position, which keeps ggplot2's own layout.
# @return The gtable, with the legend's width as attribute
#   "cpb_legend_width" (a unit) when a legend was drawn.
# @noRd
cpb_figure_bottom <- function(g, legend, legend_grid = NULL) {
  if (!is.character(legend) ||
        !legend %in% c("bottom", "none", "filled-empty")) return(NULL)
  cm <- function(v) grid::unit(v, "cm")
  zero <- vapply(g$grobs, inherits, logical(1), what = "zeroGrob")
  panel_b <- max(g$layout$b[grepl("^panel", g$layout$name)])
  below <- (panel_b + 1):nrow(g)

  box_i <- which(g$layout$name == "guide-box-bottom")
  items <- if (identical(legend, "bottom") && length(box_i)) {
    cpb_legend_items(g$grobs[[box_i]])
  } else {
    NULL
  }
  has_legend <- !is.null(items) || identical(legend, "filled-empty")
  spacing <- cpb_legend_spacing_arg(
    if (is.null(legend_grid$spacing)) "standard" else legend_grid$spacing
  )
  # a number of rows reserves their compact room, legend or not
  reserve <- if (is.numeric(spacing)) spacing else NULL
  spacing <- cpb_legend_spacings[[if (is.null(reserve)) spacing else
                                    "compact"]]
  title <- if (is.list(items)) attr(items, "title") else NULL
  # legend_nrow, else enough rows for legend_ncol columns, else 3; a
  # legend title takes the first row, leaving at most 2 for the items
  rows <- if (!is.null(legend_grid$nrow)) {
    legend_grid$nrow
  } else if (!is.null(legend_grid$ncol) && is.list(items)) {
    ceiling(length(items) / legend_grid$ncol)
  } else {
    cpb_legend_per_column
  }
  rows <- max(1, min(rows, cpb_legend_per_column - !is.null(title)))
  # the rows the legend fills: an empty legend keeps the room of 2 (or
  # of legend_nrow), one that keeps ggplot2's own layout that of 3
  used <- if (is.list(items)) {
    min(rows, length(items)) + !is.null(title)
  } else if (identical(items, NA)) {
    cpb_legend_per_column
  } else {
    min(rows, if (is.null(legend_grid$nrow)) 2 else legend_grid$nrow)
  }
  if (!has_legend) used <- 0
  drawn <- used
  if (!is.null(reserve)) {
    if (used > reserve) {
      warning("The legend needs ", used, " rows, more than `legend_spacing = ",
              reserve, "` reserves, so the plot area no longer lines up ",
              "with figures that use that setting.", call. = FALSE)
    }
    used <- max(used, reserve)
  }
  south <- if (used > 0) {
    spacing$south[min(used, cpb_legend_per_column)]
  } else {
    cpb_margin_south_no_legend_cm
  }
  total <- cm(south)

  # Keep only the rows holding tick labels or facet strips. The
  # x-title, legend and caption are redrawn at fixed positions below.
  single_row <- g$layout$t == g$layout$b
  kept <- vapply(below, function(r) {
    any(single_row & g$layout$t == r & !zero &
          grepl("^(axis-b|strip-b)", g$layout$name))
  }, logical(1))
  strips <- vapply(below, function(r) {
    any(single_row & g$layout$t == r & !zero & grepl("^strip-b", g$layout$name))
  }, logical(1))
  strip_h <- if (any(strips)) sum(g$heights[below[strips]]) else cm(0)
  last <- nrow(g)
  for (r in below[!kept & below != last]) g$heights[r] <- cm(0)
  kept_h <- if (any(kept[below != last])) {
    sum(g$heights[below[kept & below != last]])
  } else {
    cm(0)
  }
  # x tick labels taller than one line (wrapped, rotated) push the
  # x-title down by their extra height, and the legend as far as it
  # takes to keep 0.18 cm between the labels and the legend keys.
  # The legend keeps its place on the page and the plot area moves up.
  # The group names under the labels (legend_grid$below_cm) push the legend
  # and an x-title the same way.
  axis_rows <- below[kept & !strips & below != last]
  axis_h <- if (length(axis_rows)) sum(g$heights[axis_rows]) else cm(0)
  text_h <- axis_h
  below_cm <- legend_grid$below_cm
  if (is.numeric(below_cm) && length(below_cm) == 1 && below_cm > 0) {
    text_h <- max(axis_h, cm(below_cm))
  }
  # an x-title with text, as a blank one only keeps its line
  xlab_i <- which(g$layout$name == "xlab-b")
  xlab_text <- if (length(xlab_i) && !zero[xlab_i[1]]) {
    cpb_find_grob(g$grobs[[xlab_i[1]]], "text")
  }
  has_xlab <- !is.null(xlab_text) &&
    any(nzchar(trimws(as.character(xlab_text$label))))
  xlab_shift <- max(cm(0), (if (has_xlab) text_h else axis_h) -
                      cm(cpb_x_lab_line_cm))
  key_top <- spacing$top - cpb_legend_symbol_cm(spacing$line)[["height"]] / 2
  shift <- if (used > 0) {
    max(cm(0), text_h - cm(key_top - cpb_x_lab_legend_gap_cm))
  } else {
    xlab_shift
  }
  g$heights[last] <- max(cm(0), total + shift + strip_h - kept_h)

  region <- function(g, grob, name) {
    gtable::gtable_add_grob(g, grob, t = panel_b + 1, b = last, l = 1,
                            r = ncol(g),
                            clip = "off", name = name)
  }

  if (length(xlab_i) && !zero[xlab_i]) {
    text <- cpb_find_grob(g$grobs[[xlab_i]], "text")
    g$grobs[[xlab_i]] <- ggplot2::zeroGrob()
    if (!is.null(text)) {
      g <- region(
        g,
        grid::textGrob(
          text$label, x = grid::unit(1, "npc") - cm(cpb_labels_margin_cm),
          y = grid::unit(1, "npc") - cm(cpb_x_title_cm) - strip_h -
            xlab_shift,
          hjust = 1, vjust = 0.5, gp = text$gp
        ),
        "cpb-xlab"
      )
    }
  }

  caption_i <- which(g$layout$name == "caption")
  if (length(caption_i) && !zero[caption_i]) {
    text <- cpb_find_grob(g$grobs[[caption_i]], "text")
    g$grobs[[caption_i]] <- ggplot2::zeroGrob()
    if (!is.null(text)) {
      g <- region(
        g,
        grid::textGrob(
          text$label, x = grid::unit(1, "npc") - cm(cpb_footnote_cm[["x"]]),
          y = cm(cpb_footnote_cm[["y"]]), hjust = 1, vjust = 0.5,
          gp = grid::gpar(
            fontface = "italic", fontsize = cpb_font_pt * cpb_footnote_size,
            col = "black", fontfamily = cpb_font_family()
          )
        ),
        "cpb-caption"
      )
    }
  }

  if (length(box_i)) {
    box <- g$grobs[[box_i]]
    g$grobs[[box_i]] <- ggplot2::zeroGrob()
    x <- cm(cpb_labels_margin_cm)
    line <- spacing$line
    # "compact" centres the legend vertically in the room of its rows, at
    # least 2: a single row sits halfway the 2 rows, clear of the axis
    centre <- if (identical(spacing, cpb_legend_spacings$compact)) {
      (max(2, used) - drawn) * line / 2
    } else {
      0
    }
    y <- grid::unit(1, "npc") - cm(spacing$top - line / 2 + centre) -
      strip_h - shift
    if (is.list(items) && length(items)) {
      if (!is.null(title)) {
        g <- region(
          g,
          grid::textGrob(
            title$label, x = x, y = y - cm(line / 2),
            hjust = 0, vjust = 0.5, gp = title$gp
          ),
          "cpb-legend-title"
        )
        y <- y - cm(line)
      }
      grid_grob <- cpb_legend_grid(items, rows, x, y, line)
      legend_width <- attr(grid_grob, "cpb_width")
      if (!is.null(title)) {
        title_width <- grid::grobWidth(grid::textGrob(title$label,
                                                      gp = title$gp))
        legend_width <- max(legend_width, title_width)
      }
      attr(g, "cpb_legend_width") <- legend_width
      g <- region(g, grid_grob, "cpb-legend")
    } else if (identical(items, NA)) {
      g <- region(
        g,
        grid::gTree(
          children = grid::gList(box),
          vp = grid::viewport(
            x = x, y = y, width = grid::grobWidth(box),
            height = grid::grobHeight(box),
            just = c("left", "top")
          )
        ),
        "cpb-legend"
      )
      attr(g, "cpb_legend_width") <- grid::grobWidth(box)
    }
  }
  g
}

# The fixed figure top. The plot area starts 1.3 cm (0.7 cm without a
# title) below the figure's top edge, whatever sits above it. The title
# is centred 0.5 cm below that edge. ylab's caption (the subtitle) and
# `sec_ylab`, the right axis's, are centred 0.35 cm above the plot
# area, 0.45 cm from the figure's left and right edges. Facet strips
# and a top axis stay directly above the plot area. A title of two
# lines is centred on the same spot, so nothing below it moves and the
# plot area keeps its size. Two lines just fit above the y-axis titles,
# a third runs into them.
# `position` is cpb_boxplot_extended()'s ylab_position. "right" puts
# ylab's caption at the right edge. "middle" puts it at the panel's
# left edge, with the title centred over the panel. With facet strips
# above the panels, "right" gives every panel its own caption, on a
# line between its strip and its axis.
# `top_left` is the caption at the left of the subtitle line when ylab's
# caption stands at the right (see cpb_axis_labs() in wrappers.R).
# @noRd
cpb_figure_top <- function(g, sec_ylab = NULL, position = "left",
                           top_left = NULL) {
  if (is.null(position)) position <- "left"
  cm <- function(v) grid::unit(v, "cm")
  zero <- vapply(g$grobs, inherits, logical(1), what = "zeroGrob")
  above <- seq_len(min(g$layout$t[grepl("^panel", g$layout$name)]) - 1)

  # the title's and subtitle's own text (and style), lifted off the table
  take <- function(name) {
    i <- which(g$layout$name == name)
    if (length(i) != 1 || zero[i]) return(NULL)
    cpb_find_grob(g$grobs[[i]], "text")
  }
  title <- take("title")
  subtitle <- take("subtitle")
  for (name in c("title", "subtitle")) {
    i <- which(g$layout$name == name)
    if (length(i) == 1 && !zero[i]) g$grobs[[i]] <- ggplot2::zeroGrob()
  }
  has_title <- !is.null(title) && any(nzchar(title$label))

  north <- if (has_title) cpb_margin_north_cm else cpb_margin_north_no_title_cm

  # keep only the rows holding facet strips or a top axis
  single_row <- g$layout$t == g$layout$b
  kept <- vapply(above, function(r) {
    any(single_row & g$layout$t == r & !zero &
          grepl("^(axis-t|strip-t)", g$layout$name))
  }, logical(1))
  for (r in above[!kept]) g$heights[r] <- cm(0)
  g$heights[1] <- cm(north)

  # `cols` are the table columns `x` is measured in, by default the
  # whole figure
  add <- function(g, label, gp, x, y_cm, hjust, name, cols = c(1, ncol(g))) {
    gtable::gtable_add_grob(g, grid::textGrob(
      label, x = x, y = grid::unit(1, "npc") - cm(y_cm), hjust = hjust,
      vjust = 0.5, gp = gp
    ), t = 1, b = 1, l = cols[1], r = cols[2], clip = "off", name = name)
  }
  left <- cm(cpb_labels_margin_cm)
  right <- grid::unit(1, "npc") - cm(cpb_labels_margin_cm)
  y_title <- north - cpb_y_title_cm
  is_panel <- grepl("^panel", g$layout$name)
  panel <- c(min(g$layout$l[is_panel]), max(g$layout$r[is_panel]))
  strips <- which(grepl("^strip-t", g$layout$name) & !zero)
  middle <- identical(position, "middle")
  if (has_title) {
    g <- if (middle) {
      add(g, title$label, title$gp, grid::unit(0.5, "npc"), cpb_title_cm, 0.5,
          "cpb-title", panel)
    } else {
      add(g, title$label, title$gp, left, cpb_title_cm, 0, "cpb-title")
    }
  }
  if (!is.null(subtitle)) {
    # on the right only when sec_ylab doesn't need that place itself
    on_right <- identical(position, "right") && is.null(sec_ylab)
    g <- if (middle) {
      add(g, subtitle$label, subtitle$gp, grid::unit(0, "npc"), y_title, 0,
          "cpb-subtitle", panel)
    } else if (on_right && length(strips)) {
      # one caption per panel: a new line under each row of strips,
      # right-aligned with the panel below it (bottom row first, so the
      # rows still to do keep their place)
      cells <- g$layout[strips, c("t", "l", "r")]
      for (row in sort(unique(cells$t), decreasing = TRUE)) {
        g <- gtable::gtable_add_rows(g, cm(cpb_y_title_cm), pos = row)
        for (i in which(cells$t == row)) {
          g <- gtable::gtable_add_grob(
            g,
            grid::textGrob(
              subtitle$label, x = grid::unit(1, "npc"), hjust = 1, vjust = 0.5,
              gp = subtitle$gp
            ),
            t = row + 1, l = cells$l[i], r = cells$r[i], clip = "off",
            name = paste0("cpb-subtitle-", i)
          )
        }
      }
      g
    } else if (on_right) {
      add(g, subtitle$label, subtitle$gp, right, y_title, 1, "cpb-subtitle")
    } else {
      add(g, subtitle$label, subtitle$gp, left, y_title, 0, "cpb-subtitle")
    }
    # sec_ylab is styled like the subtitle (ylab's caption) it mirrors
    if (!is.null(sec_ylab)) g <- add(g, sec_ylab, subtitle$gp, right, y_title,
                                     1, "sec-ylab")
    # the caption at the left of the subtitle line, next to ylab's caption
    # at the right
    if (!is.null(top_left)) g <- add(g, top_left, subtitle$gp, left, y_title,
                                     0, "cpb-top-left")
  }
  g
}

# cpb_map()'s panel has a fixed shape (`aspect`, height / width): the
# largest one of that shape that fits the room a `width` x `height`
# (inches) figure has for it. The map is then centred in that room.
# @return c(width, height), in inches.
# @noRd
cpb_map_panel_size <- function(plot, aspect, width, height) {
  g <- cpb_resolve_gtable_units(ggplot2::ggplotGrob(plot), width, height)
  panel <- which(g$layout$name == "panel")
  room_w <- grid::convertWidth(g$widths[g$layout$l[panel]], "in",
                               valueOnly = TRUE)
  room_h <- grid::convertHeight(g$heights[g$layout$t[panel]], "in",
                                valueOnly = TRUE)
  panel_w <- min(room_w, room_h / aspect)
  c(panel_w, panel_w * aspect)
}

# cpb_map()'s legend inside the panel (legend = "topleft") is anchored
# to the panel's left edge, which sits in from the figure's edge when
# the map is narrower than the figure. Anchored to the figure's left
# margin instead, it lines up with the title, at the same height.
# @noRd
cpb_map_legend_left <- function(g) {
  i <- which(g$layout$name == "guide-box-inside")
  # column 1 is the left plot margin
  if (length(i) == 1) g$layout$l[i] <- 2
  g
}

# cpb_donut()'s default ring: resizes the (square) panel cpb_fix_panel_size()
# pinned to fill the height `page_height` (inches) leaves between the
# fixed figure top and bottom, keeping it centred between the gutter
# columns either side.
# @noRd
cpb_fill_panel <- function(g, page_height) {
  inches <- function(u, convert) convert(u, "in", valueOnly = TRUE)
  panel <- which(g$layout$name == "panel")
  row <- g$layout$t[panel]
  col <- g$layout$l[panel]
  size <- page_height - (
    sum(inches(g$heights, grid::convertHeight)) - inches(g$heights[row],
                                                         grid::convertHeight)
  )
  delta <- (inches(g$widths[col], grid::convertWidth) - size) / 2
  g$heights[row] <- grid::unit(size, "in")
  g$widths[col] <- grid::unit(size, "in")
  for (name in c("axis-l", "axis-r")) {
    i <- g$layout$l[g$layout$name == name]
    if (length(i) == 1) {
      g$widths[i] <- grid::unit(max(inches(g$widths[i], grid::convertWidth) +
                                      delta, 0), "in")
    }
  }
  g
}

# save_cpb()'s way into cpb_place_sec_ylab(). It first resolves `g` to
# the fixed output size, which cpb_fix_panel_size() and the final save
# need anyway. A missing subtitle row is an error here, where print()
# falls back to an approximation: an explicit save should fail clearly.
# @noRd
cpb_add_sec_ylab_grob <- function(g, label, page_width, page_height) {
  g <- cpb_resolve_gtable_units(g, page_width, page_height)
  placed <- cpb_place_sec_ylab(g, label)
  if (is.null(placed)) {
    stop("save_cpb(): could not find the \"subtitle\" row to align ",
      "sec_ylab against; is `plot` a sec_y chart built by one of the ",
      "ggcpb wrappers?",
      call. = FALSE
    )
  }
  placed
}

# Depth-first search through a grob's `children` (gTree) and/or
# `grobs` (gtable) for the first descendant of class `what` -- reaches
# into axis title/tick-label grobs without hardcoding a nesting depth
# or field name that could shift with a ggplot2 version.
# @noRd
cpb_find_grob <- function(x, what) {
  if (is.null(x)) return(NULL)
  if (inherits(x, what)) return(x)
  kids <- list()
  if (!is.null(x$children)) kids <- c(kids, as.list(x$children))
  if (!is.null(x$grobs)) kids <- c(kids, x$grobs)
  for (k in kids) {
    found <- cpb_find_grob(k, what)
    if (!is.null(found)) return(found)
  }
  NULL
}

# ggplot2's "xlab-t"/"xlab-b" cells hold the value-axis title (the
# wrappers' xlab/ylab convention lands it there for a horizontal
# figure, see wrappers.R). theme_cpb()'s axis.title anchors it flush
# with the *panel* edge (hjust = 1), not the axis's own outermost tick
# label. Since every value axis is flush (cpb_flush_scale_args() in
# wrappers.R: highest/lowest break exactly on the panel edge, no
# expansion) and tick text is centred on its own break, that label
# overhangs the panel edge by half its width -- the title lands short
# by exactly that much, worse for a longer label (an extra "%", more
# digits).
#
# Nudges the title out by that measured half-width (same text, same
# font, not assumed), so it keeps working under any title/panel/label
# length. Best-effort: a no-op if the expected cells/grobs aren't found
# (vertical orientation, no title, unstyled plot, a future ggplot2
# change, ...) rather than erroring over a cosmetic detail.
# @return The (possibly unchanged) gtable.
# @noRd
cpb_align_value_axis_title <- function(g) {
  for (side in c("t", "b")) {
    title_idx <- which(g$layout$name == paste0("xlab-", side))
    axis_idx <- which(g$layout$name == paste0("axis-", side))
    if (length(title_idx) != 1 || length(axis_idx) != 1) next

    title_grob <- g$grobs[[title_idx]]
    if (inherits(title_grob, "zeroGrob")) next
    title_text <- cpb_find_grob(title_grob, "text")
    if (is.null(title_text) || length(title_text$hjust) != 1) next
    if (!isTRUE(title_text$hjust %in% c(0, 1))) next

    tick_text <- cpb_find_grob(g$grobs[[axis_idx]], "text")
    if (is.null(tick_text) || is.null(tick_text$label) ||
          is.null(tick_text$x)) next
    xs <- suppressWarnings(as.numeric(tick_text$x))
    if (!length(xs) || anyNA(xs)) next

    pick <- if (title_text$hjust == 1) which.max(xs) else which.min(xs)
    label <- tick_text$label[[pick]]
    if (is.null(label) || !nzchar(label)) next

    label_width_in <- tryCatch(
      grid::convertWidth(
        grid::grobWidth(grid::textGrob(label, gp = tick_text$gp)),
        "in", valueOnly = TRUE
      ),
      error = function(e) NA_real_
    )
    if (!length(label_width_in) || is.na(label_width_in) ||
          label_width_in <= 0) next

    shift <- grid::unit(label_width_in / 2, "in")
    new_x <- if (title_text$hjust == 1) {
      grid::unit(1, "npc") + shift
    } else {
      grid::unit(0, "npc") - shift
    }

    new_title <- grid::editGrob(title_text, x = new_x)
    title_grob <- cpb_replace_grob(title_grob, title_text, new_title)
    if (!is.null(title_grob)) g$grobs[[title_idx]] <- title_grob
  }
  g
}

# Rebuilds `parent` with `old` (matched by identity, like
# cpb_take_sec_ylab()'s layer lookup) replaced by `new`, searched
# through the same children/grobs shape cpb_find_grob() reads. Returns
# NULL if `old` is not reachable from `parent`.
# @noRd
cpb_replace_grob <- function(parent, old, new) {
  if (identical(parent, old)) return(new)
  if (!is.null(parent$children) && length(parent$children)) {
    for (i in seq_along(parent$children)) {
      replaced <- cpb_replace_grob(parent$children[[i]], old, new)
      if (!is.null(replaced)) {
        parent$children[[i]] <- replaced
        return(parent)
      }
    }
  }
  if (!is.null(parent$grobs) && length(parent$grobs)) {
    for (i in seq_along(parent$grobs)) {
      replaced <- cpb_replace_grob(parent$grobs[[i]], old, new)
      if (!is.null(replaced)) {
        parent$grobs[[i]] <- replaced
        return(parent)
      }
    }
  }
  NULL
}

# Draws a gtable straight to a device, since ggplot2::ggsave() only
# accepts a ggplot object, not an already-built grob.
#
# `width`/`height` are an escape hatch for a grob whose panel cell is
# still a "null" unit (sec_ylab-only, no panel_size): it only resolves
# once drawn at a real size. Left NULL (the cpb_fix_panel_size() case,
# every cell already absolute), the device opens at the gtable's own
# natural size instead -- forcing it back to the original page size
# would just be the "shrink the panel to fit" behaviour this avoids.
# @noRd
cpb_ggsave_grob <- function(filename, grob, dpi, device, bg, width = NULL,
                            height = NULL, ...) {
  if (is.null(width)) {
    width <- sum(grid::convertWidth(grob$widths, "in", valueOnly = TRUE))
  }
  if (is.null(height)) {
    height <- sum(grid::convertHeight(grob$heights, "in", valueOnly = TRUE))
  }
  prev <- grDevices::dev.cur()
  device(
    filename = filename, width = width, height = height,
    units = "in", res = dpi, background = bg, ...
  )
  close_device <- cpb_device_closer(prev)
  on.exit(close_device())
  grid::grid.newpage()
  grid::grid.draw(grob)
  invisible(filename)
}

#' Save a plot at CPB page dimensions
#'
#' A wrapper around [ggplot2::ggsave()] that enforces the CPB page
#' widths and renders with the `ragg` device by default (needed for the
#' font to render correctly).
#'
#' It warns when the plot does not use the Rijksoverheid font, e.g.
#' because the bundled Source Sans 3 stands in for it (see
#' [cpb_register_fonts()]). `options(ggcpb.font_warning = FALSE)` turns
#' that off.
#'
#' Width is strict: it is set by `page`, not free-form. `page = "half"`
#' gives a width of 7.5 cm, `page = "full"` 15.5 cm and `page = "small"`
#' 6.8 cm (the size for a figure in a "kader"). An explicit
#' `width` is only an escape hatch and is validated against these
#' values -- any other width errors, so a stray `width = 8` fails
#' loudly rather than silently producing an off-spec figure.
#'
#' Height defaults to 7.5 cm (the `"report"` preset), or 6.8 cm for
#' `page = "small"`, which is square too. Pass
#' `preset = "presentation"` for the 2.5 in presentation height, or set
#' `height` explicitly for anything else (e.g. a tall stacked-facet
#' export). An explicit `height` always wins over `preset`. A
#' `cpb_map()` plot is saved at these sizes too: the map keeps its true
#' geographic proportions and is drawn as large as fits inside the
#' figure. `preset = "map"` instead draws the map as wide as the page
#' allows and makes the figure as tall as that takes (8.7 cm for the
#' Netherlands on a half page).
#'
#' @section Settings for a whole publication:
#' Set an option once and every figure takes this parameter setting. If
#' a parameter value is filled in for a specific figure, that value always
#' wins over the general option.
#'
#' * `ggcpb.page`: `page`, `"half"`, `"full"` or `"small"`.
#' * `ggcpb.preset`: `preset`.
#' * `ggcpb.dpi`: `dpi`.
#'
#' [generate_figures_with_excel()] takes `ggcpb.page` too.
#' \preformatted{options(ggcpb.page = "full", ggcpb.dpi = 600)}
#'
#' @param filename Path to write to; passed to [ggplot2::ggsave()].
#' @param plot The plot to save; defaults to [ggplot2::last_plot()].
#' @param page `"half"` (default, 7.5 cm wide), `"full"` (15.5 cm wide)
#'   or `"small"` (6.8 cm wide and tall, for a figure in a "kader").
#'   Ignored if `width` is supplied explicitly.
#' @param preset `"report"` (default, 7.5 cm tall, or 6.8 cm for
#'   `page = "small"`), `"presentation"` (2.5 in tall), or `"map"`.
#'   `"map"` makes a [cpb_map()] plot as tall as the map needs at the
#'   page's full width, and works as `"report"` for any other plot.
#'   Ignored if `height` is supplied explicitly.
#' @param height Explicit height in inches. `NULL` (default) uses
#'   `preset` to determine the height. A faceted plot is that height
#'   times its number of rows of panels, so two columns of four panels
#'   are twice as tall.
#' @param width Explicit width in inches. Must be `7.5 / 2.54`,
#'   `15.5 / 2.54` or `6.8 / 2.54`.
#'   `NULL` (default) uses `page` to determine the width.
#' @param dpi Resolution in dots per inch; defaults to `300`. CPB tall
#'   exports commonly use `dpi = 800`.
#' @param device Graphics device passed to [ggplot2::ggsave()];
#'   defaults to [ragg::agg_png()] so the font renders
#'   correctly.
#' @param bg Output background colour; defaults to the CPB background
#'   colour so it matches `theme_cpb()`'s on-plot background. Use
#'   `bg = NA` for a transparent background.
#' @param panel_size Pin the plot's own data area (the panel -- the
#'   ring, for `cpb_donut()`) to a constant physical size in inches,
#'   regardless of how much room the title or legend need: a number
#'   for a square panel, or `c(width, height)`. `NULL` (default) uses
#'   whatever size `plot` already asks for (some wrappers, currently
#'   `cpb_donut()`, request one on their own; pass this to override
#'   it). Anything that does not fit around a fixed-size panel -- a
#'   long title, a legend entry -- overflows past the figure's edge
#'   instead of shrinking the panel to make room.
#' @param lock If `TRUE` (default), a title or
#'   legend wider than the page allows (its width minus 0.45 cm on each
#'   side) is an error. If `FALSE`, it is only a warning. Text is
#'   never shrunk to fit either way.
#' @param ... Further arguments passed to [ggplot2::ggsave()] (or, when
#'   `panel_size` applies, to `device` instead).
#' @return Invisibly, the `filename` that was written.
#' @examples
#' \dontrun{
#' library(ggplot2)
#' p <- ggplot(mtcars, aes(factor(cyl))) +
#'   geom_bar() +
#'   theme_cpb()
#' save_cpb("cyl_bar.png", p, page = "half")
#' save_cpb("cyl_bar_full.png", p, page = "full", preset = "presentation")
#' }
#' @export
save_cpb <- function(filename,
                     plot = ggplot2::last_plot(),
                     page = getOption("ggcpb.page", "half"),
                     preset = getOption("ggcpb.preset", "report"),
                     height = NULL,
                     width = NULL,
                     dpi = getOption("ggcpb.dpi", 300),
                     device = ragg::agg_png,
                     bg = cpb_bg,
                     panel_size = NULL,
                     lock = TRUE,
                     ...) {
  # print.cpb_plot() (above) only exists to catch a bare print()
  # skipping the exact positioning below -- ggplot2::ggsave() itself
  # calls print() internally to render, so without this, the fast path
  # a few lines down would trigger that same warning on every ordinary
  # save_cpb() call for a cpb_donut()/cpb_map()/sec_ylab plot, exactly
  # the false alarm this is meant to avoid
  class(plot) <- setdiff(class(plot), "cpb_plot")

  # cpb_fix_panel_size()/cpb_add_sec_ylab_grob()/the map aspect fit
  # below all measure a grob's width/height via grid::convertWidth() --
  # even "in" to "in", this resolves through whatever device is
  # current. With none open (a plain Rscript run), R silently opens its
  # default -- usually "pdf" -- leaving a blank Rplots.pdf behind. A
  # throwaway device here covers every such call at once; ragg
  # specifically, since grDevices::pdf(NULL) doesn't know the bundled
  # font and warns on every text measurement.
  tmp_measure <- tempfile(fileext = ".png")
  on.exit(unlink(tmp_measure), add = TRUE)
  prev_device <- grDevices::dev.cur()
  ragg::agg_png(tmp_measure, width = 1, height = 1, units = "in", res = 72)
  close_measure <- cpb_device_closer(prev_device)
  on.exit(close_measure(), add = TRUE)

  page <- match.arg(page, c("half", "full", "small"))
  preset <- match.arg(preset, c("report", "presentation", "map"))

  page_widths <- cpb_cm_to_in(cpb_page_width_cm)
  allowed_widths <- unname(page_widths)

  if (is.null(width)) {
    width <- unname(page_widths[[page]])
  } else if (!any(abs(width - allowed_widths) < 1e-6)) {
    stop(
      "save_cpb(): `width` must be one of the CPB page widths (",
      paste(signif(allowed_widths, 6), collapse = " or "),
      " inches); got ", width, ". Use `page = \"half\"`, ",
      "`page = \"full\"` or `page = \"small\"` instead, or pass an ",
      "explicit width matching one of these values.",
      call. = FALSE
    )
  } else {
    # an explicit width decides which page it is, and so its height
    page <- names(page_widths)[which.min(abs(width - allowed_widths))]
  }

  # NULL means height was left to us; decides below whether cpb_map()'s
  # aspect ratio gets to auto-size the panel, or an explicit height
  # wins outright, like an explicit panel_size does
  height_auto <- is.null(height)
  if (is.null(height)) {
    height <- if (preset == "presentation") {
      2.5
    } else {
      cpb_cm_to_in(cpb_page_height_cm[[page]])
    }
  }

  # a faceted figure is as many standard heights tall as it has rows of
  # panels, unless the height was given
  if (height_auto) height <- height * cpb_facet_rows(plot)

  plot <- cpb_scale_y_lab_gap(plot, cpb_in_to_cm(width))

  cpb_check_half_page(plot, width)
  cpb_check_category_labels(plot, width)
  cpb_check_category_label_width(plot, width)
  cpb_check_box_label_room(plot, width, height)
  cpb_check_box_quartile_room(plot, width, height)
  cpb_check_house_font(plot)

  # an explicit panel_size always wins; failing that, a wrapper (only
  # cpb_donut() so far) may have already asked for one of its own
  if (is.null(panel_size)) {
    panel_size <- attr(plot, "cpb_panel_size")
  }
  # cpb_donut()'s default ring is sized below, once the fixed top and
  # bottom are known. Until then, and for a plot without them, it is
  # 1.8 in.
  fill_panel <- identical(panel_size, "fill")
  if (fill_panel) panel_size <- 1.8

  # failing that, cpb_map() tags its plot with the boundaries' true
  # aspect ratio. The map is fitted, in proportion, into the room the
  # page leaves for it, so the figure is the page's size like any
  # other. preset = "map" instead draws it as wide as the page allows
  # and lets the figure grow as tall as that takes.
  if (is.null(panel_size)) {
    map_aspect <- attr(plot, "cpb_map_aspect")
    if (!is.null(map_aspect)) {
      if (preset == "map" && height_auto) {
        g0 <- cpb_resolve_gtable_units(ggplot2::ggplotGrob(plot), width, height)
        panel_col <- unique(g0$layout$l[g0$layout$name == "panel"])
        panel_w <- grid::convertWidth(g0$widths[panel_col], "in",
                                      valueOnly = TRUE)
        panel_size <- c(panel_w, panel_w * map_aspect)
      } else {
        panel_size <- cpb_map_panel_size(plot, map_aspect, width, height)
      }
    }
  }

  # lifts out the approximate sec_ylab layer a wrapper may have added
  # (see cpb_add_sec_ylab() in wrappers.R); sec_ylab$label is NULL, and
  # plot unchanged, when there is nothing to do
  sec_ylab <- cpb_take_sec_ylab(plot)
  plot <- sec_ylab$plot

  # cpb_align_value_axis_title() is a no-op for most figures, but
  # whether it applies can only be told by building the grob and
  # looking (see its own comment). So the common no-op case builds the
  # grob twice -- here to check, again inside ggplot2::ggsave() below
  # -- accepted over guessing eligibility from plot$labels/coordinates,
  # which would drift out of sync with wrappers.R.
  grob <- if (is.null(panel_size)) {
    ggplot2::ggplotGrob(plot)
  } else {
    cpb_fix_panel_size(plot, panel_size, width, height)
  }
  if (!is.null(attr(plot, "cpb_map_aspect"))) grob <- cpb_map_legend_left(grob)
  grob_aligned <- cpb_align_value_axis_title(grob)
  title_aligned <- !identical(grob_aligned, grob)
  grob <- grob_aligned
  cpb_check_title(grob, width, lock)

  mirrored <- cpb_mirror_sec_axis_margin(grob)
  if (!is.null(mirrored)) grob <- mirrored

  top_left <- attr(plot, "cpb_top_left")
  bottom <- cpb_figure_bottom(grob, attr(plot, "cpb_legend"),
                              attr(plot, "cpb_legend_grid"))
  if (!is.null(bottom)) {
    cpb_check_legend(attr(bottom, "cpb_legend_width"), width, lock)
    # the fixed top places sec_ylab and the caption at the left itself
    grob <- cpb_figure_top(bottom, sec_ylab$label,
                           attr(plot, "cpb_ylab_position"), top_left)
    sec_ylab$label <- NULL
    top_left <- NULL
    if (fill_panel) grob <- cpb_fill_panel(grob, height)
  } else if (!is.null(top_left)) {
    placed <- cpb_place_sec_ylab(grob, top_left, side = "left")
    if (!is.null(placed)) grob <- placed
  }

  if (is.null(panel_size) && is.null(sec_ylab$label) && !title_aligned &&
        is.null(mirrored) && is.null(bottom) && is.null(top_left)) {
    ggplot2::ggsave(
      filename = filename,
      plot     = plot,
      width    = width,
      height   = height,
      units    = "in",
      dpi      = dpi,
      device   = device,
      bg       = bg,
      ...
    )
  } else {
    if (!is.null(sec_ylab$label)) {
      grob <- cpb_add_sec_ylab_grob(grob, sec_ylab$label, width, height)
    }
    if (!is.null(panel_size)) {
      # fixing the panel can need a bit more or less room than the
      # page's usual width/height (see cpb_ggsave_grob()), so what's
      # actually written is reported below, not the requested size
      width <- sum(grid::convertWidth(grob$widths, "in", valueOnly = TRUE))
      height <- sum(grid::convertHeight(grob$heights, "in", valueOnly = TRUE))
      cpb_ggsave_grob(
        filename = filename,
        grob     = grob,
        dpi      = dpi,
        device   = device,
        bg       = bg,
        ...
      )
    } else {
      # no panel_size: the panel cell is still a "null" unit, so it
      # must be told the page size to resolve against rather than
      # (wrongly) reading one back off the still-elastic grob
      cpb_ggsave_grob(
        filename = filename,
        grob     = grob,
        dpi      = dpi,
        device   = device,
        bg       = bg,
        width    = width,
        height   = height,
        ...
      )
    }
  }

  tcat(
    "ggcpb: wrote ", filename,
    " (", round(width, 2), " x ", round(height, 2), " in, ", dpi, " dpi)"
  )

  invisible(filename)
}

#' Stop (or warn) when a title is too long for the page width
#'
#' The title is drawn on one line unless it contains explicit `"\n"`
#' breaks, and is never shrunk to fit. Two lines fit, and more than
#' two is a warning. Its widest line is measured as drawn and must fit
#' the figure's width minus 0.45 cm on each side. Otherwise it is an
#' error with `lock = TRUE` and a warning with `lock = FALSE`.
#'
#' @param g The plot's gtable.
#' @param width Figure width in inches.
#' @param lock See [save_cpb()].
#' @return Invisibly `TRUE` if every line fits, `FALSE` otherwise.
#' @noRd
cpb_check_title <- function(g, width, lock = TRUE) {
  title_i <- which(g$layout$name == "title")
  title <- if (length(title_i)) cpb_find_grob(g$grobs[[title_i[1]]], "text")
  if (is.null(title) || !any(nzchar(title$label))) return(invisible(TRUE))
  # Two lines fit above the y-axis titles. The plot area does not move
  # down to make room for more.
  if (is.character(title$label) &&
        max(lengths(strsplit(title$label, "\n", fixed = TRUE))) > 2) {
    warning("ggcpb: the title has more than two lines and runs into the ",
            "axis titles below it. Shorten it to at most two lines.",
            call. = FALSE)
  }
  # The widest line, measured as drawn, must fit the figure width
  # minus the 0.45 cm margin on both sides.
  title_cm <- grid::convertWidth(grid::grobWidth(grid::textGrob(
    title$label, gp = title$gp
  )), "cm", valueOnly = TRUE)
  cpb_check_fits("title", title_cm, width, lock,
                 "Break it over two lines with \"\\n\", or shorten it.")
}

# Errors (lock = TRUE) or warns (lock = FALSE) when `what`, `width_cm`
# wide, exceeds the figure `width` (inches) minus the 0.45 cm margin on
# both sides.
# @return Invisibly `TRUE` if it fits, `FALSE` otherwise.
# @noRd
cpb_check_fits <- function(what, width_cm, width, lock, advice) {
  available_cm <- cpb_in_to_cm(width) - 2 * cpb_labels_margin_cm
  if (width_cm <= available_cm + 1e-6) return(invisible(TRUE))
  msg <- paste0(
    "ggcpb: the ", what, " is ", round(width_cm, 2), " cm wide, but a ",
    round(cpb_in_to_cm(width), 2), " cm figure leaves ", round(available_cm, 2),
    " cm for it. ", advice
  )
  if (isTRUE(lock)) stop(msg, call. = FALSE)
  warning(msg, call. = FALSE)
  invisible(FALSE)
}

# cpb_check_fits() for the legend cpb_figure_bottom() drew, if any.
# @noRd
cpb_check_legend <- function(legend_width, width, lock) {
  if (is.null(legend_width)) return(invisible(TRUE))
  cpb_check_fits("legend",
                 grid::convertWidth(legend_width, "cm", valueOnly = TRUE),
                 width, lock,
                 "Shorten the legend labels, or set legend_ncol/legend_nrow.")
}

#' Warn when the category labels are too long to sit side by side
#'
#' Each category on a discrete axis only gets its share of the panel's
#' width, so a handful of long names ("120% wml - mod.") run into each
#' other rather than wrapping or rotating -- the house style keeps them
#' horizontal. The fix is always the label, not the figure: shorten it,
#' or break it over two lines with `"\n"`. Measured as drawn, like
#' `cpb_check_title()` measures a title, and deliberately generous about
#' how much room a slot has (the whole figure within the house margins),
#' so this flags labels that genuinely collide rather than ones that
#' merely come close.
#'
#' @param plot The plot passed to `save_cpb()`.
#' @param width Figure width in inches, already resolved from `page`/
#'   `width`.
#' @return Invisibly `TRUE` if the labels fit, `FALSE` otherwise.
#' @noRd
cpb_check_category_labels <- function(plot, width) {
  built <- tryCatch(ggplot2::ggplot_build(plot), error = function(e) NULL)
  if (is.null(built)) return(invisible(TRUE))
  labels <- tryCatch(
    built$layout$panel_params[[1]]$x$get_labels(),
    error = function(e) NULL
  )
  labels <- labels[!is.na(labels)]
  if (length(labels) < 2 || !is.character(labels)) return(invisible(TRUE))

  # Measured as drawn. A label broken with "\n" counts by its longest
  # line.
  el <- ggplot2::calc_element("axis.text.x.bottom",
                              ggplot2::theme_get() + plot$theme)
  if (!inherits(el, "element_text")) return(invisible(TRUE))
  gp <- grid::gpar(fontsize = el$size, fontface = el$face,
                   fontfamily = el$family)
  widest <- max(vapply(labels, function(l) {
    grid::convertWidth(grid::grobWidth(grid::textGrob(l, gp = gp)), "cm",
                       valueOnly = TRUE)
  }, numeric(1)))
  # the figure's width within the house left and right margins, shared
  usable <- cpb_in_to_cm(width) - cpb_labels_margin_cm - cpb_margin_east_cm
  slot <- usable / length(labels)
  if (widest > slot) {
    warning(
      "ggcpb: the longest category label is ", round(widest, 2), " cm wide, ",
      "but ", length(labels), " labels side by side on a ",
      round(cpb_in_to_cm(width), 2), " cm figure get about ", round(slot, 2),
      " cm each. Text is too long for the category labels -- please shorten ",
      "them, or break them over two lines with \"\\n\".",
      call. = FALSE
    )
    return(invisible(FALSE))
  }
  invisible(TRUE)
}

# Gives a message when the category labels of a horizontal chart take more
# than 40% of the figure's width. A category label breaks only where it has
# a "\n", so a long label makes the plot area narrower. The labels are
# measured as drawn, by their longest line.
# @return Invisibly TRUE when the labels leave the plot area its room.
# @noRd
cpb_check_category_label_width <- function(plot, width, share = 0.4) {
  if (!inherits(plot$coordinates, "CoordFlip")) return(invisible(TRUE))
  built <- tryCatch(ggplot2::ggplot_build(plot), error = function(e) NULL)
  if (is.null(built)) return(invisible(TRUE))
  labels <- tryCatch(
    built$layout$panel_params[[1]]$y$get_labels(),
    error = function(e) NULL
  )
  labels <- labels[!is.na(labels)]
  if (!length(labels) || !is.character(labels)) return(invisible(TRUE))
  el <- ggplot2::calc_element("axis.text.y.left",
                              ggplot2::theme_get() + plot$theme)
  if (!inherits(el, "element_text")) return(invisible(TRUE))
  gp <- grid::gpar(fontsize = el$size, fontface = el$face,
                   fontfamily = el$family)
  widest <- max(vapply(labels, function(l) {
    grid::convertWidth(grid::grobWidth(grid::textGrob(l, gp = gp)), "cm",
                       valueOnly = TRUE)
  }, numeric(1)))
  figure <- cpb_in_to_cm(width)
  if (widest > share * figure) {
    message(
      "ggcpb: the category labels take ", round(widest, 1), " cm of the ",
      round(figure, 1), " cm wide figure, which leaves the plot area little ",
      "room. A \"\\n\" in a long label breaks it over two lines."
    )
    return(invisible(FALSE))
  }
  invisible(TRUE)
}

# Gives a message when the value labels of cpb_box() may overlap at the size
# the figure is saved at. The category axis is as long as the figure, less
# 2.5 cm in height or 1.5 cm in width, as on a half page (see
# cpb_cat_cm_to_units()). Panels side by side share the width and rows of
# panels share the height. The advice is the size that gives every panel
# the room.
# @noRd
cpb_check_box_label_room <- function(plot, width, height) {
  room <- attr(plot, "cpb_box_label_room")
  if (is.null(room)) return(invisible(TRUE))
  vertical <- room$orientation == "vertical"
  panels <- if (vertical) {
    tryCatch(
      max(ggplot2::ggplot_build(plot)$layout$layout$COL),
      error = function(e) 1L
    )
  } else {
    cpb_facet_rows(plot)
  }
  need_cm <- room$cm_per_unit * room$n_units
  axis_cm <- (cpb_in_to_cm(if (vertical) width else height) -
                if (vertical) 1.5 else 2.5) / panels
  if (axis_cm / room$n_units >= room$cm_per_unit) return(invisible(TRUE))
  advice <- if (vertical) {
    full <- cpb_page_width_cm[["full"]]
    if (cpb_in_to_cm(width) < full - 1e-6 && need_cm * panels + 1.5 <= full) {
      "A wider figure (`page = \"full\"`) gives them more room."
    } else if (panels > 1) {
      "Fewer panels next to each other (`facet_ncol`) give them more room."
    } else {
      "A shorter number format or fewer categories gives them more room."
    }
  } else {
    cm <- ceiling((need_cm * panels + 2.5) * 2) / 2
    paste0("A figure of about ", cm, " cm high gives them room (`height = ",
           round(cpb_cm_to_in(cm), 2), "` in save_cpb(), or ", cm,
           " in params.csv).")
  }
  message("ggcpb: the value labels of the ", room$n_boxes,
          " boxes may overlap. ", advice,
          " `box_labels = FALSE` leaves them out.")
  invisible(FALSE)
}

# Gives a message when the two quartile labels of a box overlap at the size
# the figure is saved at. They stand along the value axis, at p25 and p75. In
# a vertical chart they stand above each other, so the text height has to fit
# between p25 and p75. In a horizontal chart they stand side by side under
# the box, each leaning a fifth of its width into the box (hjust 0.8 and
# 0.2), so that part of both widths has to fit. The value axis is as long as
# the figure, less 2.5 cm in height or 1.5 cm and the category labels in
# width, as in cpb_check_box_label_room(). Rows of panels share the height
# and panels side by side share the width.
# @noRd
cpb_check_box_quartile_room <- function(plot, width, height) {
  room <- attr(plot, "cpb_box_quartile_room")
  if (is.null(room) || is.null(room$value_range)) return(invisible(TRUE))
  span <- diff(room$value_range)
  if (!is.finite(span) || span <= 0) return(invisible(TRUE))
  vertical <- room$orientation == "vertical"
  panels <- if (vertical) {
    cpb_facet_rows(plot)
  } else {
    tryCatch(
      max(ggplot2::ggplot_build(plot)$layout$layout$COL),
      error = function(e) 1L
    )
  }
  axis_cm <- if (vertical) {
    (cpb_in_to_cm(height) - 2.5) / panels
  } else {
    (cpb_in_to_cm(width) - 1.5 - room$cat_label_cm) / panels
  }
  if (axis_cm <= 0) return(invisible(TRUE))
  between_cm <- abs(room$p75 - room$p25) / span * axis_cm
  need_cm <- if (vertical) {
    rep(room$q_pt / 72.27 * 2.54, length(between_cm))
  } else {
    width_cm <- function(text) {
      vapply(text, cpb_text_width_cm, numeric(1), size_pt = room$q_pt)
    }
    0.2 * width_cm(room$p25_label) + 0.2 * width_cm(room$p75_label) + 0.05
  }
  n_overlap <- sum(between_cm < need_cm, na.rm = TRUE)
  if (n_overlap == 0) return(invisible(TRUE))
  message("ggcpb: the quartile labels of ", n_overlap,
          if (n_overlap == 1) " box overlap. " else " boxes overlap. ",
          "`box_labels = \"median\"` shows only the median, or a larger ",
          "figure gives them room: a higher `height` for vertical boxes, ",
          "`page = \"full\"` for horizontal boxes.")
  invisible(FALSE)
}

#' Warn when a plot's own type is a poor fit for a half page
#'
#' Some wrappers tag their own output with a plain-English reason (via
#' the `cpb_half_page_unsuitable` attribute) when their layout
#' fundamentally needs more width than a half page gives -- an extended
#' boxplot split into several facet panels, say. Checked here, once,
#' rather than
#' in each wrapper: `width` is only known for certain at save time (a
#' bare `print()`/knitr chunk never goes through save_cpb() at all, and
#' `page`/`width` can still be overridden here regardless of what the
#' wrapper itself might otherwise assume).
#'
#' @param plot The plot passed to `save_cpb()`.
#' @param width Figure width in inches, already resolved from `page`/
#'   `width`.
#' @return Invisibly `TRUE` if nothing was warned about, `FALSE`
#'   otherwise.
#' @noRd
cpb_check_half_page <- function(plot, width) {
  reason <- attr(plot, "cpb_half_page_unsuitable")
  # a half page, or the still narrower small figure
  if (is.null(reason) ||
        !isTRUE(width < cpb_cm_to_in(cpb_page_width_cm[["half"]]) + 1e-6)) {
    return(invisible(TRUE))
  }
  # phrased so `reason` sits as the object of "room for", not the
  # subject of a verb -- a plugged-in noun phrase then never needs to
  # agree in number with anything else in the sentence
  warning(
    "ggcpb: this type of plot is not suitable for a half page: it does ",
    "not leave enough room for ", reason, ". Use page = \"full\" instead.",
    call. = FALSE
  )
  invisible(FALSE)
}
