# format.R ----
#
# The fixed CPB figure format: page sizes, margins, the figure top and
# bottom, the legend grid, the footnote and the font sizes. Every
# figure is laid out with these same distances, whatever it shows.

# Page sizes, in cm, and the margins a figure is laid out with
cpb_page_width_cm    <- c(half = 7.5, full = 15.5, small = 6.8)
cpb_page_height_cm   <- c(half = 7.5, full = 7.5, small = 6.8)
# figure edge to the titles, the legend and the axis titles, left and right
cpb_labels_margin_cm <- 0.45
cpb_margin_east_cm   <- 0.635 # figure edge to the plot area, on the right
# tick labels to the plot area: 1.5% of the figure width. The category
# labels of a horizontal chart stand as far from the plot area, and so do the
# bold group names (cpb_group_headings_h())
cpb_y_lab_gap_cm <- function(width_cm) 0.015 * width_cm

# The bold group names of a horizontal chart end at the same place as the
# category labels: at the plot area, less the gap in cm. Each name is a text
# grob in the panel, at the height of its row, in the size of the category
# labels (`axis_text_size`).
# @noRd
cpb_group_headings_h <- function(pos, labels, size_pt = cpb_font_pt) {
  # the gap is that of a half page. cpb_scale_y_lab_gap() sets it for the
  # width the figure is drawn at, which it finds by the mark on the grob
  gap_cm <- cpb_y_lab_gap_cm(cpb_page_width_cm[["half"]])
  lapply(seq_along(pos), function(i) {
    grob <- grid::textGrob(
      labels[i], x = grid::unit(0, "npc") - grid::unit(gap_cm, "cm"),
      hjust = 1, vjust = 0.5,
      gp = grid::gpar(fontface = "bold", fontsize = size_pt,
                      fontfamily = cpb_font_family())
    )
    attr(grob, "cpb_heading") <- TRUE
    ggplot2::annotation_custom(grob, xmin = pos[i], xmax = pos[i],
                               ymin = -Inf, ymax = Inf)
  })
}

# The bold group names of a vertical chart, centred under the category
# labels of their group, in the size of those labels. The names are a text
# layer with its own data, so a faceted chart repeats them in every panel.
# @noRd
cpb_group_headings_v <- function(pos, labels, size_pt = cpb_font_pt) {
  ggplot2::geom_text(
    data = data.frame(x = pos, y = -Inf, label = labels),
    ggplot2::aes(x = .data$x, y = .data$y, label = .data$label),
    hjust = 0.5, vjust = 2.6, fontface = "bold",
    size = size_pt / ggplot2::.pt, family = cpb_font_family(),
    inherit.aes = FALSE
  )
}

# A distance along the category axis, in cm, as category units. The category
# axis is as long as the plot area, which is about 6.0 cm on a vertical half
# page and 5.0 cm on a horizontal one, and `n_units` long: the categories and
# the room at both ends. So the distance is the same for 3 and for 10
# categories. A figure on another page keeps the distance of the half page.
# @noRd
cpb_cat_cm_to_units <- function(cm, n_units, orientation = "vertical") {
  extent <- if (orientation == "horizontal") 5.0 else 6.0
  cm * n_units / extent
}

# The width of a text in cm, as the house font draws it at `size_pt` points.
# This needs no open device. The text is measured at ten times its size, as
# the font engine rounds a width to whole points.
# @noRd
cpb_text_width_cm <- function(text, bold = FALSE, size_pt = cpb_font_pt) {
  if (!length(text)) return(0)
  lines <- unlist(strsplit(as.character(text), "\n", fixed = TRUE))
  w <- systemfonts::shape_string(lines, family = cpb_font_family(),
                                 weight = if (bold) "bold" else "normal",
                                 size = size_pt * 10)
  max(w$metrics$width) / 10 / 72 * 2.54
}

# A bold group name wider than its category labels would stand left of the
# title. This is the overhang in cm, so that the category labels of a
# horizontal chart can be given room for it and the widest name starts where
# the title starts. Zero when the names fit. Names and labels are measured at
# `size_pt`, the size of both.
# @noRd
cpb_heading_overhang_cm <- function(cat_labels, headings,
                                    size_pt = cpb_font_pt) {
  overhang <- cpb_text_width_cm(headings, bold = TRUE, size_pt = size_pt) -
    cpb_text_width_cm(cpb_label_wrap()(cat_labels), size_pt = size_pt)
  if (is.finite(overhang) && overhang > 0) overhang else 0
}

# The figure top, in cm: the plot area starts 1.3 cm below the figure's
# top edge (0.7 cm without a title), with the title centred 0.5 cm
# below that edge and both y-axis titles 0.35 cm above the plot area
cpb_margin_north_cm          <- 1.3  # top edge to the plot area
cpb_margin_north_no_title_cm <- 0.7  # the same, without a title
cpb_title_cm                 <- 0.5  # top edge to the title's centre
cpb_y_title_cm               <- 0.35 # y-axis titles' centre above the plot area

# The figure bottom, in cm below the plot area: the x tick labels, the
# x-title's centre, and the legend grid
cpb_margin_south_no_legend_cm <- 1.25  # plot area to the bottom edge, no legend
cpb_x_lab_gap_cm              <- 0.15  # plot area to the x tick labels
cpb_x_lab_line_cm             <- 0.475 # x tick labels of one line, gap included
cpb_x_lab_legend_gap_cm       <- 0.18  # x tick labels to legend keys, at least
cpb_x_title_cm                <- 0.6   # plot area to the x-title's centre
cpb_x_lab_group_cm            <- 0.5   # tick marks to the group names' centre
cpb_legend_symbol_txt_cm <- 0.15  # legend symbol to its label
cpb_legend_column_cm     <- 0.375 # between two legend columns
cpb_legend_per_column    <- 3     # legend items per column, at most

# The legend spacing, chosen with a wrapper's `legend_spacing`:
# - "standard" (default): a fixed 2.3 cm
#   below the plot area, the first legend row centred 1.3 cm above the
#   bottom edge (legend_y), rows 0.315 cm apart, 3 per column; 1.25 cm
#   without a legend.
# - "compact", as in "Zicht op zzp'ers" (2025): the first row centred
#   0.8 cm below the plot area, rows 0.355 cm apart, and the plot area
#   1.6 cm above the bottom edge -- 1.8 cm when the legend needs its
#   third row, whose centre then sits 0.29 cm above the bottom edge.
# `top` is the plot area to the first row's centre, `line` one row's
# height, `south` the plot area to the bottom edge for 1, 2 and 3 rows.
cpb_legend_spacings <- list(
  standard = list(top = 2.3 - 1.3, line = 0.315,
                  south = rep(2.3, 3)),
  compact = list(top = 0.8, line = 0.355,
                 south = pmax(1.6, 0.8 + (0:2) * 0.355 + 0.29))
)
# A number reserves the compact room of that many legend rows (0 to 3),
# with or without a legend, so figures set to the same number get plot
# areas that line up. 0 is the room of a figure without a legend.
cpb_legend_spacing_arg <- function(legend_spacing) {
  if (is.numeric(legend_spacing)) {
    if (length(legend_spacing) != 1 || is.na(legend_spacing) ||
          !legend_spacing %in% 0:cpb_legend_per_column) {
      stop("`legend_spacing` must be \"standard\", \"compact\" or a ",
           "number of legend rows from 0 to ", cpb_legend_per_column, ".",
           call. = FALSE)
    }
    return(as.integer(legend_spacing))
  }
  match.arg(legend_spacing, names(cpb_legend_spacings))
}
cpb_legend_symbol_cm <- function(line) {
  c(width = 0.3, height = 0.8 * line)
}
# The footnote a ggplot2 caption is drawn as: right-aligned, centred
# just above the figure's bottom edge, italic
cpb_footnote_cm   <- c(x = 0.25, y = 0.15) # from the right and bottom edges
cpb_footnote_size <- 0.85                  # as a share of the base font size

# The fixed font sizes, in points: never shrunk to fit
cpb_font_pt  <- 7 # all text except the title
cpb_title_pt <- 9 # the title

cpb_cm_to_in <- function(cm) cm / 2.54
cpb_in_to_cm <- function(inches) inches * 2.54
