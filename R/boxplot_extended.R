# boxplot_extended.R ----
#
# cpb_boxplot_extended(): a fixed CPB "extended" box-plot look (a
# light blue panel, white major gridlines, a bold value-axis line on
# the panel edge it is drawn against, and a centred-or-full-width
# title depending on whether the figure is faceted) wrapped around the
# ordinary cpb_box(), so a caller fills it in exactly like cpb_box()
# itself but never has to reach for a manual theme() call, or the
# gtable/layer surgery a faceted title and a background zero-line
# otherwise need, to get that look.

#' A CPB box-plot with the "extended" published look baked in
#'
#' Everything about [cpb_box()] -- same arguments, same meaning, same
#' data shape -- with a fixed set of visual choices layered on top
#' that would otherwise need a manual `theme()` call repeated on every
#' figure: a light blue panel background, white major gridlines
#' instead of black, no axis line except a bold one on the value
#' axis's own edge, and a title that spans the full figure width when
#' faceted but sits centred over the panel when it is not (matching
#' the two ways these figures are actually published: one box per
#' category, or several years/panels side by side as facets).
#'
#' A handful of [cpb_box()]'s own defaults are changed to match, since
#' this look was built around them: `box_style = "modern"`,
#' `orientation = "horizontal"`, `value_axis = "top"`, `width = 0.45`,
#' `grid_colour = "white"` (`NULL`), `ticks = FALSE`, and `zeroline = FALSE`
#' (the zero reference is instead drawn as a thick white line under
#' every layer, see `zero_indicator` below, which reads better than a
#' black one against the light blue panel). Every one of them can
#' still be overridden like any other argument.
#'
#' `orientation = "vertical"` is supported, mapped the same way, but
#' only `"horizontal"` (the default, and the only orientation the
#' published figures this look comes from actually use) has been
#' visually checked.
#'
#' @inheritParams cpb_box
#' @param box_style One of `"modern"` (default here), `"ggcpb"`,
#'   `"james"`, `"dot"` or `"kik"`; see [cpb_box()]. `"kik"` also changes
#'   the look around the boxes: a white panel on the usual background of a
#'   figure, thin light grey gridlines, a dotted light grey line at every
#'   category (also a group of one category, such as a total), a grey zero
#'   line and the value axis at the bottom and at the top
#'   (`value_axis = "both"`), each with a line in the colour of the
#'   gridlines. `panel_fill`,
#'   `grid_colour`, `grid_linewidth` and `zero_indicator_linewidth` still
#'   take the value you give them.
#' @param value_axis Where the value axis is drawn, `"top"` or
#'   `"bottom"`; see [cpb_box()]. `NULL` (default) resolves to `"top"`
#'   normally, matching the published look this function is built
#'   around, or `"bottom"` when `sec_y` is given, since [cpb_box()]
#'   does not allow `sec_y` together with `value_axis = "top"` (both
#'   would claim the same edge of the panel) -- resolved here so that
#'   detail does not have to be worked around by hand every time.
#' @param orientation `"horizontal"` (default here) or `"vertical"`;
#'   see [cpb_box()].
#' @param facet_labels Whether the category labels of a faceted horizontal
#'   plot stand once, at the left of every row of panels. `NULL` (default)
#'   does that when every panel has the same categories and groups, and
#'   leaves the labels in every panel otherwise. `TRUE` always shows them
#'   once, so a category a panel lacks is an empty row. `FALSE` always shows
#'   them in every panel. With `facet_scales = "free_y"` or `"free"` every
#'   panel shows its own categories, and their labels stand in every panel.
#' @param grid_colour Major gridline colour. `NULL` (default) is white
#'   here (CPB legends show plain colour squares, not miniature
#'   boxplots) to read against `panel_fill`'s light background instead
#'   of the usual white one. With `box_style = "kik"` it is the house
#'   gridline colour.
#' @param minor,ticks,flush_legend,axis_text_size,grid_linewidth
#'   Forwarded to [theme_cpb()] for per-figure deviations from the
#'   house defaults -- documented here rather than left to
#'   `@inheritParams cpb_box` above, since that tag shares a single
#'   combined `@param` entry with `grid_colour` in [cpb_box()]'s own
#'   docs, and `grid_colour` is documented separately just above with
#'   a different default; inheriting only part of a combined entry
#'   isn't something roxygen2 does, so the rest of that entry needs
#'   repeating here instead of silently going undocumented.
#'   `grid_linewidth` is `NULL` (default) for `0.8`, and `0.3` with
#'   `box_style = "kik"`.
#' @param panel_fill Panel background colour. `NULL` (default) is the
#'   light blue `"#eef8ff"` this look is built around, and white with
#'   `box_style = "kik"`.
#' @param value_axis_linewidth Line width of the bold value-axis edge
#'   (`axis.line.x.top`/`axis.line.x.bottom` when `orientation` is
#'   `"horizontal"`, `axis.line.y` when `"vertical"`); defaults to
#'   `0.7`.
#' @param bold_zero If `TRUE` (default), the tick label `0` of the value axis
#'   is printed in bold when there is a tick at zero. `FALSE` keeps every
#'   tick label in the usual type.
#' @param zero_indicator Draw a thick white
#'   reference line at zero underneath every other layer, standing in
#'   for [cpb_box()]'s own black `zeroline` (forced off here, see
#'   `zeroline` below) -- a black line reads poorly against
#'   `panel_fill`'s light background, and this is drawn first so nothing
#'   else is covered by it. `NULL` (default) draws it only when zero is
#'   on the value axis. `TRUE` or `FALSE` turns it on or off.
#' @param zero_indicator_linewidth Line width of the `zero_indicator`
#'   line. `NULL` (default) is `2`, and `0.6` with `box_style = "kik"`. [cpb_box()]'s own `zeroline` is not
#'   exposed here at all (always off): it draws a black line, which
#'   reads poorly against `panel_fill`'s light background, and the two
#'   would otherwise draw one on top of the other.
#' @param ylab_position Where the `ylab` caption (the value axis's
#'   title) is placed on the subtitle line.
#'   * `"right"`: at the figure's right edge, with `xlab` at the left.
#'     With `facet`, every panel gets its own caption, under its facet
#'     name.
#'   * `"left"`: under the title, as in a vertical [cpb_box()] and
#'     [cpb_col()]. `xlab` then becomes the title of the category axis.
#'   * `"middle"`: at the panel's left edge, with the title centred
#'     over the panel. `xlab` then becomes the title of the category axis.
#'
#'   `NULL` (default) picks `"right"` when `ylab` stands above a value
#'   axis at the top (`value_axis = "top"` or `"both"`, as with
#'   `box_style = "kik"`), and `"left"` otherwise. A horizontal plot with
#'   its value axis at the bottom has `ylab` under that axis, so there
#'   the subtitle line keeps `xlab` at the left.
#' @param style Formatting style: `"dutch"` (default, `.` thousands, `,`
#' decimal)
#'   or `"english"` (`,` thousands, `.` decimal, English forecast / axis
#'   labels).
#'   Taken from `getOption("ggcpb.style")`, so an English report can set
#'   `options(ggcpb.style = "english")` once rather than passing `style` to
#'   every figure and risking a stray Dutch decimal comma.
#' @param ... Further arguments passed to both [ggplot2::geom_errorbar()]
#'   and [ggplot2::geom_boxplot()], as in [cpb_box()].
#' @return A `ggplot` object.
#' @examples
#' df <- data.frame(
#'   groep = c("laag inkomen", "midden inkomen", "hoog inkomen"),
#'   p5 = c(-8, -6, -4), p25 = c(-4, -3, -2), p50 = c(-2, -1, 0),
#'   p75 = c(0, 1, 2), p95 = c(3, 4, 5)
#' )
#' cpb_boxplot_extended(df, x = groep, p5 = p5, p25 = p25, p50 = p50,
#'   p75 = p75, p95 = p95, ylab = "%-punt verandering")
#' @export
cpb_boxplot_extended <- function(data, x, p5, p25, p50, p75, p95,
                                 mean = NULL,
                                 fill = NULL,
                                 fill_colour = NULL,
                                 group = NULL,
                                 group_gap = NULL,
                                 group_cat_gap = 1.2,
                                 box_style = c("modern", "ggcpb",
                                               "james", "dot", "kik"),
                                 dot_labels = NULL,
                                 box_labels = NULL,
                                 label_accuracy = 0.1,
                                 width = 0.45,
                                 linewidth = 0.25,
                                 palette = "qualitative",
                                 colour_index = NULL,
                                 pct_axis = FALSE,
                                 value_accuracy = NULL,
                                 value_breaks = NULL,
                                 value_limits = NULL,
                                 value_crop = FALSE,
                                 value_axis = NULL,
                                 x_lim = NULL,
                                 x_lim_follow_data = TRUE,
                                 x_acc = NULL,
                                 orientation = c("horizontal", "vertical"),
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
                                 facet_labels = NULL,
                                 legend = getOption("ggcpb.legend", "bottom"),
                                 reverse_legend = FALSE,
                                 legend_ncol = NULL,
                                 legend_nrow = NULL,
                                 legend_spacing = getOption("ggcpb.legend_spacing", "standard"),
                                 minor = FALSE,
                                 ticks = FALSE,
                                 flush_legend = TRUE,
                                 axis_text_size = 7,
                                 grid_colour = NULL,
                                 grid_linewidth = NULL,
                                 title = NULL,
                                 subtitle = NULL,
                                 xlab = NULL,
                                 ylab = NULL,
                                 legend_title = NULL,
                                 panel_fill = NULL,
                                 value_axis_linewidth = 0.7,
                                 bold_zero = TRUE,
                                 zero_indicator = NULL,
                                 zero_indicator_linewidth = NULL,
                                 ylab_position = NULL,
                                 style = getOption("ggcpb.style", "dutch"),
                                 ...) {
  style <- match.arg(style, c("dutch", "english"))
  box_style <- match.arg(box_style)
  orientation <- match.arg(orientation)
  # the look of this box style: a white panel on the usual background, thin light
  # grey gridlines, a dotted line at every category and the value axis at
  # the bottom and at the top. Settings the caller gives stay as given.
  pink_look <- box_style == "kik"
  # NULL takes the value of the look: the usual one, or that of this style
  if (is.null(panel_fill)) panel_fill <- if (pink_look) cpb_white else cpb_bg
  if (is.null(grid_colour)) grid_colour <- if (pink_look) cpb_grid else cpb_white
  if (is.null(grid_linewidth)) grid_linewidth <- if (pink_look) 0.3 else 0.8
  if (is.null(zero_indicator_linewidth)) {
    zero_indicator_linewidth <- if (pink_look) 0.6 else 2
  }
  has_facet <- !rlang::quo_is_null(rlang::enquo(facet))
  has_sec <- !rlang::quo_is_null(rlang::enquo(sec_y))
  if (is.null(value_axis)) {
    value_axis <- if (has_sec) {
      "bottom"
    } else if (pink_look) {
      "both"
    } else {
      "top"
    }
  } else {
    value_axis <- match.arg(value_axis, c("top", "bottom", "both"))
  }
  if (!is.null(ylab_position)) {
    ylab_position <- match.arg(ylab_position, c("left", "middle", "right"))
  }

  # a palette that was not given stays the default, so the groups keep one colour
  if (missing(palette)) palette <- NULL

  p <- cpb_box(data,
    x = {{ x }}, p5 = {{ p5 }}, p25 = {{ p25 }}, p50 = {{ p50 }},
    p75 = {{ p75 }}, p95 = {{ p95 }}, mean = {{ mean }},
    fill = {{ fill }}, fill_colour = fill_colour,
    group = {{ group }}, group_gap = group_gap,
    group_cat_gap = group_cat_gap,
    box_style = box_style, dot_labels = dot_labels, box_labels = box_labels,
    label_accuracy = label_accuracy, width = width, linewidth = linewidth,
    palette = palette, colour_index = colour_index,
    pct_axis = pct_axis, value_accuracy = value_accuracy,
    value_breaks = value_breaks, value_limits = value_limits,
    value_crop = value_crop,
    value_axis = value_axis, x_lim = x_lim,
    x_lim_follow_data = x_lim_follow_data, x_acc = x_acc,
    orientation = orientation,
    sec_y = {{ sec_y }}, sec_type = sec_type, sec_limits = sec_limits,
    sec_legend_label = sec_legend_label, sec_ylab = sec_ylab,
    sec_colour = sec_colour,
    sec_linewidth = sec_linewidth, sec_points = sec_points,
    sec_symbol_size = sec_symbol_size, sec_col_width = sec_col_width,
    sec_accuracy = sec_accuracy, sec_scale_auto = sec_scale_auto,
    sec_at = sec_at, sec_axis_labels = sec_axis_labels,
    facet = {{ facet }}, facet_ncol = facet_ncol, facet_scales = facet_scales,
    legend = legend, reverse_legend = reverse_legend, legend_ncol = legend_ncol,
    legend_nrow = legend_nrow, legend_spacing = legend_spacing,
    # cpb_box()'s own zeroline is always off: zero_indicator below
    # replaces it, see the `zero_indicator_linewidth` @param for why
    zeroline = FALSE,
    minor = minor, ticks = ticks, flush_legend = flush_legend,
    axis_text_size = axis_text_size,
    grid_colour = grid_colour, grid_linewidth = grid_linewidth,
    title = title, subtitle = subtitle, xlab = xlab, ylab = ylab,
    legend_title = legend_title, style = style, ...
  )

  # the value axis is x post-coord_flip() when horizontal, y when not
  # -- so is the axis the bold "value_axis = ..." edge and the major
  # gridlines belong to; the category axis gets neither, since a bold
  # line/gridlines there would compete with the category labels
  # instead of the data
  if (orientation == "horizontal") {
    value_axis_line <- if (value_axis == "top" && !pink_look) {
      ggplot2::element_line(colour = "black", linewidth = value_axis_linewidth)
    } else {
      ggplot2::element_blank()
    }
    # the pink look draws every value axis it has with a line in the colour
    # of the gridlines
    grid_axis_line <- ggplot2::element_line(colour = grid_colour,
                                            linewidth = grid_linewidth)
    theme_extra <- ggplot2::theme(
      axis.line.x.top    = if (pink_look && value_axis %in% c("top", "both")) {
        grid_axis_line
      } else {
        value_axis_line
      },
      axis.line.x.bottom = if (pink_look && value_axis %in% c("bottom", "both")) {
        grid_axis_line
      } else if (value_axis == "bottom" && !pink_look) {
        value_axis_line
      } else {
        ggplot2::element_blank()
      },
      axis.line.y        = ggplot2::element_blank(),
      panel.grid.major.x = ggplot2::element_line(colour = grid_colour,
                                                 linewidth = grid_linewidth),
      panel.grid.major.y = if (pink_look) {
        ggplot2::element_line(colour = cpb_grid_dotted, linewidth = 0.3,
                              linetype = "dotted")
      } else {
        ggplot2::element_blank()
      }
    )
  } else {
    # the vertical case has no published example to check this
    # against; mapped by the same left-right/top-bottom symmetry as
    # the horizontal case above, on a best-effort basis
    value_axis_line <- ggplot2::element_line(colour = "black",
                                             linewidth = value_axis_linewidth)
    theme_extra <- ggplot2::theme(
      axis.line.y         = value_axis_line,
      axis.line.x         = ggplot2::element_blank(),
      panel.grid.major.y  = ggplot2::element_line(colour = grid_colour,
                                                  linewidth = grid_linewidth),
      panel.grid.major.x  = ggplot2::element_blank()
    )
  }

  if (pink_look) {
    theme_extra <- theme_extra +
      ggplot2::theme(axis.ticks.x = ggplot2::element_blank())
  }

  p <- p + ggplot2::theme(
    panel.background    = ggplot2::element_rect(fill = panel_fill, colour = NA),
    plot.background      = ggplot2::element_rect(
      fill = if (pink_look) cpb_bg else cpb_white, colour = NA
    ),
    strip.text           = ggplot2::element_text(hjust = 0.5),
    strip.placement       = "outside"
  ) + theme_extra

  # cpb_box() puts ylab at the right of the subtitle line when it stands
  # above a value axis at the top, where it reads as that axis's own
  # title. A ylab_position the caller gives moves it to the left or the
  # middle, and xlab becomes the title of the category axis.
  box_position <- attr(p, "cpb_ylab_position")
  if (is.null(box_position)) box_position <- "left"
  if (is.null(ylab_position)) ylab_position <- box_position
  # ylab_position = "right" moves ylab's caption. A horizontal plot with
  # its value axis at the bottom has ylab under that axis, and xlab or the
  # subtitle stays at the left of the subtitle line.
  if (ylab_position == "right" && orientation == "horizontal" &&
        (value_axis == "bottom" || is.null(ylab))) {
    ylab_position <- "left"
  }
  if (ylab_position != "right" && box_position == "right") {
    attr(p, "cpb_top_left") <- NULL
    p <- p + if (is.null(subtitle)) {
      ggplot2::labs(subtitle = ylab, x = xlab)
    } else {
      ggplot2::labs(subtitle = subtitle, x = xlab, y = ylab)
    }
  }

  # Read by cpb_figure_top() (save.R), which places the title and the
  # `ylab` caption. The theme below gives the same placement to a plot
  # drawn without that fixed top (a legend that is not at the bottom).
  # There ggplot2 anchors title and subtitle together
  # (`plot.title.position`), so "middle" moves both over the panel.
  attr(p, "cpb_ylab_position") <- ylab_position
  p <- p + switch(ylab_position,
    left = ggplot2::theme(
      plot.title.position = "plot",
      plot.title          = ggplot2::element_text(hjust = 0),
      plot.subtitle       = ggplot2::element_text(hjust = 0)
    ),
    right = ggplot2::theme(
      plot.title.position = "plot",
      plot.title          = ggplot2::element_text(hjust = 0),
      plot.subtitle       = ggplot2::element_text(hjust = 1)
    ),
    middle = ggplot2::theme(
      plot.title.position = "panel",
      plot.title          = ggplot2::element_text(hjust = 0.5),
      plot.subtitle       = ggplot2::element_text(hjust = 0)
    )
  )

  if (has_facet) {
    # strip.position is a facet_wrap() construction argument, not a
    # theme setting -- cpb_add_facet() (see wrappers.R) always draws
    # it at the bottom (the house convention every other
    # wrapper follows), so it is moved here instead of adding a
    # second, conflicting facet_wrap() layer just to change one of its
    # own arguments
    p$facet$params$strip.position <- "top"
    if (orientation == "horizontal") {
      p <- cpb_facet_labels_once(
        p, data, rlang::enquo(facet), rlang::enquo(x), rlang::enquo(group),
        facet_ncol, facet_labels, facet_scales
      )
    }
    # One column's worth of panels (each still needing its own
    # category labels and, per box, a full whisker-to-whisker span) is
    # rarely legible split across a half page's 7.5 cm. save_cpb()
    # warns using this when asked to.
    attr(p, "cpb_half_page_unsuitable") <-
      "an extended boxplot faceted into multiple panels"
  }

  if (isTRUE(bold_zero)) {
    p <- cpb_bold_zero_label(p, both = value_axis == "both")
  }

  if (is.null(zero_indicator)) {
    # the value axis range cpb_box() set on the coord
    value_lims <- p$coordinates$limits$y
    zero_indicator <- cpb_zeroline_auto(value_lims[1], value_lims[2])
  }
  if (isTRUE(zero_indicator)) {
    p$layers <- c(
      ggplot2::geom_hline(
        yintercept = 0, colour = if (pink_look) cpb_zero else cpb_white,
        linewidth = zero_indicator_linewidth
      ),
      p$layers
    )
  }

  ggplot2::set_last_plot(p)
  p
}

# The category labels of a horizontal faceted plot stand once, at the left of
# each row of panels. `once` is NULL for "when every panel has the same
# categories and groups". The category labels are the y axis labels of the
# facet and the bold group names are layers that are drawn in every panel
# that has a row in their data, so those get the facet value of the panels at
# the left of a row. Only a facet on one plain column is handled. With
# `facet_scales` "free_y" or "free" every panel shows its own categories, so
# their labels stay in every panel.
# @noRd
cpb_facet_labels_once <- function(p, data, facet, x, group, facet_ncol, once,
                                  facet_scales = "fixed") {
  vars <- names(p$facet$params$facets)
  if (length(vars) != 1L || !vars %in% names(data)) return(p)
  if (facet_scales %in% c("free_y", "free")) {
    if (isTRUE(once)) {
      message("`facet_labels = TRUE` is ignored with facet_scales = \"",
              facet_scales, "\": every panel shows its own categories, so ",
              "their labels stay in every panel.")
    }
    return(p)
  }
  fvals <- data[[vars]]
  panels <- if (is.factor(fvals)) levels(droplevels(fvals)) else {
    sort(unique(as.character(fvals)))
  }
  if (is.null(once)) {
    key <- paste(rlang::eval_tidy(x, data),
                 if (rlang::quo_is_null(group)) "" else {
                   rlang::eval_tidy(group, data)
                 }, sep = "\r")
    once <- length(unique(lapply(split(key, as.character(fvals)),
                                 function(k) sort(unique(k))))) == 1L
  }
  if (!isTRUE(once) || length(panels) < 2L) return(p)
  ncol <- ggplot2::wrap_dims(length(panels), ncol = facet_ncol)[2]
  left <- panels[seq(1, length(panels), by = ncol)]
  p$facet$params$axis_labels$y <- FALSE
  for (i in seq_along(p$layers)) {
    grob <- p$layers[[i]]$geom_params$grob
    if (isTRUE(attr(grob, "cpb_heading"))) {
      d <- data.frame(x = NA_real_, v = left)
      names(d)[2] <- vars
      if (is.factor(fvals)) d[[vars]] <- factor(d[[vars]], levels = levels(fvals))
      p$layers[[i]]$data <- d
    }
  }
  p
}

# The label of the tick at zero of the value axis in bold. The value scale gets
# an axis guide that draws its labels as usual and then sets the type of the
# label at zero to bold. The labels stay plain text, so the axis keeps its
# height and every label its place. With `both`, the second axis of
# value_axis = "both" gets the same guide.
# @noRd
cpb_bold_zero_label <- function(p, both = FALSE) {
  scale <- p$scales$get_scales("y")
  if (is.null(scale)) return(p)
  scale$guide <- cpb_guide_axis_bold_zero()
  if (both && inherits(scale$secondary.axis, "AxisSecondary")) {
    scale$secondary.axis$guide <- cpb_guide_axis_bold_zero()
  }
  p
}

# An axis guide of ggplot2 whose label at the break zero is bold.
# @noRd
cpb_guide_axis_bold_zero <- function() {
  ggplot2::ggproto(NULL, ggplot2::guide_axis(),
    build_labels = function(self, key, elements, params) {
      grobs <- ggplot2::ggproto_parent(ggplot2::GuideAxis, self)$build_labels(
        key, elements, params
      )
      if (".type" %in% names(key)) {
        key <- key[key$.type == "major", , drop = FALSE]
      }
      if (!is.numeric(key$.value)) return(grobs)
      zero <- !is.na(key$.value) & abs(key$.value) < 1e-9
      if (!any(zero)) return(grobs)
      lapply(grobs, cpb_bold_text_at, zero = zero)
    }
  )
}

# The text grob inside an axis label grob, with the labels at `zero` in bold
# and the rest in the type they have.
# @noRd
cpb_bold_text_at <- function(g, zero) {
  if (inherits(g, "text") && length(g$label) == length(zero)) {
    faces <- c("plain", "bold", "italic", "bold.italic")
    face <- if (is.null(g$gp$font)) 1L else g$gp$font
    face <- rep_len(if (is.numeric(face)) faces[face] else face, length(zero))
    face[zero] <- "bold"
    gp <- unclass(g$gp)
    gp$font <- NULL
    gp$fontface <- face
    g$gp <- do.call(grid::gpar, gp)
  } else if (inherits(g, "gTree")) {
    g$children <- do.call(grid::gList,
                          lapply(g$children, cpb_bold_text_at, zero = zero))
  }
  g
}
