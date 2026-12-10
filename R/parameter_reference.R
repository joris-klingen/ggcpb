# The parameter reference behind Table A1 of the Excel vignette.
#
# The reference is built from the formals of the cpb_*() wrappers plus the
# texts in this file, so it follows every change of an argument. Each text is
# kept once per parameter name, because a name means the same thing in every
# plot type that has it.

# The example of a parameter that takes a column name. It is a plausible,
# generic column name, because the real one depends on the dataset.
param_ref_column_examples <- c(
  x       = "year",
  y       = "purchasing_power",
  fill    = "group",
  colour  = "group",
  group   = "sector",
  facet   = "region",
  sec_y   = "unemployment",
  extra_y  = "total",
  bar_end_label = "share",
  value_labels = "number",
  label   = "name",
  lower   = "lower_bound",
  upper   = "upper_bound",
  ymin    = "lower_bound",
  ymax    = "upper_bound",
  mean    = "mean",
  p5      = "p5",
  p25     = "p25",
  p50     = "p50",
  p75     = "p75",
  p95     = "p95",
  region  = "code",
  value   = "share"
)

# The example of a parameter that takes a value and has NULL as its
# default. A parameter with a number, TRUE/FALSE or a set of choices as its
# default uses that default as its example.
param_ref_literal_examples <- c(
  title            = "Title of the figure",
  subtitle         = "subtitle (replaces the default unit above the figure)",
  xlab             = "unit below the x-axis",
  ylab             = "% change",
  legend_title     = "Legend",
  fill_colour      = "#005faf",
  line_colour      = "#005faf",
  symbol_colour    = "#e6006e",
  sec_colour       = "#e6006e",
  sec_legend_label = "name of the second series",
  extra_y_legend_label = "name of the line",
  extra_y_colour    = "#e6006e",
  extra_y_symbol    = "dot-line",
  value_labels_colour = "white",
  bar_end_label_symbol = "%",
  sec_ylab         = "unit of the secondary axis",
  sec_limits       = "0;100",
  sec_linewidth    = "0.55",
  sec_accuracy     = "0.1",
  value_accuracy   = "0.1",
  value_breaks     = "0;25;50;75;100",
  value_limits     = "0;100",
  x_lim            = "2015;2025",
  x_acc            = "5",
  facet_labels     = "FALSE",
  bold_zero        = "FALSE",
  outline                  = "white",
  grid_colour              = "white",
  grid_linewidth           = "0.8",
  panel_fill               = "#eef8ff",
  zero_indicator_linewidth = "2",
  group_gap                = "0.8",
  forecast_from       = "2025",
  legend_ncol      = "2",
  facet_ncol       = "2",
  bins             = "30",
  binwidth         = "5",
  width            = "0.75",
  box_labels       = "TRUE",
  dot_labels       = "p5:bottom 5%;p95:top 5%",
  zeroline         = "TRUE",
  ticks            = "TRUE",
  colour_index     = "`2;6`, `siren;cold_turkey`, `continuous`",
  x_labels         = "`euro`, `number`, `pct` or labels such as `a;b;c`",
  sec_axis_labels  = "`pct`, `number`, `euro` or labels such as `a;b;c`",
  border_colour    = "white",
  na_fill          = "`4`, `lightgrey`",
  label_colour     = "white",
  value_axis       = "bottom",
  sec_at           = "0;50;100",
  legend_nrow      = "2",
  reverse_legend   = "TRUE",
  legend_spacing   = "compact",
  x_lim_follow_data = "TRUE",
  panel_size       = "1.8",
  zero_indicator   = "TRUE",
  ylab_position    = "left",
  line_label       = "inflatie",
  band_labels      = paste("5-95ste percentiel", "20-80ste percentiel",
                           "35-65ste percentiel", sep = ";"),
  band_colours     = "#87d2ff;#00aeef;#005faf"
)

# A short description per parameter, in plain language. Every parameter of
# every plot type has one, and parameter_reference() stops at a missing
# one.
param_ref_descriptions <- c(
  data = paste0(
    "Excel workflow: CSV file in the data folder. Leave blank for ",
    "data.csv. Write a;b for one figure per dataset."
  ),
  page = paste0(
    "The width of the saved figure: half is 7.5 cm, full is 15.5 cm and ",
    "small is 6.8 cm."
  ),
  height = paste0(
    "The height of the saved figure in cm. Blank gives the standard height."
  ),
  preset = paste0(
    "The height of the figure. `report` is 7.5 cm (6.8 cm for `small`), ",
    "`presentation` is 6.35 cm and `map` is as tall as the map needs."
  ),
  dpi = "The sharpness of the saved image, in dots per inch.",
  lock = paste0(
    "TRUE stops with a message when the title or legend is wider than the ",
    "page. FALSE saves the figure anyway."
  ),
  cut = paste0(
    "Cuts the numbers of the colour column into classes. The values are the ",
    "class limits."
  ),
  cut_labels = "How the class limits are written in the legend.",
  x = "The column with the categories or numbers on the x-axis.",
  y = "The column with the values.",
  fill = "The column that splits the bars or areas into colours.",
  fill_colour = paste0(
    "One colour for all bars or areas. It is used when `fill` is not ",
    "set."
  ),
  group = "The column that splits the data into groups.",
  group_gap = "The space between the groups, in bar widths.",
  group_cat_gap = paste0(
    "The distance in rows between the categories inside a group. The first ",
    "category stands 0.7 rows below its group name."
  ),
  position = paste0(
    "How bars of one category are placed: next to each other ",
    "(`dodge`), on top of each other (`stack`) or as shares of 100% ",
    "(`fill`)."
  ),
  orientation = "Draws the figure upright (vertical) or turned (horizontal).",
  sec_y = paste0(
    "The column drawn on a secondary axis. Write a;b for several columns, ",
    "each drawn on that axis."
  ),
  extra_y = paste0(
    "The column drawn as a line on the same axis as the columns, such as a ",
    "total. It takes the next colour. Write a;b for several columns, one ",
    "line each."
  ),
  extra_y_legend_label = "The name of the line of extra_y in the legend.",
  extra_y_symbol = paste0(
    "How extra_y is drawn: `line`, `dot` (points only) or `dot-line` (a ",
    "line with points)."
  ),
  extra_y_colour = paste0(
    "The colour of the line of extra_y. Blank takes the next colour of the ",
    "series."
  ),
  sec_type = paste0(
    "How the second series is drawn: `line`, `point` or `col`. With several ",
    "columns in sec_y, write one value for each, such as col;line."
  ),
  sec_limits = "The lowest and highest value of the secondary axis.",
  sec_legend_label = "The name of the second series in the legend.",
  sec_ylab = "The unit above the secondary axis.",
  sec_colour = "The colour of the second series.",
  sec_linewidth = "The line width of the second series.",
  sec_points = "TRUE adds points to the second series when it is a line.",
  sec_symbol_size = "The size of the points of the second series.",
  sec_col_width = "The width of the bars of the second series.",
  sec_accuracy = paste0(
    "The rounding of the numbers on the secondary axis. 0.001 gives ",
    "three decimals."
  ),
  sec_scale_auto = paste0(
    "TRUE chooses the secondary axis automatically, so its ticks line ",
    "up with the gridlines of the value axis."
  ),
  sec_at = "The values at which the secondary axis is labelled.",
  sec_axis_labels = paste0(
    "How the numbers on the secondary axis are written, or your own ",
    "labels. With a;b;c the ticks get the labels a, b and c, so use as ",
    "many labels as ticks (see sec_at)."
  ),
  palette = paste0(
    "The colour set used for the categories. `kansrijk` is a nominal palette. ",
    "`extended` is for testing only, not ",
    "for publication. In map a blank chooses: sequential for the classes ",
    "of `cut`, qualitative for other categories."
  ),
  colour_index = paste0(
    "Which house colours to use, by number or by name. The first is for ",
    "the first category. The names are in `cpb_cols()`, for example ",
    "`siren`. `continuous` gives a ramp from light to dark, for ordered ",
    "classes."
  ),
  pct_axis = "TRUE writes the values on the axis as percentages.",
  value_accuracy = paste0(
    "The rounding of the numbers on the value axis, such as 0.1."
  ),
  value_breaks = "The values at which the value axis is labelled.",
  value_limits = paste0(
    "The lowest and highest value of the value axis. Note: if ",
    "value_crop is not TRUE, the axis widens when the data runs past ",
    "these limits."
  ),
  value_crop = paste0(
    "TRUE cuts off the data outside the value limits, with a warning."
  ),
  value_labels = paste0(
    "The column printed inside each bar, such as y itself or a column with ",
    "numbers or text. Numbers get the style of the figure, text is printed ",
    "as it is. Blank prints no labels."
  ),
  value_labels_colour = "The colour of the value labels.",
  bar_end_label = paste0(
    "The column printed in bold at the end of each bar, such as a share."
  ),
  bar_end_label_symbol = paste0(
    "The symbol after (`%`) or before (`euro`) the numbers of bar_end_label. ",
    "Blank prints no symbol."
  ),
  x_lim = "The first and last value shown on the x-axis.",
  x_lim_follow_data = paste0(
    "TRUE lets the x-axis follow the data when it runs past x_lim."
  ),
  x_acc = paste0(
    "The step between the ticks of a numeric x-axis, such as 5 for the ",
    "labels 2000, 2005, 2010."
  ),
  x_ticks_ends = "TRUE also labels the first and last month of a monthly axis.",
  forecast_from = paste0(
    "The x value where the forecast starts. Everything after it is shaded."
  ),
  forecast_label = "The word shown in the forecast area.",
  reverse_legend = paste0(
     "TRUE reverses the order of the legend and FALSE keeps it. By default ",
    "the legend lists the series in their original order. In cpb_map you ",
    "can leave it empty. Then cpb_map decides. With the palette sequential ",
    "or blues and a vertical legend, the classes run from high at the top ",
    "to low at the bottom. Classes made with cut get the palette ",
    "sequential by default. Text classes get qualitative unless you set ",
    "the palette yourself."
  ),
  legend_ncol = "The number of columns of the legend.",
  legend_nrow = "The number of rows of the legend.",
  legend_spacing = paste0(
    "The room for a bottom legend: standard (2.3 cm below ",
    "the plot area) or compact (1.6 cm, 1.8 cm for 3 legend rows). A number ",
    "from 0 to 3 keeps the compact room of that many legend rows, with ",
    "or without a legend, so figures side by side with the same number ",
    "line up."
  ),
  facet = paste0(
    "The column that splits the figure into panels. The number of ",
    "panels equals the unique values of that column."
  ),
  facet_ncol = "The maximum number of panels next to each other per row.",
  facet_scales = paste0(
    "Whether the panels share their axes (fixed) or each have their own ",
    "(free)."
  ),
  facet_labels = paste0(
    "Blank shows the category labels once, at the left of each row of ",
    "panels, when every panel has the same categories. TRUE always does, ",
    "FALSE shows them in every panel."
  ),
  bold_zero = paste0(
    "TRUE (default) prints the tick label 0 of the value axis in bold when ",
    "there is a tick at zero. FALSE keeps every tick label in the usual type."
  ),
  legend = "Where the legend is placed. none removes it.",
  zeroline = paste0(
    "TRUE draws a line at zero. Blank draws it only when zero is on the ",
    "axis."
  ),
  minor = "TRUE adds small ticks between the labels.",
  ticks = "TRUE draws ticks on the axis.",
  flush_legend = "TRUE places the legend at the left edge of the figure.",
  axis_text_size = "The size of the axis text, in points.",
  grid_colour = "The colour of the grid lines.",
  grid_linewidth = "The width of the grid lines.",
  title = "The title above the figure.",
  subtitle = "The text under the title. It replaces the unit.",
  xlab = "The text next to the x-axis.",
  ylab = "The unit above the value axis.",
  legend_title = "The title of the legend.",
  style = paste0(
    "The language of the figure: dutch or english. It sets the number ",
    "format (1.000,5 or 1,000.5), the forecast label (raming or ",
    "forecast), the axis names in the legend (linkeras and rechteras, ",
    "or left axis and right axis) and the class labels of cut."
  ),
  colour = "The column that gives lines or points their colour.",
  line_colour = paste0(
    "One colour for the whole line. In line it is used when `colour` is ",
    "not set."
  ),


  linewidth = "The width of the line.",
  points = "TRUE adds points to the line.",
  symbol_size = "The size of the points.",
  ymin = "The column with the lower end of an uncertainty band.",
  ymax = "The column with the upper end of an uncertainty band.",
  p5 = "The column with the 5th percentile, the lower whisker.",
  p25 = "The column with the 25th percentile, the bottom of the box.",
  p50 = "The column with the median, the line in the box.",
  p75 = "The column with the 75th percentile, the top of the box.",
  p95 = "The column with the 95th percentile, the upper whisker.",
  mean = "The column with the mean, drawn as a diamond.",
  box_style = "The look of the boxes.",
  dot_labels = "Names for the dots of the dot style, as name:text pairs.",
  box_labels = "TRUE prints the values of the box.",
  label_accuracy = paste0(
    "The rounding of the printed percentages. 0.01 allows for two ",
    "decimals."
  ),
  width = "The width of the bars or boxes, as a share of the space.",
  value_axis = "Whether the value axis is at the bottom or at the top.",
  lower = paste0(
    "The column with the lower bound of the interval. In fan the columns ",
    "of the bands from the outer band in, such as p5;p20;p35."
  ),
  upper = paste0(
    "The column with the upper bound of the interval. In fan the columns ",
    "of the bands from the outer band in, such as p95;p80;p65."
  ),
  line_label = paste0(
    "The name of the line in the legend. Blank uses the column name."
  ),
  band_labels = paste0(
    "The names of the bands in the legend, from the outer band in. Blank ",
    "names each band after its columns."
  ),
  band_colours = paste0(
    "The colours of the bands, from the outer band in. Blank gives light ",
    "blue, blue and dark blue."
  ),
  symbol_colour = "The colour of the dots.",
  cap_width = "The width of the end caps of the interval.",
  x_labels = paste0(
    "How the numbers on the x-axis are written, or your own labels. ",
    "With a;b;c the ticks get the labels a, b and c, so use as many ",
    "labels as ticks."
  ),
  binwidth = "The width of one bin of the histogram.",
  bins = "The number of bins.",
  outline = "The colour of the line around the bars.",
  label = "The column with the text of each slice.",
  wedge_labels = "TRUE prints the value on each slice.",
  label_style = paste0(
    "Prints the label inside the slice (wedge) or outside with a line ",
    "(leader)."
  ),
  label_colour = "The colour of the labels in the slices.",
  leader_length = "The length of the lines to the labels.",
  legend_pct = "TRUE adds the percentage to each name in the legend.",
  ring_width = "The thickness of the ring, as a share of the radius.",
  panel_size = paste0(
    "The size of the figure area in inches. It keeps the ring the same ",
    "size."
  ),
  region = paste0(
    "The column with the codes of the municipalities, COROP regions or ",
    "provinces."
  ),
  value = "The column with the values that give the regions their colour.",
  level = "The kind of regions on the map.",
  border_colour = "The colour of the region borders.",
  border_linewidth = "The width of the region borders.",
  reverse = paste0(
    "TRUE reverses the colours of the gradient of a numeric `value` ",
    "column."
  ),
  na_fill = paste0(
    "The colour of regions without a value. Blank leaves them unfilled and ",
    "out of the legend. A number is a position in the house colours, a ",
    "colour name or hexadecimal code works too. The legend then names them ",
    "Geen gegevens, or No data in the English style."
  ),
  panel_fill = "The colour behind the figure.",
  value_axis_linewidth = "The width of the line of the value axis.",
  zero_indicator = "TRUE draws a thick white line at zero behind the data.",
  zero_indicator_linewidth = "The width of the white zero line.",
  ylab_position = "Where the unit is placed: left, middle or right."
)

# The values to choose from, for a parameter that takes one of a few words.
# They are shown as the example. A parameter with a vector of choices as its
# default (position, orientation, ...) takes its choices from the formals.
param_ref_choices <- list(
  page = c("half", "full", "small"),
  preset = c("report", "presentation", "map"),
  cut_labels = c("number", "euro", "pct"),
  palette = c("qualitative", "sequential", "blues", "extended",
              "kansrijk"),
  legend = c("bottom", "right", "left", "top", "none"),
  legend_spacing = c("standard", "compact"),
  facet_scales = c("fixed", "free", "free_x", "free_y"),
  style = c("dutch", "english"),
  ylab_position = c("left", "middle", "right")
)

# Writes c("a", "b", "c") as `a`, `b` or `c`.
param_ref_choice_text <- function(x) {
  q <- paste0("`", x, "`")
  if (length(x) == 1) return(q)
  paste0(paste(q[-length(q)], collapse = ", "), " or ", q[length(q)])
}

# Parameters read by the import itself, the same for every plot type:
# how the figure is saved, and the classes of `cut`. The defaults of the
# save parameters come from the formals of save_cpb() in
# parameter_reference(), the defaults of `cut` and `cut_labels` are here.
param_ref_import_rows <- data.frame(
  param = c("page", "height", "preset", "dpi", "lock", "cut", "cut_labels"),
  default = c(NA, NA, NA, NA, NA, "", "number"),
  example = c(param_ref_choice_text(param_ref_choices$page), "10",
              param_ref_choice_text(param_ref_choices$preset), "800", "FALSE",
              "0;20;40;Inf",
              param_ref_choice_text(param_ref_choices$cut_labels)),
  stringsAsFactors = FALSE
)

# The default of one argument as text, with its kind.
param_ref_default <- function(val) {
  # A default getOption("ggcpb.x", fallback) shows its fallback, the same in
  # every session.
  if (is.call(val) && identical(val[[1]], as.name("getOption")) &&
      length(val) == 3) {
    val <- val[[3]]
  }
  if (is.symbol(val) && identical(as.character(val), "")) {
    return(list(kind = "required", text = "(required)", is_blank = FALSE))
  }
  if (is.null(val)) {
    return(list(kind = "blank", text = "", is_blank = TRUE))
  }
  # A call such as c("stack", "dodge", "fill") gives its choices. A
  # reference to another argument, such as sec_symbol_size = symbol_size,
  # gives its source text.
  evaluated <- tryCatch(eval(val), error = function(e) NULL)
  if (is.character(evaluated) && length(evaluated) > 1) {
    return(list(
      kind = "enum",
      text = evaluated[[1]], choices = evaluated,
      is_blank = FALSE
    ))
  }
  text <- if (is.character(evaluated) && length(evaluated) == 1) {
    evaluated
  } else if (!is.null(evaluated) && length(evaluated) == 1) {
    format(evaluated)
  } else {
    paste(deparse(val), collapse = " ")
  }
  list(kind = "literal", text = text, is_blank = !nzchar(text))
}


# Examples of the columns of fan, which take several columns
param_ref_fan_examples <- c(lower = "p5;p20;p35", upper = "p95;p80;p65")

# One row per plot type and parameter, with the columns plot_type, param,
# kind, default, example and description.
parameter_reference <- function() {
  plot_types <- names(cpb_import_col_args)
  import_rows <- param_ref_import_rows
  save_formals <- formals(save_cpb)
  is_save <- import_rows$param %in% names(save_formals)
  import_rows$default[is_save] <- vapply(
    import_rows$param[is_save],
    function(nm) param_ref_default(save_formals[[nm]])$text,
    character(1)
  )
  rows <- list()
  for (pt in plot_types) {
    fn <- get(paste0("cpb_", pt), mode = "function")
    f <- formals(fn)
    col_args <- cpb_import_col_args[[pt]]
    for (nm in names(f)) {
      if (nm == "...") next
      if (nm == "data") {
        # The classes of `cut` need a fill, colour or value column, which a
        # fan chart has not
        import_pt <- if (pt == "fan") {
          import_rows[!import_rows$param %in% c("cut", "cut_labels"), ]
        } else {
          import_rows
        }
        # In a CSV `data` holds the dataset file name(s) in the data folder,
        # so it takes a value here
        rows[[length(rows) + 1]] <- data.frame(
          plot_type = pt, param = "data", kind = "literal",
          default = "data", example = "koopkracht",
          description = unname(param_ref_descriptions["data"]),
          stringsAsFactors = FALSE
        )
        rows[[length(rows) + 1]] <- data.frame(
          plot_type = pt, import_pt[, "param", drop = FALSE],
          kind = "literal", import_pt[, c("default", "example")],
          description = unname(
            param_ref_descriptions[import_pt$param]
          ),
          stringsAsFactors = FALSE
        )
        next
      }
      is_column <- nm %in% col_args
      default <- param_ref_default(f[[nm]])

      own_choices <- if (!is.null(default$choices)) default$choices else
        param_ref_choices[[nm]]
      example <- if (is_column) {
        unname(param_ref_column_examples[nm])
      } else if (!is.null(own_choices)) {
        param_ref_choice_text(own_choices)
      } else if (default$kind %in% c("literal", "enum") && !default$is_blank) {
        default$text
      } else {
        unname(param_ref_literal_examples[nm])
      }
      if (pt == "fan" && nm %in% names(param_ref_fan_examples)) {
        example <- param_ref_fan_examples[[nm]]
      }
      if (is.na(example)) example <- ""

      rows[[length(rows) + 1]] <- data.frame(
        plot_type = pt, param = nm,
        kind = if (is_column) "column (from dataset)" else "literal",
        default = default$text, example = example,
        description = unname(param_ref_descriptions[nm]),
        stringsAsFactors = FALSE
      )
    }
  }

  out <- do.call(rbind, rows)
  no_description <- unique(out$param[is.na(out$description)])
  if (length(no_description)) {
    stop("No description for: ", paste(no_description, collapse = ", "),
         " (add them to `param_ref_descriptions` in ",
         "R/parameter_reference.R).",
         call. = FALSE)
  }
  out
}
