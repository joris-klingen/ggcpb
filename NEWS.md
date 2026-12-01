# ggcpb 0.3.0

* A figure printed in RStudio's plot pane or another screen device uses the device's built-in font; files written with `save_cpb()` keep the house font. `options(ggcpb.screen_font = "house")` draws the house font on screen as well.
* New argument `legend_spacing` in every wrapper. The default `"standard"` keeps the layout of nicerplot: the plot area 2.3 cm above the bottom edge, the first legend row centred 1.3 cm above it. `"compact"` takes less room, as in "Zicht op zzp'ers": the plot area 1.6 cm above the bottom edge, or 1.8 cm for a legend of 3 rows. A number from 0 to 3, such as `legend_spacing = 3`, keeps the compact room of that many legend rows with or without a legend, so the plot areas of figures side by side line up. A compact legend is centred vertically in its room, so a single item is not cramped against the x-axis. `options(ggcpb.legend_spacing = "compact")` sets it for every figure of a project. A legend has at most 3 rows. X tick labels taller than one line (wrapped or rotated) push the x-title down, and the legend when the labels would reach it.
* **Breaking:** `cpb_col()` places columns next to each other by default (`position = "dodge"`). Before, they were stacked. Use `position = "stack"` to stack them.
* **Breaking:** the legend keeps the order of the series by default (`reverse_legend = FALSE`) in `cpb_col()`, `cpb_area()` and `cpb_hist()`. Before, it was reversed. Set `reverse_legend = TRUE` for the old order, or for horizontal dodged bars with reversed levels.
* **Breaking:** the first nine colours of `palette = "extended"` are now in the order of the qualitative palette, so `colour_index = c(6, 2)` picks the same colours in both. Positions you used with `"extended"` before now give other colours. The series colours without `colour_index` are unchanged.
* **Breaking:** `cpb_map()` leaves a region without a value unfilled, and out of the legend. Before, it was grey. Set `na_fill` (a colour or a position in the house colours) to fill it. The legend then has an item "Geen gegevens", or "No data" in the English style.
* `save_cpb()` makes a faceted figure as tall as the standard height times its number of rows of panels, unless `height` is given.
* `cpb_box()` with `box_style = "james"` or `"modern"` takes `colour_index` to colour the boxes, one position per `group`.
* `cpb_col()` has the argument `width` for the width of the bars, so it can be set in `params.csv`.
* Only three vignettes are left: `introduction`, `import` and `extended`. The other vignettes are removed. `doc/` holds the HTML of the three, made with `tools/render_vignettes.R`.

* The CSV import can make every plot type, `map` and `boxplot_extended` included, and every argument of the wrappers can be set in `params.csv`. Formatters are named (`x_labels = euro`), `dot_labels` takes name:value pairs, a column of dates gives a date axis, `Inf` is a number and `\n` a line break. `cut` and `cut_labels` make classes, such as for a classed map. `height` (cm), `preset`, `dpi` and `lock` say how a figure is saved, next to `page`.
* New vignette `extended`. It extends the introduction with colours, columns, boxplot styles and maps, each with its parameters for Excel, and with what is possible in R only. The introduction also shows facets and grouped categories.
* The parameter reference in the import vignette has a short description per parameter and lists the values to choose from.
* `cpb_import_run()` saves the other figures when one figure fails while it is drawn, and lists it in the log.

* `cpb_donut()` no longer makes `save_cpb()` warn on a half page. A donut fits a half page.

* The CSV import reads several datasets. Datasets live in a `data` folder next to `params.csv`, and the new `data` parameter names them per figure (`koopkracht`, or `a;b` for one figure per file, the `.csv` is optional). A blank `data` uses `data/data.csv`. A missing dataset is skipped with a warning and the rest is still built. Figures are named after their dataset, with the figure number added when several figures share one. The new `cpb_import_run()` is what `generate_plot.bat` starts.
* In the CSV import, text columns keep the order of the rows (not alphabetical), and a numeric `fill`, `group`, `facet` or `colour` is a category (a scatter `colour` stays numeric).
* `inst/examples/` is the one example folder. It holds the figures of the import, introduction and extended vignettes: `data/`, `params.csv`, the `generate_plot` start scripts and the generated PNGs in `generated/`. Copy the folder from the installed package. `autogenerate_plots()` is removed. The start script `run_import` is now called `generate_plot`.
* **Breaking:** `params.csv` has one layout. Column 1 holds the parameter names and every other column is one figure. The layout with one row per figure no longer works. `cpb_import_csv()` no longer takes `data_csv`. Call `cpb_import_csv("params.csv")`. The example files `import_example_data.csv` and `import_example_params.csv` are removed. The folder `examples` is the example now, with datasets in `data/`.

# ggcpb 0.2.1

* A monthly date `x` axis (all dates on the 1st of a month, incl.
  data.table's `IDate`) gets calendar breaks: month, quarter, half year,
  year or more years, at most 5. Before, typical Jan-Dec data often
  labelled only its first and last month (#75).
* `x_ticks_ends = TRUE` in `cpb_col()`, `cpb_area()` and `cpb_line()`
  also labels the first and last month of such an axis.
* A POSIXct `x` axis no longer errors on R < 4.4.
* Source Sans 3 is contained as the direct fallback font in the package. `save_cpb()` and printing a chart then warn that the figure
  does not meet the Rijkshuisstijl.

# ggcpb 0.2.0

## Changes

Renamed or removed:

| Before | Now |
|---|---|
| `import_csv()` | `cpb_import_csv()` |
| `cpb_area()` | no longer exported (`cpb_import_csv()` still draws `plot_type = "area"`) |
| `filllab`, `colourlab` | `legend_title` |
| `index`, `fill_index`, `color_index` | `colour_index` (every chart) |
| `sec_label` | `sec_legend_label` |
| `sec_point_size` | `sec_symbol_size` |
| `size` (`cpb_scatter()`, `cpb_dot()`), `point_size` (`cpb_line()`) | `symbol_size` |
| `point_colour` | `symbol_colour` |
| `legend_key_size` (charts, `theme_cpb()`) | removed: legend symbols have one fixed size |

Changed behaviour:

* Figures have a fixed layout: 7.5 cm (`page = "half"`), 15.5 cm
  (`"full"`) or 6.8 cm (`"small"`) wide, fixed margins, and a fixed top
  and bottom. The legend sits on a fixed grid. `save_cpb()` stops on a
  title or legend wider than the page (`lock = TRUE`, the default).
* `value_limits` sets the value axis range and widens when the data runs
  past it. `value_crop = TRUE` cuts off the data outside it, with a warning.
* Every continuous axis and colour bar labels its lowest and highest
  value, with equal steps.
* The zero line is drawn only when zero is on the axis.
* ggplot2 3.5.2 or newer is required.

## New features

* `palette = "extended"` gives 20 categorical colours, and
  `cpb_cols()` also finds them by name.
* `style = "english"` works in every chart, and
  `options(ggcpb.style = "english")` sets it for a whole report.
* `cpb_scatter()` and `cpb_hist()` have `value_limits`, `value_breaks`
  and `value_accuracy`. `cpb_scatter()` also has `pct_axis` and
  `x_labels`.
* The right axis (`sec_y`) ticks sit on the left axis gridlines, and the axis
  widens when its series runs past `sec_limits`. New arguments: `sec_at`,
  `sec_scale_auto`, `sec_axis_labels`. Its series is named in the legend.
* `legend_title` and `legend_nrow` work in every chart. `cpb_map()` has
  `reverse_legend`, `legend_ncol` and `legend_nrow`.
* `legend = "filled-empty"` draws no legend but keeps its space, so a figure
  without a legend has the same panel height as one with a legend.
* `cpb_boxplot_extended()` puts the axis title at same width as the value axis.
* A `cpb_map()` figure has the size of the page, and
  `save_cpb(preset = "map")` makes it as tall as the map needs.
* `cpb_donut()` uses the same layout as the other charts.
* `save_cpb()` warns when a plot does not suit a half page or when
  category labels are too long to sit side by side.

## Fixes

* The axis of a stacked chart covers the stacks ggplot2 draws, also
  with missing values and facets.
* A constant `sec_y` (the same value everywhere) stops with a clear error.
