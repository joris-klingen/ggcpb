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
# tick labels to the plot area: 1.5% of the figure width
cpb_y_lab_gap_cm <- function(width_cm) 0.015 * width_cm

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
cpb_x_lab_legend_gap_cm       <- 0.18  # x tick labels to the legend keys, at least
cpb_x_title_cm                <- 0.6   # plot area to the x-title's centre
cpb_x_lab_group_cm            <- 0.5   # tick marks to the group names' centre
cpb_legend_symbol_txt_cm <- 0.15  # legend symbol to its label
cpb_legend_column_cm     <- 0.375 # between two legend columns
cpb_legend_per_column    <- 3     # legend items per column, at most

# The legend spacing, chosen with a wrapper's `legend_spacing`:
# - "nicerplot" (default), nicerplot's own defaults: a fixed 2.3 cm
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
  nicerplot = list(top = 2.3 - 1.3, line = 0.315,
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
      stop("`legend_spacing` must be \"nicerplot\", \"compact\" or a ",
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
