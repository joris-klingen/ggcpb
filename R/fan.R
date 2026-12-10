# fan.R ----
#
# The fan chart: one line, such as a forecast, with bands of uncertainty
# around it that grow darker towards the middle.

# The colours of the bands, from the outer band to the inner one, and of the
# line, by their names in cpb_colors_extended. A fan with fewer bands takes
# the first colours.
cpb_fan_band_colours <- c("anakiwa", "cerulean", "endeavour")
cpb_fan_line_colour <- "rose"

# The columns of `lower` or `upper` as a list of quosures. The argument takes
# one column or several, as c(p5, p20, p35) or c("p5", "p20", "p35").
# @noRd
cpb_fan_columns <- function(q) {
  expr <- rlang::quo_get_expr(q)
  exprs <- if (rlang::is_call(expr, "c")) rlang::call_args(expr) else list(expr)
  lapply(unname(exprs), function(e) {
    if (is.character(e)) e <- rlang::sym(e)
    rlang::new_quosure(e, rlang::quo_get_env(q))
  })
}

# Stops when the bands are not nested: from the first band in `lower` and
# `upper` to the last, the bounds must come closer together at every x, and
# a lower bound lies below its upper bound. Rows with a missing bound are
# skipped.
# @noRd
cpb_fan_check_nested <- function(lower, upper, labels) {
  for (i in seq_along(lower)) {
    if (any(lower[[i]] > upper[[i]], na.rm = TRUE)) {
      stop("In band `", labels[i], "` the lower bound lies above the upper ",
           "bound.", call. = FALSE)
    }
    if (i > 1 && (any(lower[[i - 1]] > lower[[i]], na.rm = TRUE) ||
                    any(upper[[i - 1]] < upper[[i]], na.rm = TRUE))) {
      stop("The bands are not nested: band `", labels[i], "` is wider than ",
           "band `", labels[i - 1], "`. Give `lower` and `upper` from the ",
           "widest band to the narrowest.", call. = FALSE)
    }
  }
  invisible(TRUE)
}

#' A CPB-styled fan chart
#'
#' Draws one line, such as a forecast, with bands of uncertainty around it,
#' such as the 5-95th, 20-80th and 35-65th percentiles. The bands grow darker
#' towards the middle: light blue, blue and dark blue. The line is magenta and
#' lies on top. The legend lists the line first and then the bands, from the
#' outer band in.
#'
#' The data has one row per `x`. Before the forecast the band columns are
#' empty (`NA`), and in the last year of the realisation they equal the line,
#' so the bands open from that point.
#'
#' @param data A data.frame with one row per `x`.
#' @param x Column with the years or dates (tidy eval).
#' @param y Column with the line (tidy eval).
#' @param lower,upper Columns with the lower and upper bounds of the bands
#'   (tidy eval), from the outer band to the inner one, such as
#'   `lower = c(p5, p20, p35)` and `upper = c(p95, p80, p65)`. Both take the
#'   same number of columns. In `params.csv` write `p5;p20;p35`.
#' @param line_label Name of the line in the legend. `NULL` (default) uses
#'   the name of the `y` column.
#' @param band_labels Names of the bands in the legend, from the outer band
#'   in. `NULL` (default) names each band after its columns, such as
#'   `"p5-p95"`.
#' @param line_colour Colour of the line. `NULL` (default) is magenta
#'   (`cpb_cols("rose")`).
#' @param band_colours Colours of the bands, from the outer band in. `NULL`
#'   (default) takes light blue `"#87d2ff"`, blue `"#00aeef"` and dark blue
#'   `"#005faf"`, as many as there are bands. More than three bands need
#'   colours of your own.
#' @param linewidth Line width. The default is `0.55`.
#' @param legend_nrow,legend_ncol Number of rows or columns of the legend.
#'   Without either, the legend has 2 rows, so a line with three bands fills
#'   two columns. A legend has at most 3 rows.
#' @param legend_title Legend title, the first row of the legend.
#' @param zeroline If `TRUE`, draw a line at zero. The default (`NULL`) draws
#'   it when the line or the bands span zero.
#' @inheritParams cpb_line
#' @param ... Further arguments passed to [ggplot2::geom_line()].
#' @return A `ggplot` object.
#' @examples
#' raming <- data.frame(
#'   jaar = 2018:2027,
#'   inflatie = c(1.6, 2.7, 1.1, 2.8, 11.6, 4.1, 3.2, 2.9, 2.4, 2.1),
#'   p5  = c(NA, NA, NA, NA, NA, 4.1, 1.6, 0.6, 0.0, -0.4),
#'   p20 = c(NA, NA, NA, NA, NA, 4.1, 2.4, 1.7, 1.2, 0.8),
#'   p35 = c(NA, NA, NA, NA, NA, 4.1, 2.9, 2.5, 2.0, 1.7),
#'   p65 = c(NA, NA, NA, NA, NA, 4.1, 3.5, 3.3, 2.8, 2.5),
#'   p80 = c(NA, NA, NA, NA, NA, 4.1, 4.0, 4.1, 3.6, 3.4),
#'   p95 = c(NA, NA, NA, NA, NA, 4.1, 4.8, 5.2, 4.8, 4.6)
#' )
#' cpb_fan(raming, x = jaar, y = inflatie,
#'         lower = c(p5, p20, p35), upper = c(p95, p80, p65),
#'         band_labels = c("5-95ste percentiel", "20-80ste percentiel",
#'                         "35-65ste percentiel"),
#'         title = "Inflatie", ylab = "mutatie in %")
#' @export
cpb_fan <- function(data, x, y, lower, upper,
                    line_label = NULL,
                    band_labels = NULL,
                    line_colour = NULL,
                    band_colours = NULL,
                    linewidth = 0.55,
                    pct_axis = FALSE,
                    value_accuracy = NULL,
                    value_breaks = NULL,
                    value_limits = NULL,
                    value_crop = FALSE,
                    x_lim = NULL,
                    x_lim_follow_data = TRUE,
                    x_ticks_ends = FALSE,
                    forecast_from = NULL,
                    forecast_label = "raming",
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
  x <- rlang::enquo(x)
  y <- rlang::enquo(y)
  facet <- rlang::enquo(facet)
  lower <- cpb_fan_columns(rlang::enquo(lower))
  upper <- cpb_fan_columns(rlang::enquo(upper))
  if (length(lower) != length(upper)) {
    stop("`lower` and `upper` need the same number of columns, one pair per ",
         "band (", length(lower), " and ", length(upper), " now).",
         call. = FALSE)
  }
  n_bands <- length(lower)
  # a legend of the line and three bands fills two rows, unless the number of
  # rows or columns is set
  if (is.null(legend_nrow) && is.null(legend_ncol)) legend_nrow <- 2

  if (is.null(band_labels)) {
    band_labels <- paste0(vapply(lower, rlang::as_label, character(1)), "-",
                          vapply(upper, rlang::as_label, character(1)))
  }
  band_labels <- as.character(band_labels)
  if (anyDuplicated(band_labels)) {
    stop("`band_labels` needs a different name for every band.", call. = FALSE)
  }
  if (length(band_labels) != n_bands) {
    stop("`band_labels` needs one name per band (", n_bands, ").",
         call. = FALSE)
  }
  if (is.null(band_colours)) {
    if (n_bands > length(cpb_fan_band_colours)) {
      stop("A fan with more than ", length(cpb_fan_band_colours), " bands ",
           "needs `band_colours`, one colour per band.", call. = FALSE)
    }
    band_colours <- unname(
      cpb_colors_extended[cpb_fan_band_colours[seq_len(n_bands)]]
    )
  }
  if (length(band_colours) != n_bands) {
    stop("`band_colours` needs one colour per band (", n_bands, ").",
         call. = FALSE)
  }
  if (is.null(line_colour)) {
    line_colour <- unname(cpb_colors_extended[[cpb_fan_line_colour]])
  }
  line_label <- if (is.null(line_label)) rlang::as_label(y) else
    as.character(line_label)

  data <- as.data.frame(data)
  xvals <- rlang::eval_tidy(x, data)
  yvals <- rlang::eval_tidy(y, data)
  # one row per band and x, with the band as a factor from the outer band in,
  # so the inner bands are drawn on top of the outer ones
  lower_vals <- lapply(lower, rlang::eval_tidy, data = data)
  upper_vals <- lapply(upper, rlang::eval_tidy, data = data)
  cpb_fan_check_nested(lower_vals, upper_vals, band_labels)
  # each band keeps the columns of `data`, so a facet given as an expression
  # is evaluated on it as in the other wrappers
  bands <- do.call(rbind, lapply(seq_len(n_bands), function(i) {
    out <- data
    out$cpb__x <- xvals
    out$cpb__lower <- lower_vals[[i]]
    out$cpb__upper <- upper_vals[[i]]
    out$cpb__band <- band_labels[i]
    out
  }))
  bands$cpb__band <- factor(bands$cpb__band, levels = band_labels)

  axis_values <- c(yvals, bands$cpb__lower, bands$cpb__upper)
  if (is.null(zeroline)) {
    zeroline <- cpb_zeroline_auto(axis_values, axis_values)
  }
  scale_args <- cpb_value_scale(axis_values)
  value_limits_visual <- range(scale_args$breaks)

  p <- ggplot2::ggplot(data, ggplot2::aes(x = !!x, y = !!y))
  # background layers first: the forecast window and the zero line, then the
  # bands and the line on top
  p <- p + cpb_forecast_rect(forecast_from, xvals)
  if (isTRUE(zeroline)) {
    p <- p + ggplot2::geom_hline(yintercept = 0, colour = "black",
                                 linewidth = 0.25)
  }
  p <- p +
    ggplot2::geom_ribbon(
      data = bands,
      ggplot2::aes(x = .data[["cpb__x"]], ymin = .data[["cpb__lower"]],
                   ymax = .data[["cpb__upper"]], fill = .data[["cpb__band"]],
                   group = .data[["cpb__band"]]),
      colour = NA, inherit.aes = FALSE, key_glyph = "rect", na.rm = TRUE
    ) +
    ggplot2::geom_line(ggplot2::aes(colour = line_label, group = 1),
                       linewidth = linewidth, na.rm = TRUE, ...) +
    ggplot2::scale_fill_manual(values = stats::setNames(band_colours,
                                                        band_labels),
                               breaks = band_labels, name = NULL) +
    ggplot2::scale_colour_manual(values = stats::setNames(line_colour,
                                                          line_label),
                                 name = legend_title) +
    # the line first, then the bands from the outer band in
    ggplot2::guides(
      colour = ggplot2::guide_legend(order = 1, ncol = legend_ncol,
                                     nrow = legend_nrow),
      fill = ggplot2::guide_legend(order = 2, ncol = legend_ncol,
                                   nrow = legend_nrow)
    )
  p <- p + cpb_forecast_label(forecast_from, xvals, forecast_label,
                              style = style)

  if (length(scale_args)) {
    p <- p + do.call(ggplot2::scale_y_continuous, scale_args)
  }

  # the x axis is flush with the data, as in cpb_line()
  do_flush <- is.null(x_lim)
  flush_xlim <- if (do_flush) {
    cpb_x_flush_xlim(x, data, x_lim_follow_data)
  } else {
    NULL
  }
  xlim_final <- if (!is.null(x_lim)) x_lim else flush_xlim
  clip <- cpb_clip(x_lim, scale_args)
  if (!is.null(xlim_final) || clip == "off") {
    p <- p + ggplot2::coord_cartesian(
      xlim = xlim_final, ylim = value_limits_visual, clip = clip,
      expand = is.null(flush_xlim)
    )
  }
  if (do_flush) {
    p <- cpb_x_scale(p, x, data, flush = isTRUE(x_lim_follow_data),
                     ends = x_ticks_ends)
  } else {
    p <- cpb_x_scale(p, x, data, flush = FALSE, domain = x_lim)
  }

  p <- cpb_add_facet(p, facet, facet_ncol, facet_scales)

  # ylab goes on the subtitle line (see cpb_axis_labs())
  labs <- cpb_axis_labs(title, subtitle, xlab, ylab)
  cpb_wrapper_layout(p +
    ggplot2::labs(
      title = title, subtitle = labs$subtitle, x = labs$x, y = labs$y
    ) +
    cpb_wrapper_theme())
}
