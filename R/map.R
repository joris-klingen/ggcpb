# map.R ----
#
# Choropleth maps of the Netherlands on the bundled generalised
# CBS/Kadaster boundaries (via cartomap.github.io/nl, EPSG:28992;
# rebuilt with tools/fetch_nl_geo.R). Regions are separated by thin
# seams in the plot background colour, and the legend sits inside the
# panel at top-left, in the empty North Sea corner of the country.

.ggcpb_geo_env <- new.env(parent = emptyenv())

#' Boundaries of the Netherlands at three administrative levels
#'
#' Returns the bundled generalised boundaries (source: CBS/Kadaster via
#' cartomap, 2025; Rijksdriehoek coordinates, EPSG:28992) as a flat
#' polygon table ready for [ggplot2::geom_polygon()]: one row per
#' vertex with the region `code` (CBS "statcode", e.g. `"GM0014"`,
#' `"CR01"`, `"PV20"`) and `name`, plus `part` (polygon-part id, use as
#' `group`) and `ring` (ring id within the part, use as `subgroup`;
#' rings after the first are holes).
#'
#' @param level One of `"gemeente"` (municipalities, default),
#'   `"corop"` (COROP regions) or `"provincie"` (provinces).
#' @return A data.frame with columns `code`, `name`, `part`, `ring`,
#'   `x`, `y`.
#' @examples
#' nl <- cpb_nl_geo("provincie")
#' head(nl)
#' @importFrom rlang .data
#' @export
cpb_nl_geo <- function(level = c("gemeente", "corop", "provincie")) {
  level <- match.arg(level)
  if (is.null(.ggcpb_geo_env$geo)) {
    path <- system.file("extdata", "nl_geo.rds", package = "ggcpb")
    if (!nzchar(path)) {
      stop("the bundled boundary data (inst/extdata/nl_geo.rds) is missing; ",
           "rebuild it with tools/fetch_nl_geo.R.", call. = FALSE)
    }
    .ggcpb_geo_env$geo <- readRDS(path)
  }
  .ggcpb_geo_env$geo[[level]]
}

#' A CPB-styled choropleth map of the Netherlands
#'
#' Draws one value per Dutch municipality, COROP region or province on
#' the bundled generalised boundaries. Regions are joined to `data` by
#' CBS code (`"GM0014"`, `"CR01"`, `"PV20"`) or by name -- whichever
#' matches the `region` column best -- and filled with the CPB
#' sequential gradient (numeric values) or a discrete CPB palette.
#' Regions are separated by thin background-colour seams, and the
#' legend sits inside the panel at top-left (the empty North Sea
#' corner). Returns a real ggplot object that can be extended with `+`.
#'
#' @param data A data.frame or data.table with one row per region.
#' @param region Column (tidy eval) identifying the region, as CBS
#'   statcode or as name.
#' @param value Column (tidy eval) with the value to fill by. Numeric
#'   values get [scale_fill_cpb_c()]; discrete values get the discrete
#'   CPB palette.
#' @param level One of `"gemeente"` (default), `"corop"` or
#'   `"provincie"`; must match the regions in `data`.
#' @param border_colour Border colour between regions; defaults to the
#'   CPB background colour, a soft seam (on a classed or continuous
#'   fill neighbouring classes already differ, so this is enough). Pass
#'   `"white"` for more contrast, e.g. on a two-class discrete map.
#' @param border_linewidth Border line width; defaults to `0.15`, a
#'   thin seam that keeps adjacent regions legible without outlines.
#' @param palette CPB palette for a *discrete* `value` column; one of
#'   `"qualitative"`, `"discr"`, `"sequential"` (pink ramp), or
#'   `"blues"` (blue ramp -- the usual choice for classed maps), or
#'   `"extended"` (22 categorical colours), or `"kansrijk"` (8 colours).
#'   The default `NULL` chooses: `"sequential"` for ordered classes (an
#'   ordered factor, as [cpb_cut()] makes) and `"qualitative"` for other
#'   categories, as in the other figures.
#' @param colour_index Which house colours the series get. Either a vector
#'   of palette positions -- `c(2, 5, 6)`, forwarded to
#'   [scale_fill_cpb_manual()] -- or a keyword naming a palette:
#'   `"discrete"` for the qualitative house palette (blue, magenta,
#'   taupe, ...) and `"continuous"` for the sequential ramp. `NULL`
#'   (default) uses `palette`. A keyword and a non-matching `palette` are a
#'   conflict and raise an error, since both set the same thing.
#' @param reverse For a numeric `value` column: reverse the sequential
#'   gradient (passed to [scale_fill_cpb_c()]).
#' @param na_fill Fill for regions without a value in `data`. `NULL`
#'   (default) leaves them unfilled and out of the legend. A colour, or a
#'   position in the house palette such as `4`, fills them and adds a legend
#'   key "Geen gegevens" ("No data" in the English style). A colourbar has
#'   no key for it.
#' @param legend Legend placement. `"topleft"` (default) puts the
#'   legend inside the panel at top-left -- in the empty North Sea
#'   corner of the Netherlands -- as a vertical block. Any other value
#'   (e.g. `"bottom"`, `"none"`) is forwarded to [theme_cpb()].
#' @param flush_legend Anchor a `"bottom"` legend flush bottom-left, as
#'   in the other wrappers. Ignored when `legend = "topleft"`.
#' @param reverse_legend,legend_ncol,legend_nrow For a discrete `value`:
#'   reverse the legend order, or lay it out in that many columns or
#'   rows, as in [cpb_col()]. A numeric `value` has a colourbar instead,
#'   reversed with `reverse`. The default `NULL` of `reverse_legend`
#'   chooses: classes on a ramp (`palette = "sequential"` or `"blues"`)
#'   in a vertical legend (`legend = "topleft"`, `"left"` or `"right"`) run
#'   from high at the top to low at the bottom, like a colourbar. Every other
#'   legend keeps the order of the classes. `TRUE` or `FALSE` overrules this.
#' @param title,subtitle Plot title/subtitle. As elsewhere, `ylab` does
#'   not exist here: use `subtitle` for the unit caption.
#' @param legend_title Legend title. Defaults to `NULL` (no title).
#' @param style Number format of a numeric legend: `"dutch"` (default,
#'   `,` decimal) or `"english"` (`.` decimal). Taken from
#'   `getOption("ggcpb.style")`, as in the other charts.
#' @param ... Further arguments passed to [ggplot2::geom_polygon()].
#' @return A `ggplot` object.
#' @examples
#' df <- data.frame(prov = c("Groningen", "Friesland", "Drenthe"),
#'                  waarde = c(1.2, 3.4, 2.1))
#' cpb_map(df, region = prov, value = waarde, level = "provincie",
#'         title = "Voorbeeld", subtitle = "waarde")
#' @export
cpb_map <- function(data, region, value,
                    level = c("gemeente", "corop", "provincie"),
                    border_colour = NULL,
                    border_linewidth = 0.15,
                    palette = NULL,
                    colour_index = NULL,
                    reverse = FALSE,
                    na_fill = NULL,
                    legend = "topleft",
                    flush_legend = TRUE,
                    reverse_legend = NULL,
                    legend_ncol = NULL,
                    legend_nrow = NULL,
                    title = NULL,
                    subtitle = NULL,
                    legend_title = NULL,
                    style = getOption("ggcpb.style", "dutch"),
                    ...) {
  region <- rlang::enquo(region)
  value <- rlang::enquo(value)
  vals <- rlang::eval_tidy(value, data)
  # Numbers and ordered classes, such as those of cpb_cut(), need a ramp.
  # Other categories get the house colours, as in the other figures.
  palette_supplied <- !is.null(palette)
  if (!palette_supplied) {
    palette <- if (is.numeric(vals) || is.ordered(vals)) {
      "sequential"
    } else {
      "qualitative"
    }
  }
  .cpb_idx <- cpb_resolve_index(colour_index, palette, palette_supplied,
                                "colour_index")
  index <- .cpb_idx$index
  palette <- .cpb_idx$palette
  style <- match.arg(style, c("dutch", "english"))
  level <- match.arg(level)

  geo <- cpb_nl_geo(level)
  keys <- as.character(rlang::eval_tidy(region, data))

  # Classes on a colour ramp read from high at the top to low at the bottom
  # in a vertical legend, like a colourbar. Other legends keep the order of
  # the classes. An explicit reverse_legend always wins.
  if (is.null(reverse_legend)) {
    vertical <- is.character(legend) && length(legend) == 1L &&
      legend %in% c("topleft", "left", "right")
    reverse_legend <- !is.numeric(vals) && vertical &&
      palette %in% c("sequential", "blues")
  }

  # join by code or by name, whichever matches more regions
  by_code <- mean(keys %in% geo$code)
  by_name <- mean(keys %in% geo$name)
  geo_key <- if (by_code >= by_name) geo$code else geo$name
  unmatched <- setdiff(keys, geo_key)
  if (length(unmatched)) {
    warning("ggcpb: ", length(unmatched),
            " region(s) in `data` not found on the ",
            level, " map (", paste(utils::head(unmatched, 5), collapse = ", "),
            if (length(unmatched) > 5) ", ..." else "",
            "); check the level and the region codes/names.", call. = FALSE)
  }
  if (anyDuplicated(keys)) {
    stop("`data` must have exactly one row per region; duplicated: ",
         paste(utils::head(unique(keys[duplicated(keys)]), 5), collapse = ", "),
         call. = FALSE)
  }
  geo$cpb__value <- vals[match(geo_key, keys)]

  tokens <- cpb_tokens()
  # thin seams in the plot background colour separate the regions; on a
  # classed/continuous fill neighbouring classes already differ, so a
  # soft seam is enough. Pass border_colour = "white" for more contrast.
  if (is.null(border_colour)) border_colour <- tokens$bg
  # no na_fill: regions without a value stay unfilled and get no legend
  # key; with one, they are filled and the key says so
  na_args <- list(na.value = NA, na.translate = FALSE)
  if (!is.null(na_fill)) {
    if (grepl("^[0-9]+$", as.character(na_fill))) {
      # a palette position, as in colour_index
      na_fill <- unname(cpb_cols(as.integer(na_fill)))
    }
    no_data <- if (style == "english") "No data" else "Geen gegevens"
    na_args <- list(
      na.value = na_fill,
      labels = function(x) ifelse(is.na(x), no_data, x)
    )
  }

  # the legend sits inside the panel, top-left, by default -- the empty
  # North Sea corner of the Netherlands leaves room for it there
  inside <- identical(legend, "topleft")

  p <- ggplot2::ggplot(geo, ggplot2::aes(
    x = .data$x, y = .data$y, group = .data$part, subgroup = .data$ring,
    fill = .data$cpb__value
  )) +
    ggplot2::geom_polygon(colour = border_colour,
                          linewidth = border_linewidth, ...) +
    # Rijksdriehoek coordinates are metres: equal scales, no projection
    ggplot2::coord_fixed(ratio = 1)

  # reversed keys: the classes from last to first, the colours stay with
  # their class
  break_args <- if (isTRUE(reverse_legend) && !is.numeric(vals)) {
    # NA stays in the breaks, last, when regions without data get a key
    list(breaks = c(rev(levels(factor(vals))),
                    if (!is.null(na_fill)) NA))
  } else {
    list()
  }
  # a numeric colour bar runs between two labelled round values
  bar_breaks <- if (is.numeric(vals)) cpb_bar_breaks(vals)
  p <- p + if (is.numeric(vals)) {
    scale_fill_cpb_c(reverse = reverse, na.value = na_args$na.value,
                     limits = range(bar_breaks), breaks = bar_breaks,
                     labels = label_number_nl(style = style))
  } else if (!is.null(index)) {
    do.call(scale_fill_cpb_manual,
            c(list(index = index, palette = palette), na_args, break_args))
  } else {
    do.call(scale_fill_cpb_d, c(list(palette = palette), na_args,
                                break_args))
  }
  if (!is.numeric(vals)) {
    # the order of the keys is set by the breaks above, so the key for
    # regions without data stays last. guide_legend(reverse) would move it
    # to the top.
    p <- cpb_add_legend_guide(p, "fill", FALSE, legend_ncol, legend_nrow)
  }
  if (is.numeric(vals)) {
    # a compact colourbar, thin like the legend keys; vertical when the
    # legend sits inside top-left, horizontal along the bottom otherwise
    p <- p + ggplot2::guides(fill = ggplot2::guide_colourbar(
      direction = if (inside) "vertical" else "horizontal",
      theme = ggplot2::theme(
        legend.key.height = grid::unit(if (inside) 2.4 else 0.25, "cm"),
        legend.key.width  = grid::unit(if (inside) 0.30 else 2.8, "cm")
      )
    ))
  }

  p <- p +
    ggplot2::labs(title = title, subtitle = subtitle, fill = legend_title) +
    theme_cpb(grid = "none", ticks = FALSE,
              legend = if (inside) "bottom" else legend,
              flush_legend = if (inside) FALSE else flush_legend) +
    ggplot2::theme(
      axis.text  = ggplot2::element_blank(),
      axis.title = ggplot2::element_blank(),
      axis.line  = ggplot2::element_blank(),
      axis.ticks = ggplot2::element_blank()
    )

  if (inside) {
    p <- p + ggplot2::theme(
      legend.position        = "inside",
      legend.position.inside = c(0, 0.98),
      legend.justification   = c(0, 1),
      legend.direction       = "vertical"
    )
  }

  # coord_fixed(1) locks the panel to the boundaries' true (metres)
  # aspect ratio; save_cpb() reads this back to size the panel itself
  # to that ratio (rather than the panel sitting undersized inside a
  # taller/wider page, leaving blank background above/below or beside
  # it) unless the caller asks for an explicit height of their own.
  attr(p, "cpb_map_aspect") <- diff(range(geo$y)) / diff(range(geo$x))
  # print.cpb_plot() (see save.R) warns, once, that a bare print()
  # shows this approximately rather than exactly -- only save_cpb()
  # reads the attribute above
  class(p) <- union("cpb_plot", class(p))
  ggplot2::set_last_plot(p)
  p
}
