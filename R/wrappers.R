# wrappers.R ----
#
# Thin, high-level wrapper functions: data.frame in, finished-styled
# ggplot object out. Each wrapper applies theme_cpb() and a CPB scale
# and returns a real ggplot object -- it never saves or prints as a
# side effect, so users can keep adding layers with `+`. Columns are
# selected with tidy evaluation, so a plain data.frame or a
# data.table works transparently (both inherit data.frame).


# shared wrapper tail ----

# Every cpb_*() wrapper ends the same way: forward the shared theme
# knobs to theme_cpb(). The knobs are read *by name* from the wrapper's
# own frame, so a wrapper that misses one of them fails loudly here
# (mget() errors on a missing name) instead of silently dropping the
# argument -- the mechanism that keeps the wrapper signatures from
# drifting apart.
cpb_wrapper_theme <- function(env = parent.frame()) {
  args <- mget(
    c("legend", "minor", "ticks", "flush_legend", "axis_text_size",
      "grid_colour", "grid_linewidth"),
    envir = env
  )
  args$orientation <- mget("orientation", envir = env,
                           ifnotfound = list("vertical"))[[1]]
  th <- do.call(theme_cpb, args)
  # a wrapper with group names wider than its category labels sets the
  # overhang (cpb_heading_overhang_cm()), which the labels get room for
  overhang <- get0("heading_overhang_cm", envir = env, inherits = FALSE,
                   ifnotfound = 0)
  if (overhang > 0) {
    right <- grid::convertWidth(th$axis.text.y.left$margin[2], "cm",
                                valueOnly = TRUE)
    th <- th + ggplot2::theme(
      axis.text.y.left = ggplot2::element_text(
        margin = ggplot2::margin(r = right, l = overhang, unit = "cm"),
        inherit.blank = TRUE
      )
    )
  }
  th
}

# Marks a wrapper's plot for the fixed figure top and bottom, with the
# legend on its grid. save_cpb() and print.cpb_plot() apply them to the
# built gtable. A legend that is not flush keeps ggplot2's own layout.
cpb_wrapper_layout <- function(p, env = parent.frame()) {
  if (isTRUE(get0("flush_legend", envir = env, inherits = FALSE,
                 ifnotfound = TRUE))) {
    nrow <- get0("legend_nrow", envir = env, inherits = FALSE)
    if (!is.null(get0("legend_title", envir = env, inherits = FALSE)) &&
          !is.null(nrow) && nrow > 2) {
      stop("`legend_nrow` can be at most 2 with a `legend_title`: the title ",
           "takes the first of the legend's 3 rows.", call. = FALSE)
    }
    if (!is.null(nrow) && nrow > cpb_legend_per_column) {
      warning("`legend_nrow` is capped at ", cpb_legend_per_column,
              ": the legend has at most ", cpb_legend_per_column,
              " rows. Further items go into the next column.", call. = FALSE)
    }
    spacing <- cpb_legend_spacing_arg(
      get0("legend_spacing", envir = env, inherits = FALSE,
           ifnotfound = "standard")
    )
    attr(p, "cpb_legend") <- get("legend", envir = env)
    # a wrapper with group names under its category labels sets their
    # bottom (cpb_group_labels_bottom_cm()), which the legend keeps clear of
    attr(p, "cpb_legend_grid") <- list(
      ncol = get0("legend_ncol", envir = env, inherits = FALSE),
      nrow = nrow, spacing = spacing,
      below_cm = get0("group_labels_cm", envir = env, inherits = FALSE,
                      ifnotfound = 0)
    )
    class(p) <- union("cpb_plot", class(p))
    # so save_cpb()'s default last_plot() is this marked plot
    ggplot2::set_last_plot(p)
  }
  p
}

# Two-level category axis without facets: categories keep one shared
# value axis, but are laid out in blocks with a gap between groups (see
# the grouped published figures, e.g. "geslacht" vs "opleiding ouders").
# Returns one row per category with its numeric axis position plus the
# group centres for the bold group labels.
cpb_group_positions <- function(cats, groups, gap = 0.8, repeated = FALSE) {
  cats <- as.factor(cats)
  groups <- as.factor(groups)
  # one group per category (categories nested in groups), unless `repeated`
  # lets the same category (such as a year) stand in several groups
  map <- unique(data.frame(cat = cats, grp = groups))
  if (!repeated && anyDuplicated(map$cat)) {
    stop("each `x` category must belong to exactly one `group`.", call. = FALSE)
  }
  # lay the groups out in factor-level order, categories in level order
  # within their group
  map <- map[order(as.integer(map$grp), as.integer(map$cat)), , drop = FALSE]
  offset <- (as.integer(factor(map$grp, levels = unique(map$grp))) - 1) * gap
  map$pos <- seq_len(nrow(map)) + offset
  centres <- vapply(split(map$pos, map$grp), mean, numeric(1))
  list(map = map, centres = centres[unique(as.character(map$grp))])
}

# The bold group names under a grouped category axis, centred 0.53 cm
# below the tick marks the category labels hang from. That keeps them
# clear of the legend, whose first row is centred 1 cm below the axis.
# Category labels wrapped over more lines push the names down by those
# lines' height. The names have the size of the category labels. Each point
# above or below 7 moves them 1.5 point: one for the category labels and half
# a point for the names themselves.
# @noRd
cpb_group_labels <- function(centres, cats, size_pt = cpb_font_pt) {
  y_cm <- cpb_group_labels_centre_cm(cats, size_pt)
  lapply(seq_along(centres), function(i) {
    ggplot2::annotation_custom(
      grid::textGrob(
        names(centres)[i], y = grid::unit(0, "npc") - grid::unit(y_cm, "cm"),
        vjust = 0.5,
        gp = grid::gpar(fontface = "bold", fontsize = size_pt,
                        fontfamily = cpb_font_family())
      ),
      xmin = centres[[i]], xmax = centres[[i]], ymin = -Inf, ymax = Inf
    )
  })
}

# The centre of the group names of cpb_group_labels(), in cm below the plot
# area.
# @noRd
cpb_group_labels_centre_cm <- function(cats, size_pt = cpb_font_pt) {
  lines <- max(lengths(strsplit(cpb_label_wrap()(cats), "\n", fixed = TRUE)))
  pt <- 2.54 / 72.27
  cpb_x_lab_group_cm + 2.2 * pt + (size_pt - cpb_font_pt) * 1.5 * pt +
    (lines - 1) * size_pt * 0.9 * pt
}

# The bottom of those names, in cm below the plot area: their centre and half
# the height of a capital, 0.7 times the font size. cpb_figure_bottom() keeps
# the x-title and the legend below it.
# @noRd
cpb_group_labels_bottom_cm <- function(cats, size_pt = cpb_font_pt) {
  cpb_group_labels_centre_cm(cats, size_pt) + 0.35 * size_pt * 2.54 / 72.27
}

# Grouped category slots with a heading row per group (the vertical
# grouping of the published distributional figures: a bold group name
# on its own row above its categories, all sharing one value axis).
# Returns one row per slot: heading rows have heading = TRUE. Positions
# descend from the first slot, so under coord_flip() the first group
# reads from the top. The same category may stand in several groups, so
# a row of data finds its slot by group and category together.
# Distance in rows from a bold group heading to the first category below it.
cpb_heading_step <- 0.7

cpb_group_heading_positions <- function(cats, groups, gap = 0.3,
                                        cat_gap = 1.2) {
  map <- cpb_group_positions(cats, groups, gap = 0, repeated = TRUE)$map
  out <- NULL
  pos <- 0
  for (g in unique(as.character(map$grp))) {
    if (!is.null(out)) pos <- pos - gap
    cts <- as.character(map$cat[as.character(map$grp) == g])
    if (length(cts) == 1 && cts == g) {
      # a single-category group named after itself collapses onto its
      # heading row (e.g. the "Alle huishoudens" total)
      pos <- pos - 1
      out <- rbind(out, data.frame(label = g, grp = g, cat = cts,
                                   heading = TRUE, pos = pos))
      next
    }
    pos <- pos - 1
    out <- rbind(out, data.frame(label = g, grp = g, cat = NA_character_,
                                 heading = TRUE, pos = pos))
    # the heading has no box, so the first category stands close below it
    step <- cpb_heading_step
    for (ct in cts) {
      pos <- pos - step
      step <- cat_gap
      out <- rbind(out, data.frame(label = ct, grp = g, cat = ct,
                                   heading = FALSE, pos = pos))
    }
  }
  out$pos <- out$pos - min(out$pos) + 1
  out
}

# The rows of cpb_group_heading_positions() as blocks of a vertical chart:
# the categories from left to right in the order they have from top to
# bottom, one apart, with `gap` between the groups, as cpb_group_positions()
# lays out cpb_col(). The group names stand below the categories, so the
# heading rows drop out.
# @noRd
cpb_group_columns <- function(slots, gap = 0.8) {
  rows <- slots[!is.na(slots$cat), , drop = FALSE]
  rows <- rows[order(-rows$pos), , drop = FALSE]
  gi <- as.integer(factor(rows$grp, levels = unique(rows$grp)))
  rows$pos <- seq_len(nrow(rows)) + (gi - 1) * gap
  rows$heading <- FALSE
  rows
}

# The centre of every group of cpb_group_columns(), named after the group. A
# group of one category with the name of that category gets no name below it.
# @noRd
cpb_group_column_centres <- function(rows) {
  grp <- factor(rows$grp, levels = unique(rows$grp))
  centres <- vapply(split(rows$pos, grp), mean, numeric(1))
  cats <- split(rows$cat, grp)
  solo <- lengths(cats) == 1L &
    names(centres) == vapply(cats, `[`, character(1), 1L)
  centres[!solo]
}

# The default of `group_gap` in cpb_box() and cpb_dot(): 0.3 between the
# heading rows of a horizontal chart, 0.8 between the blocks of a vertical
# one, as in cpb_col().
# @noRd
cpb_box_group_gap <- function(group_gap, orientation) {
  if (!is.null(group_gap)) return(group_gap)
  if (orientation == "horizontal") 0.3 else 0.8
}

# The slot position of every data row, found by group and category together.
# @noRd
cpb_slot_positions <- function(slots, cats, groups) {
  slot_key <- paste(slots$grp, slots$cat, sep = "\r")
  slots$pos[match(paste(as.character(groups), as.character(cats), sep = "\r"),
                  slot_key)]
}

# The room the value labels of cpb_box() need, for save_cpb() to check
# against the size of the figure. All lengths along the category axis are in
# category units (one unit per category) or in cm, and `cm_per_unit` is the
# least number of cm a category needs. In a vertical chart the median label
# stands right of its box and the quartile labels left of it, so both have to
# fit between two boxes. In a horizontal chart the median label stands above
# the box and the quartile labels below it, so the text height has to fit.
# Each label keeps the gap `gap_cm` on both sides.
# @noRd
cpb_box_label_room <- function(med, quartiles, med_pt, q_pt, med_bold, width,
                               med_line, gap_cm, n_units, n_boxes,
                               orientation) {
  vertical <- orientation == "vertical"
  # the cm of a label across the category axis: its width or its height
  across <- function(text, pt, bold = FALSE) {
    if (!length(text)) return(0)
    if (vertical) {
      cpb_text_width_cm(text, bold = bold, size_pt = pt)
    } else {
      pt / 72.27 * 2.54
    }
  }
  # the least cm per unit for a label of `cm` beyond `start` units
  least <- function(cm, start) {
    free <- 1 - width / 2 - start
    if (free <= 0) Inf else (cm + 2 * gap_cm) / free
  }
  need <- least(across(med, med_pt, med_bold), med_line)
  if (length(quartiles)) {
    need <- max(need, least(across(quartiles, q_pt), width / 2))
  }
  list(cm_per_unit = need, n_units = n_units, n_boxes = n_boxes,
       orientation = orientation)
}

# A box has no sum, so two rows for the same panel, group, category and fill
# level can only be a mistake in the data.
# @noRd
cpb_check_box_duplicates <- function(cats, groups, fills = NULL,
                                     panels = NULL) {
  key <- data.frame(cat = as.character(cats), grp = as.character(groups))
  if (!is.null(fills)) key$fill <- as.character(fills)
  if (!is.null(panels)) key$panel <- as.character(panels)
  dup <- duplicated(key)
  if (any(dup)) {
    first <- key[which(dup)[1], ]
    stop("category `", first$cat, "` occurs more than once in group `",
         first$grp, "`",
         if (!is.null(fills)) paste0(" for fill level `", first$fill, "`"),
         if (!is.null(panels)) paste0(" in panel `", first$panel, "`"),
         ". Boxes cannot be stacked. Remove the duplicate row or add a ",
         "`fill` variable to tell the rows apart.", call. = FALSE)
  }
  invisible(TRUE)
}

# Grouped category rows of a horizontal chart: a bold heading row per group,
# with its categories below it. As in cpb_group_heading_positions(), the
# same category (such as a year) may be in several groups. One row per slot.
# Positions descend from the first slot, so the first group is at the top.
# @noRd
cpb_group_rows <- function(cats, groups, gap = 0.8) {
  cats <- as.factor(cats)
  groups <- as.factor(groups)
  pairs <- unique(data.frame(cat = as.character(cats),
                             grp = as.character(groups),
                             ci = as.integer(cats), gi = as.integer(groups),
                             stringsAsFactors = FALSE))
  pairs <- pairs[order(pairs$gi, pairs$ci), , drop = FALSE]
  out <- NULL
  pos <- 0
  for (g in unique(pairs$grp)) {
    if (!is.null(out)) pos <- pos - gap
    pos <- pos - 1
    out <- rbind(out, data.frame(label = g, cat = NA_character_, grp = g,
                                 heading = TRUE, pos = pos,
                                 stringsAsFactors = FALSE))
    for (ct in pairs$cat[pairs$grp == g]) {
      pos <- pos - 1
      out <- rbind(out, data.frame(label = ct, cat = ct, grp = g,
                                   heading = FALSE, pos = pos,
                                   stringsAsFactors = FALSE))
    }
  }
  out$pos <- out$pos - min(out$pos) + 1
  out
}

# The text of `bar_end_label`: numbers in the style of the figure, with the
# symbol after them (%) or before them (euro), as label_pct_nl() and
# label_euro_nl() do. All labels have the same number of decimals.
# @noRd
cpb_bar_end_labels <- function(values, symbol = "none", style = "dutch") {
  if (is.numeric(values)) {
    acc <- cpb_accuracy(values)
    switch(symbol,
      "%" = label_pct_nl(accuracy = acc, style = style)(values),
      "\u20ac" = label_euro_nl(accuracy = acc, style = style)(values),
      label_number_nl(accuracy = acc, style = style)(values)
    )
  } else {
    # text is printed as it is, with the symbol next to it
    values <- as.character(values)
    switch(symbol,
      "%" = paste0(values, "%"),
      "\u20ac" = paste0("\u20ac", values),
      values
    )
  }
}

# Faceting in house style: the facet title is a bold strip *below*
# its panel and every panel is a
# complete mini-figure with its own axes and axis labels.
cpb_add_facet <- function(p, facet, facet_ncol = NULL, facet_scales = "fixed") {
  if (rlang::quo_is_null(facet)) return(p)
  p + ggplot2::facet_wrap(ggplot2::vars(!!facet), ncol = facet_ncol,
                          scales = facet_scales,
                          strip.position = "bottom",
                          axes = "all", axis.labels = "all")
}

# p's last layer as ggplot2 draws it: stacked per facet panel, NA rows
# dropped, area gaps filled in, histogram bins, with ggplot2's own
# rounding.
cpb_drawn_layer <- function(p, facet, facet_ncol, facet_scales) {
  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)
  # its warnings (e.g. removed NA rows) come again when p is drawn
  suppressWarnings(ggplot2::layer_data(p, length(p$layers)))
}

# The value range of that layer, for the axis to cover exactly.
cpb_drawn_extent <- function(p, facet, facet_ncol, facet_scales) {
  drawn <- cpb_drawn_layer(p, facet, facet_ncol, facet_scales)
  c(drawn$ymin, drawn$ymax, 0)
}

# reverse_legend, legend_ncol and legend_nrow all configure the same
# guide_legend(), so they are resolved together: setting one through a
# wrapper argument must not silently drop the others (which a bare
# guides() call appended after the wrapper would do).
cpb_add_legend_guide <- function(p, aesthetic, reverse = FALSE, ncol = NULL,
                                 nrow = NULL) {
  if (!isTRUE(reverse) && is.null(ncol) && is.null(nrow)) return(p)
  args <- list(ggplot2::guide_legend(reverse = isTRUE(reverse), ncol = ncol,
                                     nrow = nrow))
  names(args) <- aesthetic
  p + do.call(ggplot2::guides, args)
}

# geom_errorbar()'s default legend key is a bare line -- draw_key_path(),
# with no whiskers -- so a capped interval in the plot shows an
# uncapped line in the legend. Returns a key_glyph function that draws
# a capped bar matching the geom's own orientation instead, for use
# where an errorbar layer gets its own named legend key (box_style =
# "dot" does; the plain box styles map fill on the box, not the
# errorbar, so they are unaffected).
cpb_key_errorbar <- function(orientation = c("horizontal", "vertical")) {
  orientation <- match.arg(orientation)
  function(data, params, size) {
    colour <- if (!is.null(data$colour)) data$colour else "black"
    alpha <- if (!is.null(data$alpha)) data$alpha else NA
    colour <- scales::alpha(colour, alpha)
    linewidth <- if (!is.null(data$linewidth)) data$linewidth else 0.5
    linetype <- if (!is.null(data$linetype)) data$linetype else 1
    gp <- grid::gpar(
      col = colour, lwd = linewidth * ggplot2::.pt,
      lty = linetype, lineend = "butt"
    )
    if (orientation == "horizontal") {
      grid::grobTree(
        grid::segmentsGrob(0.15, 0.5, 0.85, 0.5, gp = gp),
        grid::segmentsGrob(0.15, 0.2, 0.15, 0.8, gp = gp),
        grid::segmentsGrob(0.85, 0.2, 0.85, 0.8, gp = gp)
      )
    } else {
      grid::grobTree(
        grid::segmentsGrob(0.5, 0.15, 0.5, 0.85, gp = gp),
        grid::segmentsGrob(0.2, 0.15, 0.8, 0.15, gp = gp),
        grid::segmentsGrob(0.2, 0.85, 0.8, 0.85, gp = gp)
      )
    }
  }
}

# a titled figure always reserves the subtitle line, so the gap between
# title and panel is stable whether or not a subtitle is set
cpb_reserve_subtitle <- function(title, subtitle, force = FALSE) {
  # force: a plot with a right-hand sec_ylab caption needs the
  # subtitle row reserved too, whether or not there is a title -- the
  # caption is placed on that row (see cpb_add_sec_ylab_grob() in
  # save.R), and with nothing else giving that row real height,
  # save_cpb() ends up squeezing the caption into the tick-label row
  # below it instead, overlapping the axis's own top value.
  if (is.null(subtitle) && (!is.null(title) || isTRUE(force))) " " else subtitle
}

# The axis titles and subtitle for labs(). ylab names the values, the
# `y` aesthetic, and xlab names the categories, the `x` aesthetic, in
# every orientation. Each caption stands by its own axis. CPB house style
# keeps every caption horizontal, so the caption of the vertical axis goes
# on the subtitle line above the plot area and the caption of the
# horizontal axis under that axis, at the right.
#
# * vertical: ylab on the subtitle line, xlab under the category axis.
# * horizontal, value axis at the bottom: ylab under the value axis
#   (the y aesthetic, drawn horizontally under coord_flip()), xlab on
#   the subtitle line.
# * horizontal, value axis at the top or at both edges: both on the
#   subtitle line, ylab at the right above the value axis and xlab at
#   the left. `top_left` holds the caption at the left, which save_cpb()
#   places, and `side`, the side of ylab's caption, is "right".
#
# An explicit subtitle takes the left of the subtitle line. The caption
# that had that place becomes a rotated axis title.
# `force` works as in cpb_reserve_subtitle().
# The names of the list start with other letters than x and y, so that
# labs$x and labs$y match only themselves.
# @return list(x, y, subtitle, top_left, side)
# @noRd
cpb_axis_labs <- function(title, subtitle, xlab, ylab, orientation = "vertical",
                          value_axis = "bottom", force = FALSE) {
  labs <- list(x = NULL, y = NULL, top_left = NULL, side = "left")
  if (orientation != "horizontal") {
    labs$x <- xlab
    if (is.null(subtitle)) subtitle <- ylab else labs$y <- ylab
  } else if (!value_axis %in% c("top", "both") || is.null(ylab)) {
    if (!value_axis %in% c("top", "both")) labs$y <- ylab
    if (is.null(subtitle)) subtitle <- xlab else labs$x <- xlab
  } else {
    # ylab takes the right of the subtitle line, the left goes to the
    # explicit subtitle or else to xlab
    labs$side <- "right"
    if (is.null(subtitle)) {
      labs$top_left <- xlab
    } else {
      labs$top_left <- subtitle
      labs$x <- xlab
    }
    subtitle <- ylab
  }
  labs$subtitle <- cpb_reserve_subtitle(title, subtitle, force = force)
  labs
}

# Gives a plot the captions of cpb_axis_labs() that stand outside labs():
# the caption at the left of the subtitle line, and the right-hand
# placement of ylab's caption, which save_cpb() and print() read. The
# theme puts the subtitle at the right for a plot drawn without the
# fixed figure top too.
# @noRd
cpb_add_top_captions <- function(p, labs) {
  attr(p, "cpb_top_left") <- labs$top_left
  if (identical(labs$side, "right")) {
    attr(p, "cpb_ylab_position") <- "right"
    p <- p + ggplot2::theme(
      plot.title.position = "plot",
      plot.title          = ggplot2::element_text(hjust = 0),
      plot.subtitle       = ggplot2::element_text(hjust = 1)
    )
  }
  p
}

# The discrete fill/colour scale every wrapper falls back to: an
# index-based manual palette when `index` is supplied, the ordinary
# discrete CPB palette otherwise. One source of truth for this choice
# so it can't drift apart between the fill wrappers and the colour
# ones.
cpb_discrete_scale <- function(aesthetic = c("fill", "colour"), index = NULL,
                               palette = "qualitative",
                               labels = ggplot2::waiver(), n_extra = 0,
                               limits = NULL) {
  aesthetic <- match.arg(aesthetic)
  # n_extra: series that share the colours but not this scale. The order of
  # the colours depends on the number of series, so they count too.
  if (is.null(index) && n_extra > 0) {
    pal <- cpb_pal(palette)
    return(ggplot2::discrete_scale(
      aesthetics = aesthetic,
      palette = function(n) pal(n + n_extra)[seq_len(n)],
      na.value = cpb_na, labels = labels, limits = limits
    ))
  }
  if (aesthetic == "fill") {
    if (!is.null(index)) {
      scale_fill_cpb_manual(index = index, palette = palette, labels = labels,
                            limits = limits)
    } else {
      scale_fill_cpb_d(palette = palette, labels = labels, limits = limits)
    }
  } else {
    if (!is.null(index)) {
      scale_colour_cpb_manual(index = index, palette = palette,
                              labels = labels, limits = limits)
    } else {
      scale_colour_cpb_d(palette = palette, labels = labels, limits = limits)
    }
  }
}

# A numeric colour's legend: ordinary legend items rather than a colour
# bar, one per palette colour, at evenly spaced values from the lowest
# to the highest, so both limits are shown. Labels keep two significant digits
# of the step between them.
# @noRd
cpb_numeric_legend_scale <- function(values, style = "dutch") {
  lims <- range(values, na.rm = TRUE)
  # equal steps between the data limits, labelled exactly
  breaks <- cpb_axis_ticks(lims[1], lims[2], max_labels = 7)$breaks
  scale_colour_cpb_c(
    breaks = breaks,
    labels = label_number_nl(accuracy = cpb_label_accuracy(breaks),
                             style = style),
    guide = "legend"
  )
}

# Equally spaced ticks for a numeric x axis from `lo` to `hi` (the
# data, or x_lim). Whole-number data (years) gets whole-number steps.
# `edge`: the axis ends at lo and hi, so both are labelled; when no
# equal step fits, only the two ends are. The axis never runs past hi,
# so a year without data is not labelled. Without `edge` (bars: the
# axis has room around the first and last value) the ticks start at lo
# and the last one may stop short of hi.
# @return list(breaks, lo, hi)
# @noRd
cpb_axis_ticks <- function(lo, hi, whole = FALSE, edge = TRUE, max_labels = 7) {
  span <- hi - lo
  out <- function(breaks) list(breaks = breaks, lo = lo, hi = hi)
  if (!(span > 0)) return(out(lo))
  ks <- 2:(max_labels - 1)
  # a step of 1, 2 or a multiple of 5 reads best; it may take one more label
  nice <- function(step) step %in% c(1, 2) | step %% 5 == 0
  if (whole) {
    exact <- c(ks, max_labels)[span %% c(ks, max_labels) == 0]
    good <- exact[nice(span / exact)]
    exact <- if (length(good)) good else exact[exact <= max(ks)]
    if (length(exact)) {
      k <- max(exact)
      return(out(lo + (0:k) * span / k))
    }
    if (span < 2) return(out(c(lo, hi)))
    if (edge) return(out(c(lo, hi)))
    step <- ceiling(span / (max_labels - 2))
    return(out(lo + (0:floor(span / step)) * step))
  }
  # any step: a round one (1, 2, 2.5 or 5 times a power of ten) if there
  # is one, even at one more label; else 3 or 4; else any. As few
  # decimals as possible.
  mantissa <- function(k) round(span / k / 10^floor(log10(span / k)), 6)
  decimals <- function(k) {
    step <- span / k
    for (d in 0:3) {
      tol <- 1e-9 * max(1, abs(step * 10^d))
      if (abs(step * 10^d - round(step * 10^d)) < tol) return(d)
    }
    4
  }
  ks <- 3:max_labels
  pool <- ks[vapply(ks, mantissa, 0) %in% c(1, 2, 2.5, 5)]
  if (!length(pool)) {
    ks <- 3:(max_labels - 1)
    pool <- ks[vapply(ks, mantissa, 0) %in% c(3, 4)]
    if (!length(pool)) pool <- ks
  }
  k <- pool[order(vapply(pool, decimals, 0), abs(pool - 5))[1]]
  # the last tick is hi itself: a rounding error past the axis end
  # would make ggplot2 drop it
  out(c(lo + (0:(k - 1)) * span / k, hi))
}

# The same for a Date or POSIXct x. Dates on the first of a month get
# calendar breaks: the finest of every month, quarter, half year, year
# (or 2, 5, 10, ... years) that gives at most 5. The axis still runs to
# the first and last month, which are only labelled when they fall on a
# break (#75). With `ends` they always are, with at most 4 breaks in
# between; a break less than half a step from either end is then
# dropped, so labels don't crowd. Others step in equal days (or
# seconds), both ends labelled.
# @noRd
cpb_time_ticks <- function(lo, hi, edge = TRUE, ends = FALSE) {
  first <- inherits(lo, "Date") && all(format(c(lo, hi), "%d") == "01")
  if (first) {
    # months since year 0, so a step that divides 12 (or is a whole
    # number of years) lands on calendar quarters, half years and years
    months <- function(d) {
      as.integer(format(d, "%Y")) * 12L +
        as.integer(format(d, "%m")) - 1L
    }
    a <- months(lo)
    b <- months(hi)
    if (b <= a) return(list(breaks = lo, lo = lo, hi = hi))
    calendar <- function(step, from, to) {
      from <- ceiling(from / step) * step
      if (from <= to) seq(from, to, by = step) else numeric(0)
    }
    for (step in c(1, 3, 6, 12, 24, 60, 120, 240, 600)) {
      if (ends) {
        m <- calendar(step, a + 1, b - 1)
        m <- m[m - a >= step / 2 & b - m >= step / 2]
        if (length(m) <= 4) break
      } else {
        m <- calendar(step, a, b)
        if (length(m) <= 5) break
      }
    }
    if (ends) m <- c(a, m, b)
    breaks <- as.Date(sprintf("%d-%02d-01", m %/% 12, m %% 12 + 1))
    return(list(breaks = breaks, lo = lo, hi = hi))
  }
  tk <- cpb_axis_ticks(as.numeric(lo), as.numeric(hi), whole = FALSE,
                       edge = edge, max_labels = 5)
  # no `%||%`: base R only has it from 4.4
  tz <- if (is.null(attr(lo, "tzone"))) "" else attr(lo, "tzone")
  back <- if (inherits(lo,
                       "Date")) as.Date else function(x) as.POSIXct(x, tz = tz)
  list(breaks = back(tk$breaks), lo = lo, hi = hi)
}

# The ticks and axis range of a numeric, Date or POSIXct x, shared by
# cpb_x_scale() and cpb_x_flush_xlim() so they cannot disagree.
# @noRd
cpb_x_ticks <- function(xvals, lo, hi, edge, ends = FALSE, x_acc = NULL) {
  if (inherits(xvals, c("Date", "POSIXt"))) return(cpb_time_ticks(lo, hi,
                                                                  edge, ends))
  if (!is.null(x_acc)) {
    if (!is.numeric(x_acc) || length(x_acc) != 1 || !(x_acc > 0)) {
      stop("`x_acc` is one positive number, the step between the ticks ",
           "of the x-axis, such as x_acc = 5.", call. = FALSE)
    }
    # the multiples of x_acc inside the axis, so 1999.083 to 2025.917 with
    # x_acc = 5 is labelled 2000, 2005, ... 2025
    first <- ceiling(lo / x_acc - 1e-9)
    last <- floor(hi / x_acc + 1e-9)
    if (last >= first) {
      return(list(breaks = (first:last) * x_acc, lo = lo, hi = hi))
    }
  }
  whole <- all(c(xvals, lo, hi) == round(c(xvals, lo, hi)), na.rm = TRUE)
  cpb_axis_ticks(lo, hi, whole, edge)
}

# Round, labelled ends for a colour bar, as tight around the data as 3
# to 5 evenly spaced labels allow.
# @noRd
cpb_bar_breaks <- function(values) {
  r <- range(values, na.rm = TRUE)
  candidates <- lapply(3:5, function(n) {
    br <- pretty(r, n = n)
    steps <- length(br) - 1
    # every k-th break, so both ends stay labelled
    k <- Find(function(k) steps %% k == 0 && steps / k + 1 <= 5, seq_len(steps))
    if (!is.null(k)) br[seq(1, length(br), by = k)]
  })
  ok <- Filter(function(br) length(br) >= 3, candidates)
  if (!length(ok)) return(pretty(r, n = 3))
  ok[[which.min(vapply(ok, function(br) diff(range(br)), 0))]]
}

# Dates as short as all breaks allow: 2020, 2020-07 or 2020-07-15.
# @noRd
cpb_date_labels <- function(x) {
  x <- as.Date(x)
  fmt <- if (all(format(x, "%m-%d") == "01-01", na.rm = TRUE)) {
    "%Y"
  } else if (all(format(x, "%d") == "01", na.rm = TRUE)) {
    "%Y-%m"
  } else {
    "%Y-%m-%d"
  }
  format(x, fmt)
}

# A numeric, Date or POSIXct x axis labels its first and last value
# (cpb_axis_ticks()); `domain` is the data, or x_lim when given. A
# whole-number x axis (almost always a year) never gets a fractional
# break: both ggplot2 and pretty() can pick one for some ranges (e.g.
# 2020-2021 -> 2020, 2020.2, ..., 2021).
#
# `flush` (x_lim_follow_data's own job) is handled here, via the
# scale, only for a discrete x. A numeric x's flush goes through the
# coord's own xlim instead (cpb_x_flush_xlim() below), since unlike a
# scale's expand it survives a caller adding their own
# scale_x_continuous() afterward (e.g. for minor ticks). A discrete x
# can't use that trick: a blanket coord-level expand = FALSE also
# strips its default padding, clipping markers/labels at the first/last
# category (a real bug, previously found and fixed) -- so it keeps the
# more limited, collision-prone scale-based flush instead.
cpb_x_scale <- function(p, x, data, flush, domain = NULL, bars = FALSE,
                        ends = FALSE, x_acc = NULL) {
  xvals <- rlang::eval_tidy(x, data)
  user_lim <- !is.null(domain)
  if (is.null(domain)) domain <- xvals
  # a Date/POSIXct x is continuous, not categorical: is.numeric() is
  # FALSE for both, so without these branches it fell through to
  # scale_x_discrete(), which cannot map it at all. Its flush already
  # comes from the coord (cpb_x_flush_xlim()), as for a numeric x.
  if (!is.null(x_acc) && !is.numeric(xvals)) {
    stop("`x_acc` is for a numeric `x`, such as a year. A date axis has ",
         "calendar ticks, see `x_ticks_ends`.", call. = FALSE)
  }
  if (inherits(xvals, c("Date", "POSIXt")) || is.numeric(xvals)) {
    edge <- user_lim || !bars
    # an explicit x_lim is always labelled at both ends
    tk <- cpb_x_ticks(xvals, min(domain, na.rm = TRUE),
                      max(domain, na.rm = TRUE),
                      edge, ends = ends || user_lim, x_acc = x_acc)
    if (inherits(xvals, "Date")) {
      p + ggplot2::scale_x_date(breaks = tk$breaks, labels = cpb_date_labels)
    } else if (inherits(xvals, "POSIXt")) {
      p + ggplot2::scale_x_datetime(breaks = tk$breaks)
    } else {
      p + ggplot2::scale_x_continuous(breaks = tk$breaks)
    }
  } else {
    p + ggplot2::scale_x_discrete(
      labels = cpb_label_wrap(),
      expand = if (isTRUE(flush)) {
        ggplot2::expansion(mult = 0)
      } else {
        ggplot2::waiver()
      }
    )
  }
}

# Wraps each element of `text` at `width` characters -- but any "\n"
# already in an element is the caller's own deliberate line break and
# is always kept exactly as given, never reflowed away by a fresh
# scales::label_wrap() pass (which alone would just collapse it back
# to a space and rewrap the whole thing from scratch, silently
# discarding where the caller actually wanted the break); only an
# individual *line* that is itself still too wide for `width` gets
# wrapped further, on its own. Shared by cpb_label_wrap() and
# cpb_wrap_capped() below, so a manual "\n" a caller puts in a
# category, legend, or wedge label is honoured the same way in each.
cpb_wrap_respecting_breaks <- function(text, width) {
  vapply(text, function(t) {
    if (is.na(t)) return(NA_character_)
    lines_in <- strsplit(t, "\n", fixed = TRUE)[[1]]
    if (length(lines_in) <= 1) return(unname(scales::label_wrap(width)(t)))
    out <- vapply(lines_in, function(ln) {
      if (nchar(ln) <= width) ln else unname(scales::label_wrap(width)(ln))
    }, character(1))
    paste(out, collapse = "\n")
  }, character(1), USE.NAMES = FALSE)
}

# The house wrap width, in characters, of a donut wedge label (see
# cpb_wrap_capped() below).
cpb_wrap_width_default <- 18

# The category labels as drawn. A label breaks over more lines only where
# it has a "\n", so its author chooses the break. A long label of a
# horizontal chart makes the plot area narrower, and save_cpb() gives a
# message when the labels take a large part of the figure. Long labels
# side by side in a vertical chart give a warning in save_cpb(). With a
# `width` in characters a line longer than that breaks too. Used both as
# a scale `labels` formatter (a function) and applied directly to a
# literal label vector (the grouped wrappers' own custom-positioned
# scale_x_continuous() breaks/labels).
cpb_label_wrap <- function(width = Inf) {
  function(x) {
    if (is.finite(width)) return(cpb_wrap_respecting_breaks(x, width))
    # plain text, without the attributes a scale gives its breaks
    out <- as.character(x)
    attributes(out) <- NULL
    out
  }
}

# Wraps text at `width` (respecting any manual "\n" already in it --
# see cpb_wrap_respecting_breaks()), then caps the *number* of
# resulting lines at `max_lines` -- an unbounded wrap still leaves an
# unbounded label height (a full sentence wraps onto as many lines as
# it takes), which can grow taller than whatever fixed vertical
# spacing the label sits in (e.g. adjacent donut wedge labels, or the
# fixed line height a plot title's panel budgets for). Cutting the
# *text* off at some fixed character count instead would break words
# mid-word and still not bound the line count if width is small;
# capping lines directly bounds height regardless of width, input
# length, or how many of those lines came from a manual break. Only
# the truncated case gets a trailing "..." -- a label that already fit
# within max_lines is returned exactly as wrapped.
cpb_wrap_capped <- function(text, width = cpb_wrap_width_default,
                            max_lines = 3) {
  wrapped <- cpb_wrap_respecting_breaks(text, width)
  vapply(wrapped, function(w) {
    lines <- strsplit(w, "\n", fixed = TRUE)[[1]]
    if (length(lines) <= max_lines) return(w)
    kept <- lines[seq_len(max_lines)]
    kept[max_lines] <- paste0(kept[max_lines], "...")
    paste(kept, collapse = "\n")
  }, character(1), USE.NAMES = FALSE)
}

# The coord-based half of x_lim_follow_data's flush, for a numeric x
# only -- see cpb_x_scale() above for why. Returns NULL (nothing to
# add) for a discrete x or when flush is not wanted, so callers can
# unconditionally fold this into whatever xlim they would otherwise
# pass their own coord_cartesian()/coord_flip() -- an explicit x_lim
# from the caller already wins outright (this is never called when
# x_lim is set).
#
# `pad` extends the raw data range by a fixed amount on each side --
# for cpb_col()'s own bars specifically (see there for why: a bar's
# own width sticks out past its x position by half of it, which the
# data values alone know nothing about, and clip is "off" here by
# default now, so that overhang would otherwise render spilling past
# the panel instead of being invisibly cropped the way it used to be).
cpb_x_flush_xlim <- function(x, data, flush, pad = 0) {
  if (!isTRUE(flush)) return(NULL)
  xvals <- rlang::eval_tidy(x, data)
  if (!is.numeric(xvals) && !cpb_is_datetime(xvals)) return(NULL)
  r <- range(xvals, na.rm = TRUE)
  # bars (pad > 0) have room around the first and last value
  tk <- cpb_x_ticks(xvals, r[1], r[2], edge = pad == 0)
  c(tk$lo, tk$hi) + c(-pad, pad)
}

# Date/POSIXct (incl. data.table's IDate, which inherits from Date):
# continuous on the x axis, but is.numeric() is FALSE for them.
cpb_is_datetime <- function(x) {
  inherits(x, c("Date", "POSIXt"))
}

# cpb_box() and cpb_dot() share the same orientation-aware coord +
# x_lim_follow_data handling byte for byte; kept as one function so
# the two can't drift apart when either one changes. skip_x_flush:
# cpb_box() adds its own wider x scale right after this call when
# box_labels needs the room (see below), which would otherwise just
# get silently added on top of (and replace) the flush one from here,
# for no visible difference other than a "scale already present"
# warning.
#
# clip is "off": a flush axis (x or value) legitimately puts a real
# data point (a p5/p95 marker, box_style = "dot"'s own dot, ...)
# exactly on the panel edge, and clip = "on" would cut half of its
# symbol off there for no reason. The value axis never needs clipping
# any more -- its breaks are extended to span the data, so nothing
# falls outside it (see cpb_flush_scale_args()). An explicit x_lim is
# different: it is documented as a deliberate visual crop ("a bar just
# outside the window still contributes to breaks/totals but is only
# clipped for display"), so that one keeps clipping.
cpb_apply_coord <- function(p, orientation, x_lim, value_limits,
                            x, data, x_lim_follow_data, has_group,
                            skip_x_flush = FALSE, scale_args = NULL,
                            x_acc = NULL) {
  clip <- cpb_clip(x_lim, scale_args)
  do_flush <- is.null(x_lim) && !has_group && !skip_x_flush
  flush_xlim <- if (do_flush) cpb_x_flush_xlim(x, data,
                                               x_lim_follow_data) else NULL
  xlim_final <- if (!is.null(x_lim)) x_lim else flush_xlim

  # expand = FALSE only to skip the *default* expansion flush_xlim
  # itself already excludes -- ggplot2's coord_cartesian(expand =)
  # is otherwise a single blanket switch for both axes, which would
  # strip the value axis's own (already zero, via cpb_flush_scale_args())
  # expansion too if forced off unconditionally; TRUE here just means
  # "leave that alone", not "add padding"
  expand <- is.null(flush_xlim)
  if (orientation == "horizontal") {
    p <- p + if (!is.null(value_limits) || !is.null(xlim_final)) {
      ggplot2::coord_flip(xlim = xlim_final, ylim = value_limits, clip = clip,
                          expand = expand)
    } else {
      ggplot2::coord_flip(clip = clip)
    }
  } else if (!is.null(value_limits) || !is.null(xlim_final)) {
    p <- p + ggplot2::coord_cartesian(
      xlim = xlim_final, ylim = value_limits, clip = clip, expand = expand
    )
  } else if (clip == "off") {
    # covers every other reason the caller asked for clip = "off"
    # (has_group, box_labels, box_style = "dot", has_sec, ...) even
    # when there's no x_lim/value_limits to otherwise trigger a
    # coord_cartesian() call at all
    p <- p + ggplot2::coord_cartesian(clip = "off")
  }
  if (do_flush) {
    p <- cpb_x_scale(p, x, data, flush = isTRUE(x_lim_follow_data),
                     x_acc = x_acc)
  } else if (!is.null(x_lim) && !has_group && !skip_x_flush) {
    p <- cpb_x_scale(p, x, data, flush = FALSE, domain = x_lim, x_acc = x_acc)
  }
  p
}

# The house single-colour fallback used wherever a wrapper draws one
# flat colour in the absence of a fill/colour mapping: an explicit
# override if supplied, else the given CPB palette position. One
# source of truth for the "no mapping" default across every wrapper.
cpb_single_colour <- function(value, index = 6) {
  if (is.null(value)) unname(cpb_cols(index)) else value
}

# The number of series in a column that is mapped to fill or colour.
cpb_n_series <- function(values) length(unique(values[!is.na(values)]))

# The series of `sec_y` and `extra_y`: one column, or several written as
# c(a, b). A list with one quosure per series, empty for NULL.
cpb_series_quos <- function(q) {
  if (rlang::quo_is_null(q)) return(list())
  e <- rlang::quo_get_expr(q)
  if (is.call(e) && identical(e[[1]], as.name("c")) && length(e) > 1) {
    env <- rlang::quo_get_env(q)
    return(lapply(as.list(e)[-1], rlang::new_quosure, env = env))
  }
  list(q)
}

# A setting with one value per series: a single value holds for every
# series, otherwise there must be one value for each. NULL stays NULL.
cpb_per_series <- function(value, n, name) {
  if (is.null(value) || n < 1) return(value)
  if (length(value) == 1) return(rep(value, n))
  if (length(value) != n) {
    stop("`", name, "` has ", length(value), " values for ", n,
         " series: give one value, or one value per series.", call. = FALSE)
  }
  value
}

# The legend names of the series: the given labels, or the column names.
cpb_series_labels <- function(quos, labels, name) {
  own <- vapply(quos, rlang::as_label, character(1))
  if (is.null(labels)) return(own)
  cpb_per_series(labels, length(quos), name)
}

# The choice(s) of an argument such as sec_type = c("line", "point", "col").
# Left at its default it is the first choice. A vector of choices, one for
# each series, is kept.
cpb_match_choices <- function(value, choices, name) {
  if (identical(value, choices)) return(choices[[1]])
  value <- as.character(value)
  bad <- setdiff(value, choices)
  if (length(bad)) {
    stop("`", name, "` should be one of ",
         paste0("\"", choices, "\"", collapse = ", "), ", not \"", bad[[1]],
         "\".", call. = FALSE)
  }
  value
}

# The colour of the series on the second axis. An explicit sec_colour wins.
# Otherwise it counts as one more series and takes the next colour of the
# palette: the first colour, in the order the series take
# them, that the primary series do not use. `used` holds the primary colours
# when they do not come from the palette.
cpb_sec_colour <- function(sec_colour, palette, n_primary = 1, index = NULL,
                           used = NULL, n_sec = 1) {
  if (!is.null(sec_colour)) return(sec_colour)
  swatches <- unname(cpb_palette_colours(palette))
  n <- n_primary + n_sec
  ordered <- if (palette %in% c("qualitative", "extended")) {
    # not through cpb_pal(), which would warn a second time for "extended"
    swatches[cpb_series_positions(length(swatches), n)]
  } else {
    # a ramp gives n colours of its own for n series
    unique(c(suppressWarnings(cpb_pal(palette)(n)), swatches))
  }
  if (is.null(used)) {
    primary <- if (is.null(index)) ordered else swatches[index]
    used <- primary[seq_len(min(n_primary, length(primary)))]
  }
  free <- ordered[!toupper(ordered) %in% toupper(used)]
  if (!length(free)) free <- ordered
  # one colour for each series on the second axis
  rep_len(free, n_sec)
}

# A horizontal chart reads from the top down: the first category is
# at the top and, in a dodge, so is the first
# series. A stack starts with the first series, at the bottom or at the left.

# Reversed levels, to give the series of a dodge the opposite order.
cpb_rev_levels <- function(values) {
  f <- factor(values)
  factor(f, levels = rev(levels(f)))
}

# The category axis of a horizontal chart becomes a discrete one, so it can
# run from the top down. Numbers and dates keep their order and are written
# as on a continuous axis: dates as short as they allow, numbers in full with
# the decimal mark of the style. An expression for `x`, such as
# reorder(k, y), is stored in a column of its own, so it gets the same order
# as a bare column name. Returns the data and the new `x`.
# @noRd
cpb_discrete_x <- function(data, x, style = "dutch") {
  values <- rlang::eval_tidy(x, data)
  if (is.numeric(values) || cpb_is_datetime(values)) {
    lev <- sort(unique(values))
    fmt <- function(v) {
      if (cpb_is_datetime(v)) return(cpb_date_labels(v))
      format(v, scientific = FALSE, trim = TRUE,
             decimal.mark = if (style == "english") "." else ",")
    }
    values <- factor(fmt(values), levels = unique(fmt(lev)))
  } else if (rlang::quo_is_symbol(x)) {
    return(list(data = data, x = x))
  }
  data <- as.data.frame(data)
  name <- if (rlang::quo_is_symbol(x)) rlang::as_name(x) else "cpb__cat"
  data[[name]] <- values
  list(data = data, x = rlang::quo(.data[[!!name]]))
}

# Turns the discrete category axis of a horizontal chart upside down. It
# changes the scale the plot already has, so its labels and spacing stay.
cpb_top_down <- function(p) {
  scale <- p$scales$get_scales("x")
  if (is.null(scale)) return(p + ggplot2::scale_x_discrete(limits = rev))
  new <- scale$clone()
  new$limits <- rev
  p$scales <- p$scales$clone()
  p$scales$scales <- Filter(function(s) !"x" %in% s$aesthetics,
                            p$scales$scales)
  p + new
}

# The house style bolds the zero line only when zero actually falls
# within the lo-hi span -- an unconditional hline at 0 would stretch
# an all-positive chart (e.g. an index series) down to zero. Used
# wherever `zeroline` defaults to auto-detecting from the data instead
# of a fixed TRUE/FALSE.
cpb_zeroline_auto <- function(lo, hi) {
  is.numeric(lo) && is.numeric(hi) &&
    min(lo, na.rm = TRUE) <= 0 && max(hi, na.rm = TRUE) >= 0
}

# ---- sec_y helpers ----
#
# Shared machinery behind `sec_y`: a second series drawn on its own
# right-hand axis, in wrappers like cpb_col(). Every wrapper that
# supports sec_y calls all five of these, in the same order.
#
# The core idea: the secondary series has its own value range (say,
# 0-3), but is drawn on the same panel as the primary bars, whose range
# differs (say, 0-20). So every secondary value is converted to a
# "primary axis position" before drawing, and the right-hand axis shows
# the reverse conversion, so its labels read in the secondary series'
# own units again.

# Calculates secondary breaks matching the number of primary gridlines N,
# ensuring right y-axis ticks align at the exact height of left y-axis
# gridlines.
odd_elements <- function(x) {
  x[seq(1, length(x), by = 2)]
}

# The breaks of the second axis when the value axis crosses zero and so does
# the second series: the same number of gridlines, with zero on the same
# one, so a column starts on the zero line of both axes. The step is the
# smallest round one that holds the data. NULL when this does not apply: the
# primary axis has no gridline at zero, or the data of the second series
# does not run on both sides of zero.
cpb_sec_zero_breaks <- function(primary_breaks, sec_vals) {
  finite <- sec_vals[is.finite(sec_vals)]
  n <- length(primary_breaks)
  if (!length(finite) || min(finite) >= 0 || max(finite) <= 0) return(NULL)
  tol <- 1e-9 * diff(range(primary_breaks))
  zero <- which(abs(primary_breaks) < tol)
  if (length(zero) != 1 || zero == 1 || zero == n) return(NULL)
  need <- max(-min(finite) / (zero - 1), max(finite) / (n - zero))
  power <- 10^floor(log10(need))
  step <- NULL
  for (m in c(1, 2, 2.5, 3, 4, 5, 10)) {
    if (m * power >= need * (1 - 1e-9)) {
      step <- m * power
      break
    }
  }
  (seq_len(n) - zero) * step
}

cpb_find_sec_breaks <- function(primary_breaks, sec_vals, sec_limits = NULL,
                                sec_at = NULL, sec_scale_auto = TRUE) {
  n_labels <- length(primary_breaks)
  if (n_labels < 2) {
    stop("The primary value axis must have at least 2 breaks for `sec_y` ",
         "mapping.", call. = FALSE)
  }

  # A high-to-low sec_limits/sec_at reads naturally enough as "the range
  # 15 to 25, written the other way round", but every step below (and
  # the linear mapping cpb_sec_map() anchors on the result) assumes
  # low-to-high: left descending, the axis comes out with its boundary
  # labels dropped and the rest against the wrong gridlines. Sorted
  # here, once, so both arguments behave the same way -- an axis
  # deliberately drawn high-to-low is not something these wrappers
  # support either way, so nothing that used to work changes.
  if (!is.null(sec_at)) {
    sec_at <- sort(sec_at)
  }
  if (!is.null(sec_limits) && is.numeric(sec_limits) &&
        length(sec_limits) == 2) {
    sec_limits <- sort(sec_limits)
  }

  if (!is.null(sec_at)) {
    if (length(sec_at) != n_labels) {
      stop(
        sprintf(
          paste0("Number of values in `sec_at` (%d) must match the number of ",
                 "primary axis gridlines (%d)."),
          length(sec_at), n_labels
        ),
        call. = FALSE
      )
    }
    return(sec_at)
  }

  # both axes cross zero: put the two zeros on the same gridline
  if (is.null(sec_limits) && isTRUE(sec_scale_auto)) {
    aligned <- cpb_sec_zero_breaks(primary_breaks, sec_vals)
    if (!is.null(aligned)) return(aligned)
  }

  # explicit limits are kept, even when they equal the data range
  user_custom_limits <- !is.null(sec_limits)

  if (is.null(sec_limits)) {
    finite <- sec_vals[is.finite(sec_vals)]
    if (!length(finite)) {
      stop("`sec_y` has no values to draw.", call. = FALSE)
    }
    sec_limits <- range(finite)
    if (isTRUE(all.equal(sec_limits[[1]], sec_limits[[2]]))) {
      stop("`sec_y` has the same value everywhere, so its axis has no ",
        "range. Pass `sec_limits` to give it one.",
        call. = FALSE
      )
    }
  }
  if (length(sec_limits) != 2 || !is.numeric(sec_limits) ||
        isTRUE(all.equal(sec_limits[[1]], sec_limits[[2]]))) {
    stop("`sec_limits` must be a length-2 numeric vector spanning a ",
      "non-zero range.",
      call. = FALSE
    )
  }

  low <- sec_limits[1]
  high <- sec_limits[2]

  # data past the limits would be drawn off the axis: widen it to round
  # values instead, as value_limits does
  widened <- FALSE
  if (user_custom_limits) {
    finite <- sec_vals[is.finite(sec_vals)]
    tol <- (high - low) * 1e-9
    if (length(finite) &&
          (min(finite) < low - tol || max(finite) > high + tol)) {
      widened <- TRUE
      low <- min(low, finite)
      high <- max(high, finite)
    }
  }

  if ((!isTRUE(sec_scale_auto) || user_custom_limits) && !widened) {
    sec_breaks <- seq(low, high, length.out = n_labels)
  } else {
    sec_breaks <- pretty(c(low, high), n = n_labels)
    n <- n_labels - length(sec_breaks)
    delta <- if (length(sec_breaks) >= 2) {
      diff(sec_breaks[1:2])
    } else {
      (high - low) / n_labels
    }

    while (n != 0) {
      if (n > 0) {
        for (i in seq_len(n)) {
          if ((low - sec_breaks[1]) < (utils::tail(sec_breaks, 1) - high)) {
            sec_breaks <- c(sec_breaks[1] - delta, sec_breaks)
          } else {
            sec_breaks <- c(sec_breaks, utils::tail(sec_breaks, 1) + delta)
          }
        }
      } else {
        sec_breaks <- odd_elements(sec_breaks)
        delta <- if (length(sec_breaks) >= 2) diff(sec_breaks[1:2]) else delta
      }
      n <- n_labels - length(sec_breaks)
    }
  }
  if (widened) {
    message(
      "ggcpb: the data of `sec_y` (",
      paste(signif(range(sec_vals, na.rm = TRUE), 4), collapse = " to "),
      ") runs past `sec_limits`, so the right axis is widened to ",
      paste(signif(range(sec_breaks), 4), collapse = " to "), "."
    )
  }

  sec_breaks
}

cpb_sec_map <- function(sec_vals, sec_limits = NULL, prim_min = NULL,
                        prim_max = NULL,
                        primary_breaks = NULL, sec_at = NULL,
                        sec_scale_auto = TRUE) {
  if (!is.numeric(sec_vals)) {
    stop("`sec_y` must be a numeric column.", call. = FALSE)
  }

  if (!is.null(prim_min) && !is.null(prim_max)) {
    if (isTRUE(all.equal(prim_min, prim_max))) {
      stop("the primary value axis has no range for `sec_y` to map onto.",
           call. = FALSE)
    }
    if (is.null(primary_breaks)) {
      primary_breaks <- seq(prim_min, prim_max, length.out = 5)
    }
  } else if (!is.null(primary_breaks) && length(primary_breaks) == 2 &&
               !is.null(sec_limits) && is.numeric(sec_limits)) {
    legacy_sec_limits <- primary_breaks
    legacy_prim_min <- sec_limits
    legacy_prim_max <- prim_min
    if (isTRUE(all.equal(legacy_prim_min, legacy_prim_max))) {
      stop("the primary value axis has no range for `sec_y` to map onto.",
           call. = FALSE)
    }
    primary_breaks <- seq(legacy_prim_min, legacy_prim_max, length.out = 5)
    sec_limits <- legacy_sec_limits
  } else if (!is.null(primary_breaks) && length(primary_breaks) == 2) {
    if (isTRUE(all.equal(primary_breaks[1], primary_breaks[2]))) {
      stop("the primary value axis has no range for `sec_y` to map onto.",
           call. = FALSE)
    }
    primary_breaks <- seq(primary_breaks[1], primary_breaks[2], length.out = 5)
  }

  if (is.null(primary_breaks)) {
    primary_breaks <- seq(0, 1, length.out = 5)
  }

  sec_breaks <- cpb_find_sec_breaks(
    primary_breaks, sec_vals, sec_limits = sec_limits, sec_at = sec_at,
    sec_scale_auto = sec_scale_auto
  )

  # TRUE when the breaks are an even split of sec_limits, not pretty().
  # Those are arbitrary fractions, so cpb_sec_axis() caps their label
  # precision. An explicit sec_at is left alone.
  user_custom_limits <- is.numeric(sec_limits) && length(sec_limits) == 2
  forced_linear <- is.null(sec_at) &&
    (!isTRUE(sec_scale_auto) || user_custom_limits)

  p_min <- primary_breaks[1]
  p_max <- primary_breaks[length(primary_breaks)]
  s_min <- sec_breaks[1]
  s_max <- sec_breaks[length(sec_breaks)]

  if (isTRUE(all.equal(p_min, p_max))) {
    stop("the primary value axis has no range for `sec_y` to map onto.",
         call. = FALSE)
  }

  list(
    prim_min = p_min,
    prim_max = p_max,
    sec_min = s_min,
    sec_max = s_max,
    sec_breaks = sec_breaks,
    primary_breaks = primary_breaks,
    forced_linear = forced_linear
  )
}

# The primary <-> secondary conversion, as a two-point interpolation
# between the two axes' outermost breaks rather than a precomputed
# slope/intercept pair.
#
# Why it matters: ggplot2 derives the secondary axis's own range by
# resampling the primary range through this function and taking range()
# of the result, then censors any break outside it with a strict
# `<`/`>`, no tolerance (AxisSecondary$break_info() -> oob_censor_any()).
# Our outermost breaks sit exactly on that boundary by construction, so
# a transform that lands even 1 ulp inside loses its first or last tick
# label. A slope/intercept form does exactly that: both constants come
# out of a division, so neither endpoint round-trips exactly.
#
# Here the low end is exact for free -- at v == from_lo the (v - from_lo)
# term is exactly 0, so the result is to_lo unchanged. The high end is
# not: multiplying by (to_hi - to_lo) then dividing by (from_hi - from_lo)
# does not cancel exactly in floating point, so it is pinned explicitly.
cpb_sec_interp <- function(v, from_lo, from_hi, to_lo, to_hi) {
  out <- to_lo + (v - from_lo) * (to_hi - to_lo) / (from_hi - from_lo)
  out[which(v == from_hi)] <- to_hi
  out
}

# Maps secondary y-axis values onto primary y-axis positions for drawing
# secondary series (lines, points, or bars).
cpb_sec_to_primary <- function(v, sec_map) {
  cpb_sec_interp(v, sec_map$sec_min, sec_map$sec_max,
                 sec_map$prim_min, sec_map$prim_max)
}

# Builds the right-hand secondary axis, converting primary y-axis positions
# back into secondary values with formatted tick labels.
cpb_sec_axis <- function(sec_map, accuracy = NULL, sec_axis_labels = NULL,
                         style = "dutch", primary_breaks = NULL) {
  to_sec <- function(v) {
    cpb_sec_interp(v, sec_map$prim_min, sec_map$prim_max,
                   sec_map$sec_min, sec_map$sec_max)
  }

  breaks_val <- if (!is.null(sec_map$sec_breaks)) {
    sec_map$sec_breaks
  } else if (!is.null(primary_breaks)) {
    to_sec(primary_breaks)
  } else {
    to_sec(c(sec_map$prim_min, sec_map$prim_max))
  }

  # Resolve the label accuracy. On a forced linear split the breaks are
  # arbitrary fractions (97.142857...), so the labels get as many
  # decimals as it takes to stay true to the tick (cpb_label_accuracy()).
  # An explicit sec_accuracy wins.
  acc <- accuracy
  if (is.null(acc) && is.null(sec_axis_labels) &&
        isTRUE(sec_map$forced_linear)) {
    acc <- cpb_label_accuracy(breaks_val)
  }

  labels_arg <- if (!is.null(sec_axis_labels)) {
    sec_axis_labels
  } else {
    label_number_nl(accuracy = acc, style = style)
  }

  # An explicit sec_accuracy coarser than the break spacing rounds every
  # break to the same text: gridlines still right, but the axis reads as
  # though it repeats itself. (The auto path above already backs off.)
  if (!is.null(accuracy) && is.null(sec_axis_labels)) {
    shown <- tryCatch(labels_arg(breaks_val), error = function(e) NULL)
    if (!is.null(shown) && anyDuplicated(shown) > 0) {
      warning(
        "ggcpb: `sec_accuracy` = ", accuracy, " rounds the secondary axis's ",
        "breaks to only ", length(unique(shown)), " distinct label(s) for ",
        length(breaks_val), " gridlines (",
        paste(unique(shown), collapse = ", "),
        "). Use a finer `sec_accuracy` -- the breaks themselves are ",
        round(min(diff(sort(breaks_val))), 6), " apart.",
        call. = FALSE
      )
    }
  }

  ggplot2::sec_axis(
    transform = to_sec,
    breaks = breaks_val,
    labels = labels_arg
  )
}

# Columns on the second axis start at its zero. The mapping puts that zero at
# cpb_sec_to_primary(0, sec_map) on the primary scale.
# @noRd
cpb_sec_col_base <- function(sec_map) {
  cpb_sec_to_primary(0, sec_map)
}

# The position of columns that start at `base` instead of at zero: the column
# runs from `base` to its value. Every column keeps its value as `y`, so the
# scale keeps every column that lies on the axis.
# @noRd
cpb_position_base <- function(base) {
  ggplot2::ggproto(NULL, ggplot2::Position,
    compute_layer = function(self, data, params, layout) {
      data$ymin <- pmin(data$y, base)
      data$ymax <- pmax(data$y, base)
      data
    }
  )
}

# The values the second axis is fitted to. Columns need their zero on the
# axis, so with a series of sec_type = "col" the zero joins the values. A
# range the caller gives with `sec_limits` or `sec_at` stays as given, with a
# message when it leaves out the zero.
# @noRd
cpb_sec_fit_values <- function(sec_vals, sec_type, sec_limits = NULL,
                               sec_at = NULL) {
  if (!any(sec_type == "col")) return(sec_vals)
  given <- if (!is.null(sec_at)) sec_at else sec_limits
  if (is.null(given)) return(c(sec_vals, 0))
  if (is.numeric(given) && (min(given) > 0 || max(given) < 0)) {
    message("ggcpb: the second axis leaves out zero, so the columns of ",
            "`sec_y` start at the edge of the plot area. Leave out ",
            "`sec_limits` and `sec_at` to start them at zero, or use ",
            "sec_type = \"line\".")
  }
  sec_vals
}

# The gridlines of both axes when the second axis has a zero: zero on a
# gridline of the second axis, and on the zero gridline of the first axis
# when that one has a zero too. The first axis gets extra gridlines when the
# second series needs room past its zero. A second series on one side of
# zero gets a zero too when the first axis has one, as long as its data
# fill at least half of the second axis. Returns list(primary, sec_at), or
# NULL when `sec_limits` or `sec_at` is given, sec_scale_auto is FALSE, or
# the second axis keeps its own range.
# @noRd
cpb_sec_align <- function(primary_breaks, sec_vals, sec_type,
                          sec_limits = NULL, sec_at = NULL,
                          sec_scale_auto = TRUE) {
  if (!is.null(sec_limits) || !is.null(sec_at) ||
        !isTRUE(sec_scale_auto) || length(primary_breaks) < 2) {
    return(NULL)
  }
  finite <- sec_vals[is.finite(sec_vals)]
  if (!length(finite)) return(NULL)
  cols <- any(sec_type == "col")
  low <- min(finite, if (cols) 0)
  high <- max(finite, if (cols) 0)
  if (!(high > low)) return(NULL)
  # the second axis has a zero: columns, data on both sides of zero, or an
  # axis that reaches zero by itself
  plain <- tryCatch(
    cpb_find_sec_breaks(primary_breaks, finite, sec_scale_auto = TRUE),
    error = function(e) NULL
  )
  has_zero <- cols || (low < 0 && high > 0) ||
    (!is.null(plain) && min(plain) <= 0 && max(plain) >= 0)
  n <- length(primary_breaks)
  tol <- 1e-9 * diff(range(primary_breaks))
  z0 <- which(abs(primary_breaks) < tol)
  # a second series on one side of zero still gets a zero on the zero
  # gridline of the first axis, so the two zeros share one gridline. The
  # data then fill at least half of the second axis, or the second axis
  # keeps its own range.
  forced <- !has_zero && length(z0) == 1
  if (!has_zero && !forced) return(NULL)
  data_span <- high - low
  if (forced) {
    low <- min(low, 0)
    high <- max(high, 0)
  }
  fills <- function(res) {
    if (!forced || is.null(res)) return(res)
    if (data_span >= 0.5 * diff(range(res$sec_at))) res else NULL
  }
  nice <- function(need) {
    if (!is.finite(need)) return(Inf)
    if (need <= 0) return(0)
    power <- 10^floor(log10(need))
    for (m in c(1, 2, 2.5, 3, 4, 5, 10)) {
      if (m * power >= need * (1 - 1e-9)) return(m * power)
    }
  }
  step_at <- function(z, n) {
    below <- if (low < 0) -low / (z - 1) else 0
    above <- if (high > 0) high / (n - z) else 0
    nice(max(below, above))
  }
  if (length(z0) != 1) {
    # the first axis has no zero: zero goes on the gridline that gives the
    # second axis the smallest round step
    steps <- vapply(seq_len(n), step_at, numeric(1), n = n)
    z <- which.min(steps)
    if (!is.finite(steps[z]) || steps[z] == 0) return(NULL)
    return(list(primary = primary_breaks,
                sec_at = (seq_len(n) - z) * steps[z]))
  }
  # both axes have a zero, on one gridline. Extra gridlines below or above
  # the first axis give the second series room, in the step of the first
  # axis or in twice that step. The choice fills the most of both axes,
  # with each extra gridline counting against it, and at most
  # max(n, max_lines) gridlines.
  max_lines <- 8
  d <- diff(primary_breaks[1:2])
  bases <- list(primary_breaks)
  wide <- seq(floor(primary_breaks[1] / (2 * d) + 1e-9) * 2 * d,
              ceiling(primary_breaks[n] / (2 * d) - 1e-9) * 2 * d,
              by = 2 * d)
  if (length(wide) >= 3) bases <- c(bases, list(wide))
  best <- NULL
  for (b in bases) {
    if (!is.null(best)) break
    nb <- length(b)
    zb <- which(abs(b) < tol)
    step_b <- diff(b[1:2])
    for (below in 0:(n - 1)) for (above in 0:(n - 1)) {
      m <- nb + below + above
      if (m > max(n, max_lines)) next
      z <- zb + below
      step <- step_at(z, m)
      if (!is.finite(step) || step == 0) next
      score <- (n - 1) * d / ((m - 1) * step_b) *
        (high - low) / (step * (m - 1)) * 0.9^(below + above)
      if (is.null(best) || score > best$score + 1e-9) {
        best <- list(score = score, b = b, step_b = step_b, below = below,
                     above = above, z = z, step = step, m = m)
      }
    }
  }
  if (is.null(best)) return(NULL)
  b <- best$b
  primary <- c(b[1] - rev(seq_len(best$below)) * best$step_b, b,
               b[length(b)] + seq_len(best$above) * best$step_b)
  fills(list(primary = primary,
             sec_at = (seq_len(best$m) - best$z) * best$step))
}

# The key of the columns of the second axis: a square in their own colour,
# and nothing in the keys of the other series of the same colour scale.
# @noRd
cpb_sec_col_key <- function(own) {
  function(data, params, size) {
    if (!identical(tolower(as.character(data$colour)), tolower(own))) {
      return(grid::nullGrob())
    }
    ggplot2::draw_key_rect(data, params, size)
  }
}

# Draws the secondary series (line, points, or bars) on the primary scale,
# adding a legend key with axis suffix.
# The key's label always gets " (rechteras)" ("right axis") appended --
# the CPB convention for showing which axis a legend entry belongs to.
#
# sec_symbol_size/sec_col_width are exposed, not hardcoded, so e.g.
# sec_type = "point" on cpb_dot() can be sized to match that wrapper's
# own primary `symbol_size`; each wrapper's call site picks its own default.
cpb_sec_layer <- function(p, data, x, sec_vals, sec_map, sec_type,
                          sec_col, sec_lab, sec_linewidth, sec_points,
                          sec_symbol_size, sec_col_width, style = "dutch") {
  # one series, or a list of them: every argument that belongs to a series
  # has one value per series
  if (!is.list(sec_vals)) sec_vals <- list(sec_vals)
  n <- length(sec_vals)
  sec_type <- rep_len(sec_type, n)
  sec_col <- rep_len(sec_col, n)
  sec_lab <- rep_len(sec_lab, n)
  sec_linewidth <- if (is.null(sec_linewidth)) {
    rep(list(NULL), n)
  } else {
    as.list(rep_len(sec_linewidth, n))
  }
  keep <- !duplicated(rlang::eval_tidy(x, data))
  # the columns are drawn first, so the lines and points run over them
  for (i in order(sec_type != "col")) {
    sec_df <- as.data.frame(data)
    sec_df[["cpb__sec"]] <- cpb_sec_to_primary(sec_vals[[i]], sec_map)
    sec_df <- sec_df[keep, , drop = FALSE]
    lab <- sec_lab[[i]]
    if (sec_type[[i]] == "col") {
      base <- cpb_sec_col_base(sec_map)
      p <- p + ggplot2::geom_col(
        data = sec_df,
        ggplot2::aes(x = !!x, y = .data[["cpb__sec"]], colour = !!lab),
        fill = sec_col[[i]], width = sec_col_width,
        position = if (base == 0) "stack" else cpb_position_base(base),
        key_glyph = cpb_sec_col_key(sec_col[[i]])
      )
    } else if (sec_type[[i]] == "point") {
      p <- p + ggplot2::geom_point(
        data = sec_df,
        ggplot2::aes(x = !!x, y = .data[["cpb__sec"]], colour = !!lab),
        size = sec_symbol_size
      )
    } else {
      p <- p + ggplot2::geom_line(
        data = sec_df,
        ggplot2::aes(
          x = !!x, y = .data[["cpb__sec"]], colour = !!lab,
          group = 1
        ),
        linewidth = sec_linewidth[[i]]
      )
      if (isTRUE(sec_points)) {
        # a smaller marker than a standalone sec_type = "point" series --
        # here it is decorating a line, not standing in as the only mark
        p <- p + ggplot2::geom_point(
          data = sec_df,
          ggplot2::aes(x = !!x, y = .data[["cpb__sec"]], colour = !!lab),
          size = sec_symbol_size * 0.7
        )
      }
    }
  }
  sec_values <- sec_col
  names(sec_values) <- sec_lab
  suffix <- if (style == "english") " (right axis)" else " (rechteras)"
  p + ggplot2::scale_colour_manual(
    values = sec_values, name = NULL,
    breaks = sec_lab,
    labels = function(b) paste0(b, suffix)
  )
}

# Step 5: the primary series gets the mirror-image treatment -- once
# there's a second axis, its own legend label(s) get " (linkeras)"
# ("left axis") appended too, so every entry says which axis it
# belongs to. No secondary axis at all: a no-op (ggplot2::waiver()
# keeps the scale's normal default labels).
cpb_linkeras_labels <- function(has_sec, style = "dutch") {
  suffix <- if (style == "english") " (left axis)" else " (linkeras)"
  if (isTRUE(has_sec)) function(b) paste0(b, suffix) else ggplot2::waiver()
}

# cpb_line()/cpb_dot() key the primary and secondary series on one shared
# scale, so cpb_linkeras_labels() (which suffixes every entry) would
# label the sec_y key "(linkeras)" too. This suffixes the sec_y level
# "(rechteras)" and every other level "(linkeras)" instead.
cpb_dual_axis_labels <- function(sec_lab, style = "dutch") {
  left  <- if (style == "english") " (left axis)" else " (linkeras)"
  right <- if (style == "english") " (right axis)" else " (rechteras)"
  function(b) {
    ifelse(as.character(b) %in% sec_lab, paste0(b, right),
           paste0(b, left))
  }
}

# The line of cpb_col(extra_y = ): a series on the same value axis as the
# columns, with a legend key of its own.
# @noRd
cpb_add_extra_y <- function(p, data, x, extra_y, facet, lab, colour,
                           symbol = "line") {
  quos <- cpb_series_quos(extra_y)
  n <- length(quos)
  lab <- cpb_per_series(lab, n, "extra_y_legend_label")
  colour <- cpb_per_series(colour, n, "extra_y_colour")
  symbol <- cpb_per_series(symbol, n, "extra_y_symbol")
  by <- data.frame(x = rlang::eval_tidy(x, data))
  if (!rlang::quo_is_null(facet)) by$facet <- rlang::eval_tidy(facet, data)
  for (i in seq_len(n)) {
    line_df <- as.data.frame(data)
    line_df[["cpb__line"]] <- rlang::eval_tidy(quos[[i]], data)
    once <- !duplicated(data.frame(by, line = line_df[["cpb__line"]]))
    if (anyDuplicated(by[once, , drop = FALSE])) {
      stop("`extra_y` needs one value per `x`, but some have several.",
           call. = FALSE)
    }
    line_df <- line_df[once, , drop = FALSE]
    this_lab <- lab[[i]]
    mapping <- ggplot2::aes(x = !!x, y = .data[["cpb__line"]],
                            colour = !!this_lab, group = 1)
    # "line", "dot" or "dot-line". The legend key shows the same
    if (symbol[[i]] != "dot") {
      p <- p + ggplot2::geom_line(data = line_df, mapping = mapping,
                                  linewidth = 0.55, inherit.aes = FALSE)
    }
    if (symbol[[i]] != "line") {
      p <- p + ggplot2::geom_point(data = line_df, mapping = mapping,
                                   size = 1.6, inherit.aes = FALSE)
    }
  }
  p +
    ggplot2::scale_colour_manual(values = stats::setNames(colour, lab),
                                 breaks = lab, name = NULL)
}

# Step 6: once has_sec is TRUE, the primary fill guide and sec_y's own
# colour guide are two separate ggplot2 guides; stack them into one
# left-aligned block instead of letting them sit side by side, fill
# named first, as in the published figures. override.aes: without
# this, ggplot2 sometimes carries the sec_y point/line layer's own
# colour and point shape into the fill guide's key background (a
# stray dot rendered on top of a fill square) when the two guides are
# stacked like this -- telling the fill guide explicitly to ignore
# those aesthetics is the documented ggplot2 fix for that.
#
# Shared by every fill-primary wrapper with sec_y (cpb_col(),
# cpb_area(), cpb_box()); cpb_line()/cpb_dot() key their primary
# series on colour directly, so sec_y joins that same scale instead
# and never needs this. Previously duplicated byte-for-byte across
# those three wrappers -- kept here as one function so a fix to this
# guide-stacking logic can't land in one wrapper and miss the others.
cpb_add_sec_guides <- function(p, has_sec, reverse_legend, legend_ncol,
                               legend_nrow = NULL) {
  if (!isTRUE(has_sec)) return(p)
  p +
    ggplot2::guides(
      fill = ggplot2::guide_legend(
        order = 1, reverse = isTRUE(reverse_legend),
        ncol = legend_ncol, nrow = legend_nrow,
        override.aes = list(colour = NA, shape = NA)
      ),
      colour = ggplot2::guide_legend(order = 2)
    ) +
    ggplot2::theme(legend.box = "vertical", legend.box.just = "left")
}

# The secondary value axis of cpb_col(), cpb_area(), cpb_box() and
# cpb_dot(): maps sec_y onto the primary breaks, draws it, and adds the
# right axis to scale_args. Reads the wrapper's sec_* arguments by name
# from its frame, like cpb_wrapper_theme().
# @return list(p, scale_args)
# @noRd
cpb_add_sec_y <- function(p, scale_args, env = parent.frame()) {
  a <- mget(c("data", "x", "sec_y", "sec_type", "sec_legend_label",
              "sec_colour",
              "sec_linewidth", "sec_points", "sec_symbol_size", "sec_col_width",
              "sec_accuracy", "sec_limits", "sec_at", "sec_scale_auto",
              "sec_axis_labels",
              "style"), envir = env)
  quos <- cpb_series_quos(a$sec_y)
  n <- length(quos)
  sec_vals <- lapply(quos, rlang::eval_tidy, data = a$data)
  types <- cpb_per_series(a$sec_type, n, "sec_type")
  aligned <- cpb_sec_align(scale_args$breaks, unlist(sec_vals), types,
                           a$sec_limits, a$sec_at, a$sec_scale_auto)
  col_at <- NULL
  if (!is.null(aligned)) {
    col_at <- aligned$sec_at
    scale_args$breaks <- aligned$primary
    if (!is.null(scale_args$limits)) {
      scale_args$limits <- range(c(scale_args$limits, aligned$primary))
    }
  }
  sec_map <- cpb_sec_map(
    cpb_sec_fit_values(unlist(sec_vals), types, a$sec_limits, a$sec_at),
    primary_breaks = scale_args$breaks,
    sec_limits = a$sec_limits,
    sec_at = if (is.null(col_at)) a$sec_at else col_at,
    sec_scale_auto = a$sec_scale_auto
  )
  sec_lab <- cpb_series_labels(quos, a$sec_legend_label, "sec_legend_label")
  p <- cpb_sec_layer(p, a$data, a$x, sec_vals, sec_map,
                     cpb_per_series(a$sec_type, n, "sec_type"),
                     cpb_per_series(cpb_single_colour(a$sec_colour, 2), n,
                                    "sec_colour"),
                     sec_lab,
                     cpb_per_series(a$sec_linewidth, n, "sec_linewidth"),
                     a$sec_points, a$sec_symbol_size, a$sec_col_width,
                     style = a$style)
  scale_args$sec.axis <- cpb_sec_axis(
    sec_map, accuracy = a$sec_accuracy, sec_axis_labels = a$sec_axis_labels,
    style = a$style
  )
  list(p = p, scale_args = scale_args)
}

# Draws sec_ylab as an approximate placement -- right-aligned, italic,
# nudged above the panel -- so a bare print()/knitr display still shows
# something without going through save_cpb(). It only lands close, not
# exact, since neither the subtitle row nor the tick label column is
# known before the plot is actually rendered. save_cpb() replaces it
# with an exact one (cpb_take_sec_ylab()/cpb_add_sec_ylab_grob() in
# save.R), which is why this layer is recorded as an attribute here
# rather than by position.
cpb_add_sec_ylab <- function(p, has_sec, sec_ylab) {
  if (!has_sec) {
    return(p)
  }
  # the right margin mirrors the left one,
  # which save_cpb()/print.cpb_plot() set on the built gtable
  attr(p, "cpb_sec_axis") <- TRUE
  class(p) <- union("cpb_plot", class(p))
  ggplot2::set_last_plot(p)
  if (is.null(sec_ylab)) {
    return(p)
  }
  p <- p + ggplot2::annotate(
    "text", x = Inf, y = Inf, label = sec_ylab,
    hjust = 1, vjust = -0.9, fontface = "italic",
    size = cpb_font_pt / ggplot2::.pt, family = cpb_font_family()
  )
  # recorded by object, not position: a caller reordering plot$layers
  # afterward (e.g. p$layers <- c(new, p$layers), to draw something
  # underneath everything) would shift a stored position out from
  # under it. cpb_take_sec_ylab() (save.R) looks this up by identity
  # instead, which survives that.
  attr(p, "cpb_sec_ylab") <- list(label = sec_ylab,
                                  layer_obj = p$layers[[length(p$layers)]])
  # print.cpb_plot() (see save.R) warns, once, that a bare print()
  # shows this approximately rather than exactly -- only save_cpb()
  # reads the attribute above
  class(p) <- union("cpb_plot", class(p))
  ggplot2::set_last_plot(p)
  p
}

# Every wrapper's value axis: cpb_flush_scale_args() with the wrapper's
# value_* arguments, read by name from its frame like
# cpb_wrapper_theme(). Its crop no longer applies as a scale limit when
# it would drop data (see there): wrappers set range(scale_args$breaks)
# as their coord's ylim instead, which crops nothing, since the breaks
# already span the data.
# @noRd
cpb_value_scale <- function(axis_values, pct_scale = 1, env = parent.frame()) {
  a <- mget(c("pct_axis", "value_accuracy", "value_breaks",
              "value_limits", "style"),
            envir = env)
  a$value_crop <- get0("value_crop", envir = env, inherits = FALSE,
                       ifnotfound = FALSE)
  cpb_flush_scale_args(
    axis_values = axis_values, pct_axis = a$pct_axis, pct_scale = pct_scale,
    value_accuracy = a$value_accuracy, value_breaks = a$value_breaks,
    value_limits = a$value_limits, value_crop = a$value_crop, style = a$style,
    orientation = get0("orientation", envir = env, inherits = FALSE,
                       ifnotfound = "vertical")
  )
}

# Scale args assembled once so pct labels, custom breaks, and flush
# limits land in a single scale_y_continuous() -- a second call would
# silently replace the first.
#
# Flush via pretty() breaks as explicit limits: first and last
# gridline land exactly on the axis edge. pretty() is used over
# extended_breaks() because it's guaranteed to cover its input range;
# extended_breaks() can silently drop data when used as limits.
# Caller-supplied value_breaks/value_limits always wins, but never
# narrows the *scale*'s own limits below the data (see args$limits
# below) -- callers are expected to apply the narrower request
# themselves as a coord_cartesian()/coord_flip() ylim instead, so a
# deliberately tight value_breaks/value_limits still visually crops
# the data rather than deleting it outright.
cpb_flush_scale_args <- function(axis_values, pct_axis = FALSE, pct_scale = 1,
                                 value_accuracy = NULL,
                                 value_breaks = NULL, value_limits = NULL,
                                 value_crop = FALSE,
                                 style = "dutch", orientation = "vertical") {
  if (isTRUE(pct_axis) && !is.null(value_accuracy)) {
    stop("`pct_axis` and `value_accuracy` cannot be combined: `pct_axis` ",
      "already controls the value-axis label format.",
      call. = FALSE
    )
  }
  args <- list()
  # CPB figures are Dutch-language throughout: the value axis uses a
  # decimal comma (and a point as thousands separator), never the
  # ggplot2 default "0.5". Only whole-number breaks hide the difference.
  args$labels <- if (isTRUE(pct_axis)) {
    label_pct_nl(scale = pct_scale, style = style)
  } else if (!is.null(value_accuracy)) {
    label_number_nl(accuracy = value_accuracy, style = style)
  } else {
    label_number_nl(style = style)
  }
  # The axis always covers the data. `value_breaks` says where the ticks
  # go and `value_limits` the span the axis must *at least* reach; if the
  # data runs past either, the ticks are extended outward in whole steps
  # rather than the data being hidden. Cropping a value out of a figure
  # is never something a labelling or minimum-range argument should do
  # silently -- pass coord_cartesian(ylim = ) yourself for a deliberate
  # zoom, where it is visible in the calling code.
  data_range <- range(axis_values, na.rm = TRUE)
  if (isTRUE(value_crop)) {
    return(cpb_crop_scale_args(args, data_range, value_limits, value_breaks))
  }
  needed <- range(c(data_range, value_limits))
  # limits the data fits inside are shown exactly, with equal steps
  lim <- if (!is.null(value_limits)) range(value_limits)
  fits <- !is.null(lim) && is.null(value_breaks) && diff(lim) > 0 &&
    all(data_range >= lim[1] - diff(lim) * 1e-6 & data_range <= lim[2] +
          diff(lim) * 1e-6)
  breaks_final <- if (!is.null(value_breaks)) {
    value_breaks
  } else if (fits) {
    cpb_limit_ticks(lim, widen = TRUE)
  } else {
    pretty(needed)
  }
  breaks_final <- cpb_extend_breaks(breaks_final, needed)
  args$breaks <- breaks_final
  # Normally the extended breaks already span `needed`, so the axis ends
  # exactly on a labelled gridline, as the flush house style wants. When
  # they could not be extended -- irregular spacing, or a step so fine
  # that covering the data would take a wall of gridlines -- the limits
  # still have to cover the data, or the scale would censor rows right
  # back out of the figure. The axis then simply does not end on a tick.
  args$limits <- range(c(breaks_final, needed))
  if (!isTRUE(all.equal(args$limits, range(breaks_final)))) {
    warning(
      "ggcpb: `value_breaks` do not cover the data (",
      paste(signif(data_range, 4), collapse = " to "),
      ") and could not be extended to, so the axis does not end on a ",
      "gridline. Give evenly spaced breaks, at a step that reaches the ",
      "data without needing hundreds of them.",
      call. = FALSE
    )
  }
  # tol ignores rounding noise, as cpb_extend_breaks() does.
  # One message names the argument the data runs past: value_limits when
  # it does, otherwise value_breaks when its ticks were extended.
  runs_past <- function(edges) {
    tol <- diff(range(edges)) * 1e-6
    data_range[1] < min(edges) - tol || data_range[2] > max(edges) + tol
  }
  past_limits <- !is.null(value_limits) && runs_past(value_limits)
  past_breaks <- !past_limits && !is.null(value_breaks) &&
    isTRUE(all.equal(args$limits, range(breaks_final))) &&
    runs_past(value_breaks)
  if (past_limits) {
    message(
      "ggcpb: the data (", paste(signif(data_range, 4), collapse = " to "),
      ") runs past `value_limits`, so the axis is widened to ",
      paste(signif(args$limits, 4), collapse = " to "),
      ". Use `value_crop = TRUE` to show only `value_limits`."
    )
  } else if (past_breaks) {
    message(
      "ggcpb: the data (", paste(signif(data_range, 4), collapse = " to "),
      ") runs past `value_breaks`, so the ticks are extended to ",
      paste(signif(args$limits, 4), collapse = " to "),
      ". Use `value_limits` with `value_crop = TRUE` to show only part ",
      "of the data."
    )
  }
  cpb_breaks_zero_message(value_breaks, args$limits)
  args$expand <- ggplot2::expansion(mult = c(0, 0))
  args
}

# A message when the caller's `value_breaks` leave out zero while the axis
# reaches zero. The ticks stay as given.
# @noRd
cpb_breaks_zero_message <- function(value_breaks, limits) {
  if (is.null(value_breaks) || !is.numeric(value_breaks)) return(invisible())
  tol <- 1e-9 * diff(range(limits))
  if (limits[1] <= tol && limits[2] >= -tol &&
        !any(abs(value_breaks) < tol, na.rm = TRUE)) {
    message("ggcpb: the value axis reaches zero, but `value_breaks` (",
            paste(signif(value_breaks, 4), collapse = ", "),
            ") has no tick at zero. Add 0 to `value_breaks` to give zero ",
            "a tick.")
  }
  invisible()
}

# The ticks of `value_limits`. Limits that run across zero get a tick at
# zero and at both ends:
# - an even split from end to end when it has zero, or else a step from
#   zero that reaches both ends.
# - otherwise, with `widen = TRUE`, the axis runs on to the next multiple of
#   a round step past each end. `c(-2.5, 4)` gives -3 to 4.
# - with `widen = FALSE` (value_crop) the ends stay and take a tick of their
#   own, with the multiples of a round step in between. An inner tick
#   closer than three quarters of a step to an end gives way.
#   `c(-2.5, 4)` gives -2.5, -1, 0, ..., 4.
# @noRd
cpb_limit_ticks <- function(lim, widen = TRUE) {
  even <- cpb_axis_ticks(lim[1], lim[2])$breaks
  tol <- 1e-9 * diff(lim)
  if (!(lim[1] < -tol && lim[2] > tol) || any(abs(even) < tol)) return(even)
  decimals <- function(step) {
    sum(abs(step * 10^(0:3) - round(step * 10^(0:3))) > 1e-9)
  }
  # a step from zero that reaches both ends, in 4 to 8 ticks
  exact <- NULL
  for (above in 1:7) {
    step <- lim[2] / above
    below <- -lim[1] / step
    n <- round(below) + above + 1
    if (abs(below - round(below)) > 1e-6 || n < 4 || n > 8) next
    rank <- decimals(step) * 10 + abs(n - 6)
    if (is.null(exact) || rank < exact$rank) {
      exact <- list(rank = rank, ticks = (-round(below):above) * step)
    }
  }
  if (!is.null(exact)) return(exact$ticks)
  power <- 10^floor(log10(diff(lim)))
  steps <- sort(unique(c(outer(c(1, 2, 2.5, 5), power * 10^(-2:0)))))
  ticks <- lapply(steps, function(step) {
    if (widen) {
      seq(floor(lim[1] / step + 1e-9), ceiling(lim[2] / step - 1e-9)) * step
    } else {
      seq(ceiling(lim[1] / step - 1e-9), floor(lim[2] / step + 1e-9)) * step
    }
  })
  n <- lengths(ticks)
  ok <- which(n >= 4 & n <= 8)
  if (!length(ok)) return(even)
  dec <- vapply(steps, decimals, numeric(1))
  if (widen) {
    # the least widening, then the fewest decimals, then close to six ticks
    past <- vapply(ticks, function(t) {
      max(0, lim[1] - min(t)) + max(0, max(t) - lim[2])
    }, numeric(1))
    return(ticks[[ok[order(round(past[ok], 9), dec[ok], abs(n[ok] - 6))[1]]]])
  }
  # the fewest decimals, then close to six ticks, then the widest reach
  reach <- vapply(ticks, function(t) diff(range(t)), numeric(1))
  inner <- ticks[[ok[order(dec[ok], abs(n[ok] - 6), -reach[ok])[1]]]]
  step <- diff(inner[1:2])
  inner <- inner[inner - lim[1] > 0.75 * step - tol &
                   lim[2] - inner > 0.75 * step - tol]
  c(lim[1], inner, lim[2])
}

# value_crop = TRUE: `value_limits` is a hard window. The axis is exactly
# the limits with equal steps, and the wrapper's coord crops the view to
# it (clip on). The scale keeps the data in range, so a bar or line
# running past the window is cut at the edge, not dropped.
cpb_crop_scale_args <- function(args, data_range, value_limits, value_breaks) {
  if (is.null(value_limits)) {
    stop("`value_crop = TRUE` needs `value_limits`.", call. = FALSE)
  }
  lim <- range(value_limits)
  if (!(diff(lim) > 0)) stop("`value_limits` must span a range.", call. = FALSE)
  tol <- diff(lim) * 1e-6
  if (data_range[1] < lim[1] - tol || data_range[2] > lim[2] + tol) {
    warning(
      "ggcpb: `value_crop = TRUE` shows only ", lim[1], " to ", lim[2],
      ", so not all data is shown (the data runs from ",
      signif(data_range[1], 4), " to ", signif(data_range[2], 4), ").",
      call. = FALSE
    )
  }
  args$breaks <- if (is.null(value_breaks)) {
    cpb_limit_ticks(lim, widen = FALSE)
  } else {
    value_breaks[value_breaks >= lim[1] - tol & value_breaks <= lim[2] + tol]
  }
  args$limits <- range(c(lim, data_range))
  cpb_breaks_zero_message(value_breaks, lim)
  args$expand <- ggplot2::expansion(mult = c(0, 0))
  attr(args, "crop") <- TRUE
  args
}

# Clip the panel for an explicit x_lim or a cropped value axis. Otherwise
# off, since a flush axis puts a real point on the panel edge.
cpb_clip <- function(x_lim, scale_args) {
  if (is.null(x_lim) && !isTRUE(attr(scale_args, "crop"))) "off" else "on"
}

# Widen a break sequence outward, in its own step, until it spans
# `needed`. Extension is driven by the data, so a zero-anchored axis
# whose data never goes negative is never extended below zero.
#
# Returned unchanged when it cannot sensibly be done: an irregular
# sequence has no single step to extend by, and a step fine enough to
# need more than `max_breaks` gridlines would draw a solid wall of them
# (value_breaks = c(0, 1) against data reaching 500 wants 501). The
# caller widens the scale's limits to cover the data either way, so
# nothing is hidden -- the axis just stops somewhere other than a tick.
cpb_extend_breaks <- function(breaks, needed, max_breaks = 25) {
  b <- sort(unique(breaks[is.finite(breaks)]))
  if (length(b) < 2 || !all(is.finite(needed))) return(breaks)
  steps <- diff(b)
  step <- steps[1]
  if (step <= 0 || !isTRUE(all.equal(max(steps), min(steps)))) return(breaks)
  tol <- step * 1e-6
  below <- max(0, ceiling((b[1] - needed[1] - tol) / step))
  above <- max(0, ceiling((needed[2] - b[length(b)] - tol) / step))
  if (length(b) + below + above > max_breaks) return(breaks)
  seq(b[1] - below * step, b[length(b)] + above * step, by = step)
}

# columns / bars ----

#' Forecast-window annotation layers
#'
#' The house convention for marking the forecast part of a time axis
#' (nicknamed the "raming" window): a translucent white rectangle from
#' `forecast_from` to the right panel edge, drawn *underneath* the data,
#' plus an italic grey label centred in the window at the top of the
#' panel, drawn on top. Split in two helpers so the wrappers can layer
#' them on either side of their geoms.
#'
#' Resolve `forecast_from` to a numeric position on the panel
#'
#' A discrete scale places category `i` at position `i`, so a category
#' name has to become its level index before any arithmetic. The window
#' then starts at that category's left edge rather than its centre, so
#' the shaded band covers the whole bar. Numeric x axes pass straight
#' through.
#' @noRd
cpb_forecast_pos <- function(forecast_from, xvals) {
  if (cpb_is_datetime(xvals)) {
    # kept in the axis's own class so it maps onto the date scale
    if (inherits(xvals, "POSIXt")) {
      tz <- attr(xvals, "tzone")
      return(as.POSIXct(forecast_from, tz = if (is.null(tz)) "" else tz[[1]]))
    }
    return(as.Date(forecast_from))
  }
  if (is.numeric(forecast_from)) return(forecast_from)
  levs <- if (is.factor(xvals)) {
    levels(xvals)
  } else {
    sort(unique(as.character(xvals)))
  }
  pos <- match(as.character(forecast_from), levs)
  if (is.na(pos)) {
    stop("`forecast_from` (\"", forecast_from, "\") is not one of the values ",
         "on the x axis.", call. = FALSE)
  }
  pos - 0.5
}

# The forecast window from forecast_from to the axis end. NULL, which
# adds nothing to a plot, without a forecast_from.
#' @noRd
cpb_forecast_rect <- function(forecast_from, xvals) {
  if (is.null(forecast_from)) return(NULL)
  forecast_from <- cpb_forecast_pos(forecast_from, xvals)
  # Inf kept in forecast_from's own class, so a date scale accepts it
  x_end <- Inf
  if (cpb_is_datetime(forecast_from)) {
    x_end <- structure(Inf, class = class(forecast_from),
                       tzone = attr(forecast_from, "tzone"))
  }
  ggplot2::annotate("rect", xmin = forecast_from, xmax = x_end,
                    ymin = -Inf, ymax = Inf, fill = cpb_white, alpha = 0.45)
}

# The window's label. NULL without a forecast_from or label.
#' @noRd
cpb_forecast_label <- function(forecast_from, xvals, label, style = "dutch") {
  if (is.null(forecast_from) || is.null(label) || !nzchar(label)) return(NULL)
  forecast_from <- cpb_forecast_pos(forecast_from, xvals)
  if (identical(label, "raming") && style == "english") label <- "forecast"
  x_max <- suppressWarnings(max(as.numeric(xvals), na.rm = TRUE))
  if (is.finite(x_max) && x_max > as.numeric(forecast_from)) {
    # centred in the window, as the legacy plotter does; on a date
    # axis the midpoint is taken numerically and restored to its class
    label_x <- (as.numeric(forecast_from) + x_max) / 2
    if (cpb_is_datetime(forecast_from)) {
      label_x <- structure(label_x, class = class(forecast_from),
                           tzone = attr(forecast_from, "tzone"))
    }
    hjust <- 0.5
  } else {
    label_x <- forecast_from
    hjust <- -0.15
  }
  ggplot2::annotate("text", x = label_x, y = Inf, label = label,
                    vjust = 1.8, hjust = hjust, size = 2.2,
                    colour = "#666666", family = cpb_font_family(),
                    fontface = "italic")
}

#' A CPB-styled column (bar) chart
#'
#' Thin wrapper around [ggplot2::geom_col()] with CPB theming and
#' colour scale applied. Returns a real ggplot object that can be
#' extended further with `+`.
#'
#' @section Settings for a whole publication:
#' Set an option once and every figure takes this parameter setting. If
#' a parameter value is filled in for a specific figure, that value always
#' wins over the general option.
#'
#' * `ggcpb.style`: `style`, `"dutch"` or `"english"`.
#' * `ggcpb.legend`: `legend`, such as `"bottom"` or `"filled-empty"`.
#'
#' The other wrappers take the same options. [cpb_map()] takes `style` and
#' keeps its own legend place. [save_cpb()] has options for the page, the
#' size and the resolution.
#' \preformatted{options(ggcpb.style = "english",
#'         ggcpb.legend = "filled-empty")}
#'
#' @param data A data.frame or data.table with one row per bar segment.
#' @param x,y Columns mapped to the x and y aesthetics (tidy eval).
#' @param fill Optional column mapped to the fill aesthetic (tidy
#'   eval); if omitted, bars are drawn in a single colour (`fill_colour`)
#'   with no legend of its own -- unless `sec_y` is also set, in which
#'   case the bars still get a one-level legend key (named after `y`)
#'   so both series are always represented, not just `sec_y`. Whenever
#'   `sec_y` is set, every fill legend label (real or the one-level
#'   fallback) is suffixed `"(linkeras)"` (left axis) to tell it apart
#'   from `sec_y`'s own `"(rechteras)"` (right axis) key -- house
#'   convention, applied automatically; do not add it to `fill`'s own
#'   factor levels yourself.
#' @param fill_colour Constant bar fill used when no `fill` column is
#'   mapped. Defaults to `NULL`, which resolves to the CPB primary blue
#'   (`cpb_cols(6)`, `"#005faf"`). Ignored when `fill` is supplied.
#' @param group Optional column (tidy eval) assigning each `x` category
#'   to a group, for the published two-level category axis: categories
#'   are laid out in blocks with a gap between groups on *one shared
#'   value axis* (no facets), and the group names are printed in bold
#'   under the category labels. Groups and categories follow their
#'   factor-level order, and the same category (such as a year) may be in
#'   several groups. In a vertical chart the group labels take the line
#'   under the category axis, the place of `xlab`. In a horizontal chart
#'   every group has its bold name on a row above its categories.
#' @param width Width of the bars, as a share of the room of one
#'   category. `NULL` (default) is `0.9`.
#' @param group_gap Gap between group blocks, in category widths;
#'   defaults to `0.8`.
#' @param position One of `"dodge"` (default, the columns next to each
#'   other), `"stack"` or `"fill"`.
#' @param orientation `"vertical"` (default) or `"horizontal"` (adds
#'   [ggplot2::coord_flip()] and is forwarded to [theme_cpb()]).
#' @param sec_y Optional column (tidy eval) holding a series to draw
#'   (or several, written `sec_y = c(a, b)`: each is drawn on the same
#'   secondary axis. `sec_type`, `sec_colour`, `sec_legend_label` and
#'   `sec_linewidth` then take one value for all series or one value per
#'   series, such as `sec_type = c("col", "line")`)
#'   against a **secondary value axis** on the right, the house
#'   combination chart (e.g. a stacked wealth total in billions with
#'   the tax raised on it, an order of magnitude smaller, alongside).
#'   One value per `x`. Only supported for vertical, ungrouped columns.
#' @param sec_type How `sec_y` is drawn: `"line"` (default), `"point"`
#'   (markers only, no connecting line), or `"col"` (thin bars,
#'   narrower than the primary columns so the two stay visually
#'   distinct). All three read off the same secondary axis and share
#'   one legend key with the primary fill.
#' @param sec_limits Length-2 numeric vector giving the range the
#'   secondary axis spans. `NULL` (default) uses the range of `sec_y`
#'   itself, minimum to maximum. `sec_y` is placed by mapping this
#'   range linearly onto the primary range, so the two axes always
#'   start together. Giving this explicitly also spaces the breaks
#'   evenly across it, overriding `sec_scale_auto`. If `sec_y` runs
#'   past it, the axis is widened to round values (with a message), so
#'   no value is cut off.
#' @param sec_legend_label Name of the `sec_y` series in the legend.
#'   `NULL` (default) uses the `sec_y` column name. Automatically suffixed
#'   `"(rechteras)"`
#'   (right axis) -- don't add it yourself, e.g. `sec_legend_label =
#'   "erfbelasting"` shows as `"erfbelasting (rechteras)"`.
#' @param sec_ylab Unit caption for the secondary axis, drawn
#'   right-aligned above the panel to mirror the left-hand unit that
#'   `ylab` puts in the subtitle. `NULL` (default) draws none.
#' @param sec_colour Colour for `sec_y`; defaults to `NULL`. Then `sec_y`
#'   counts as one more series and takes the next colour of the order in
#'   [cpb_pal()] or of the chosen `palette`, so it differs from
#'   the columns.
#' @param sec_linewidth Line width; only used when `sec_type = "line"`.
#'   Defaults to `0.55`, as in [cpb_line()].
#' @param sec_points If `TRUE`, add a marker at every point of the
#'   `sec_y` line. Only used when `sec_type = "line"` -- for markers
#'   without a connecting line, use `sec_type = "point"` instead.
#' @param sec_symbol_size Symbol size; only used when `sec_type = "point"`
#'   (the main marker) or `sec_type = "line"` with `sec_points = TRUE`
#'   (a smaller marker decorating the line, at 0.7x this). Defaults
#'   to `1.6`.
#' @param sec_col_width Column width; only used when `sec_type = "col"`,
#'   drawn narrower than the primary bars' own default width (about
#'   `0.9`) so the two do not simply overlap. Defaults to `0.3`.
#' @param sec_accuracy Rounding accuracy for the right-hand axis's own
#'   labels, passed to [label_number_nl()]. `NULL` (default) uses that
#'   function's own automatic rounding -- set this when `sec_y` needs
#'   a different precision than its default (e.g. whole numbers for a
#'   count alongside a one-decimal percentage share).
#' @param sec_scale_auto If `TRUE` (default), auto-scale the secondary
#'   axis's breaks to "nice" numbers via [pretty()], matching the
#'   primary axis's own break count. Set to `FALSE` to instead space
#'   breaks evenly across `sec_limits` (or the `sec_y` data range)
#'   without rounding them to nice numbers. Only takes effect when
#'   `sec_limits` is left at its default: an explicit `sec_limits` is
#'   always spaced evenly, whatever this is set to, since breaks
#'   rounded to nice numbers would not land on the endpoints asked
#'   for.
#' @param sec_at Explicit secondary-axis break values, in `sec_y`'s own
#'   units. Must have exactly as many values as the primary axis has
#'   breaks, since each secondary break is drawn level with one
#'   primary gridline. `NULL` (default) auto-computes them; see
#'   `sec_scale_auto`.
#' @param sec_axis_labels Labels at the tick marks of the right axis;
#'   anything ggplot2's own axis `labels` accepts (a character vector
#'   matching `sec_at`/the auto-computed breaks one-for-one, or a
#'   labelling function such as [scales::label_number()]). `NULL`
#'   (default) uses [label_number_nl()], like the primary axis.
#' @param extra_y Optional column (tidy eval) with a series drawn as a line
#'   (or several, written `extra_y = c(a, b)`, one line each. Then
#'   `extra_y_legend_label`, `extra_y_symbol` and `extra_y_colour` take one
#'   value for all or one value per series)
#'   against the **same** value axis as the columns, such as the total of a
#'   decomposition. One value per `x` (and per panel). It counts as one more
#'   series and takes the next colour of the order in [cpb_pal()]. Cannot be
#'   combined with `sec_y`, `group` or `position = "fill"`. For a line on a
#'   second axis, use `sec_y`.
#' @param extra_y_legend_label Name of the `extra_y` series in the legend.
#'   `NULL` (default) uses the column name.
#' @param extra_y_symbol How the `extra_y` series is drawn: `"line"` (default),
#'   `"dot"` (points only, no line) or `"dot-line"` (a line with a point at
#'   every value). The legend key shows the same.
#' @param extra_y_colour Colour of the `extra_y` series. `NULL` (default) takes
#'   the next colour.
#' @param value_limits Optional length-2 numeric vector giving the span
#'   the value axis must *at least* cover -- typically to force it wider
#'   than the data needs, e.g. always showing zero, or a fixed range
#'   shared across several figures. It is a minimum, not a crop: when
#'   the data fits inside it, the axis shows exactly those limits, with
#'   equal steps; where the data runs past it the axis is widened to
#'   round values (with a message), so no value is ever hidden. `NULL`
#'   (default) flushes to the full data range (for boxes p5 to p95, for
#'   the dot chart the interval bounds; see `x_lim`/`x_lim_follow_data`
#'   for the category axis's equivalent). To show only the limits, use
#'   `value_crop`.
#' @param value_crop If `TRUE`, `value_limits` is a window instead of a
#'   minimum: the axis is exactly those limits, with equal steps, and
#'   values outside are cut off at the edge. A warning says when not all
#'   data is shown. Needs `value_limits`. Default `FALSE`.
#' @param x_lim Optional length-2 vector zooming the category (`x`)
#'   axis to a range, without dropping data -- applied as a
#'   coordinate-system zoom ([ggplot2::coord_cartesian()] /
#'   [ggplot2::coord_flip()] `xlim`), so a bar just outside the window
#'   still contributes to breaks/totals but is only clipped for
#'   display. `NULL` (default) shows the full range.
#' @param x_lim_follow_data If `TRUE`, the `x` axis sits flush to the
#'   data's own range, with no padding on either side (for bars their
#'   width is included, so the outermost bars never spill past the panel
#'   edge). Defaults: `FALSE` for columns and areas, `TRUE` for lines,
#'   boxes and dots, because a solid fill runs edge-to-edge and a flush
#'   axis would then leave no cue where the data starts and ends. Ticks
#'   are equally spaced and the first and last value are labelled; a
#'   whole-number `x` (a year) only gets whole-number steps. When no
#'   equal step fits, only the two ends are labelled (on bars the ticks
#'   run from the first value instead). A monthly date `x` in [cpb_col()],
#'   [cpb_area()] or [cpb_line()] gets calendar breaks instead (see their
#'   `x_ticks_ends`). With `x_lim` the exact limits
#'   are labelled and nothing goes beyond them (`x_lim_follow_data` is
#'   then ignored, as when `group` is mapped: the grouped layout needs
#'   its own fixed margin). Adding your own
#'   `scale_x_continuous()`/`scale_x_discrete()` afterward replaces this
#'   one entirely (ggplot2 keeps only one scale per aesthetic) -- add
#'   `expand = ggplot2::expansion(mult = 0)` to it to keep the flush
#'   behaviour.
#' @param x_ticks_ends For a monthly date `x` (all dates on the 1st of
#'   a month, e.g. a `Date` or data.table `IDate`): the axis gets
#'   calendar breaks -- every month, quarter, half year, year or more
#'   years, at most 5 -- and the first and last month are only labelled
#'   when they fall on one. `TRUE` always labels the first and last
#'   month too, with at most 4 calendar breaks in between. Default
#'   `FALSE`. With `x_lim` both ends are always labelled.
#' @param x_acc The step between the ticks of a numeric `x` axis, such as
#'   `x_acc = 5` for the labels 2000, 2005, 2010. The ticks are the
#'   multiples of this number inside the axis, so a monthly year such as
#'   1999.083 starts at the first multiple after it. `NULL` (default)
#'   chooses the step itself. Not for a date `x`, which has calendar
#'   ticks (see `x_ticks_ends`).
#' @param palette CPB palette to use for `fill`; one of
#'   `"qualitative"` (default), `"sequential"`
#'   (pink ramp), `\"blues\"` (blue ramp) or `\"extended\"`
#'   (20 categorical colours) or `"kansrijk"`
#'   (8 colours).
#' @param colour_index Which house colours the series get. Either a vector
#'   of palette positions, `c(2, 5, 6)`, or of colour names,
#'   `c("siren", "cold_turkey")`, forwarded to
#'   [scale_fill_cpb_manual()] or [scale_colour_cpb_manual()], or a keyword
#'   naming a palette:
#'   `"discrete"` for the qualitative house palette (blue, magenta,
#'   taupe, ...) and `"continuous"` for the sequential ramp; the palette
#'   names (such as `"extended"`, 20 colours for charts with more than
#'   nine series) work as keywords too. `NULL`
#'   (default) uses `palette`, which is `"discrete"` for every wrapper
#'   except [cpb_map()]. A keyword and a non-matching `palette` are a
#'   conflict and raise an error, since both set the same thing.
#' @param pct_axis If `TRUE`, format the value axis with
#'   [label_pct_nl()], for values already in percentage points. With
#'   `position = "fill"` (proportions) the scale is 100 automatically.
#' @param value_accuracy Rounding accuracy for the value axis labels,
#'   passed to [label_number_nl()] (e.g. `0.1` for one decimal place).
#'   `NULL` (default) lets `scales` pick a sensible accuracy from the
#'   breaks. Cannot be combined with `pct_axis`. Use this instead of
#'   adding a second `scale_y_continuous()`, which would discard the
#'   wrapper's flush axis (see `value_breaks`).
#' @param value_breaks Optional breaks for the value axis (passed to
#'   the wrapper-built [ggplot2::scale_y_continuous()]). Use this
#'   instead of adding a second y scale, which would discard the
#'   wrapper's axis formatting and expansion. These choose where the
#'   ticks sit, not where the axis stops: if the data runs past the
#'   outermost break, evenly spaced breaks are extended outward in
#'   their own step until they cover it, so the axis still ends on a
#'   labelled gridline and no value is hidden.
#' @param value_labels Optional column (tidy eval) printed inside the bars as
#'   [ggplot2::geom_text()] labels. Use `value_labels = y` to print the
#'   values of `y`, or another column, such as the number of persons in a bar
#'   that is as long as their share. Numbers are written in the style of the
#'   figure, text is printed as it is. `NULL` (default) prints no labels. With
#'   `position = "dodge"` they stand inside the bar at its start, all at the
#'   same distance from it. In a vertical chart the text is written upwards,
#'   along the bar. A bar shorter than its text leaves part of it outside the
#'   bar. With `"stack"` and `"fill"` they stand in the middle of each part.
#' @param value_labels_colour Colour of the value labels. Defaults to
#'   `"black"`; use `"white"` for labels at the base of dark bars.
#' @param bar_end_label Optional column (tidy eval) printed in bold at the end
#'   of each bar, in the colour of the bar, such as the share of the group
#'   next to a number of persons. Numbers are written in the style of the
#'   figure (a decimal comma in Dutch). Only for `position = "dodge"`. The
#'   text stands outside the bars, so leave room with `value_limits`.
#' @param bar_end_label_symbol The symbol of `bar_end_label`: `"none"`
#'   (default), `"%"` (after the number) or `"€"` or `"euro"` (the euro
#'   sign, before the number), as [label_pct_nl()] and [label_euro_nl()] write them. Data in
#'   percentage points, such as 3.1, becomes "3,1%".
#' @param forecast_from Optional x value where the forecast window starts
#'   (vertical charts with a numeric/time x-axis). Everything to its
#'   right is overlaid with a translucent white rectangle underneath
#'   the bars and labelled with `forecast_label`. Pick a value between
#'   two bars (e.g. `2025.5`) so no bar is cut.
#' @param forecast_label Label for the forecast window; defaults to
#'   `"raming"`. Use `NULL` (or `""`) for no label.
#' @param reverse_legend If `TRUE`, reverse the fill legend order via
#'   `guide_legend(reverse = TRUE)`. The default `FALSE` keeps the order of
#'   the series.
#' @param legend_ncol Number of columns to lay the legend keys out in,
#'   passed to `guide_legend(ncol = )`. `NULL` (default) keeps
#'   the house 3 keys per column, filled column by column. A set
#'   number spreads the keys over that many columns instead.
#' @param legend_nrow Number of rows to lay the legend keys out in,
#'   passed to `guide_legend(nrow = )`. Combine with `legend_ncol` to
#'   pin both dimensions of the grid at once. `NULL` (default) keeps
#'   the house 3 rows.
#' @param legend_spacing Room for a bottom legend. `"standard"` (default):
#'   the plot area 2.3 cm above the
#'   figure's bottom edge, the first legend row centred 1.3 cm above that
#'   edge, rows 0.315 cm apart. `"compact"` takes less room, as in the
#'   publication "Zicht op zzp'ers" (2025): the first legend row 0.8 cm
#'   below the plot area, and the plot area 1.6 cm above the bottom
#'   edge, or 1.8 cm when the legend needs a third row. A compact legend
#'   is centred vertically in its room: a single item sits halfway the
#'   room of 2 rows. A number from
#'   `0` to `3` reserves the compact room of that many legend rows,
#'   whether the figure has a legend or not (`legend = "none"`
#'   included), so compact figures side by side line up: e.g. `3` for a
#'   figure without a legend next to one with a 3-row legend. `0` is the
#'   room of a figure without a legend (1.25 cm). With `"standard"`,
#'   `legend = "filled-empty"` keeps the legend's room on a figure
#'   without a legend. Set `options(ggcpb.legend_spacing = "compact")`
#'   once to make it the default for every figure of a project.
#' @param facet Optional column (tidy eval) to facet by. Facets follow
#'   the house convention: the facet title is a bold
#'   strip *below* each panel, and every panel is a complete
#'   mini-figure with its own axes and axis labels.
#' @param facet_ncol Number of facet columns, passed to
#'   [ggplot2::facet_wrap()].
#' @param facet_scales Whether facet axis ranges are shared; passed to
#'   [ggplot2::facet_wrap()] (`"fixed"` default, or `"free"`,
#'   `"free_x"`, `"free_y"`).
#' @param legend Legend position, forwarded to [theme_cpb()]; accepts
#'   `"bottom"` (default), `"right"`, `"left"`, `"top"`, `"none"`, or
#'   a two-element numeric vector of plot-relative coordinates.
#' @param zeroline If `TRUE`, draw a solid black line at zero on the
#'   value axis on top of the bars, as the CPB house style does.
#'   Defaults to `TRUE` (bars are anchored at zero).
#' @param minor,ticks,flush_legend,axis_text_size,grid_colour,grid_linewidth
#'   Forwarded to [theme_cpb()] for per-figure deviations from the
#'   house defaults.
#' @param title,subtitle Plot title/subtitle. `subtitle` is normally
#'   left `NULL`: CPB house style fills the subtitle line with the
#'   caption of the vertical axis. An explicit `subtitle` takes that
#'   line, and the caption it had becomes a rotated axis title.
#' @param ylab Label for the values, the `y` column, in every
#'   orientation. It stands by the value axis, in italic. In a vertical
#'   chart that is the subtitle line, a caption at the top left, in house
#'   style instead of a rotated axis title. In a horizontal chart
#'   (`orientation = "horizontal"`) it stands under the value axis, at
#'   the right.
#' @param xlab Label for the categories, the `x` column, in every
#'   orientation. It stands by the category axis, in italic: under it at
#'   the right in a vertical chart, on the subtitle line at the left in a
#'   horizontal chart.
#' @param legend_title Legend title, drawn in italic as the first row of
#'   the legend, with at most 2 rows of legend items below it (title and
#'   items together take the 3 rows a legend has without a title).
#'   `NULL` (default) draws no title, matching CPB house style.
#' @param style Formatting style: `"dutch"` (default, `.` thousands, `,`
#' decimal)
#'   or `"english"` (`,` thousands, `.` decimal, English forecast / axis
#'   labels).
#'   Taken from `getOption("ggcpb.style")`, so an English report can set
#'   `options(ggcpb.style = "english")` once rather than passing `style` to
#'   every figure and risking a stray Dutch decimal comma.
#' @param ... Further arguments passed to [ggplot2::geom_col()].
#' @return A `ggplot` object.
#' @examples
#' library(ggplot2)
#' df <- data.frame(
#'   year = rep(2021:2023, each = 2),
#'   group = rep(c("huishoudens", "bedrijven"), 3),
#'   value = c(10, 15, 12, 18, 14, 20)
#' )
#' cpb_col(df, x = year, y = value, fill = group)
#' @export
cpb_col <- function(data, x, y, fill = NULL,
                    fill_colour = NULL,
                    group = NULL,
                    group_gap = 0.8,
                    position = c("dodge", "stack", "fill"),
                    orientation = c("vertical", "horizontal"),
                    sec_y = NULL,
                    sec_type = c("line", "point", "col"),
                    sec_limits = NULL,
                    sec_legend_label = NULL,
                    sec_ylab = NULL,
                    sec_colour = NULL,
                    sec_linewidth = 0.55,
                    sec_points = FALSE,
                    sec_symbol_size = 1.6,
                    sec_col_width = 0.3,
                    sec_accuracy = NULL,
                    sec_scale_auto = TRUE,
                    sec_at = NULL,
                    sec_axis_labels = NULL,
                    extra_y = NULL,
                    extra_y_legend_label = NULL,
                    extra_y_colour = NULL,
                    extra_y_symbol = c("line", "dot", "dot-line"),
                    palette = "qualitative",
                    colour_index = NULL,
                    pct_axis = FALSE,
                    value_accuracy = NULL,
                    value_breaks = NULL,
                    value_limits = NULL,
                    value_crop = FALSE,
                    value_labels = NULL,
                    value_labels_colour = "black",
                    bar_end_label = NULL,
                    bar_end_label_symbol = c("none", "%", "\u20ac"),
                    x_lim = NULL,
                    x_lim_follow_data = FALSE,
                    x_acc = NULL,
                    x_ticks_ends = FALSE,
                    forecast_from = NULL,
                    forecast_label = "raming",
                    reverse_legend = FALSE,
                    legend_ncol = NULL,
                    legend_nrow = NULL,
                    legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                    facet = NULL,
                    facet_ncol = NULL,
                    facet_scales = "fixed",
                    legend = getOption("ggcpb.legend", "bottom"),
                    zeroline = TRUE,
                    minor = FALSE,
                    ticks = NULL,
                    flush_legend = TRUE,
                    axis_text_size = 7,
                    grid_colour = "black",
                    grid_linewidth = 0.1,
                    title = NULL,
                    subtitle = NULL,
                    xlab = NULL,
                    ylab = NULL,
                    legend_title = NULL,
                    style = getOption("ggcpb.style", "dutch"),
                    width = NULL,
                    ...) {
  style <- match.arg(style, c("dutch", "english"))
  .cpb_idx <- cpb_resolve_index(colour_index, palette, !missing(palette),
                                "colour_index")
  index <- .cpb_idx$index
  palette <- .cpb_idx$palette
  position <- match.arg(position)
  orientation <- match.arg(orientation)
  # passing width = NULL on would make ggplot2 warn about an empty aesthetic
  width_arg <- if (is.null(width)) list() else list(width = width)
  sec_type <- cpb_match_choices(sec_type, c("line", "point", "col"),
                                "sec_type")
  extra_y_symbol <- cpb_match_choices(extra_y_symbol,
                                      c("line", "dot", "dot-line"),
                                      "extra_y_symbol")
  if (identical(bar_end_label_symbol, "euro")) bar_end_label_symbol <- "\u20ac"
  bar_end_label_symbol <- match.arg(bar_end_label_symbol,
                                   c("none", "%", "\u20ac"))

  x <- rlang::enquo(x)
  y <- rlang::enquo(y)
  fill <- rlang::enquo(fill)
  group <- rlang::enquo(group)
  facet <- rlang::enquo(facet)
  sec_y <- rlang::enquo(sec_y)
  extra_y <- rlang::enquo(extra_y)
  bar_end_label <- rlang::enquo(bar_end_label)
  value_labels <- rlang::enquo(value_labels)
  if (is.logical(rlang::quo_get_expr(value_labels))) {
    stop("`value_labels` is a column, such as `value_labels = y`, not TRUE or ",
         "FALSE. Leave it out for no labels.", call. = FALSE)
  }
  has_value_labels <- !rlang::quo_is_null(value_labels)
  has_bar_end_label <- !rlang::quo_is_null(bar_end_label)
  has_line <- !rlang::quo_is_null(extra_y)
  has_fill <- !rlang::quo_is_null(fill)
  has_group <- !rlang::quo_is_null(group)
  has_sec <- !rlang::quo_is_null(sec_y)
  n_sec_series <- length(cpb_series_quos(sec_y))

  if (has_sec) {
    if (orientation == "horizontal") {
      stop("`sec_y` is only supported for vertical column charts: the ",
           "secondary axis is drawn on the right of the value axis.",
           call. = FALSE)
    }
    if (has_group) {
      stop("`sec_y` and `group` cannot be combined: the bold group headings ",
           "and the secondary axis both claim the space beside the panel.",
           call. = FALSE)
    }
    if (position == "fill") {
      stop("`sec_y` cannot be combined with position = \"fill\": a ",
           "proportional value axis has no scale for a second series to ",
           "share.", call. = FALSE)
    }
  }

  if (has_line) {
    if (has_sec) {
      stop("`extra_y` and `sec_y` cannot be combined: draw the line on one ",
           "of the two axes.", call. = FALSE)
    }
    if (has_group) {
      stop("`extra_y` and `group` cannot be combined.", call. = FALSE)
    }
    if (position == "fill") {
      stop("`extra_y` cannot be combined with position = \"fill\": the axis ",
           "shows shares.", call. = FALSE)
    }
  }
  if (has_bar_end_label && position != "dodge") {
    stop("`bar_end_label` needs position = \"dodge\": it is printed at the ",
         "end of each bar.", call. = FALSE)
  }
  # a second series, on either axis, needs a legend key next to the bars'
  has_extra <- has_sec || has_line
  n_extra_series <- n_sec_series + length(cpb_series_quos(extra_y))

  if (has_group) {
    # a two-level category axis: categories in gapped group blocks on
    # one shared value axis, group names in bold under the categories
    if (!is.null(forecast_from)) {
      stop("`group` and `forecast_from` cannot be combined: the grouped ",
           "category axis is not a time axis.", call. = FALSE)
    }
    if (orientation == "horizontal") {
      # a bold heading row per group, its categories below it; the same
      # category may be in more than one group
      slots <- cpb_group_rows(rlang::eval_tidy(x, data),
                              rlang::eval_tidy(group, data), gap = group_gap)
      data <- as.data.frame(data)
      key <- paste(as.character(rlang::eval_tidy(group, data)),
                   as.character(rlang::eval_tidy(x, data)), sep = "\r")
      slot_key <- paste(slots$grp, slots$cat, sep = "\r")
      data[["cpb__x"]] <- slots$pos[match(key, slot_key)]
    } else {
      grp <- cpb_group_positions(rlang::eval_tidy(x, data),
                                 rlang::eval_tidy(group, data),
                                 gap = group_gap, repeated = TRUE)
      data <- as.data.frame(data)
      # the same category may stand in several groups: match on both
      key <- paste(as.character(rlang::eval_tidy(group, data)),
                   as.character(rlang::eval_tidy(x, data)), sep = "\r")
      map_key <- paste(as.character(grp$map$grp), as.character(grp$map$cat),
                       sep = "\r")
      data[["cpb__x"]] <- grp$map$pos[match(key, map_key)]
    }
    x <- rlang::quo(.data[["cpb__x"]])
    # Every slot is one unit wide, so a bar is 0.9 wide whatever the distance
    # between the positions is. With one category per group that distance
    # includes the gap and the heading row.
    if (is.null(width)) {
      width <- 0.9
      width_arg <- list(width = width)
    }
  }

  # horizontal: the first category at the top. An x_lim or a forecast window
  # counts along the axis from the bottom, so they keep that direction.
  top_down <- orientation == "horizontal" && is.null(x_lim) &&
    is.null(forecast_from) && !has_group
  if (top_down) {
    dx <- cpb_discrete_x(data, x, style)
    data <- dx$data
    x <- dx$x
  }

  # a secondary axis means two series share the panel: the primary bars
  # need their own legend key too, not just the secondary one, so
  # without a real fill mapping they get a one-level dummy fill (a
  # constant label, the same trick sec_y's own colour legend already
  # uses) instead of an unmapped constant that has no legend at all
  single_fill <- cpb_single_colour(fill_colour, 6)
  primary_lab <- rlang::as_label(y)

  if (has_fill) {
    mapping <- ggplot2::aes(x = !!x, y = !!y, fill = !!fill)
  } else if (has_extra) {
    mapping <- ggplot2::aes(x = !!x, y = !!y, fill = primary_lab)
  } else {
    mapping <- ggplot2::aes(x = !!x, y = !!y)
  }
  # horizontal dodge: the first series at the top
  if (has_fill && orientation == "horizontal" && position == "dodge") {
    mapping$group <- rlang::quo(cpb_rev_levels(!!fill))
  }
  # a stack starts with the first series
  bar_position <- switch(position,
    dodge = "dodge",
    stack = ggplot2::position_stack(reverse = TRUE),
    fill = ggplot2::position_fill(reverse = TRUE)
  )

  p <- ggplot2::ggplot(data, mapping)

  # the forecast window sits underneath the bars
  p <- p + cpb_forecast_rect(forecast_from, rlang::eval_tidy(x, data))

  p <- p + if (has_fill || has_extra) {
    # fill is aes-mapped in both cases (a real column, or the dummy
    # constant label above), so no literal fill= parameter here.
    # show.legend = c(fill = TRUE, ...) forces a key even for a
    # drop = FALSE level with zero rows in this layer's data, which
    # ggplot2 otherwise blanks by default. key_glyph = "rect" is what
    # geom_col() already looks like by default (a plain colour
    # square), set explicitly so it stays that way regardless of
    # geom_col()'s own future default.
    #
    # colour = FALSE matters more than it looks: a bare
    # show.legend = TRUE does not just force this layer's own key into
    # the fill guide, it also draws this layer's key glyph into every
    # *other* active guide in the plot, including one this layer maps
    # nothing to at all -- with has_sec, sec_y's own colour guide
    # would otherwise get a stray grey fill square drawn in behind its
    # line/point/col key (see the "sec_y helpers" block near the top
    # of this file). Naming fill = TRUE, colour = FALSE keeps the key
    # in the one guide it actually belongs to.
    rlang::exec(ggplot2::geom_col, position = bar_position,
                show.legend = c(fill = TRUE, colour = FALSE),
                key_glyph = "rect", !!!width_arg, ...)
  } else {
    # No fill mapping and no secondary axis: draw one flat house-style
    # colour (CPB primary blue by default) rather than ggplot2's grey,
    # with no legend -- a single-series bar chart needs none.
    rlang::exec(ggplot2::geom_col, position = bar_position, fill = single_fill,
                !!!width_arg, ...)
  }

  # the axis spans the bars as drawn: a stack reaches its total, a filled
  # stack reaches 1 (and -1 with negative values)
  axis_values <- switch(position,
    fill  = ,
    stack = cpb_drawn_extent(p, facet, facet_ncol, facet_scales),
    dodge = c(rlang::eval_tidy(y, data), 0)
  )
  if (has_line) {
    axis_values <- c(axis_values, unlist(lapply(cpb_series_quos(extra_y),
                                                rlang::eval_tidy, data = data)))
  }
  scale_args <- cpb_value_scale(axis_values,
                                pct_scale = if (position == "fill") 100 else 1)
  # ggplot2 applies scale limits to the values before it turns them into
  # shares, which drops every bar higher than 1. The axis of a filled stack
  # follows from the shares as drawn.
  if (position == "fill") scale_args$limits <- NULL
  if (has_group && isTRUE(value_crop)) {
    stop("`value_crop` cannot be combined with `group`.", call. = FALSE)
  }
  value_limits_visual <- range(scale_args$breaks)

  if (has_sec) {
    sec_colour <- cpb_sec_colour(
      sec_colour, palette, index = index,
      n_primary = if (has_fill) {
        cpb_n_series(rlang::eval_tidy(fill, data))
      } else {
        1
      },
      used = if (!has_fill) single_fill, n_sec = n_sec_series
    )
    sec <- cpb_add_sec_y(p, scale_args)
    p <- sec$p
    scale_args <- sec$scale_args
    value_limits_visual <- range(c(value_limits_visual, scale_args$breaks))
  }

  # the line counts as one more series: it takes the next colour
  if (has_line) {
    line_lab <- cpb_series_labels(cpb_series_quos(extra_y),
                                  extra_y_legend_label,
                                  "extra_y_legend_label")
    extra_y_colour <- cpb_sec_colour(
      extra_y_colour, palette, index = index,
      n_primary = if (has_fill) {
        cpb_n_series(rlang::eval_tidy(fill, data))
      } else {
        1
      },
      used = if (!has_fill) single_fill,
      n_sec = length(cpb_series_quos(extra_y))
    )
  }

  # The zero line sits on the value axis (the y aesthetic even under
  # coord_flip()) and is drawn on top of the bars.
  if (isTRUE(zeroline)) {
    p <- p + ggplot2::geom_hline(yintercept = 0, colour = "black",
                                 linewidth = 0.25)
  }
  p <- p + cpb_forecast_label(forecast_from, rlang::eval_tidy(x, data),
                              forecast_label, style = style)

  # drawn after the zero line, so the line stays on top
  if (has_line) {
    p <- cpb_add_extra_y(p, data, x, extra_y, facet, line_lab, extra_y_colour,
                        extra_y_symbol)
  }

  bar_width <- width
  if (is.null(bar_width)) {
    xvals_for_width <- rlang::eval_tidy(x, data)
    bar_width <- if (is.numeric(xvals_for_width) ||
                       cpb_is_datetime(xvals_for_width)) {
      0.9 * ggplot2::resolution(xvals_for_width, zero = FALSE)
    } else {
      0.9
    }
  }
  do_flush <- is.null(x_lim) && !has_group
  flush_xlim <- if (do_flush) {
    cpb_x_flush_xlim(x, data, x_lim_follow_data, pad = bar_width / 2)
  } else {
    NULL
  }
  xlim_final <- if (!is.null(x_lim)) x_lim else flush_xlim
  # off: every flush axis (x or value) legitimately puts a real data
  # point (a sec_y marker, for instance -- its default range runs to
  # the data's own max) exactly on the panel edge, and clip = "on"
  # would cut half of its symbol off there for no reason. Only an
  # explicit x_lim, a deliberate visual crop, keeps clipping.
  # expand = FALSE only skips the default expansion flush_xlim itself
  # already excludes -- the value axis's own expansion is already zero
  # either way (see cpb_flush_scale_args()), so this never strips
  # anything from it
  # The clip follows x_lim and value_crop. Without them it is off, so the
  # bar end label may stand outside the panel
  clip <- cpb_clip(x_lim, scale_args)
  expand <- is.null(flush_xlim)

  if (has_group && orientation == "horizontal") {
    cat_rows <- slots[!slots$heading, , drop = FALSE]
    head_rows <- slots[slots$heading, , drop = FALSE]
    heading_overhang_cm <- cpb_heading_overhang_cm(cat_rows$label,
                                                   head_rows$label,
                                                   axis_text_size)
    p <- p +
      ggplot2::scale_x_continuous(
        breaks = cat_rows$pos,
        labels = cpb_label_wrap()(cat_rows$label),
        limits = range(slots$pos) + c(-0.7, 0.7),
        expand = ggplot2::expansion(add = 0)
      ) +
      # the bold group names stand left of the category labels, like the
      # group headings of cpb_box()
      cpb_group_headings_h(head_rows$pos, head_rows$label, axis_text_size) +
      ggplot2::coord_flip(ylim = value_limits_visual, clip = "off")
  } else if (has_group) {
    group_labels_cm <- cpb_group_labels_bottom_cm(as.character(grp$map$cat),
                                                  axis_text_size)
    p <- p +
      ggplot2::scale_x_continuous(
        breaks = grp$map$pos,
        labels = cpb_label_wrap()(as.character(grp$map$cat)),
        expand = ggplot2::expansion(add = 0.7)
      ) +
      # The group names sit in bold under the category labels. Clip is
      # off so the text can be drawn below the panel.
      cpb_group_labels(grp$centres, as.character(grp$map$cat),
                       axis_text_size) +
      ggplot2::coord_cartesian(xlim = x_lim, ylim = value_limits_visual,
                               clip = "off")
  } else if (orientation == "horizontal") {
    p <- p + if (!is.null(value_limits) || !is.null(xlim_final)) {
      ggplot2::coord_flip(
        xlim = xlim_final, ylim = value_limits_visual, clip = clip,
        expand = expand
      )
    } else {
      ggplot2::coord_flip(clip = clip)
    }
  } else if (!is.null(value_limits) || !is.null(xlim_final) || clip == "off") {
    p <- p + ggplot2::coord_cartesian(
      xlim = xlim_final, ylim = value_limits_visual, clip = clip,
      expand = expand
    )
  }
  if (do_flush) {
    p <- cpb_x_scale(p, x, data, flush = isTRUE(x_lim_follow_data), bars = TRUE,
                     ends = x_ticks_ends, x_acc = x_acc)
  } else if (!is.null(x_lim) && !has_group) {
    p <- cpb_x_scale(p, x, data, flush = FALSE, domain = x_lim,
                     x_acc = x_acc)
  }

  p <- cpb_add_sec_ylab(p, has_sec, sec_ylab)

  # a label past the end of its bar may stand outside the axis range. Keep it,
  # as the axis would otherwise drop it without a word
  if (has_bar_end_label && !is.null(scale_args$limits)) {
    scale_args$oob <- function(x, range) x
  }
  if (length(scale_args)) {
    p <- p + do.call(ggplot2::scale_y_continuous, scale_args)
  }

  # a label in a bar, or past its end, needs the group of a dodge to follow
  # the order of the series like the bars do
  label_group <- if (has_fill && orientation == "horizontal" &&
                       position == "dodge") {
    ggplot2::aes(group = cpb_rev_levels(!!fill))
  } else {
    list()
  }
  value_span <- diff(range(value_limits_visual))
  label_gap <- 0.012 * value_span
  # the text on the bars stands a little further from the base of the bar
  base_gap <- 0.025 * value_span
  font_size <- cpb_font_pt / ggplot2::.pt
  # the text printed on and at the end of the bars has the size of the other text
  bar_text_size <- font_size
  # the figures of the house font hang below the line, so the text looks low
  # when its box is centred on the bar. A vjust below 0.5 lifts it to the
  # middle of the bar
  bar_text_vjust <- 0.3
  # the end label holds a comma and a percent sign, so it sits a little lower
  bar_end_vjust <- 0.42

  if (has_value_labels) {
    # numbers in the style of the figure; text (or a factor) as it is
    number_label <- label_number_nl(style = style)
    value_label <- function(v) {
      if (is.numeric(v)) number_label(v) else as.character(v)
    }
    # the column printed in the bar
    label_y <- value_labels
    if (position == "dodge") {
      # inside the bar, at its base. The gap to the base is a share of the
      # value axis. A vertical axis is shorter on the page than a horizontal
      # one, so it gets a larger share to have about the same gap in cm
      label_gap <- if (orientation == "horizontal") base_gap else 1.2 * base_gap
      label_mapping <- ggplot2::aes(
        x = !!x, y = sign(!!y) * label_gap, label = value_label(!!label_y)
      )
      # the text starts at the base of the bar and runs along it. In a
      # vertical chart that is bottom to top, so the number fits in a narrow
      # bar; the text is centred across the bar
      label_mapping$hjust <- rlang::quo(as.numeric(!!y < 0))
      label_mapping$vjust <- bar_text_vjust
      label_mapping <- utils::modifyList(label_mapping, label_group)
      p <- p + ggplot2::geom_text(
        mapping = label_mapping,
        position = ggplot2::position_dodge(width = bar_width),
        angle = if (orientation == "vertical") 90 else 0,
        size = bar_text_size, family = cpb_font_family(),
        colour = value_labels_colour
      )
    } else {
      # stack and fill: the text in the middle of each part, in the same
      # size and font as the text at the base of a dodged bar
      label_position <- switch(position,
        stack = ggplot2::position_stack(vjust = 0.5, reverse = TRUE),
        fill  = ggplot2::position_fill(vjust = 0.5, reverse = TRUE)
      )
      p <- p + ggplot2::geom_text(
        mapping  = ggplot2::aes(label = value_label(!!label_y)),
        position = label_position,
        vjust    = bar_text_vjust,
        size     = bar_text_size, family = cpb_font_family(),
        colour   = value_labels_colour
      )
    }
  }

  if (has_bar_end_label) {
    # printed past the end of each bar, in the colour of the bar
    extra_df <- as.data.frame(data)
    extra_df[["cpb__info"]] <- cpb_bar_end_labels(
      rlang::eval_tidy(bar_end_label, data), bar_end_label_symbol, style
    )
    y_val <- rlang::eval_tidy(y, data)
    if (orientation == "horizontal") {
      # a gap in value units, then the text starts (or ends) there
      extra_df[["cpb__end"]] <- y_val + sign(y_val) * label_gap
      extra_df[["cpb__side"]] <- as.numeric(y_val < 0)
    } else {
      # a vertical axis is shorter on the page, so a gap in value units
      # would be smaller than in a horizontal chart. Lift the text by a share
      # of its own height instead, which is the same distance on any page
      extra_df[["cpb__end"]] <- y_val
      extra_df[["cpb__side"]] <- ifelse(y_val < 0, 1.6, -0.6)
    }
    along <- if (orientation == "horizontal") "hjust" else "vjust"
    info_mapping <- ggplot2::aes(
      x = !!x, y = .data[["cpb__end"]], label = .data[["cpb__info"]]
    )
    info_mapping[[along]] <- rlang::quo(.data[["cpb__side"]])
    info_mapping <- utils::modifyList(info_mapping, label_group)
    # across the bar the text is centred on it. Along the bar vjust is the gap
    info_across <- if (orientation == "horizontal") {
      list(vjust = bar_end_vjust)
    } else {
      list()
    }
    info_colour <- if (has_fill) {
      info_mapping$colour <- rlang::quo(ggplot2::after_scale(fill))
      list()
    } else {
      list(colour = single_fill)
    }
    p <- p + rlang::exec(
      ggplot2::geom_text, data = extra_df, mapping = info_mapping,
      position = ggplot2::position_dodge(width = bar_width),
      size = bar_text_size, fontface = "bold", family = cpb_font_family(),
      show.legend = FALSE, !!!info_across, !!!info_colour
    )
  }

  if (has_fill) {
    p <- p + cpb_discrete_scale(
      "fill", index, palette,
      labels = cpb_linkeras_labels(has_sec, style = style),
      n_extra = n_extra_series
    )
    p <- cpb_add_legend_guide(p, "fill", reverse_legend, legend_ncol,
                              legend_nrow)
  } else if (has_extra) {
    p <- p + ggplot2::scale_fill_manual(
      values = stats::setNames(single_fill, primary_lab), name = NULL,
      labels = cpb_linkeras_labels(has_sec, style = style)
    )
    p <- cpb_add_legend_guide(p, "fill", reverse_legend, legend_ncol,
                              legend_nrow)
  }

  # ylab stands by the value axis, xlab by the category axis (see
  # cpb_axis_labs())
  labs <- cpb_axis_labs(
    title, subtitle, xlab, ylab, orientation, force = has_sec &&
      !is.null(sec_ylab)
  )
  # the bold group labels occupy the axis-title line, so it is always
  # reserved (an explicit xlab would collide with them)
  if (has_group && orientation == "vertical") labs$x <- " "

  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)

  p <- p +
    ggplot2::labs(
      title = title, subtitle = labs$subtitle, x = labs$x, y = labs$y,
      fill = legend_title
    ) +
    cpb_wrapper_theme()
  p <- cpb_wrapper_layout(p)

  if (top_down) p <- cpb_top_down(p)
  cpb_add_sec_guides(p, has_extra, reverse_legend, legend_ncol, legend_nrow)
}

# stacked area ----

#' A CPB-styled stacked area chart
#'
#' Thin wrapper around [ggplot2::geom_area()] with CPB theming and
#' colour scale applied, for the recurring "share of total over time"
#' chart.
#'
#' @param data A data.frame or data.table with one row per time x group
#'   combination.
#' @param x,y Columns mapped to the x and y aesthetics (tidy eval);
#'   typically a time variable and a value or share.
#' @param fill Column mapped to the fill aesthetic (tidy eval), i.e.
#'   the grouping variable being stacked. Whenever `sec_y` is set,
#'   every fill legend label is suffixed `"(linkeras)"` (left axis) to
#'   tell it apart from `sec_y`'s own `"(rechteras)"` (right axis) key
#'   -- house convention, applied automatically; do not add it to
#'   `fill`'s own factor levels yourself.
#' @param sec_y Optional column (tidy eval) holding a series to draw
#'   (or several, written `sec_y = c(a, b)`: each is drawn on the same
#'   secondary axis. `sec_type`, `sec_colour`, `sec_legend_label` and
#'   `sec_linewidth` then take one value for all series or one value per
#'   series, such as `sec_type = c("col", "line")`)
#'   against a **secondary value axis** on the right, alongside the
#'   stacked areas. One value per `x`.
#' @param sec_type How `sec_y` is drawn: `"line"` (default), `"point"`
#'   (markers only, no connecting line), or `"col"` (thin bars). All
#'   three read off the same secondary axis and share one legend key
#'   with the primary fill.
#' @inheritParams cpb_col
#' @param sec_colour Colour for `sec_y`; defaults to `NULL`. Then `sec_y`
#'   counts as one more series and takes the next colour of the order in
#'   [cpb_pal()] or of the chosen `palette`, so it differs from
#'   the areas.
#' @param x_lim Optional length-2 vector zooming the `x` axis to a
#'   range, without dropping data -- applied as a coordinate-system
#'   zoom ([ggplot2::coord_cartesian()] `xlim`). `NULL` (default) shows
#'   the full range.
#' @param reverse_legend If `TRUE`, reverse the fill legend
#'   order via `guide_legend(reverse = TRUE)`. Defaults to `FALSE`.
#' @param forecast_from Optional x value where the forecast window
#'   starts; overlaid and labelled as in [cpb_line()].
#' @param legend Legend position, forwarded to [theme_cpb()].
#' @param zeroline If `TRUE` (default), draw a solid black line at
#'   zero on the value axis on top of the areas, as the CPB house
#'   style does.
#' @param title,subtitle Plot title/subtitle.
#' @param xlab Axis title override. Defaults to `NULL` (no axis
#'   title), matching CPB house style.
#' @param ylab Label for the value (y) axis. Following CPB house style
#'   it is rendered as the plot *subtitle* -- a left-aligned italic
#'   caption above the panel -- unless an explicit `subtitle` is also
#'   given, in which case it falls back to a rotated y-axis title.
#' @param ... Further arguments passed to [ggplot2::geom_area()]. With
#'   `position = "fill"` every value becomes its share of the total.
#' @return A `ggplot` object.
#' @examples
#' library(ggplot2)
#' df <- data.frame(
#'   year = rep(2020:2023, each = 2),
#'   bron = rep(c("gas", "elektriciteit"), 4),
#'   aandeel = c(60, 40, 55, 45, 50, 50, 48, 52)
#' )
#' ggcpb:::cpb_area(df, x = year, y = aandeel, fill = bron, pct_axis = TRUE)
#' @keywords internal
cpb_area <- function(data, x, y, fill,
                     sec_y = NULL,
                     sec_type = c("line", "point", "col"),
                     sec_limits = NULL,
                     sec_legend_label = NULL,
                     sec_ylab = NULL,
                     sec_colour = NULL,
                     sec_linewidth = 0.55,
                     sec_points = FALSE,
                     sec_symbol_size = 1.6,
                     sec_col_width = 0.3,
                     sec_accuracy = NULL,
                     sec_scale_auto = TRUE,
                     sec_at = NULL,
                     sec_axis_labels = NULL,
                     palette = "qualitative",
                     colour_index = NULL,
                     pct_axis = FALSE,
                     value_accuracy = NULL,
                     value_breaks = NULL,
                     value_limits = NULL,
                     value_crop = FALSE,
                     x_lim = NULL,
                     x_lim_follow_data = FALSE,
                     x_acc = NULL,
                     x_ticks_ends = FALSE,
                     forecast_from = NULL,
                     forecast_label = "raming",
                     reverse_legend = FALSE,
                     legend_ncol = NULL,
                     legend_nrow = NULL,
                     legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                     facet = NULL,
                     facet_ncol = NULL,
                     facet_scales = "fixed",
                     legend = getOption("ggcpb.legend", "bottom"),
                     zeroline = TRUE,
                     minor = FALSE,
                     ticks = TRUE,
                     flush_legend = TRUE,
                     axis_text_size = 7,
                     grid_colour = "black",
                     grid_linewidth = 0.1,
                     title = NULL,
                     subtitle = NULL,
                     xlab = NULL,
                     ylab = NULL,
                     legend_title = NULL,
                     style = getOption("ggcpb.style", "dutch"),
                     ...) {
  style <- match.arg(style, c("dutch", "english"))
  .cpb_idx <- cpb_resolve_index(colour_index, palette, !missing(palette),
                                "colour_index")
  index <- .cpb_idx$index
  palette <- .cpb_idx$palette
  sec_type <- cpb_match_choices(sec_type, c("line", "point", "col"),
                                "sec_type")
  x <- rlang::enquo(x)
  y <- rlang::enquo(y)
  fill <- rlang::enquo(fill)
  facet <- rlang::enquo(facet)
  sec_y <- rlang::enquo(sec_y)
  has_sec <- !rlang::quo_is_null(sec_y)
  n_sec_series <- length(cpb_series_quos(sec_y))

  p <- ggplot2::ggplot(data, ggplot2::aes(x = !!x, y = !!y, fill = !!fill))

  # the forecast window sits underneath the areas
  p <- p + cpb_forecast_rect(forecast_from, rlang::eval_tidy(x, data))

  # key_glyph = "rect": a plain colour square, CPB house style.
  # show.legend = c(fill = TRUE, ...) forces a key even for a
  # drop = FALSE level with zero rows in this layer's data; colour is
  # named FALSE alongside it so this layer's own key glyph does not
  # also get drawn into sec_y's colour guide, which it otherwise would
  # (a bare show.legend = TRUE draws a layer's key into every active
  # guide, not just ones it maps something to -- see the "sec_y
  # helpers" block near the top of this file).
  # a stack starts with the first series, at the bottom
  area_args <- list(show.legend = c(fill = TRUE, colour = FALSE),
                    key_glyph = "rect", ...)
  if (is.null(area_args$position)) area_args$position <- "stack"
  if (identical(area_args$position, "stack")) {
    area_args$position <- ggplot2::position_stack(reverse = TRUE)
  } else if (identical(area_args$position, "fill")) {
    area_args$position <- ggplot2::position_fill(reverse = TRUE)
  }
  is_filled <- inherits(area_args$position, "PositionFill")
  p <- p + do.call(ggplot2::geom_area, area_args)
  # geom_area() stacks, so the axis spans the stacked areas as drawn
  axis_values <- cpb_drawn_extent(p, facet, facet_ncol, facet_scales)

  # on top of the areas
  if (isTRUE(zeroline)) {
    p <- p + ggplot2::geom_hline(yintercept = 0, colour = "black",
                                 linewidth = 0.25)
  }
  p <- p + cpb_forecast_label(forecast_from, rlang::eval_tidy(x, data),
                              forecast_label, style = style)

  scale_args <- cpb_value_scale(axis_values,
                                pct_scale = if (is_filled) 100 else 1)
  value_limits_visual <- range(scale_args$breaks)
  # as in cpb_col(): scale limits would apply to the values before they become
  # shares, and drop every value higher than 1
  if (is_filled) scale_args$limits <- NULL

  if (has_sec) {
    sec_colour <- cpb_sec_colour(
      sec_colour, palette, index = index,
      n_primary = cpb_n_series(rlang::eval_tidy(fill, data)),
      n_sec = n_sec_series
    )
    sec <- cpb_add_sec_y(p, scale_args)
    p <- sec$p
    scale_args <- sec$scale_args
    value_limits_visual <- range(c(value_limits_visual, scale_args$breaks))
  }
  if (length(scale_args)) {
    p <- p + do.call(ggplot2::scale_y_continuous, scale_args)
  }
  # x_lim_follow_data's flush: for a numeric x, computed as the
  # coord's own xlim (survives a caller's own follow-up
  # scale_x_continuous(), e.g. for minor ticks -- see cpb_x_scale()'s
  # own comment for why); for a discrete x, scale-based instead
  # (cpb_x_scale(), below). Superseded by an explicit x_lim.
  do_flush <- is.null(x_lim)
  flush_xlim <- if (do_flush) cpb_x_flush_xlim(x, data,
                                               x_lim_follow_data) else NULL
  xlim_final <- if (!is.null(x_lim)) x_lim else flush_xlim
  # always off unless the caller explicitly zoomed with x_lim -- every
  # flush axis (x or value) legitimately puts a real data point (a
  # sec_y marker, for instance -- its default range runs to the data's
  # own max) exactly on the panel edge, and clip = "on" would cut half
  # of its symbol off there; an explicit x_lim is a deliberate visual
  # crop instead, so that one case keeps clipping
  clip <- cpb_clip(x_lim, scale_args)
  if (!is.null(value_limits) || !is.null(xlim_final) || clip == "off") {
    # expand = FALSE only skips the default expansion flush_xlim
    # itself already excludes -- the value axis's own expansion is
    # already zero either way (see cpb_flush_scale_args()), so this
    # never strips anything from it
    p <- p + ggplot2::coord_cartesian(
      xlim = xlim_final, ylim = value_limits_visual, clip = clip,
      expand = is.null(flush_xlim)
    )
  }
  if (do_flush) {
    p <- cpb_x_scale(p, x, data, flush = isTRUE(x_lim_follow_data),
                     ends = x_ticks_ends, x_acc = x_acc)
  } else if (!is.null(x_lim)) {
    p <- cpb_x_scale(p, x, data, flush = FALSE, domain = x_lim,
                     x_acc = x_acc)
  }

  p <- cpb_add_sec_ylab(p, has_sec, sec_ylab)

  p <- p + cpb_discrete_scale(
    "fill", index, palette,
    labels = cpb_linkeras_labels(has_sec, style = style),
    n_extra = n_sec_series
  )

  p <- cpb_add_legend_guide(p, "fill", reverse_legend, legend_ncol, legend_nrow)

  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)

  # ylab goes on the subtitle line (see cpb_axis_labs())
  labs <- cpb_axis_labs(title, subtitle, xlab, ylab, force = has_sec &&
                          !is.null(sec_ylab))

  p <- p +
    ggplot2::labs(
      title = title, subtitle = labs$subtitle, x = labs$x, y = labs$y,
      fill = legend_title
    ) +
    cpb_wrapper_theme()
  p <- cpb_wrapper_layout(p)

  cpb_add_sec_guides(p, has_sec, reverse_legend, legend_ncol, legend_nrow)
}

# lines ----

#' A CPB-styled line chart
#'
#' Thin wrapper around [ggplot2::geom_line()] with CPB theming and
#' colour scale applied.
#'
#' @param data A data.frame or data.table with one row per x x group
#'   combination.
#' @inheritParams cpb_col
#' @param colour Optional column mapped to the colour aesthetic (tidy
#'   eval); if omitted, a single line is drawn in `line_colour`.
#'   Cannot be combined with `sec_y`: both would need the colour
#'   aesthetic and its one legend, so `sec_y` is only for an otherwise
#'   single, unmapped line.
#' @param line_colour Constant line colour used when no `colour` column
#'   is mapped. Defaults to `NULL`, which resolves to the CPB primary
#'   blue (`cpb_cols(6)`, `"#005faf"`). Ignored when `colour` is
#'   supplied.
#' @param linewidth Line width; defaults to `0.55`, matching the
#'   published CPB figures.
#' @param points If `TRUE`, draw a point marker at every observation on
#'   top of the line, the house variant used when the x-axis holds a
#'   handful of discrete categories (age brackets, quintiles) rather
#'   than a dense time series. Markers take the line colour, and the
#'   legend key shows a line with a marker on it.
#'   Markers have a radius, so drawing them expands the panel slightly
#'   beyond the data range -- otherwise the first, last and extreme
#'   points are sliced in half by the panel edge. A line on its own
#'   keeps the tight panel, where the axis meets the outermost
#'   gridlines.
#' @param symbol_size Marker size when `points = TRUE`; defaults to
#'   `1.1`, which reads as the published dot against the default
#'   `linewidth`.
#' @param sec_y Optional column (tidy eval) holding a series to draw
#'   (or several, written `sec_y = c(a, b)`: each is drawn on the same
#'   secondary axis. `sec_type`, `sec_colour`, `sec_legend_label` and
#'   `sec_linewidth` then take one value for all series or one value per
#'   series, such as `sec_type = c("col", "line")`)
#'   against a **secondary value axis** on the right, alongside the
#'   line. One value per `x`. Requires `colour` to be unset (see
#'   above); the primary line stays a plain, unlabelled line in
#'   `line_colour`, and only `sec_y` gets a legend key.
#' @param sec_type How `sec_y` is drawn: `"line"` (default), `"point"`
#'   (markers only, no connecting line), or `"col"` (thin bars).
#' @param sec_colour Colour for `sec_y`; defaults to `NULL`. Then `sec_y`
#'   counts as one more series and takes the next colour of the order in
#'   [cpb_pal()], so it differs from the lines. This
#'   argument sets the fill of the columns of `sec_type = "col"`.
#' @param sec_linewidth Line width; only used when `sec_type = "line"`.
#'   Defaults to `0.55`.
#' @param palette CPB palette to use for `colour`; one of
#'   `"qualitative"` (default), `"sequential"`
#'   (pink ramp), `\"blues\"` (blue ramp) or `\"extended\"`
#'   (20 categorical colours) or `"kansrijk"`
#'   (8 colours).
#' @param x_lim Optional length-2 vector zooming the `x` axis to a
#'   range, without dropping data -- applied as a coordinate-system
#'   zoom ([ggplot2::coord_cartesian()] `xlim`). `NULL` (default) shows
#'   the full range.
#' @param reverse_legend If `TRUE`, reverse the colour legend order
#'   via `guide_legend(reverse = TRUE)`. Defaults to `FALSE`: unlike
#'   the stacked wrappers, line order carries no stacking convention.
#' @param ymin,ymax Optional columns (tidy eval) bounding an
#'   uncertainty band, drawn as a translucent ribbon underneath the
#'   line(s). With a `colour` mapping each series gets a band in its
#'   own colour; otherwise the band uses the line colour.
#' @param forecast_from Optional x value where the forecast window
#'   starts. Everything to its right is overlaid with a translucent
#'   white rectangle (drawn underneath the data) and labelled with
#'   `forecast_label`, the house convention for marking predicted
#'   values.
#' @param legend Legend position, forwarded to [theme_cpb()].
#' @param zeroline If `TRUE`, draw a solid black line at zero on the
#'   value axis underneath the data lines. `NULL` (default) draws it
#'   automatically when the `y` data spans (or touches) zero, the
#'   house bold-axis-if-zero convention.
#' @param title,subtitle Plot title/subtitle.
#' @param xlab Axis title override. Defaults to `NULL` (no axis
#'   title), matching CPB house style.
#' @param ylab Label for the value (y) axis. Following CPB house style
#'   it is rendered as the plot *subtitle* -- a left-aligned italic
#'   caption above the panel (e.g. the unit, `"%"`) -- unless an
#'   explicit `subtitle` is also given, in which case it falls back to
#'   a rotated y-axis title.
#' @param ... Further arguments passed to [ggplot2::geom_line()].
#' @return A `ggplot` object.
#' @examples
#' library(ggplot2)
#' df <- data.frame(
#'   jaar = rep(2018:2022, 2),
#'   raming = rep(c("CEP", "MEV"), each = 5),
#'   bbp_groei = c(2.1, 1.8, -3.8, 4.9, 4.5, 2.4, 1.6, -3.6, 4.6, 4.2)
#' )
#' cpb_line(df, x = jaar, y = bbp_groei, colour = raming)
#' @export
cpb_line <- function(data, x, y, colour = NULL,
                     line_colour = NULL,
                     linewidth = 0.55,
                     points = FALSE,
                     symbol_size = 1.1,
                     sec_y = NULL,
                     sec_type = c("line", "point", "col"),
                     sec_limits = NULL,
                     sec_legend_label = NULL,
                     sec_ylab = NULL,
                     sec_colour = NULL,
                     sec_linewidth = NULL,
                     sec_points = FALSE,
                     sec_symbol_size = 1.6,
                     sec_col_width = 0.3,
                     sec_accuracy = NULL,
                     sec_scale_auto = TRUE,
                     sec_at = NULL,
                     sec_axis_labels = NULL,
                     palette = "qualitative",
                     colour_index = NULL,
                     pct_axis = FALSE,
                     value_accuracy = NULL,
                     value_breaks = NULL,
                     value_limits = NULL,
                     value_crop = FALSE,
                     x_lim = NULL,
                     x_lim_follow_data = TRUE,
                     x_acc = NULL,
                     x_ticks_ends = FALSE,
                     ymin = NULL,
                     ymax = NULL,
                     forecast_from = NULL,
                     forecast_label = "raming",
                     reverse_legend = FALSE,
                     legend_ncol = NULL,
                     legend_nrow = NULL,
                     legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                     facet = NULL,
                     facet_ncol = NULL,
                     facet_scales = "fixed",
                     legend = getOption("ggcpb.legend", "bottom"),
                     zeroline = NULL,
                     minor = FALSE,
                     ticks = TRUE,
                     flush_legend = TRUE,
                     axis_text_size = 7,
                     grid_colour = "black",
                     grid_linewidth = 0.1,
                     title = NULL,
                     subtitle = NULL,
                     xlab = NULL,
                     ylab = NULL,
                     legend_title = NULL,
                     style = getOption("ggcpb.style", "dutch"),
                     ...) {
  style <- match.arg(style, c("dutch", "english"))
  .cpb_idx <- cpb_resolve_index(colour_index, palette, !missing(palette),
                                "colour_index")
  index <- .cpb_idx$index
  palette <- .cpb_idx$palette
  sec_type <- cpb_match_choices(sec_type, c("line", "point", "col"),
                                "sec_type")
  x <- rlang::enquo(x)
  y <- rlang::enquo(y)
  colour <- rlang::enquo(colour)
  ymin <- rlang::enquo(ymin)
  ymax <- rlang::enquo(ymax)
  sec_y <- rlang::enquo(sec_y)
  facet <- rlang::enquo(facet)
  has_colour <- !rlang::quo_is_null(colour)
  has_sec <- !rlang::quo_is_null(sec_y)
  n_sec_series <- length(cpb_series_quos(sec_y))
  has_band <- !rlang::quo_is_null(ymin) && !rlang::quo_is_null(ymax)

  if (is.null(zeroline)) {
    yvals <- rlang::eval_tidy(y, data)
    zeroline <- cpb_zeroline_auto(yvals, yvals)
  }

  # Use pretty() breaks as scale limits to keep the value axis flush.
  # Built here, before the secondary series rather than after it, so
  # that sec_map below is anchored to the very same breaks the axis is
  # finally drawn with -- the arrangement every other sec_y wrapper
  # uses. Computing it twice (once for the mapping, once for the scale)
  # left the two free to disagree, and warned twice over for one
  # too-narrow value_breaks/value_limits.
  axis_values <- rlang::eval_tidy(y, data)
  if (has_band) {
    axis_values <- c(
      axis_values, rlang::eval_tidy(ymin, data),
      rlang::eval_tidy(ymax, data)
    )
  }
  scale_args <- cpb_value_scale(axis_values)
  value_limits_visual <- range(scale_args$breaks)

  # `group` is set explicitly rather than left to ggplot2, which infers
  # it from every discrete aesthetic: on a categorical x axis (age
  # brackets, quintiles) that puts each observation in a group of its
  # own and the lines disappear entirely. One series per colour level,
  # or a single series when no colour is mapped, is always what is
  # meant here.
  # the secondary series is placed by mapping its range linearly onto
  # the primary one, so the two axes always start together
  if (has_sec) {
    sec_quos <- cpb_series_quos(sec_y)
    sec_list <- lapply(sec_quos, rlang::eval_tidy, data = data)
    if (!all(vapply(sec_list, is.numeric, logical(1)))) {
      stop("`sec_y` must be a numeric column.", call. = FALSE)
    }
    sec_lab <- cpb_series_labels(sec_quos, sec_legend_label,
                                 "sec_legend_label")
    prim_lab <- if (is.null(ylab)) rlang::as_label(y) else ylab

    types <- cpb_per_series(sec_type, length(sec_list), "sec_type")
    aligned <- cpb_sec_align(scale_args$breaks, unlist(sec_list), types,
                             sec_limits, sec_at, sec_scale_auto)
    col_at <- NULL
    if (!is.null(aligned)) {
      col_at <- aligned$sec_at
      scale_args$breaks <- aligned$primary
      scale_args$limits <- range(c(scale_args$limits, aligned$primary))
      value_limits_visual <- range(c(value_limits_visual, aligned$primary))
    }
    sec_map <- cpb_sec_map(
      cpb_sec_fit_values(unlist(sec_list), types, sec_limits, sec_at),
      primary_breaks = scale_args$breaks,
      sec_limits = sec_limits,
      sec_at = if (is.null(col_at)) sec_at else col_at,
      sec_scale_auto = sec_scale_auto
    )
    keep <- !duplicated(rlang::eval_tidy(x, data))
    # one data frame for each series on the second axis
    sec_dfs <- lapply(seq_along(sec_list), function(i) {
      sec_df <- as.data.frame(data)
      sec_df[["cpb__sec"]] <- cpb_sec_to_primary(sec_list[[i]], sec_map)
      # without a colour mapping, factor the shared-scale labels so the
      # primary series stays first (CPB blue) and sec_y second (pink) --
      # a bare character would order the palette alphabetically instead
      sec_df[["cpb__seclab"]] <- if (has_colour) {
        sec_lab[[i]]
      } else {
        factor(sec_lab[[i]], levels = c(prim_lab, sec_lab))
      }
      sec_df[keep, , drop = FALSE]
    })
  }

  if (has_colour) {
    mapping <- ggplot2::aes(x = !!x, y = !!y, colour = !!colour,
                            group = !!colour)
  } else if (has_sec) {
    # without a colour mapping there would be no key naming the primary
    # line, leaving the legend explaining only the secondary axis. Give
    # the primary line a key of its own, named after the `y` column.
    data <- as.data.frame(data)
    data[["cpb__primlab"]] <- factor(prim_lab, levels = c(prim_lab, sec_lab))
    mapping <- ggplot2::aes(x = !!x, y = !!y,
                            colour = .data[["cpb__primlab"]], group = 1)
  } else {
    mapping <- ggplot2::aes(x = !!x, y = !!y, group = 1)
  }

  p <- ggplot2::ggplot(data, mapping)

  # background layers first: the forecast window, then the zero line,
  # then the uncertainty band, so the data lines stay on top
  p <- p + cpb_forecast_rect(forecast_from, rlang::eval_tidy(x, data))
  if (isTRUE(zeroline)) {
    p <- p + ggplot2::geom_hline(yintercept = 0, colour = "black",
                                 linewidth = 0.25)
  }

  single_colour <- cpb_single_colour(line_colour, 6)

  if (has_band) {
    if (has_colour) {
      p <- p + ggplot2::geom_ribbon(
        ggplot2::aes(ymin = !!ymin, ymax = !!ymax, fill = !!colour),
        alpha = 0.25, colour = NA
      ) +
        # a second axis adds a series to the lines, not to the bands
        cpb_discrete_scale("fill", index, palette,
                           n_extra = n_sec_series) +
        ggplot2::guides(fill = "none")
    } else {
      p <- p + ggplot2::geom_ribbon(
        ggplot2::aes(ymin = !!ymin, ymax = !!ymax),
        fill = single_colour, alpha = 0.25, colour = NA
      )
    }
  }

  p <- p + if (has_colour || has_sec) {
    ggplot2::geom_line(linewidth = linewidth, show.legend = TRUE, ...)
  } else {
    # no colour mapping: draw one flat house-style colour (CPB primary
    # blue by default) rather than black
    ggplot2::geom_line(linewidth = linewidth, colour = single_colour, ...)
  }

  # markers sit on top of the line, in the same colour. Both layers map
  # the same colour variable, so ggplot2 overlays their glyphs into one
  # key -- a line with a marker on it, as in the published figures.
  if (isTRUE(points)) {
    p <- p + if (has_colour || has_sec) {
      ggplot2::geom_point(size = symbol_size, show.legend = TRUE)
    } else {
      ggplot2::geom_point(size = symbol_size, colour = single_colour)
    }
  }

  # the secondary series is rescaled onto the primary range and drawn
  # as one more line. Unlike cpb_col(), where the columns key on fill
  # and the line on colour, here the primary series already key on
  # colour -- so the secondary line joins that same scale and takes the
  # next palette position, which is how the published figures name both
  # axes in a single legend block.
  # sec_type/sec_points/sec_symbol_size/sec_col_width/sec_colour mean the
  # same here as in cpb_sec_layer() (which every other sec_y wrapper
  # calls); this block is separate only because the secondary series
  # keys on the shared colour scale rather than getting its own literal
  # colour, per the note above.
  if (has_sec) {
    sec_aes <- ggplot2::aes(x = !!x, y = .data[["cpb__sec"]],
                            colour = .data[["cpb__seclab"]])
    sec_types <- cpb_per_series(sec_type, n_sec_series, "sec_type")
    sec_colours <- cpb_per_series(sec_colour, n_sec_series, "sec_colour")
    sec_widths <- cpb_per_series(sec_linewidth, n_sec_series,
                                 "sec_linewidth")
    n_primary <- 1 + if (has_colour) {
      cpb_n_series(rlang::eval_tidy(colour, data)) - 1
    } else {
      0
    }
    for (i in seq_len(n_sec_series)) {
      sec_df <- sec_dfs[[i]]
      if (sec_types[[i]] == "col") {
        # the fill of the columns is the colour of their key: the next one
        fill_i <- if (is.null(sec_colours)) {
          n_all <- n_primary + i
          if (is.null(index)) {
            suppressWarnings(cpb_pal(palette)(n_all))[[n_all]]
          } else {
            unname(cpb_palette_colours(palette))[index[n_all]]
          }
        } else {
          sec_colours[[i]]
        }
        base <- cpb_sec_col_base(sec_map)
        p <- p + ggplot2::geom_col(
          data = sec_df, sec_aes,
          fill = fill_i, width = sec_col_width,
          position = if (base == 0) "stack" else cpb_position_base(base),
          key_glyph = cpb_sec_col_key(fill_i),
          show.legend = TRUE
        )
        # the columns are drawn first, so the lines run over them
        n_layers <- length(p$layers)
        p$layers <- c(p$layers[n_layers], p$layers[-n_layers])
      } else if (sec_types[[i]] == "point") {
        p <- p + ggplot2::geom_point(
          data = sec_df, sec_aes, size = sec_symbol_size, show.legend = TRUE
        )
      } else {
        p <- p + ggplot2::geom_line(
          data = sec_df,
          ggplot2::aes(x = !!x, y = .data[["cpb__sec"]],
                       colour = .data[["cpb__seclab"]],
                       group = 1),
          linewidth = if (is.null(sec_widths)) linewidth else sec_widths[[i]],
          show.legend = TRUE
        )
        # markers keep following the primary series' own `points` (a line
        # chart with markers wants them on both series, and that is what
        # this wrapper has always done). sec_points turns them on for the
        # secondary series by itself, at cpb_sec_layer()'s smaller
        # decorating-a-line size
        if (isTRUE(points) || isTRUE(sec_points)) {
          p <- p + ggplot2::geom_point(
            data = sec_df, sec_aes,
            size = if (isTRUE(points)) symbol_size else sec_symbol_size * 0.7,
            show.legend = TRUE
          )
        }
      }
    }
  }

  # the label sits on top of everything
  p <- p + cpb_forecast_label(forecast_from, rlang::eval_tidy(x, data),
                              forecast_label, style = style)

  p <- cpb_add_sec_ylab(p, has_sec, sec_ylab)

  # scale_args (and value_limits_visual) are built once, near the top of
  # this function, so the secondary mapping and this scale cannot drift
  # apart -- see there.
  if (has_sec) {
    scale_args$sec.axis <- cpb_sec_axis(
      sec_map, accuracy = sec_accuracy, sec_axis_labels = sec_axis_labels,
      style = style
    )
  }
  if (length(scale_args)) {
    p <- p + do.call(ggplot2::scale_y_continuous, scale_args)
  }

  # x_lim_follow_data's flush: for a numeric x, computed as the
  # coord's own xlim (survives a caller's own follow-up
  # scale_x_continuous(), e.g. for minor ticks -- this is exactly the
  # coord-based approach the comment above found and reverted, just
  # scoped to numeric x only this time); for a discrete x, scale-based
  # instead (cpb_x_scale(), below). Superseded by an explicit x_lim.
  do_flush <- is.null(x_lim)
  flush_xlim <- if (do_flush) cpb_x_flush_xlim(x, data,
                                               x_lim_follow_data) else NULL
  xlim_final <- if (!is.null(x_lim)) x_lim else flush_xlim
  # off: every flush axis (x or value) legitimately puts a real data
  # point (a sec_y marker, a points = TRUE marker, ...) exactly on the
  # panel edge, and clip = "on" would cut half of its symbol off there
  # for no reason. Only an explicit x_lim, a deliberate visual crop,
  # keeps clipping.
  clip <- cpb_clip(x_lim, scale_args)

  if (!is.null(xlim_final) || clip == "off") {
    # expand = FALSE only skips the default expansion flush_xlim
    # itself already excludes -- the value axis's own expansion is
    # already zero either way (see cpb_flush_scale_args()), so this
    # never strips anything from it
    p <- p + ggplot2::coord_cartesian(
      xlim = xlim_final, ylim = value_limits_visual, clip = clip,
      expand = is.null(flush_xlim)
    )
  }
  if (do_flush) {
    p <- cpb_x_scale(p, x, data, flush = isTRUE(x_lim_follow_data),
                     ends = x_ticks_ends, x_acc = x_acc)
  } else if (!is.null(x_lim)) {
    p <- cpb_x_scale(p, x, data, flush = FALSE, domain = x_lim,
                     x_acc = x_acc)
  }

  if (has_colour || has_sec) {
    # with sec_y the primary and secondary series share this one colour
    # scale; suffix every key with the axis it belongs to (the sec_y
    # level is `sec_lab`), the way cpb_col() does on its fill scale
    sec_labels_fn <- if (has_sec) {
      cpb_dual_axis_labels(sec_lab, style)
    } else {
      ggplot2::waiver()
    }
    # the second axis is the last series, also when its name sorts first
    sec_last <- if (has_sec) {
      function(x) c(setdiff(x, sec_lab), sec_lab)
    }
    p <- p + cpb_discrete_scale("colour", index, palette,
                                labels = sec_labels_fn, limits = sec_last)
    p <- cpb_add_legend_guide(p, "colour", reverse_legend, legend_ncol,
                              legend_nrow)
  }

  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)

  # ylab goes on the subtitle line (see cpb_axis_labs())
  labs <- cpb_axis_labs(title, subtitle, xlab, ylab, force = has_sec &&
                          !is.null(sec_ylab))

  cpb_wrapper_layout(p +
    ggplot2::labs(
      title = title, subtitle = labs$subtitle, x = labs$x, y = labs$y,
      colour = legend_title
    ) +
    cpb_wrapper_theme())
}

# quantile box/errorbar combo ----

#' A CPB-styled quantile box-and-errorbar chart
#'
#' Reproduces the p5/p25/p50/p75/p95 errorbar-plus-boxplot combination
#' used in CPB distributional figures: a thin errorbar
#' spanning the p5-p95 range, with a box spanning the p25-p75
#' interquartile range and a median line at p50 drawn on top. Both
#' layers use `stat = "identity"` -- pass precomputed quantile columns
#' rather than raw observations.
#'
#' @param data A data.frame or data.table with one row per box, holding
#'   precomputed quantile columns.
#' @param x Column mapped to the x aesthetic (tidy eval), i.e. the
#'   category each box belongs to.
#' @param p5,p25,p50,p75,p95 Columns holding the precomputed 5th,
#'   25th, 50th (median), 75th and 95th percentiles (tidy eval).
#' @param mean Optional column holding the mean of each distribution
#'   (tidy eval), drawn as a diamond marker. Only used by
#'   `box_style = "dot"`; ignored by the box-drawing styles, which have
#'   no published mean marker.
#' @param fill Optional column mapped to the fill aesthetic (tidy
#'   eval), e.g. for grouped boxes side by side. Only supported by
#'   `box_style = "ggcpb"`.
#' @param fill_colour Constant box fill used when no `fill` column is
#'   mapped. Defaults to `NULL`, which resolves to the CPB primary blue
#'   (`cpb_cols(6)`, `"#005faf"`) for `"ggcpb"`/`"james"` and the CPB
#'   light blue (`cpb_cols(5)`, `"#87d2ff"`) for `"modern"` and the CPB
#'   pink (`cpb_cols(1)`, `"#F596AF"`) for `"kik"`. Ignored
#'   when `fill` is supplied. For the `"james"`/`"modern"` styles it
#'   may also be a *vector* with one colour per row of `data` (e.g.
#'   one colour per `group`), recycled if shorter.
#' @param group Optional column (tidy eval) assigning each `x` category
#'   to a group, for the published vertically grouped layout: every
#'   group gets its name as a bold heading row on the category axis
#'   above its categories, all boxes share one value axis. A group
#'   containing exactly one category with the same name as the group
#'   collapses onto its heading row (e.g. an "Alle huishoudens" total).
#'   The same category (such as "man") may stand in several groups, each
#'   group then has its own box for it. A category may occur only once per
#'   group (and fill level), since boxes cannot be stacked.
#'   Combines with a `fill` mapping (`"ggcpb"` style): pass a
#'   `position_dodge()` for e.g. two dodged years per category under
#'   the group headings. Typically used with
#'   `orientation = "horizontal"`. The category rows keep the house
#'   category ticks; the bold headings carry none and are outdented.
#'   With `orientation = "vertical"` the categories stand in blocks from
#'   left to right and the bold group name stands below the category labels
#'   of its block, as in [cpb_col()]. A group of one category with the name
#'   of that category has no name below it there.
#' @param group_gap Extra gap between group blocks, in category
#'   widths. `NULL` (default) is `0.3` with `orientation = "horizontal"` and
#'   `0.8` with `"vertical"`, as in [cpb_col()]. A number applies in both.
#' @param group_cat_gap Distance in rows between the categories inside a
#'   group of a horizontal chart; defaults to `1.2`. It applies with
#'   `group` only. The first category stands `0.6` rows below its bold
#'   group name. In a vertical chart the categories stand one apart.
#' @param box_style How the boxes are constructed:
#'   * `"ggcpb"` (default): the style already used in CPB
#'     distributional figures -- capped errorbar whiskers plus an
#'     outlined box with a median line.
#'   * `"james"`: an alternative box style, a borderless filled box with
#'     plain (capless) whiskers in the box colour, a black median line
#'     extending slightly beyond the box, and the median value printed
#'     above it.
#'   * `"modern"`: a variant of `"james"` -- light-blue box
#'     and whiskers, a thick dark-blue median line, the median value
#'     in bold above it and the p25/p75 values printed below the box
#'     ends (a horizontal chart) or left of it (a vertical one).
#'   * `"kik"`: the shape of `"modern"` in the pink of the house palette.
#'     The box, the whiskers and the p25/p75 values are `cpb_cols(1)`, the
#'     median line and its value `cpb_cols(2)`.
#'   * `"dot"`: the marker variant used for survey distributions --
#'     no box at all. A dashed connector spans p5-p95 with a light dot
#'     at each end, a capped bar spans the p25-p75 range, a filled dot
#'     marks the median and (when `mean` is supplied) a diamond marks
#'     the mean. Unlike the other styles it draws a legend naming each
#'     marker, so the reader can tell the five statistics apart.
#'
#'   `"james"`, `"modern"`, `"kik"` and `"dot"` follow the house convention of
#'   horizontal boxes; combine them with
#'   `orientation = "horizontal"`.
#' @param dot_labels Legend labels for `box_style = "dot"`, as a named
#'   character vector with elements `p5`, `iqr`, `p50`, `p95` and
#'   `mean`. `NULL` (default) uses the published Dutch labels. Supply
#'   only the elements you want to change; the rest keep their
#'   defaults. Ignored by the other styles.
#' @param box_labels Whether to print the value labels of the
#'   `"james"`, `"modern"` and `"kik"` styles. `TRUE` prints the median
#'   and, in `"modern"` and `"kik"`, the quartiles. `"median"` prints only
#'   the median, which helps when the quartile labels of a narrow box
#'   overlap. `FALSE` prints none. `NULL` (default) is `TRUE` for
#'   `"james"`, `"modern"` and `"kik"`. Ignored for `"ggcpb"`.
#'   [save_cpb()] gives a message when the labels may overlap, with the
#'   height or page that gives them room.
#' @param label_accuracy Rounding of the printed value labels, passed
#'   to [label_number_nl()]; defaults to `0.1` (one decimal, Dutch
#'   comma).
#' @param width Box width; the errorbar width is drawn at half this
#'   value. `NULL` (default) is `0.5`, and for `box_style = "modern"` `0.35`
#'   in a horizontal chart and `0.25` in a vertical one, as its numbers need
#'   more room between the boxes.
#' @param linewidth Stroke width of the box outlines, median line and
#'   errorbars in the `"ggcpb"` style. Defaults to `0.25`, matching
#'   the thin strokes of the published CPB distributional figures.
#' @inheritParams cpb_col
#' @param colour_index Which house colours the series get, as for
#'   [cpb_col()]. For the `"james"` and `"modern"` styles, which have no
#'   `fill` mapping, the positions colour the boxes instead: one position
#'   per `group`, or one per row of `data`, recycled. With `group` and a
#'   `palette` of your own (and no `colour_index`), the boxes of a group
#'   share one colour of that palette, in the order of the groups, in every
#'   style except `"dot"`. Without either, all boxes have one colour.
#' @param value_axis Where the value axis is drawn: `"bottom"`
#'   (default), `"top"` or `"both"`. `"top"` places the numeric scale along
#'   the top of the panel, the convention of the CPB koopkracht figures.
#'   `"both"` draws it at the bottom and at the top. It applies to
#'   horizontal boxes (the value axis is the flipped axis).
#' @param x_lim Optional length-2 vector zooming the category (`x`)
#'   axis to a range, without dropping data -- applied as a
#'   coordinate-system zoom ([ggplot2::coord_cartesian()] /
#'   [ggplot2::coord_flip()] `xlim`). `NULL` (default) shows the full
#'   range.
#' @param sec_y Optional column (tidy eval) holding a series to draw
#'   (or several, written `sec_y = c(a, b)`: each is drawn on the same
#'   secondary axis. `sec_type`, `sec_colour`, `sec_legend_label` and
#'   `sec_linewidth` then take one value for all series or one value per
#'   series, such as `sec_type = c("col", "line")`)
#'   against a **secondary value axis** on the right, alongside the
#'   boxes. One value per `x`. Only supported for vertical boxes with
#'   no `group` mapping, `box_style` other than `"dot"`, and
#'   `value_axis = "bottom"` -- each of those already claims the space
#'   `sec_y` needs (the right/top edge of the panel, or the colour
#'   aesthetic). With no `fill` mapping the boxes get their own legend
#'   key too (a plain square in `fill_colour`), so both series are
#'   always named in the legend.
#' @param sec_type How `sec_y` is drawn: `"line"` (default), `"point"`
#'   (markers only, no connecting line), or `"col"` (thin bars).
#' @param sec_limits Length-2 numeric vector giving the range the
#'   secondary axis spans. `NULL` (default) uses zero to the maximum of
#'   `sec_y`. `sec_y` is placed by mapping this range linearly onto
#'   the primary (p5-p95) range, so the two axes always start together.
#' @param sec_colour Colour for `sec_y`; defaults to `NULL`. Then `sec_y`
#'   counts as one more series and takes the next colour of the order in
#'   [cpb_pal()] or of the chosen `palette`, so it differs from
#'   the boxes.
#' @param sec_linewidth Line width; only used when `sec_type = "line"`.
#'   Defaults to `0.55`.
#' @param reverse_legend If `TRUE`, reverse the fill legend order via
#'   `guide_legend(reverse = TRUE)`. Defaults to `FALSE`; useful when
#'   the fill levels were reversed to control the dodge order under
#'   `coord_flip()`.
#' @param legend Legend position, forwarded to [theme_cpb()].
#' @param zeroline If `TRUE`, draw a solid black line at zero on the
#'   value axis underneath the boxes. `NULL` (default) draws it
#'   automatically when the p5-p95 data spans (or touches) zero, the
#'   house bold-axis-if-zero convention.
#' @param title,subtitle Plot title/subtitle. An explicit `subtitle` takes
#'   the left of the subtitle line, and the caption it had becomes a
#'   rotated axis title.
#' @param xlab Label for the categories, the `x` column, in every
#'   orientation. It stands by the category axis: under it at the right
#'   in a vertical chart, on the subtitle line at the left in a horizontal
#'   chart. `NULL` (default) draws none.
#' @param ylab Label for the values, `p5` to `p95`, in every orientation.
#'   It stands by the value axis. In a vertical chart that is the
#'   subtitle line, at the left. In a horizontal chart it stands under a
#'   value axis at the bottom, at the right, and on the subtitle line at
#'   the right above a value axis at the top (`value_axis = "top"` or
#'   `"both"`). `xlab` then takes the left of that line.
#' @param ... Further arguments passed to both [ggplot2::geom_errorbar()]
#'   and [ggplot2::geom_boxplot()].
#' @return A `ggplot` object.
#' @examples
#' library(ggplot2)
#' df <- data.frame(
#'   groep = c("laag inkomen", "midden inkomen", "hoog inkomen"),
#'   p5  = c(-8, -6, -4),
#'   p25 = c(-4, -3, -2),
#'   p50 = c(-2, -1, 0),
#'   p75 = c(0, 1, 2),
#'   p95 = c(3, 4, 5)
#' )
#' cpb_box(df, x = groep, p5 = p5, p25 = p25, p50 = p50, p75 = p75, p95 = p95)
#' @export
cpb_box <- function(data, x, p5, p25, p50, p75, p95,
                    mean = NULL,
                    fill = NULL,
                    fill_colour = NULL,
                    group = NULL,
                    group_gap = NULL,
                    group_cat_gap = 1.2,
                    box_style = c("ggcpb", "james", "modern", "dot", "kik"),
                    dot_labels = NULL,
                    box_labels = NULL,
                    label_accuracy = 0.1,
                    width = NULL,
                    linewidth = 0.25,
                    palette = "qualitative",
                    colour_index = NULL,
                    pct_axis = FALSE,
                    value_accuracy = NULL,
                    value_breaks = NULL,
                    value_limits = NULL,
                    value_crop = FALSE,
                    value_axis = c("bottom", "top", "both"),
                    x_lim = NULL,
                    x_lim_follow_data = TRUE,
                    x_acc = NULL,
                    orientation = c("vertical", "horizontal"),
                    sec_y = NULL,
                    sec_type = c("line", "point", "col"),
                    sec_limits = NULL,
                    sec_legend_label = NULL,
                    sec_ylab = NULL,
                    sec_colour = NULL,
                    sec_linewidth = 0.55,
                    sec_points = FALSE,
                    sec_symbol_size = 1.6,
                    sec_col_width = 0.3,
                    sec_accuracy = NULL,
                    sec_scale_auto = TRUE,
                    sec_at = NULL,
                    sec_axis_labels = NULL,
                    facet = NULL,
                    facet_ncol = NULL,
                    facet_scales = "fixed",
                    legend = getOption("ggcpb.legend", "bottom"),
                    reverse_legend = FALSE,
                    legend_ncol = NULL,
                    legend_nrow = NULL,
                    legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                    zeroline = NULL,
                    minor = FALSE,
                    ticks = NULL,
                    flush_legend = TRUE,
                    axis_text_size = 7,
                    grid_colour = "black",
                    grid_linewidth = 0.1,
                    title = NULL,
                    subtitle = NULL,
                    xlab = NULL,
                    ylab = NULL,
                    legend_title = NULL,
                    style = getOption("ggcpb.style", "dutch"),
                    ...) {
  style <- match.arg(style, c("dutch", "english"))
  # NULL is the default palette without having been chosen
  # (cpb_boxplot_extended() passes it on when it was not given)
  given <- !missing(palette) && !is.null(palette)
  if (is.null(palette)) palette <- "qualitative"
  .cpb_idx <- cpb_resolve_index(colour_index, palette, given,
                                "colour_index")
  index <- .cpb_idx$index
  # a palette of the caller's own (not the default) colours the groups
  palette_chosen <- given || !identical(.cpb_idx$palette, palette)
  palette <- .cpb_idx$palette
  orientation <- match.arg(orientation)
  box_style <- match.arg(box_style)
  if (is.null(width)) {
    width <- if (!box_style %in% c("modern", "kik")) {
      0.5
    } else if (orientation == "vertical") {
      0.25
    } else {
      0.35
    }
  }
  value_axis <- match.arg(value_axis)
  sec_type <- cpb_match_choices(sec_type, c("line", "point", "col"),
                                "sec_type")

  x <- rlang::enquo(x)
  p5  <- rlang::enquo(p5)
  p25 <- rlang::enquo(p25)
  p50 <- rlang::enquo(p50)
  p75 <- rlang::enquo(p75)
  p95 <- rlang::enquo(p95)
  mean <- rlang::enquo(mean)
  has_mean <- !rlang::quo_is_null(mean)
  fill <- rlang::enquo(fill)
  group <- rlang::enquo(group)
  facet <- rlang::enquo(facet)
  sec_y <- rlang::enquo(sec_y)
  has_fill <- !rlang::quo_is_null(fill)
  has_group <- !rlang::quo_is_null(group)
  has_sec <- !rlang::quo_is_null(sec_y)
  n_sec_series <- length(cpb_series_quos(sec_y))

  if (has_sec) {
    if (orientation == "horizontal") {
      stop("`sec_y` is only supported for vertical box charts: the ",
           "secondary axis is drawn on the right of the value axis.",
           call. = FALSE)
    }
    if (has_group) {
      stop("`sec_y` and `group` cannot be combined: the bold group ",
           "headings and the secondary axis both claim the space beside ",
           "the panel.", call. = FALSE)
    }
    if (box_style == "dot") {
      stop("`sec_y` cannot be combined with box_style = \"dot\": both ",
           "need the colour aesthetic and its one legend.", call. = FALSE)
    }
    if (value_axis != "bottom") {
      stop("`sec_y` cannot be combined with value_axis = \"", value_axis,
           "\": both ",
           "claim the right/top edge of the panel.", call. = FALSE)
    }
  }
  # the label used for the boxes' own legend key when sec_y needs one
  # added and there is no real `fill` mapping to name it after instead
  # (see the "always show a legend for both series" comment below)
  primary_lab <- rlang::as_label(p50)

  # horizontal: the first category at the top (a group layout does so itself)
  top_down <- orientation == "horizontal" && is.null(x_lim) && !has_group
  if (top_down) {
    dx <- cpb_discrete_x(data, x, style)
    data <- dx$data
    x <- dx$x
  }

  slots <- NULL
  group_gap <- cpb_box_group_gap(group_gap, orientation)
  if (has_group) {
    # a horizontal chart has a bold heading row above the categories of
    # every group, a vertical one blocks of categories with the bold group
    # name below them. All boxes share one value axis
    slots <- cpb_group_heading_positions(rlang::eval_tidy(x, data),
                                         rlang::eval_tidy(group, data),
                                         gap = group_gap,
                                         cat_gap = group_cat_gap)
    if (orientation == "vertical") {
      slots <- cpb_group_columns(slots, gap = group_gap)
    }
    data <- as.data.frame(data)
    cpb_check_box_duplicates(
      rlang::eval_tidy(x, data), rlang::eval_tidy(group, data),
      if (has_fill) rlang::eval_tidy(fill, data),
      if (!rlang::quo_is_null(facet)) rlang::eval_tidy(facet, data)
    )
    data[["cpb__x"]] <- cpb_slot_positions(slots, rlang::eval_tidy(x, data),
                                           rlang::eval_tidy(group, data))
    x <- rlang::quo(.data[["cpb__x"]])
  }

  if (has_fill && box_style != "ggcpb") {
    stop("box_style = \"", box_style, "\" draws single-colour boxes and does ",
         "not support a `fill` mapping; use box_style = \"ggcpb\" for ",
         "fill-grouped boxes.", call. = FALSE)
  }
  # the "dot" style carries a legend instead of printed values
  if (is.null(box_labels)) {
    box_labels <- box_style %in% c("james", "modern", "kik")
  }
  if (!(isTRUE(box_labels) || isFALSE(box_labels) ||
          identical(box_labels, "median"))) {
    stop("`box_labels` takes TRUE, FALSE or \"median\".", call. = FALSE)
  }
  # "median" prints the median label and leaves out the quartile labels
  median_only <- identical(box_labels, "median")
  if (median_only) box_labels <- TRUE
  if (isTRUE(box_labels) && box_style == "dot") {
    stop("box_style = \"dot\" does not print value labels; it names the ",
         "markers in a legend instead (see `dot_labels`).", call. = FALSE)
  }
  if (has_mean && box_style != "dot") {
    stop("`mean` is only drawn by box_style = \"dot\"; the box styles have ",
         "no published mean marker.", call. = FALSE)
  }

  if (is.null(zeroline)) {
    zeroline <- cpb_zeroline_auto(rlang::eval_tidy(p5, data),
                                  rlang::eval_tidy(p95, data))
  }

  if (has_fill) {
    # the x-fill interaction drives the dodge: errorbars have no fill
    # aesthetic (mapping one only warns), and on the numeric category
    # axis of the grouped layout fill alone would chain across rows
    mapping_errorbar <- ggplot2::aes(x = !!x, ymin = !!p5, ymax = !!p95,
                                     group = interaction(!!x, !!fill))
    mapping_box <- ggplot2::aes(
      x = !!x, ymin = !!p25, lower = !!p25, middle = !!p50, upper = !!p75,
      ymax = !!p75, fill = !!fill, group = interaction(!!x, !!fill)
    )
  } else if (has_sec) {
    # no real fill mapping, but a second axis means the boxes need
    # their own legend key too, not just sec_y's -- see "always show a
    # legend for both series" below
    mapping_errorbar <- ggplot2::aes(x = !!x, ymin = !!p5, ymax = !!p95,
                                     group = !!x)
    mapping_box <- ggplot2::aes(
      x = !!x, ymin = !!p25, lower = !!p25, middle = !!p50, upper = !!p75,
      ymax = !!p75, fill = primary_lab, group = !!x
    )
  } else {
    # the explicit group keeps one box per category when the category
    # axis is numeric (the grouped-slots layout)
    mapping_errorbar <- ggplot2::aes(x = !!x, ymin = !!p5, ymax = !!p95,
                                     group = !!x)
    mapping_box <- ggplot2::aes(
      x = !!x, ymin = !!p25, lower = !!p25, middle = !!p50, upper = !!p75,
      ymax = !!p75, group = !!x
    )
  }

  # horizontal dodge: the first series at the top. The group sets the order
  # of the dodge.
  if (has_fill && orientation == "horizontal") {
    by_series <- rlang::quo(interaction(!!x, cpb_rev_levels(!!fill)))
    mapping_errorbar$group <- by_series
    mapping_box$group <- by_series
  }
  # With `fill` the boxes stand next to each other, and the whiskers have to
  # move with them. The extra width leaves a gap between the boxes. A
  # position of the caller's own applies to both, through `...`.
  box_dodge <- list()
  if (has_fill && is.null(list(...)$position)) {
    box_dodge <- list(position = ggplot2::position_dodge(width = width * 1.25))
  }

  # A vector fill_colour gives every box its own colour (e.g. one
  # colour per group in the grouped layout). It is carried as a data
  # column and mapped with I(), because ggplot2 reorders rows by axis
  # position and a plain parameter vector would not travel with them.
  row_cols <- NULL
  # colour_index gives the same, by palette position: one position per
  # group (with `group`), else one per row, recycled
  if (box_style != "ggcpb" && is.null(fill_colour) && !has_fill &&
        !is.null(index)) {
    pal <- unname(cpb_cols(index, palette = palette))
    grp_val <- if (has_group) factor(rlang::eval_tidy(group, data))
    fill_colour <- if (!is.null(grp_val) && nlevels(grp_val) == length(pal)) {
      pal[as.integer(grp_val)]
    } else {
      rep_len(pal, nrow(data))
    }
  }
  # a palette without colour_index: one colour per group, from the palette
  # (a palette has its own order for fewer than four groups). The boxes
  # have no legend: the bold group names say what the colours mean.
  if (box_style != "dot" && is.null(fill_colour) && !has_fill && !has_sec &&
        is.null(index) && has_group && palette_chosen) {
    grp_val <- factor(rlang::eval_tidy(group, data))
    pal <- cpb_pal(palette)(nlevels(grp_val))
    fill_colour <- pal[as.integer(grp_val)]
  }
  # a fill mapping or a secondary axis of the ggcpb style keeps its own fill
  if (box_style != "dot" && length(fill_colour) > 1 &&
        (box_style != "ggcpb" || (!has_fill && !has_sec))) {
    data <- as.data.frame(data)
    data[["cpb__boxcol"]] <- rep_len(fill_colour, nrow(data))
    row_cols <- TRUE
  }

  p <- ggplot2::ggplot(data)

  # underneath the boxes
  if (isTRUE(zeroline)) {
    p <- p + ggplot2::geom_hline(yintercept = 0, colour = "black",
                                 linewidth = 0.25)
  }

  if (box_style == "dot") {
    # Markers only: a dashed p5-p95 connector with a light dot at each
    # end, a capped p25-p75 bar, a filled median dot and an optional
    # mean diamond. Every layer maps `colour` to a constant label so
    # the markers get named legend keys; because each layer's data
    # holds exactly one level, a key row only ever picks up the glyph
    # of the layer it belongs to.
    labs_default <- c(p5 = "5e percentiel", iqr = "25e-75e percentiel",
                      p50 = "mediaan", p95 = "95e percentiel",
                      mean = "gemiddelde")
    if (!is.null(dot_labels)) {
      if (is.null(names(dot_labels)) ||
            !all(names(dot_labels) %in% names(labs_default))) {
        stop("`dot_labels` must be a named character vector using the names ",
             paste0("\"", names(labs_default), "\"", collapse = ", "), ".",
             call. = FALSE)
      }
      labs_default[names(dot_labels)] <- dot_labels
    }
    lab <- as.list(labs_default)

    accent <- cpb_single_colour(fill_colour, 2)[[1]]
    light  <- unname(cpb_cols(1))
    meancol <- unname(cpb_cols(5))

    # legend order follows the published figure: the two tails first,
    # then the interquartile range, the median and the mean
    dot_values <- c(light, accent, accent, light, meancol)
    names(dot_values) <- c(lab$p5, lab$iqr, lab$p50, lab$p95, lab$mean)
    dot_breaks <- c(lab$p5, lab$p95, lab$iqr, lab$p50)
    if (has_mean) dot_breaks <- c(dot_breaks, lab$mean)

    p <- p +
      # the connector runs the full p5-p95 span underneath everything
      ggplot2::geom_errorbar(
        ggplot2::aes(x = !!x, ymin = !!p5, ymax = !!p95),
        width = 0, linewidth = 0.25, linetype = "dashed", colour = light
      ) +
      ggplot2::geom_point(
        ggplot2::aes(x = !!x, y = !!p5, colour = lab$p5), size = 1.1
      ) +
      ggplot2::geom_point(
        ggplot2::aes(x = !!x, y = !!p95, colour = lab$p95), size = 1.1
      ) +
      ggplot2::geom_errorbar(
        ggplot2::aes(x = !!x, ymin = !!p25, ymax = !!p75, colour = lab$iqr),
        width = width / 2, linewidth = 0.4,
        key_glyph = cpb_key_errorbar(orientation)
      ) +
      ggplot2::geom_point(
        ggplot2::aes(x = !!x, y = !!p50, colour = lab$p50), size = 1.6, ...
      )
    if (has_mean) {
      p <- p + ggplot2::geom_point(
        ggplot2::aes(x = !!x, y = !!mean, colour = lab$mean),
        shape = 23, fill = meancol, size = 1.5, stroke = 0.3
      )
    }
    p <- p + ggplot2::scale_colour_manual(
      values = dot_values, breaks = dot_breaks, name = NULL
    )
  } else if (box_style == "ggcpb") {
    # key_glyph = "rect": CPB legends show plain colour squares, not
    # miniature boxplots. Without a fill mapping the boxes are drawn in
    # one flat house-style colour (CPB primary blue by default).
    # colour = FALSE alongside fill = TRUE keeps this layer's key out
    # of sec_y's own colour guide -- a bare show.legend = TRUE draws a
    # layer's key glyph into every active guide, not just ones it maps
    # something to (see the "sec_y helpers" block near the top of this
    # file).
    box_args <- list(mapping = mapping_box, stat = "identity", width = width,
                     linewidth = linewidth, key_glyph = "rect",
                     show.legend = c(fill = TRUE, colour = FALSE), ...)
    style_fill_col <- cpb_single_colour(fill_colour, 6)
    if (!is.null(row_cols)) {
      # one colour per box, carried as a data column (see row_cols above)
      box_args$mapping <- utils::modifyList(
        mapping_box, ggplot2::aes(fill = I(.data[["cpb__boxcol"]]))
      )
    } else if (!has_fill && !has_sec) {
      # fill is a literal constant here; with has_sec it is aes-mapped
      # to primary_lab instead (set above), so a literal value here
      # would silently override that mapping
      box_args$fill <- style_fill_col
    }
    whiskers <- list(mapping = mapping_errorbar, width = width / 2,
                     linewidth = linewidth, ...)
    p <- p +
      do.call(ggplot2::geom_errorbar, c(whiskers, box_dodge)) +
      do.call(ggplot2::geom_boxplot, c(box_args, box_dodge))
  } else {
    # "james" (the legacy CPB box), "modern" (its designer
    # variant) and the pink style share one construction: a borderless filled box over
    # p25-p75, plain capless whiskers in the box colour, and a median
    # line extending slightly beyond the box. They differ in colours,
    # weights and which value labels are printed.
    sty <- switch(box_style,
      james = list(
        box_col   = cpb_single_colour(fill_colour, 6),
        whisk_lw  = 0.4,
        med_col   = "black", med_lw = 0.4, med_ext = 0.15,
        med_lab_col = "black", med_lab_face = "plain", med_lab_size = 2.2,
        q_labels  = FALSE
      ),
      modern = list(
        box_col   = cpb_single_colour(fill_colour, 5),
        whisk_lw  = 0.55,
        med_col   = unname(cpb_cols(6)), med_lw = 1.3, med_ext = 0.2,
        med_lab_col = unname(cpb_cols(6)), med_lab_face = "bold",
        med_lab_size = 2.6,
        q_labels  = TRUE, q_lab_col = "#00a5ff", q_lab_size = 2.2
      ),
      # the shape of "modern" in the pink of the house palette
      kik = list(
        box_col   = cpb_single_colour(fill_colour, 1),
        whisk_lw  = 0.55,
        med_col   = unname(cpb_cols(2)), med_lw = 1.3, med_ext = 0.2,
        med_lab_col = unname(cpb_cols(2)), med_lab_face = "bold",
        med_lab_size = 2.6,
        q_labels  = TRUE, q_lab_col = cpb_single_colour(fill_colour, 1),
        q_lab_size = 2.2
      )
    )
    if (median_only) sty$q_labels <- FALSE
    fmt <- label_number_nl(accuracy = label_accuracy, style = style)

    # plain whiskers: capless (width = 0) segments p5-p25 and p75-p95;
    # then the borderless box (colour = NA also hides the boxplot's own
    # median line, which is drawn separately so it can extend past the
    # box). With per-row colours the colour/fill ride along as I()
    # (asis) aesthetics.
    whisk_lo <- ggplot2::aes(x = !!x, ymin = !!p5, ymax = !!p25)
    whisk_hi <- ggplot2::aes(x = !!x, ymin = !!p75, ymax = !!p95)
    whisk_args <- list(width = 0, linewidth = sty$whisk_lw)
    box_args2 <- list(mapping = mapping_box, stat = "identity",
                      width = width, colour = NA, key_glyph = "rect")
    style_fill_col <- sty$box_col
    if (is.null(row_cols)) {
      whisk_args$colour <- sty$box_col
      if (!has_sec) {
        # fill is a literal constant here; with has_sec it is
        # aes-mapped to primary_lab instead (set above, in
        # mapping_box), so a literal value here would silently
        # override that mapping
        box_args2$fill <- sty$box_col
      }
    } else {
      col_aes <- ggplot2::aes(colour = I(.data[["cpb__boxcol"]]))
      whisk_lo <- utils::modifyList(whisk_lo, col_aes)
      whisk_hi <- utils::modifyList(whisk_hi, col_aes)
      box_args2$mapping <- utils::modifyList(
        mapping_box, ggplot2::aes(fill = I(.data[["cpb__boxcol"]]))
      )
    }

    p <- p +
      do.call(ggplot2::geom_errorbar,
              c(list(mapping = whisk_lo), whisk_args, list(...))) +
      do.call(ggplot2::geom_errorbar,
              c(list(mapping = whisk_hi), whisk_args, list(...))) +
      do.call(ggplot2::geom_boxplot, c(box_args2, list(...))) +
      # the median: a zero-span errorbar whose cap IS the median line,
      # slightly wider than the box
      ggplot2::geom_errorbar(ggplot2::aes(x = !!x, ymin = !!p50, ymax = !!p50),
                             width = width * (1 + 2 * sty$med_ext),
                             linewidth = sty$med_lw, colour = sty$med_col, ...)

    if (isTRUE(box_labels)) {
      # The labels are offset along the category axis: the median value
      # beyond the end of the median line, the quartile values (modern)
      # beside the box. The gap between a label and the line or the box is
      # 0.06 cm in a vertical chart and 0.04 cm in a horizontal one, where
      # the labels of two boxes stand above each other. It is the same on any
      # number of categories, so it is worked out in category units from the
      # length of the axis.
      cat_pos <- if (has_group) slots$pos else
        seq_along(unique(rlang::eval_tidy(x, data)))
      n_units <- diff(range(cat_pos)) + 1.2
      lab_gap <- cpb_cat_cm_to_units(if (orientation == "vertical") 0.06 else 0.04,
                                     n_units, orientation)
      med_end <- width * (0.5 + sty$med_ext) + lab_gap
      vertical <- orientation == "vertical"
      p <- p + ggplot2::geom_text(
        ggplot2::aes(x = !!x, y = !!p50, label = fmt(!!p50)),
        nudge_x = med_end,
        # the text starts where the offset ends: right of the line in a
        # vertical chart and above it in a horizontal one
        hjust = if (vertical) 0 else 0.5, vjust = if (vertical) 0.5 else 0,
        size = sty$med_lab_size,
        colour = sty$med_lab_col, fontface = sty$med_lab_face,
        family = cpb_font_family()
      )
      if (isTRUE(sty$q_labels)) {
        # a vertical chart has both quartile values right-aligned at one
        # distance from the box. A horizontal chart has them below the box,
        # each on its own side of its end
        q_nudge <- -(width / 2 + lab_gap)
        q_hjust <- if (vertical) c(1, 1) else c(0.8, 0.2)
        q_vjust <- if (vertical) 0.5 else 1
        p <- p +
          ggplot2::geom_text(
            ggplot2::aes(x = !!x, y = !!p25, label = fmt(!!p25)),
            nudge_x = q_nudge, hjust = q_hjust[1], vjust = q_vjust,
            size = sty$q_lab_size,
            colour = sty$q_lab_col, family = cpb_font_family()
          ) +
          ggplot2::geom_text(
            ggplot2::aes(x = !!x, y = !!p75, label = fmt(!!p75)),
            nudge_x = q_nudge, hjust = q_hjust[2], vjust = q_vjust,
            size = sty$q_lab_size,
            colour = sty$q_lab_col, family = cpb_font_family()
          )
      }
      attr(p, "cpb_box_label_room") <- cpb_box_label_room(
        med = fmt(rlang::eval_tidy(p50, data)),
        quartiles = if (isTRUE(sty$q_labels)) {
          fmt(c(rlang::eval_tidy(p25, data), rlang::eval_tidy(p75, data)))
        },
        med_pt = sty$med_lab_size * ggplot2::.pt,
        q_pt = sty$q_lab_size * ggplot2::.pt,
        med_bold = identical(sty$med_lab_face, "bold"),
        width = width, med_line = width * (0.5 + sty$med_ext),
        gap_cm = if (orientation == "vertical") 0.06 else 0.04,
        n_units = n_units,
        n_boxes = if (has_group) sum(!slots$heading) else length(cat_pos),
        orientation = orientation
      )
      if (isTRUE(sty$q_labels)) {
        # the quartile labels of one box stand next to each other along the
        # value axis. save_cpb() checks that they fit between p25 and p75.
        # In a horizontal chart the category labels take part of the width.
        # The range of the value axis is added below.
        cat_label_cm <- 0
        if (!vertical) {
          cat_labels <- if (has_group) {
            labels <- c(as.character(slots$cat), as.character(slots$grp))
            unique(labels[!is.na(labels)])
          } else {
            unique(as.character(rlang::eval_tidy(x, data)))
          }
          cat_label_cm <- cpb_text_width_cm(cat_labels,
                                            size_pt = axis_text_size)
        }
        attr(p, "cpb_box_quartile_room") <- list(
          p25 = rlang::eval_tidy(p25, data),
          p75 = rlang::eval_tidy(p75, data),
          p25_label = fmt(rlang::eval_tidy(p25, data)),
          p75_label = fmt(rlang::eval_tidy(p75, data)),
          q_pt = sty$q_lab_size * ggplot2::.pt,
          orientation = orientation,
          cat_label_cm = cat_label_cm
        )
      }
    }
  }

  # boxes do not grow from the axis (no forced zero baseline, unlike
  # cpb_col()), but both ends are still drawn flush to the p5-p95 (and
  # mean, for box_style = "dot") range
  axis_values <- c(rlang::eval_tidy(p5, data), rlang::eval_tidy(p95, data))
  if (has_mean) axis_values <- c(axis_values, rlang::eval_tidy(mean, data))
  scale_args <- cpb_value_scale(axis_values)
  value_limits_visual <- range(scale_args$breaks)

  if (has_sec) {
    # the colours the boxes themselves use, when they have no fill column
    box_colours <- if (!has_fill) {
      # the "modern" style also draws its median in blue
      if (box_style == "kik") {
        c(cpb_single_colour(fill_colour, 1), unname(cpb_cols(2)))
      } else if (box_style == "modern") {
        c(cpb_single_colour(fill_colour, 5), unname(cpb_cols(6)))
      } else {
        cpb_single_colour(fill_colour, 6)
      }
    }
    sec_colour <- cpb_sec_colour(
      sec_colour, palette, index = index,
      n_primary = if (has_fill) {
        cpb_n_series(rlang::eval_tidy(fill, data))
      } else {
        1
      },
      used = box_colours, n_sec = n_sec_series
    )
    sec <- cpb_add_sec_y(p, scale_args)
    p <- sec$p
    scale_args <- sec$scale_args
    value_limits_visual <- range(c(value_limits_visual, scale_args$breaks))
  }
  if (!is.null(attr(p, "cpb_box_quartile_room"))) {
    attr(p, "cpb_box_quartile_room")$value_range <- value_limits_visual
  }

  p <- cpb_apply_coord(
    p, orientation, x_lim, value_limits_visual,
    x, data, x_lim_follow_data, has_group,
    skip_x_flush = isTRUE(box_labels) && !has_group, scale_args = scale_args,
    x_acc = x_acc
  )

  # value_axis = "top" draws the value scale at the top of the panel
  # (the koopkracht-figure convention). The value is the y aesthetic;
  # under coord_flip() its "right" position renders along the top edge.
  if (value_axis == "top") scale_args$position <- "right"
  # both: the scale at the bottom with a copy of it at the top
  if (value_axis == "both") scale_args$sec.axis <- ggplot2::dup_axis(name = NULL)
  if (length(scale_args)) {
    p <- p + do.call(ggplot2::scale_y_continuous, scale_args)
  }
  p <- cpb_add_sec_ylab(p, has_sec, sec_ylab)

  if (isTRUE(box_labels) && !has_group) {
    # the value labels are nudged along the category axis past their
    # own box's slot (the median label above it, the modern quartile
    # labels below) -- close enough to the first/last category that
    # the ggplot2 discrete default (add = 0.6) can crop them. 0.9
    # matches the margin the grouped layout already uses below for
    # its own heading rows.
    p <- p + ggplot2::scale_x_discrete(
      labels = cpb_label_wrap(),
      expand = ggplot2::expansion(add = 0.9)
    )
  }

  if (has_group) {
    # only the plain category rows are axis breaks, so the house
    # category ticks land on them (and not on the bold group-heading
    # rows). The heading names are drawn separately as bold text.
    cat_rows <- slots[!slots$heading, , drop = FALSE]
    head_rows <- slots[slots$heading, , drop = FALSE]
    if (orientation == "horizontal") {
      heading_overhang_cm <- cpb_heading_overhang_cm(cat_rows$label,
                                                     head_rows$label,
                                                     axis_text_size)
    }
    # a group of one category that is named after it stands on its heading
    # row. That row has a box, so it is a break too, with its bold name as
    # the only label
    box_rows <- slots[!is.na(slots$cat), , drop = FALSE]
    box_labels_axis <- ifelse(box_rows$heading, "", box_rows$label)
    p <- p + ggplot2::scale_x_continuous(
      breaks = box_rows$pos,
      labels = cpb_label_wrap()(box_labels_axis),
      # keep the heading-only rows inside the panel range
      limits = range(slots$pos) + c(-0.9, 0.9),
      expand = ggplot2::expansion(add = 0)
    )
    # the bold headings are drawn as text on the axis side (no tick),
    # right-aligned like the category labels, at the value-axis minimum
    # (the left edge after coord_flip). A vertical chart has the bold
    # group names below the category labels, as cpb_col() has them.
    if (orientation == "horizontal" && nrow(head_rows)) {
      p <- p + cpb_group_headings_h(head_rows$pos, head_rows$label,
                                    axis_text_size)
    } else if (orientation == "vertical") {
      group_labels_cm <- cpb_group_labels_bottom_cm(cat_rows$label,
                                                    axis_text_size)
      p <- p + cpb_group_labels(cpb_group_column_centres(cat_rows),
                                cat_rows$label, axis_text_size)
    }
  }

  if (has_fill) {
    p <- p + cpb_discrete_scale(
      "fill", index, palette,
      labels = cpb_linkeras_labels(has_sec, style = style),
      n_extra = n_sec_series
    )
    p <- cpb_add_legend_guide(p, "fill", reverse_legend, legend_ncol,
                              legend_nrow)
  } else if (has_sec) {
    # no real fill mapping, so the boxes' own legend key (added above,
    # via mapping_box's fill = primary_lab) needs a matching one-colour
    # scale -- the same "always show a legend for both series" trick
    # cpb_col() uses
    p <- p + ggplot2::scale_fill_manual(
      values = stats::setNames(style_fill_col, primary_lab), name = NULL,
      labels = cpb_linkeras_labels(TRUE, style = style)
    )
    p <- cpb_add_legend_guide(p, "fill", reverse_legend, legend_ncol,
                              legend_nrow)
  }

  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)

  # ylab stands by the value axis, xlab by the category axis (see
  # cpb_axis_labs())
  labs <- cpb_axis_labs(
    title, subtitle, xlab, ylab, orientation, value_axis = value_axis,
    force = has_sec && !is.null(sec_ylab)
  )
  # the bold group names take the line of the axis title, as in cpb_col()
  if (has_group && orientation == "vertical") labs$x <- " "

  p <- p +
    ggplot2::labs(
      title = title, subtitle = labs$subtitle, x = labs$x, y = labs$y,
      fill = legend_title
    ) +
    cpb_wrapper_theme()
  p <- cpb_wrapper_layout(p)

  if (top_down) p <- cpb_top_down(p)
  p <- cpb_add_sec_guides(p, has_sec, reverse_legend, legend_ncol, legend_nrow)
  cpb_add_top_captions(p, labs)
}

# scatter ----

#' A CPB-styled scatter plot
#'
#' Thin wrapper around [ggplot2::geom_point()] with CPB theming and
#' colour scale applied. Returns a real ggplot object that can be
#' extended further with `+`.
#'
#' @param data A data.frame or data.table with one row per point.
#' @inheritParams cpb_col
#' @inheritParams cpb_line
#' @param colour Optional column mapped to the colour aesthetic (tidy
#'   eval). A numeric column gets the continuous CPB gradient
#'   ([scale_colour_cpb_c()]); a discrete column gets the discrete CPB
#'   palette. If omitted, points are drawn in `symbol_colour`.
#' @param symbol_colour Constant point colour used when no `colour`
#'   column is mapped. Defaults to `NULL`, which resolves to the CPB
#'   primary blue (`cpb_cols(6)`, `"#005faf"`).
#' @param symbol_size Symbol size; defaults to `0.8`.
#' @param palette CPB palette used for a *discrete* `colour` column;
#'   one of `"qualitative"` (default), `"sequential"`
#'   (pink ramp), `\"blues\"` (blue ramp) or `\"extended\"`
#'   (20 categorical colours) or `"kansrijk"`
#'   (8 colours).
#' @param x_lim Optional length-2 vector zooming the `x` axis to a
#'   range, without dropping data. Also recomputes the flush breaks
#'   for that window, rather than the full data's (which would mostly
#'   fall outside it). `NULL` (default) shows the full range.
#' @param x_lim_follow_data If `TRUE`, flush the `x` axis exactly to the
#'   data's own range instead of round values. Both ends are still
#'   labelled. Defaults to `FALSE`. Ignored when `x_lim` is set.
#' @param x_labels Labels at the `x` ticks: a labelling function such as
#'   [label_euro_nl()], or a character vector. `NULL` (default) uses
#'   [label_number_nl()]. Use this instead of adding your own
#'   `scale_x_continuous()`, which replaces the ticks and with them the
#'   labelled ends of the axis.
#' @param forecast_from Optional x value where the forecast window
#'   starts; overlaid and labelled as in [cpb_line()].
#' @param reverse_legend If `TRUE`, reverse the colour legend order
#'   via `guide_legend(reverse = TRUE)` (discrete `colour` only).
#'   Defaults to `FALSE`.
#' @param legend Legend position, forwarded to [theme_cpb()].
#' @param zeroline If `TRUE`, draw a solid black line at zero on the
#'   value axis underneath the points. `NULL` (default) draws it
#'   automatically when the `y` data spans (or touches) zero.
#' @param title,subtitle Plot title/subtitle.
#' @param xlab Axis title override. Defaults to `NULL`, matching CPB
#'   house style.
#' @param ylab Label for the value (y) axis. Following CPB house style
#'   it is rendered as the plot *subtitle* -- a left-aligned italic
#'   caption above the panel -- unless an explicit `subtitle` is also
#'   given, in which case it falls back to a rotated y-axis title.
#' @param ... Further arguments passed to [ggplot2::geom_point()].
#' @return A `ggplot` object.
#' @examples
#' library(ggplot2)
#' df <- data.frame(inkomen = rlnorm(100, log(2500), 0.3))
#' df$energie <- 100 + 0.03 * df$inkomen + rnorm(100, 0, 30)
#' cpb_scatter(df, x = inkomen, y = energie,
#'   title = "Energierekening naar inkomen",
#'   ylab  = "energierekening (euro per maand)",
#'   xlab  = "besteedbaar inkomen (euro per maand)")
#' @export
cpb_scatter <- function(data, x, y, colour = NULL,
                        symbol_colour = NULL,
                        symbol_size = 0.8,
                        palette = "qualitative",
                        colour_index = NULL,
                        pct_axis = FALSE,
                        value_accuracy = NULL,
                        value_breaks = NULL,
                        value_limits = NULL,
                        value_crop = FALSE,
                        x_lim = NULL,
                        x_lim_follow_data = FALSE,
                        x_labels = NULL,
                        forecast_from = NULL,
                        forecast_label = "raming",
                        reverse_legend = FALSE,
                        legend_ncol = NULL,
                        legend_nrow = NULL,
                        legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                        facet = NULL,
                        facet_ncol = NULL,
                        facet_scales = "fixed",
                        legend = getOption("ggcpb.legend", "bottom"),
                        zeroline = NULL,
                        minor = FALSE,
                        ticks = TRUE,
                        flush_legend = TRUE,
                        axis_text_size = 7,
                        grid_colour = "black",
                        grid_linewidth = 0.1,
                        title = NULL,
                        subtitle = NULL,
                        xlab = NULL,
                        ylab = NULL,
                        legend_title = NULL,
                        style = getOption("ggcpb.style", "dutch"),
                        ...) {
  style <- match.arg(style, c("dutch", "english"))
  .cpb_idx <- cpb_resolve_index(colour_index, palette, !missing(palette),
                                "colour_index")
  index <- .cpb_idx$index
  palette <- .cpb_idx$palette
  x <- rlang::enquo(x)
  y <- rlang::enquo(y)
  colour <- rlang::enquo(colour)
  facet <- rlang::enquo(facet)
  has_colour <- !rlang::quo_is_null(colour)

  scale_args <- cpb_value_scale(rlang::eval_tidy(y, data))

  if (is.null(zeroline)) {
    yvals <- rlang::eval_tidy(y, data)
    zeroline <- cpb_zeroline_auto(yvals, yvals)
  }

  if (has_colour) {
    mapping <- ggplot2::aes(x = !!x, y = !!y, colour = !!colour)
  } else {
    mapping <- ggplot2::aes(x = !!x, y = !!y)
  }

  p <- ggplot2::ggplot(data, mapping)

  # underneath the points: first the forecast window, then the zero line
  p <- p + cpb_forecast_rect(forecast_from, rlang::eval_tidy(x, data))
  if (isTRUE(zeroline)) {
    p <- p + ggplot2::geom_hline(yintercept = 0, colour = "black",
                                 linewidth = 0.25)
  }

  p <- p + if (has_colour) {
    ggplot2::geom_point(size = symbol_size, show.legend = TRUE, ...)
  } else {
    single_colour <- cpb_single_colour(symbol_colour, 6)
    ggplot2::geom_point(size = symbol_size, colour = single_colour, ...)
  }

  # the label sits on top of everything
  p <- p + cpb_forecast_label(forecast_from, rlang::eval_tidy(x, data),
                              forecast_label, style = style)

  # a numeric colour column gets the continuous gradient, anything
  # else the discrete palette
  if (has_colour) {
    colvals <- rlang::eval_tidy(colour, data)
    p <- p + if (is.numeric(colvals)) {
      cpb_numeric_legend_scale(colvals, style)
    } else {
      cpb_discrete_scale("colour", index, palette)
    }
    p <- cpb_add_legend_guide(p, "colour", reverse_legend, legend_ncol,
                              legend_nrow)
  }

  # both axes are drawn flush at both ends (the value axis as in the
  # other wrappers, via cpb_value_scale()). Kept coord-based, not scale
  # limits/expand: a caller's own scale_x_continuous() replaces the
  # ticks but the flush survives. Both axes are continuous here, so a
  # blanket coord expand = FALSE has no discrete-axis clipping risk.
  x_data_range <- range(rlang::eval_tidy(x, data), na.rm = TRUE)
  xvals <- rlang::eval_tidy(x, data)
  if (!is.null(x_lim)) {
    # a manual zoom: both ends of x_lim labelled, equal steps between
    tk <- cpb_x_ticks(xvals, x_lim[1], x_lim[2], edge = TRUE)
    x_breaks <- tk$breaks
    flush_xlim <- x_lim
  } else if (isTRUE(x_lim_follow_data)) {
    # no rounding: flush to the data, both ends labelled
    tk <- cpb_x_ticks(xvals, x_data_range[1], x_data_range[2], edge = TRUE)
    x_breaks <- tk$breaks
    flush_xlim <- c(tk$lo, tk$hi)
  } else {
    x_breaks <- pretty(x_data_range)
    flush_xlim <- range(x_breaks)
  }
  # always off unless the caller explicitly zoomed with x_lim -- a
  # point can legitimately land exactly on either flush boundary, and
  # clip = "on" would cut half its symbol off there; an explicit
  # x_lim is a deliberate visual crop instead, so that one case keeps
  # clipping
  p <- p + ggplot2::coord_cartesian(
    xlim = flush_xlim, ylim = range(scale_args$limits),
    expand = FALSE, clip = cpb_clip(x_lim, scale_args)
  )
  x_scale_args <- list(
    labels = if (is.null(x_labels)) label_number_nl(style = style) else x_labels
  )
  if (!is.null(x_breaks)) x_scale_args$breaks <- x_breaks
  p <- p + do.call(ggplot2::scale_x_continuous, x_scale_args) +
    ggplot2::scale_y_continuous(breaks = scale_args$breaks,
                                labels = scale_args$labels)

  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)

  # ylab goes on the subtitle line (see cpb_axis_labs())
  labs <- cpb_axis_labs(title, subtitle, xlab, ylab)

  cpb_wrapper_layout(p +
    ggplot2::labs(
      title = title, subtitle = labs$subtitle, x = labs$x, y = labs$y,
      colour = legend_title
    ) +
    cpb_wrapper_theme())
}

# histogram ----

# ggplot2 4.0 changed where the default `bins`-based histogram starts:
# 3.5 anchors the bin edges at width / 2, 4.x at min(x) - width / 2,
# so the same data gave different bars depending on the installed
# version. Spell out the 4.x binwidth and boundary here so both
# versions draw identical bins. Left to ggplot2 whenever the caller
# already pins the bins (binwidth, center, boundary, breaks) or a free
# x facet scale gives every panel its own range.
cpb_hist_bin_args <- function(xvals, binwidth, bins, dots, facet_scales) {
  keep <- list(binwidth = binwidth, bins = bins, boundary = NULL)
  if (!is.null(binwidth) ||
        any(c("center", "boundary", "breaks") %in% names(dots)) ||
        facet_scales %in% c("free", "free_x") || !is.numeric(xvals)) {
    return(keep)
  }
  x_range <- range(xvals[is.finite(xvals)])
  if (is.null(bins)) bins <- 30
  if (length(x_range) != 2 || !all(is.finite(x_range)) ||
        diff(x_range) == 0 || bins <= 1) {
    return(keep)
  }
  width <- diff(x_range) / (bins - 1)
  boundary <- x_range[1] - width / 2
  if (any(x_range %% width == boundary %% width)) width <- diff(x_range) / bins
  list(binwidth = width, bins = NULL, boundary = boundary)
}

#' A CPB-styled histogram
#'
#' Thin wrapper around [ggplot2::geom_histogram()] with CPB theming
#' applied: house-blue bars with white outlines, a black zero line and
#' a histogram axis that starts on the axis line. Returns a real ggplot
#' object that can be extended further with `+`.
#'
#' @param data A data.frame or data.table with one row per observation.
#' @param x Column with the observations to bin (tidy eval).
#' @param fill Optional column mapped to the fill aesthetic (tidy
#'   eval) for grouped histograms; if omitted, bars are drawn in
#'   `fill_colour`.
#' @param fill_colour Constant bar fill used when no `fill` column is
#'   mapped. Defaults to `NULL`, which resolves to the CPB primary
#'   blue (`cpb_cols(6)`, `"#005faf"`).
#' @param binwidth,bins Passed to [ggplot2::geom_histogram()]; set one
#'   of them (ggplot2 defaults to `bins = 30` with a warning
#'   otherwise).
#' @param outline Bar outline colour. `NULL` (default) is white, the house
#'   look for histograms.
#' @param position Position adjustment for grouped histograms;
#'   defaults to `"stack"`.
#' @inheritParams cpb_col
#' @param x_lim Optional length-2 vector zooming the `x` axis to a
#'   range, without dropping data. Bins are computed from the full
#'   data first, so this only ever changes what is visible, never the
#'   binning itself. `NULL` (default) shows the full range.
#' @param x_lim_follow_data If `TRUE`, the `x` axis ends exactly at the
#'   outer bin edges instead of on round values. Both ends are still
#'   labelled. Defaults to `FALSE`. Ignored when `x_lim` is set.
#' @param reverse_legend If `TRUE`, reverse the fill legend
#'   order via `guide_legend(reverse = TRUE)`. Defaults to `FALSE`.
#' @param legend Legend position, forwarded to [theme_cpb()].
#' @param zeroline If `TRUE` (default), draw a solid black line at
#'   zero on the count axis on top of the bars.
#' @param title,subtitle Plot title/subtitle.
#' @param xlab Axis title override. Defaults to `NULL`, matching CPB
#'   house style.
#' @param ylab Label for the histogram (y) axis, rendered as the plot
#'   *subtitle* (e.g. `"aantal"`) unless an explicit `subtitle` is
#'   also given.
#' @param ... Further arguments passed to [ggplot2::geom_histogram()].
#' @return A `ggplot` object.
#' @examples
#' library(ggplot2)
#' df <- data.frame(duur = rgamma(1000, 8, 0.6))
#' cpb_hist(df, x = duur, binwidth = 2,
#'   title = "Verdeling van de duur",
#'   ylab  = "aantal",
#'   xlab  = "duur (maanden)")
#' @export
cpb_hist <- function(data, x, fill = NULL,
                     fill_colour = NULL,
                     binwidth = NULL,
                     bins = NULL,
                     outline = NULL,
                     position = "stack",
                     palette = "qualitative",
                     colour_index = NULL,
                     value_accuracy = NULL,
                     value_breaks = NULL,
                     value_limits = NULL,
                     value_crop = FALSE,
                     x_lim = NULL,
                     x_lim_follow_data = FALSE,
                     reverse_legend = FALSE,
                     legend_ncol = NULL,
                     legend_nrow = NULL,
                     legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                     facet = NULL,
                     facet_ncol = NULL,
                     facet_scales = "fixed",
                     legend = getOption("ggcpb.legend", "bottom"),
                     zeroline = TRUE,
                     minor = FALSE,
                     ticks = TRUE,
                     flush_legend = TRUE,
                     axis_text_size = 7,
                     grid_colour = "black",
                     grid_linewidth = 0.1,
                     title = NULL,
                     subtitle = NULL,
                     xlab = NULL,
                     ylab = NULL,
                     legend_title = NULL,
                     style = getOption("ggcpb.style", "dutch"),
                     ...) {
  style <- match.arg(style, c("dutch", "english"))
  if (is.null(outline)) outline <- cpb_white
  .cpb_idx <- cpb_resolve_index(colour_index, palette, !missing(palette),
                                "colour_index")
  index <- .cpb_idx$index
  palette <- .cpb_idx$palette
  x <- rlang::enquo(x)
  fill <- rlang::enquo(fill)
  facet <- rlang::enquo(facet)
  has_fill <- !rlang::quo_is_null(fill)

  if (has_fill) {
    mapping <- ggplot2::aes(x = !!x, fill = !!fill)
  } else {
    mapping <- ggplot2::aes(x = !!x)
  }

  p <- ggplot2::ggplot(data, mapping)

  bin_args <- cpb_hist_bin_args(rlang::eval_tidy(x, data), binwidth, bins,
                                list(...), facet_scales)
  binwidth <- bin_args$binwidth
  bins <- bin_args$bins

  # a stack starts with the first series, at the bottom
  if (identical(position, "stack")) {
    position <- ggplot2::position_stack(reverse = TRUE)
  } else if (identical(position, "fill")) {
    position <- ggplot2::position_fill(reverse = TRUE)
  }

  p <- p + if (has_fill) {
    ggplot2::geom_histogram(binwidth = binwidth, bins = bins,
                            position = position,
                            boundary = bin_args$boundary,
                            colour = outline, linewidth = 0.2,
                            show.legend = TRUE, ...)
  } else {
    single_fill <- cpb_single_colour(fill_colour, 6)
    ggplot2::geom_histogram(binwidth = binwidth, bins = bins,
                            position = position,
                            boundary = bin_args$boundary,
                            colour = outline, linewidth = 0.2,
                            fill = single_fill, ...)
  }

  # the bars as drawn, read before the zero line becomes the last layer
  drawn <- cpb_drawn_layer(p, facet, facet_ncol, facet_scales)
  free_x <- facet_scales %in% c("free", "free_x")
  free_y <- facet_scales %in% c("free", "free_y")

  # counts are anchored at zero: black zero line on top of the bars and
  # a count axis flush with the axis line
  if (isTRUE(zeroline)) {
    p <- p + ggplot2::geom_hline(yintercept = 0, colour = "black",
                                 linewidth = 0.25)
  }
  # flush on a labelled round value, as the other charts; free y facets
  # each get their own
  p <- p + if (free_y && is.null(value_breaks) && is.null(value_limits)) {
    ggplot2::scale_y_continuous(
      limits = function(l) range(pretty(c(0, l))),
      breaks = function(l) pretty(l),
      expand = ggplot2::expansion(mult = 0),
      labels = label_number_nl(accuracy = value_accuracy, style = style)
    )
  } else {
    do.call(ggplot2::scale_y_continuous, cpb_flush_scale_args(
      c(drawn$ymin, drawn$ymax, 0), value_accuracy = value_accuracy,
      value_breaks = value_breaks, value_limits = value_limits,
      value_crop = value_crop, style = style
    ))
  }
  # a later coord_cartesian() replaces this one, so both carry the window
  crop_ylim <- if (isTRUE(value_crop)) range(value_limits)
  crop_clip <- if (isTRUE(value_crop)) "on" else "off"

  # bins are computed from the full data before any x zoom applies, so
  # x_lim only ever changes what is visible, never the binning itself
  xvals <- rlang::eval_tidy(x, data)
  if (!is.numeric(xvals)) {
    p <- if (!is.null(x_lim)) {
      p + ggplot2::coord_cartesian(xlim = x_lim, ylim = crop_ylim,
                                   clip = crop_clip)
    } else {
      cpb_x_scale(p, x, data, flush = isTRUE(x_lim_follow_data))
    }
  } else {
    # the axis runs over x_lim, the outer bin edges, or round values
    # around them; both ends are labelled
    bin_range <- range(drawn$xmin, drawn$xmax, na.rm = TRUE)
    if (!is.null(x_lim)) {
      tk <- cpb_axis_ticks(x_lim[1], x_lim[2], whole = FALSE, edge = TRUE)
      x_range <- x_lim
      x_breaks <- tk$breaks
    } else if (isTRUE(x_lim_follow_data)) {
      tk <- cpb_axis_ticks(bin_range[1], bin_range[2], whole = FALSE,
                           edge = TRUE)
      x_range <- c(tk$lo, tk$hi)
      x_breaks <- tk$breaks
    } else {
      x_breaks <- pretty(bin_range)
      x_range <- range(x_breaks)
    }
    p <- p + ggplot2::scale_x_continuous(breaks = x_breaks)
    if (!free_x) {
      p <- p + ggplot2::coord_cartesian(
        xlim = x_range, ylim = crop_ylim, expand = FALSE, clip = crop_clip
      )
    }
  }

  if (has_fill) {
    p <- p + cpb_discrete_scale("fill", index, palette)
    p <- cpb_add_legend_guide(p, "fill", reverse_legend, legend_ncol,
                              legend_nrow)
  }

  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)

  # ylab goes on the subtitle line (see cpb_axis_labs())
  labs <- cpb_axis_labs(title, subtitle, xlab, ylab)

  cpb_wrapper_layout(p +
    ggplot2::labs(
      title = title, subtitle = labs$subtitle, x = labs$x, y = labs$y,
      fill = legend_title
    ) +
    cpb_wrapper_theme())
}

# dot-and-interval ----

#' A CPB-styled dot-and-interval chart
#'
#' The coefficient-plot form used for regression output in CPB
#' publications: one point estimate per row with a horizontal interval
#' through it, a black reference line at zero, and (optionally) the
#' rows collected under bold group headings. Both layers use
#' `stat = "identity"` -- pass precomputed estimates and interval
#' bounds rather than raw observations.
#'
#' Unlike [cpb_scatter()], which draws a cloud of observations on two
#' continuous axes, this wrapper puts a categorical axis against a
#' single value axis, and is horizontal by default: the estimate rows
#' read top to bottom.
#'
#' @param data A data.frame or data.table with one row per estimate.
#' @param x Column mapped to the category axis (tidy eval), i.e. the
#'   term each estimate belongs to.
#' @param y Column holding the point estimate (tidy eval).
#' @param lower,upper Columns holding the lower and upper bounds of the
#'   interval around each estimate (tidy eval). Both are required: an
#'   estimate without its uncertainty is a job for [cpb_col()].
#' @param colour Optional column mapped to the colour aesthetic (tidy
#'   eval), e.g. to distinguish two model specifications. If omitted,
#'   everything is drawn in `symbol_colour`.
#' @param symbol_colour Constant colour used when no `colour` column is
#'   mapped. Defaults to `NULL`, which resolves to the CPB primary blue
#'   (`cpb_cols(6)`, `"#005faf"`).
#' @param group Optional column (tidy eval) assigning each `x` category
#'   to a group; every group gets its name as a bold heading row above
#'   its categories, exactly as in [cpb_box()]. With
#'   `orientation = "vertical"` the categories stand in blocks with the bold
#'   group name below them, as in [cpb_col()]. The same category may
#'   stand in several groups, but only once per group (and colour).
#' @param group_gap Extra gap between group blocks, in category widths.
#'   `NULL` (default) is `0.3` with `orientation = "horizontal"` and `0.8`
#'   with `"vertical"`, as in [cpb_col()]. A number applies in both.
#' @param group_cat_gap Distance in rows between the categories inside a
#'   group of a horizontal chart, defaults to `1.2`. The first category
#'   stands `0.6` rows below its bold group name. In a vertical chart the
#'   categories stand one apart.
#' @param symbol_size Symbol size; defaults to `1.4`.
#' @param linewidth Interval line width; defaults to `0.4`.
#' @param cap_width Width of the interval end caps, in category widths;
#'   defaults to `0.25`. Use `0` for plain capless intervals.
#' @param orientation `"horizontal"` (default, the published form,
#'   adding [ggplot2::coord_flip()]) or `"vertical"`.
#' @param sec_y Optional column (tidy eval) holding a series to draw
#'   (or several, written `sec_y = c(a, b)`: each is drawn on the same
#'   secondary axis. `sec_type`, `sec_colour`, `sec_legend_label` and
#'   `sec_linewidth` then take one value for all series or one value per
#'   series, such as `sec_type = c("col", "line")`)
#'   against a **secondary value axis** on the right, alongside the
#'   points. One value per `x`. Requires `orientation = "vertical"`
#'   (the secondary axis is drawn on the right of the value axis), no
#'   `group` mapping (the bold group headings claim the same space),
#'   and `colour` to be unset (both need the colour aesthetic and its
#'   one legend); the primary points stay plain and unlabelled in
#'   `symbol_colour`, and only `sec_y` gets a legend key.
#' @param sec_type How `sec_y` is drawn: `"line"` (default), `"point"`
#'   (markers only, no connecting line), or `"col"` (thin bars).
#' @param sec_limits Length-2 numeric vector giving the range the
#'   secondary axis spans. `NULL` (default) uses zero to the maximum of
#'   `sec_y`. `sec_y` is placed by mapping this range linearly onto
#'   the primary (lower-upper) range, so the two axes always start
#'   together.
#' @inheritParams cpb_col
#' @inheritParams cpb_line
#' @param sec_colour Colour for `sec_y`; defaults to `NULL`. Then `sec_y`
#'   counts as one more series and takes the next colour of the order in
#'   [cpb_pal()], so it differs from the points.
#' @param sec_linewidth Line width; only used when `sec_type = "line"`.
#'   Defaults to `0.55`.
#' @param sec_symbol_size Symbol size; only used when `sec_type = "point"`
#'   (the main marker) or `sec_type = "line"` with `sec_points = TRUE`
#'   (a smaller marker decorating the line, at 0.7x this). Defaults to
#'   `symbol_size`, matching the primary points.
#' @param sec_col_width Column width; only used when `sec_type = "col"`,
#'   drawn narrow enough not to visually compete with the point/interval
#'   marks. Defaults to `0.3`.
#' @param palette CPB palette to use for `colour`; one of
#'   `"qualitative"` (default), `"sequential"`
#'   (pink ramp), `\"blues\"` (blue ramp) or `\"extended\"`
#'   (20 categorical colours) or `"kansrijk"`
#'   (8 colours).
#' @param x_lim Optional length-2 vector zooming the category (`x`)
#'   axis to a range, without dropping data -- applied as a
#'   coordinate-system zoom ([ggplot2::coord_cartesian()] /
#'   [ggplot2::coord_flip()] `xlim`). `NULL` (default) shows the full
#'   range.
#' @param zeroline Draw a solid black reference
#'   line at zero on the value axis -- the line the intervals are read
#'   against. `NULL` (default) draws it only when zero is on the axis.
#'   `TRUE` or `FALSE` turns it on or off.
#' @param reverse_legend If `TRUE`, reverse the colour legend order.
#'   Defaults to `FALSE`.
#' @param facet Optional column (tidy eval) to facet by.
#' @param facet_scales Whether facet axis ranges are shared; passed to
#'   [ggplot2::facet_wrap()].
#' @param legend Legend position, forwarded to [theme_cpb()].
#' @param minor,ticks,flush_legend,axis_text_size,grid_colour,grid_linewidth
#'   Passed through to [theme_cpb()].
#' @param title,subtitle Plot title/subtitle.
#' @param xlab Label for the categories, the `x` column. In the default
#'   horizontal chart it stands on the subtitle line at the left. Following
#'   CPB house style it is normally left `NULL`.
#' @param ylab Label for the values, the `y` column. In the default
#'   horizontal chart it stands under the value axis, at the right.
#' @param ... Further arguments passed to [ggplot2::geom_point()].
#' @return A `ggplot` object.
#' @examples
#' df <- data.frame(
#'   term  = c("Vertrouwen in de politiek", "Succes door hard werken",
#'             "Heeft kinderen", "Vermogenskwintiel"),
#'   coef  = c(2.9, -2.0, -1.4, -2.5),
#'   lo    = c(1.9, -3.0, -3.3, -3.2),
#'   hi    = c(3.9, -1.1, 0.6, -1.8)
#' )
#' cpb_dot(df, x = term, y = coef, lower = lo, upper = hi,
#'         ylab = "%-punt verandering")
#' @export
cpb_dot <- function(data, x, y, lower, upper,
                    colour = NULL,
                    symbol_colour = NULL,
                    group = NULL,
                    group_gap = NULL,
                    group_cat_gap = 1.2,
                    symbol_size = 1.4,
                    linewidth = 0.4,
                    cap_width = 0.25,
                    orientation = c("horizontal", "vertical"),
                    sec_y = NULL,
                    sec_type = c("line", "point", "col"),
                    sec_limits = NULL,
                    sec_legend_label = NULL,
                    sec_ylab = NULL,
                    sec_colour = NULL,
                    sec_linewidth = 0.55,
                    sec_points = FALSE,
                    sec_symbol_size = symbol_size,
                    sec_col_width = 0.3,
                    sec_accuracy = NULL,
                    sec_scale_auto = TRUE,
                    sec_at = NULL,
                    sec_axis_labels = NULL,
                    palette = "qualitative",
                    colour_index = NULL,
                    pct_axis = FALSE,
                    value_accuracy = NULL,
                    value_breaks = NULL,
                    value_limits = NULL,
                    value_crop = FALSE,
                    x_lim = NULL,
                    x_lim_follow_data = TRUE,
                    x_acc = NULL,
                    zeroline = NULL,
                    reverse_legend = FALSE,
                    legend_ncol = NULL,
                    legend_nrow = NULL,
                    legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                    facet = NULL,
                    facet_ncol = NULL,
                    facet_scales = "fixed",
                    legend = getOption("ggcpb.legend", "bottom"),
                    minor = FALSE,
                    ticks = NULL,
                    flush_legend = TRUE,
                    axis_text_size = 7,
                    grid_colour = "black",
                    grid_linewidth = 0.1,
                    title = NULL,
                    subtitle = NULL,
                    xlab = NULL,
                    ylab = NULL,
                    legend_title = NULL,
                    style = getOption("ggcpb.style", "dutch"),
                    ...) {
  style <- match.arg(style, c("dutch", "english"))
  .cpb_idx <- cpb_resolve_index(colour_index, palette, !missing(palette),
                                "colour_index")
  index <- .cpb_idx$index
  palette <- .cpb_idx$palette
  orientation <- match.arg(orientation)
  sec_type <- cpb_match_choices(sec_type, c("line", "point", "col"),
                                "sec_type")

  x <- rlang::enquo(x)
  y <- rlang::enquo(y)
  lower <- rlang::enquo(lower)
  upper <- rlang::enquo(upper)
  colour <- rlang::enquo(colour)
  group <- rlang::enquo(group)
  facet <- rlang::enquo(facet)
  sec_y <- rlang::enquo(sec_y)
  has_colour <- !rlang::quo_is_null(colour)
  has_group <- !rlang::quo_is_null(group)
  has_sec <- !rlang::quo_is_null(sec_y)
  n_sec_series <- length(cpb_series_quos(sec_y))

  if (has_sec) {
    if (orientation == "horizontal") {
      stop("`sec_y` is only supported for vertical dot charts (the ",
           "secondary axis is drawn on the right of the value axis); ",
           "pass orientation = \"vertical\".", call. = FALSE)
    }
    if (has_colour) {
      stop("`sec_y` cannot be combined with `colour`: both need the ",
           "colour aesthetic and its one legend, so `sec_y` is only ",
           "supported for otherwise unmapped points.", call. = FALSE)
    }
    if (has_group) {
      stop("`sec_y` and `group` cannot be combined: the bold group ",
           "headings and the secondary axis both claim the space beside ",
           "the panel.", call. = FALSE)
    }
  }

  single_colour <- cpb_single_colour(symbol_colour, 6)
  primary_lab <- if (is.null(ylab)) rlang::as_label(y) else ylab

  # horizontal: the first category at the top (a group layout does so itself)
  top_down <- orientation == "horizontal" && is.null(x_lim) && !has_group
  if (top_down) {
    dx <- cpb_discrete_x(data, x, style)
    data <- dx$data
    x <- dx$x
  }

  slots <- NULL
  group_gap <- cpb_box_group_gap(group_gap, orientation)
  if (has_group) {
    # same two-level category axis as cpb_box(): bold heading rows above
    # the categories of a horizontal chart, blocks with the bold group name
    # below them in a vertical one, one shared value axis
    slots <- cpb_group_heading_positions(rlang::eval_tidy(x, data),
                                         rlang::eval_tidy(group, data),
                                         gap = group_gap,
                                         cat_gap = group_cat_gap)
    if (orientation == "vertical") {
      slots <- cpb_group_columns(slots, gap = group_gap)
    }
    data <- as.data.frame(data)
    cpb_check_box_duplicates(
      rlang::eval_tidy(x, data), rlang::eval_tidy(group, data),
      if (has_colour) rlang::eval_tidy(colour, data),
      if (!rlang::quo_is_null(facet)) rlang::eval_tidy(facet, data)
    )
    data[["cpb__x"]] <- cpb_slot_positions(slots, rlang::eval_tidy(x, data),
                                           rlang::eval_tidy(group, data))
    x <- rlang::quo(.data[["cpb__x"]])
  }

  # the interaction keeps one interval per category when the category
  # axis is numeric (the grouped-slots layout) and colour is mapped
  if (has_colour) {
    mapping_interval <- ggplot2::aes(x = !!x, ymin = !!lower, ymax = !!upper,
                                     colour = !!colour,
                                     group = interaction(!!x, !!colour))
    mapping_point <- ggplot2::aes(x = !!x, y = !!y, colour = !!colour,
                                  group = interaction(!!x, !!colour))
  } else {
    mapping_interval <- ggplot2::aes(x = !!x, ymin = !!lower, ymax = !!upper,
                                     group = !!x)
    # sec_y keys the secondary line on colour; give the estimate series
    # a one-level fill mapping so it gets its own square legend key too
    mapping_point <- if (has_sec) {
      ggplot2::aes(x = !!x, y = !!y, fill = primary_lab, group = !!x)
    } else {
      ggplot2::aes(x = !!x, y = !!y, group = !!x)
    }
  }

  p <- ggplot2::ggplot(data)

  interval_args <- list(mapping = mapping_interval, width = cap_width,
                        linewidth = linewidth)
  # With sec_y the point layer names the primary series on its `fill`
  # mapping (a square, via key_glyph); show.legend is named per aesthetic
  # -- fill on, colour off -- so its glyph never bleeds into sec_y's own
  # colour guide, the same fix cpb_col()/cpb_area()/cpb_box() use.
  point_args <- list(mapping = mapping_point, size = symbol_size,
                     show.legend = has_colour, ...)
  if (has_sec && !has_colour) {
    point_args$show.legend <- c(fill = TRUE, colour = FALSE)
    point_args$key_glyph <- "rect"
  }
  if (!has_colour) {
    interval_args$colour <- single_colour
    point_args$colour <- single_colour
  }
  p <- p +
    do.call(ggplot2::geom_errorbar, interval_args) +
    do.call(ggplot2::geom_point, point_args)

  # estimates do not grow from the axis (no forced zero baseline), but
  # both ends are still drawn flush to the lower-upper (and point) range
  axis_values <- c(
    rlang::eval_tidy(lower, data), rlang::eval_tidy(upper, data),
    rlang::eval_tidy(y, data)
  )
  scale_args <- cpb_value_scale(axis_values)
  value_limits_visual <- range(scale_args$breaks)

  if (is.null(zeroline)) {
    zeroline <- cpb_zeroline_auto(value_limits_visual[1],
                                  value_limits_visual[2])
  }
  # first layer, so it sits underneath the estimates
  if (isTRUE(zeroline)) {
    p$layers <- c(
      ggplot2::geom_hline(yintercept = 0, colour = "black", linewidth = 0.25),
      p$layers
    )
  }

  if (has_sec) {
    sec_colour <- cpb_sec_colour(sec_colour, palette, used = single_colour,
                                 n_sec = n_sec_series)
    sec <- cpb_add_sec_y(p, scale_args)
    p <- sec$p
    scale_args <- sec$scale_args
    value_limits_visual <- range(c(value_limits_visual, scale_args$breaks))
  }

  p <- cpb_apply_coord(
    p, orientation, x_lim, value_limits_visual,
    x, data, x_lim_follow_data, has_group, scale_args = scale_args,
    x_acc = x_acc
  )

  if (length(scale_args)) {
    p <- p + do.call(ggplot2::scale_y_continuous, scale_args)
  }
  p <- cpb_add_sec_ylab(p, has_sec, sec_ylab)

  if (has_group) {
    cat_rows <- slots[!slots$heading, , drop = FALSE]
    head_rows <- slots[slots$heading, , drop = FALSE]
    if (orientation == "horizontal") {
      heading_overhang_cm <- cpb_heading_overhang_cm(cat_rows$label,
                                                     head_rows$label,
                                                     axis_text_size)
    }
    p <- p + ggplot2::scale_x_continuous(
      breaks = cat_rows$pos,
      labels = cpb_label_wrap()(cat_rows$label),
      limits = range(slots$pos) + c(-0.9, 0.9),
      expand = ggplot2::expansion(add = 0)
    )
    if (orientation == "horizontal" && nrow(head_rows)) {
      p <- p + cpb_group_headings_h(head_rows$pos, head_rows$label,
                                    axis_text_size)
    } else if (orientation == "vertical") {
      group_labels_cm <- cpb_group_labels_bottom_cm(cat_rows$label,
                                                    axis_text_size)
      p <- p + cpb_group_labels(cpb_group_column_centres(cat_rows),
                                cat_rows$label, axis_text_size)
    }
  }

  if (has_colour) {
    p <- p + cpb_discrete_scale("colour", index, palette)
    p <- cpb_add_legend_guide(p, "colour", reverse_legend, legend_ncol,
                              legend_nrow)
  } else if (has_sec) {
    # the estimate series has no colour/fill mapping of its own, so key
    # it on a one-colour fill scale (a square) beside sec_y's own line
    # key -- both axes named in one stacked legend block, as cpb_col()
    # and cpb_box() do (cpb_add_sec_guides() stacks them, applied last)
    p <- p + ggplot2::scale_fill_manual(
      values = stats::setNames(single_colour, primary_lab), name = NULL,
      labels = cpb_linkeras_labels(TRUE, style = style)
    )
  }

  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)

  # ylab stands by the value axis, xlab by the category axis (see
  # cpb_axis_labs())
  labs <- cpb_axis_labs(
    title, subtitle, xlab, ylab, orientation, force = has_sec &&
      !is.null(sec_ylab)
  )
  # the bold group names take the line of the axis title, as in cpb_col()
  if (has_group && orientation == "vertical") labs$x <- " "

  p <- p +
    ggplot2::labs(title = title, subtitle = labs$subtitle,
                  x = labs$x, y = labs$y,
                  colour = legend_title) +
    cpb_wrapper_theme()
  p <- cpb_wrapper_layout(p)

  # stack the primary fill key and sec_y's colour key into one block --
  # applied after the theme so its legend.box override survives, as in
  # the box plot
  if (top_down) p <- cpb_top_down(p)
  cpb_add_sec_guides(p, has_sec && !has_colour, reverse_legend,
                     legend_ncol, legend_nrow)
}

# donut ----

#' A CPB-styled donut chart
#'
#' Thin wrapper around [ggplot2::geom_col()] and [ggplot2::coord_polar()]
#' with CPB theming and colour scale applied, for a single "share of
#' total" breakdown: one ring, one wedge per category. Draws no value
#' axis -- there is nothing on it to label -- so read wedge sizes off
#' the legend or the data itself.
#'
#' The first level of `fill` starts at 12 o'clock and the others follow
#' clockwise, in the order of the legend.
#'
#' @param data A data.frame or data.table with one row per category.
#' @param fill Column mapped to the fill aesthetic (tidy eval), i.e.
#'   the category each wedge represents.
#' @param y Column holding each wedge's value (tidy eval). Must be
#'   non-negative -- a wedge with a negative angle has no sensible
#'   meaning. Also drives the percentage shown by `wedge_labels` and
#'   `legend_pct`: always computed as this row's share of the sum of
#'   `y`, regardless of what unit `y` itself is in.
#' @param label Optional column (tidy eval) holding a ready-formatted
#'   value string per wedge, e.g. `"5,1 miljoen"` -- printed as-is, not
#'   derived from `y`. `NULL` (default): the wedge label is just its
#'   percentage share; supplying `label` prints `"<label> (<share>%)"`
#'   instead.
#' @param wedge_labels If `TRUE` (default), print a value/percentage
#'   label for every wedge (see `label`). Either style always sits at
#'   its wedge's own angular midpoint, using the same stacking order
#'   as the wedges themselves, so it can't drift out of sync. With
#'   `"wedge"`, thin wedges can still overlap their own label; with
#'   `"leader"` the lines instead spread apart automatically (see
#'   `label_style`). If `FALSE`, `legend` may not be `"none"` -- with
#'   no values printed anywhere on the plot, the legend becomes the
#'   only way to tell the wedges apart.
#' @param label_style Where the label sits: `"wedge"` (default,
#'   printed on the wedge itself) or `"leader"` (printed just outside
#'   the ring, connected to the wedge by a line). `"leader"`'s line
#'   always has two straight parts: a tick perpendicular to the wedge
#'   (starting at the ring's outer edge, see `leader_length`), then a
#'   horizontal run out to the label, with every same-side label lined
#'   up at one shared distance. Wedges whose ticks would otherwise
#'   land close enough for their labels to overlap (several thin
#'   wedges bunched together) get their *own* tick extended further
#'   out first, just enough to clear their neighbour, before the
#'   horizontal run -- so `"leader"` stays legible with many, or very
#'   unevenly sized, wedges where `"wedge"` would not.
#' @param label_colour Colour of the printed wedge/leader labels.
#'   Defaults to `"black"`; pass `"white"` (or another colour) if your
#'   own `palette`/`colour_index` choice comes out darker/more saturated (for
#'   `"wedge"` labels only -- `"leader"` labels sit outside the ring,
#'   against the plot background, so contrast doesn't depend on the
#'   wedge colours).
#' @param leader_length How far the `"leader"`-style line's first,
#'   radial part extends beyond the ring's outer edge, before bending
#'   towards the label, in the same units as `ring_width`. This is a
#'   minimum: a tick whose wedge is crowded by a neighbour is extended
#'   further automatically (up to 6x `leader_length`) to keep the
#'   labels legible -- capped there because a tick's own physical room
#'   to extend into is itself fixed (see `panel_size`), so a longer
#'   cap would just run labels past the figure's own edge instead of
#'   separating them any further. Defaults to `0.15`. Ignored when
#'   `label_style = "wedge"`.
#' @param legend_pct If `TRUE`, suffix every legend entry with its
#'   percentage share too, e.g. `"gas (45%)"`. Independent of
#'   `wedge_labels` -- either, both, or neither can be on. Defaults to
#'   `FALSE`.
#' @param label_accuracy Rounding accuracy for every percentage this
#'   function prints (`wedge_labels` and `legend_pct` alike), passed
#'   to [label_pct_nl()]. Defaults to `1` (whole percentage points).
#' @param ring_width Width of the ring, from just over `0` (a thin
#'   ring around a large hole) to `2` (no hole at all -- a full pie).
#'   Defaults to `0.6`.
#' @param panel_size The ring's own physical size, in inches (a square
#'   panel; `coord_polar()` is aspect-locked so a single number is
#'   enough). `NULL` (default) fills the room [save_cpb()]'s page height
#'   leaves between the fixed figure top and bottom, so a donut
#'   is as tall as any other figure: a 3.9 cm ring on the default
#'   7.5 cm page with a title. A number pins the ring to that size
#'   instead, and the figure's height then follows from it. Forwarded
#'   to [save_cpb()] as its `panel_size` (which can still override it
#'   at save time).
#' @inheritParams cpb_col
#' @param reverse_legend If `TRUE`, reverse the fill legend order via
#'   `guide_legend(reverse = TRUE)`. Defaults to `FALSE`.
#' @param legend_ncol Number of columns to lay the legend keys out in,
#'   passed to `guide_legend(ncol = ...)`. `NULL` (default) keeps
#'   ggplot2's own single-row/column layout.
#' @param legend_nrow Number of rows to lay the legend keys out in,
#'   passed to `guide_legend(nrow = ...)`. Combine with `legend_ncol`
#'   to pin both dimensions of the grid at once. `NULL` (default) keeps
#'   ggplot2's own sizing.
#' @param legend Legend position, forwarded to [theme_cpb()].
#' @param flush_legend Forwarded to [theme_cpb()] for
#'   per-figure deviations from the house defaults. Unlike the other
#'   wrappers, `minor`, `ticks`, `axis_text_size`, `grid_colour` and
#'   `grid_linewidth` are not exposed here: a donut draws no axis or
#'   gridlines for them to affect.
#' @param title,subtitle Plot title/subtitle.
#' @param style Formatting style for the percentages: `"dutch"`
#'   (default, `,` decimal) or `"english"` (`.` decimal). Taken from
#'   `getOption("ggcpb.style")`, so an English report can set
#'   `options(ggcpb.style = "english")` once rather than passing `style` to
#'   every figure and risking a stray Dutch decimal comma.
#' @return A `ggplot` object.
#' @examples
#' df <- data.frame(
#'   bron  = c("gas", "elektriciteit", "warmte", "overig"),
#'   share = c(45, 30, 15, 10),
#'   mld   = c("4,5 mld", "3,0 mld", "1,5 mld", "1,0 mld")
#' )
#' cpb_donut(df, fill = bron, y = share, label = mld,
#'   title = "Energiemix",
#'   colour_index = c(6, 2, 5, 1)
#' )
#' @export
cpb_donut <- function(data, fill, y,
                      label = NULL,
                      wedge_labels = TRUE,
                      label_style = c("wedge", "leader"),
                      label_colour = "black",
                      leader_length = 0.15,
                      legend_pct = FALSE,
                      label_accuracy = 1,
                      ring_width = 0.6,
                      panel_size = NULL,
                      palette = "qualitative",
                      colour_index = NULL,
                      reverse_legend = FALSE,
                      legend_ncol = NULL,
                      legend_nrow = NULL,
                      legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                      legend = getOption("ggcpb.legend", "bottom"),
                      flush_legend = TRUE,
                      title = NULL,
                      subtitle = NULL,
                      legend_title = NULL,
                      style = getOption("ggcpb.style", "dutch"),
                      ...) {
  .cpb_idx <- cpb_resolve_index(colour_index, palette, !missing(palette),
                                "colour_index")
  index <- .cpb_idx$index
  palette <- .cpb_idx$palette
  fill <- rlang::enquo(fill)
  y <- rlang::enquo(y)
  label <- rlang::enquo(label)
  has_label <- !rlang::quo_is_null(label)
  label_style <- match.arg(label_style)
  style <- match.arg(style, c("dutch", "english"))

  if (ring_width <= 0 || ring_width > 2) {
    stop("`ring_width` must be greater than 0 and at most 2 (2 draws a ",
      "full pie, with no hole).",
      call. = FALSE
    )
  }
  if (!isTRUE(wedge_labels) && identical(legend, "none")) {
    stop("`legend` cannot be \"none\" when `wedge_labels = FALSE`: with no ",
      "values printed on the wedges themselves, the legend is the only ",
      "way to tell them apart.",
      call. = FALSE
    )
  }
  yvals <- rlang::eval_tidy(y, data)
  if (any(yvals < 0, na.rm = TRUE)) {
    stop("`y` must be non-negative: a wedge cannot have a negative angle.",
      call. = FALSE
    )
  }

  fmt_pct <- label_pct_nl(accuracy = label_accuracy, style = style)
  pct <- yvals / sum(yvals, na.rm = TRUE) * 100

  # a single constant x stacks every fill level into one bar; wrapping
  # that one stacked bar in coord_polar() turns it into a ring. The
  # hole is the gap between xlim()'s lower bound (0) and the bar's own
  # inner edge (x_pos - ring_width / 2) -- a wider ring_width shrinks
  # that gap, until ring_width = 2 closes it entirely (a full pie).
  x_pos <- 1
  data <- as.data.frame(data)
  data[["cpb__wedge_label"]] <- if (has_label) {
    # wraps only the label text, not the trailing " (pct%)" -- so the
    # percentage always stays intact on the label's last line rather
    # than risking a break of its own. Capped at 3 lines (not a bare
    # wrap()): "leader" places labels with its own collision-avoidance
    # math (min_row_gap, above) sized for a roughly-bounded label
    # height, which an arbitrarily long, arbitrarily tall label would
    # defeat -- capping the line count keeps that height bounded
    # regardless of how long the input text runs.
    label_text <- cpb_wrap_capped(as.character(rlang::eval_tidy(label, data)),
                                  max_lines = 3)
    paste0(label_text, " (", fmt_pct(pct), ")")
  } else {
    fmt_pct(pct)
  }

  outer_edge <- x_pos + ring_width / 2

  # the base layer, without a coord/scale yet -- "leader" needs to work
  # out how much radial room its labels actually need before the x
  # scale can be sized correctly (see below), and a plain geom_col()
  # layer's own computed ymin/ymax (needed for that) do not depend on
  # which coord or scale limits eventually get attached to the plot
  # the first series starts at 12 o'clock and the ring runs clockwise
  p <- ggplot2::ggplot(data, ggplot2::aes(x = x_pos, y = !!y, fill = !!fill)) +
    ggplot2::geom_col(width = ring_width, key_glyph = "rect",
                      position = ggplot2::position_stack(reverse = TRUE), ...)

  leader_data <- NULL
  path_data <- NULL
  if (isTRUE(wedge_labels) && label_style == "leader") {
    # Read back geom_col()'s own computed ymin/ymax (rather than
    # recomputing the stacking order by hand) so the leader lines can
    # never disagree with where the wedges actually ended up -- same
    # one-source-of-truth reasoning as position_stack() uses for
    # "wedge" below, just needed as real numbers here instead of left
    # to ggplot2 to draw.
    wedge_data <- ggplot2::ggplot_build(p)$data[[1]]
    ymid <- (wedge_data$ymin + wedge_data$ymax) / 2
    total <- sum(yvals, na.rm = TRUE)
    theta <- ymid / total * 2 * pi
    on_right <- theta >= 0 & theta <= pi

    # The line has two parts. The first is a radial tick from the
    # wedge's own outer edge, always at the wedge's own true angle, so
    # it is always perpendicular to the wedge and always points at
    # exactly the right one. Its LENGTH is what resolves overlap: two
    # ticks at nearly the same angle would otherwise land at nearly
    # the same height, so a crowded tick is simply extended further
    # out along its own angle until its end point clears its
    # neighbour -- staying at the same angle the whole way, this is
    # still an ordinary same-y, different-x move in the plot's own
    # (angle, radius) data space, no trigonometry needed yet.
    r_base <- outer_edge + leader_length
    max_extend <- leader_length * 6
    natural_y <- r_base * cos(theta)

    # extending a tick's radius moves its end point along the line
    # that already points straight out from the centre -- which only
    # ever carries it further from the theta = 90/270 degree line
    # (where a wedge sits exactly level with the centre), never back
    # across it. So within each quarter of the circle, the wedge
    # closest to that line is left as the anchor, and any other wedge
    # in the same quarter that lands too close to an already-placed
    # neighbour is pushed further away from that line -- the one
    # direction a longer tick can actually reach.
    min_row_gap <- 0.6
    push_dir <- ifelse(cos(theta) >= 0, 1, -1)

    # Several thin wedges together at the top (or bottom) of the ring
    # would all stack their labels on one side, straight out of the
    # figure. Those are shared out over both sides instead: the half
    # nearest the other side gets its labels there.
    for (d in c(1, -1)) {
      cluster <- which(cos(theta) * d > 0.9)
      if (length(cluster) > 2 && length(unique(on_right[cluster])) == 1) {
        # in order across the top (or bottom), from the left to the right
        cluster <- cluster[order(sin(theta[cluster]))]
        on_right[cluster] <- seq_along(cluster) > length(cluster) / 2
      }
    }

    # the labels stay inside the panel: above it is the title, below it
    # the legend
    y_lim <- outer_edge + leader_length + 0.3 + 0.1 - 0.15
    target_y <- natural_y
    for (grp in list(
      which(on_right & push_dir > 0), which(on_right & push_dir < 0),
      which(!on_right & push_dir > 0), which(!on_right & push_dir < 0)
    )) {
      if (length(grp) < 2) next
      d <- push_dir[grp[1]]
      grp <- grp[order(natural_y[grp] * d)]
      for (i in seq_along(grp)[-1]) {
        cur <- grp[i]
        prev <- grp[i - 1]
        if ((target_y[cur] - target_y[prev]) * d < min_row_gap) {
          target_y[cur] <- target_y[prev] + min_row_gap * d
        }
      }
      # a stack that runs past the panel's edge is pulled back from that
      # edge, closing the rows up (to no less than a line of text and a
      # bit) as far as that takes
      n <- length(grp)
      if (target_y[grp[n]] * d > y_lim) {
        gap <- max(0.35, min(min_row_gap,
                             (y_lim - target_y[grp[1]] * d) / (n - 1)))
        target_y[grp[n]] <- y_lim * d
        for (i in rev(seq_len(n - 1))) {
          if ((target_y[grp[i + 1]] - target_y[grp[i]]) * d < gap) {
            target_y[grp[i]] <- target_y[grp[i + 1]] - gap * d
          }
        }
      }
    }
    # reaching a given height at this wedge's own fixed angle always
    # takes the same radius: height / cos(angle). Near the sides
    # (angle close to 90/270 degrees) height barely changes with
    # radius at all, so the extension is capped rather than left to
    # blow up chasing a target it cannot reach that way.
    safe_cos <- ifelse(abs(cos(theta)) < 0.05,
                       sign(cos(theta)) * 0.05, cos(theta))
    r_tick <- pmin(pmax(target_y / safe_cos, r_base), r_base + max_extend)
    tick_y <- r_tick * cos(theta)
    tick_x <- r_tick * sin(theta)

    # The second part runs from each tick's own end point out to one
    # shared distance per side, lining every same-side label up in a
    # column. coord_polar()'s own data space is fundamentally angular,
    # with no way to ask it for "a horizontal line" directly -- and
    # geom_segment() itself gets curved under coord_polar() whenever
    # its two end points sit at different angles, since ggplot2 draws
    # an arc between them rather than a straight chord. So instead of
    # one segment, this samples several points along the real,
    # straight Cartesian line, and inverts coord_polar()'s own
    # transform on each one to find the (x, y) *in its data space*
    # that renders there. Close enough together, the curve coord_polar()
    # would otherwise add between any two of them is imperceptible, so
    # the joined-up path reads as a straight line.
    #
    # That line's own height is target_y, not tick_y: near the sides
    # (theta close to 90/270 degrees) a longer tick barely moves
    # tick_y at all (see safe_cos, above) -- extending the tick alone
    # cannot separate two labels there. Ending this second run at
    # target_y instead means it picks up the rest of the separation
    # that the tick's own radius could not reach, sloping slightly
    # rather than running dead flat only in that situation.
    #
    # this only needs to clear whatever this data actually pushed a
    # tick out to -- not the worst case max_extend could ever reach --
    # so an uncrowded donut's labels stay close to the ring instead of
    # always budgeting for a crowd that may not be there
    reach <- max(r_base, r_tick) + 0.3
    horiz_x_end <- ifelse(on_right, reach, -reach)
    n_steps <- 12
    step <- seq(0, 1, length.out = n_steps)

    # invert the transform: given the Cartesian point a point needs to
    # end up at, find the (r, y) pair that renders there
    to_polar_data <- function(x_cart, y_cart) {
      r <- sqrt(x_cart^2 + y_cart^2)
      th <- atan2(x_cart, y_cart) %% (2 * pi)
      list(r = r, y = th / (2 * pi) * total)
    }

    path_rows <- lapply(seq_along(theta), function(i) {
      along <- function(t) {
        list(x = tick_x[i] + t * (horiz_x_end[i] - tick_x[i]),
             y = tick_y[i] + t * (target_y[i] - tick_y[i]))
      }
      piece <- function(t, id) {
        at <- along(t)
        pos <- to_polar_data(at$x, at$y)
        data.frame(grp = id, x = pos$r, y = pos$y)
      }
      # A line to the other side of the ring crosses 12 o'clock, where
      # the angle jumps from the end of its scale back to the start. A
      # single path would go all the way round the ring, so it is drawn
      # as two pieces that meet at the crossing.
      t_top <- tick_x[i] / (tick_x[i] - horiz_x_end[i])
      if (is.finite(t_top) && t_top > 0 && t_top < 1 && along(t_top)$y > 0) {
        top <- function(left, id) {
          data.frame(grp = id, x = along(t_top)$y, y = if (left) total else 0)
        }
        return(rbind(
          piece(step[step < t_top], paste0(i, "a")),
          top(tick_x[i] < 0, paste0(i, "a")),
          top(tick_x[i] > 0, paste0(i, "b")),
          piece(step[step > t_top], paste0(i, "b"))
        ))
      }
      piece(step, as.character(i))
    })
    path_data <- do.call(rbind, path_rows)

    # a small gap between the end of the line and the first character
    gap_x <- ifelse(on_right, reach + 0.06, -(reach + 0.06))
    text_pos <- to_polar_data(gap_x, target_y)

    leader_data <- data.frame(
      x_wedge = outer_edge, x_tick = r_tick,
      y_wedge = ymid,
      x_text  = text_pos$r, y_text = text_pos$y,
      hjust   = ifelse(on_right, 0, 1),
      wedge_label = data[["cpb__wedge_label"]]
    )
  }

  if (!is.null(leader_data)) {
    # The ring's own size in the panel must never depend on how far a
    # crowded dataset's ticks had to stretch to avoid overlapping --
    # otherwise one dataset with several tiny, bunched wedges would
    # render a visibly smaller ring than another with the same
    # ring_width. So the radial scale's limit is fixed from the
    # *uncrowded* defaults alone (the ring, one default-length tick,
    # and the shared label column -- see leader_length and reach,
    # above), never from any row's actual computed geometry.
    #
    # A tick that needed more room than that still gets it -- oob
    # (out-of-bounds) normally converts anything past a scale's limits
    # to NA and drops it even under clip = "off" (clip only controls
    # whether in-range geometry gets cropped at the panel edge), so
    # this swaps in a no-op oob that leaves those values alone. With
    # clip = "off" they then draw exactly where they land, visibly
    # past the ring's usual margin, rather than either vanishing or
    # shrinking everyone else's ring to make room.
    xlim_max <- outer_edge + leader_length + 0.3 + 0.1
    p <- p +
      ggplot2::coord_polar(theta = "y", clip = "off") +
      ggplot2::scale_x_continuous(
        limits = c(0, xlim_max),
        oob = function(x, range) x
      )
  } else {
    p <- p +
      ggplot2::coord_polar(theta = "y") +
      ggplot2::xlim(0, outer_edge + 0.05)
  }

  if (isTRUE(wedge_labels) && label_style == "wedge") {
    # position_stack(vjust = 0.5) centres the label on its own wedge's
    # angular span, using the exact same stacking logic as geom_col()
    # itself (same fill aesthetic, same data), so the two can never
    # drift out of sync with each other
    p <- p + ggplot2::geom_text(
      ggplot2::aes(x = x_pos, y = !!y, label = .data[["cpb__wedge_label"]]),
      position = ggplot2::position_stack(vjust = 0.5, reverse = TRUE),
      colour = label_colour, size = cpb_font_pt / ggplot2::.pt,
      family = cpb_font_family()
    )
  } else if (!is.null(leader_data)) {
    p <- p +
      ggplot2::geom_segment(
        data = leader_data,
        ggplot2::aes(
          x = .data[["x_wedge"]], xend = .data[["x_tick"]],
          y = .data[["y_wedge"]], yend = .data[["y_wedge"]]
        ),
        inherit.aes = FALSE, colour = "grey30", linewidth = 0.3
      ) +
      ggplot2::geom_path(
        data = path_data,
        ggplot2::aes(x = .data[["x"]], y = .data[["y"]],
                     group = .data[["grp"]]),
        inherit.aes = FALSE, colour = "grey30", linewidth = 0.3
      ) +
      ggplot2::geom_text(
        data = leader_data,
        ggplot2::aes(
          x = .data[["x_text"]], y = .data[["y_text"]],
          label = .data[["wedge_label"]], hjust = .data[["hjust"]]
        ),
        inherit.aes = FALSE, colour = label_colour,
        size = cpb_font_pt / ggplot2::.pt,
        family = cpb_font_family()
      )
  }

  # each legend entry stays a single line (unlike the wedge/leader
  # labels and the axis ticks elsewhere, which do wrap) -- ggplot2's
  # own waiver() default, i.e. the plain category text
  fill_labels <- ggplot2::waiver()
  if (isTRUE(legend_pct)) {
    fill_chr <- as.character(rlang::eval_tidy(fill, data))
    pct_by_level <- tapply(pct, fill_chr, sum)
    fill_labels <- function(breaks) {
      paste0(breaks, " (", fmt_pct(pct_by_level[breaks]), ")")
    }
  }
  p <- p + cpb_discrete_scale("fill", index, palette, labels = fill_labels)
  p <- cpb_add_legend_guide(p, "fill", reverse_legend, legend_ncol, legend_nrow)

  subtitle <- cpb_reserve_subtitle(title, subtitle)

  p <- p +
    ggplot2::labs(title = title, subtitle = subtitle, fill = legend_title) +
    theme_cpb(
      legend = legend, flush_legend = flush_legend,
      grid = "none", ticks = FALSE
    ) +
    ggplot2::theme(
      axis.text  = ggplot2::element_blank(),
      axis.title = ggplot2::element_blank(),
      axis.ticks = ggplot2::element_blank(),
      axis.line  = ggplot2::element_blank(),
      panel.grid = ggplot2::element_blank(),
      # a donut's legend is often the longest in the house style (one
      # row per wedge, no axis to share the load with), so the key/text
      # gap is tightened from theme_cpb()'s usual 3.5 pt to fit more
      # rows in the same fixed panel_size before running out of room
      legend.text = ggplot2::element_text(
        face = "italic", size = cpb_font_pt, margin = ggplot2::margin(l = 1.5)
      )
    )
  # the fixed legend grid, figure bottom and top, as every other wrapper
  p <- cpb_wrapper_layout(p)
  # read by save_cpb() so a plain save_cpb(cpb_donut(...)) gets a
  # constant-size ring for free, without the caller having to repeat
  # panel_size at the save call too (though they still can, to
  # override it)
  attr(p, "cpb_panel_size") <- if (is.null(panel_size)) "fill" else panel_size
  # print.cpb_plot() (see save.R) warns, once, that a bare print()
  # shows this approximately rather than exactly -- only save_cpb()
  # reads the attribute above
  class(p) <- union("cpb_plot", class(p))
  ggplot2::set_last_plot(p)
  p
}
