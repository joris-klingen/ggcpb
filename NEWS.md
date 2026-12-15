# ggcpb 0.4.0

* **Breaking:** a category label breaks over more lines only where it has a `"\n"`, in `cpb_col()`, `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()`. Labels used to break after 18 characters. A long label of a horizontal chart now makes the plot area narrower, and `save_cpb()` gives a message when the category labels take more than 40% of the figure width. A `\n` typed in a text cell of a dataset of `figures_from_csv()` is a line break, as in `params.csv`.
* **Breaking:** `ylab` names the values and `xlab` the categories, in every orientation, as the columns `y` and `x` do. Each caption stands by its own axis. In a horizontal `cpb_col()`, `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()`, `ylab` now stands under the value axis at the bottom and `xlab` on the line above the figure at the left. With the value axis at the top, `ylab` stands at the right of that line, above the axis, and `xlab` at its left. Vertical charts keep their captions. `params.csv` gets the same meaning, and its examples have their `xlab` and `ylab` in the right columns again.
* A series of `sec_y` that stays on one side of zero gets a zero on the second axis, on the zero gridline of the first axis, as long as its data fill at least half of the second axis. The two zeros then share a gridline, with labels past zero on the second axis. A series far from zero keeps the range of its own data.
* New function `cpb_fan()` draws a fan chart: a line with bands of uncertainty around a forecast, such as percentiles 5-95, 20-80 and 35-65. The bands come from the columns `p5` and `p95`, `p20` and `p80`, and `p35` and `p65` of the data. A band needs both of its columns, and a band without either column is left out. The legend names the bands after their percentiles, such as "5-95ste percentiel" or with `style = "english"` "5-95th percentile". In `params.csv` the plot type is `fan`.
* In `cpb_boxplot_extended()` with `box_style = "kik"` the value axes have a line in the colour of the gridlines, at the top, at the bottom or at both. A group of one category that is named after it, such as "Alle huishoudens", has the dotted line that every category has.
* `box_labels = "median"` in `cpb_box()` and `cpb_boxplot_extended()` prints only the median value of `box_style = "modern"` and `"kik"`, without the quartile values. `save_cpb()` gives a message when the two quartile values of a box overlap, in a vertical and a horizontal chart. The message advises `box_labels = "median"`, a higher `height` for vertical boxes or `page = "full"` for horizontal boxes.
* `cpb_tokens()` also returns `white`, `grid_dotted` and `zero`, the colours that the pink box style needs besides the palette. The gridlines of that style are the house gridline colour `grid`.
* New value `"both"` for `value_axis` of `cpb_box()` and `cpb_boxplot_extended()`. The value axis is then drawn at the bottom and at the top of the panel. It cannot be combined with `sec_y`. In a horizontal `cpb_boxplot_extended()` the `ylab` then stands at the right, above the top axis and under the panel title, as with `value_axis = "top"`.
* New value `box_style = "kik"` in `cpb_box()` and `cpb_boxplot_extended()`. It has the shape of `"modern"` in the pink of the house palette: box, whiskers and the p25 and p75 values in `cpb_cols(1)`, the median line and its value in `cpb_cols(2)`. In `cpb_boxplot_extended()` it also gives a white panel on the usual background, thin light grey gridlines, a dotted line at every category, a grey zero line and the value axis at the bottom and at the top.
* New argument `facet_labels` in `cpb_boxplot_extended()`. With a horizontal plot in panels, the category labels and the bold group names stand once, at the left of each row of panels, when every panel has the same categories and groups. `facet_labels = FALSE` keeps them in every panel, `TRUE` shows them once also when a panel lacks a category, which is then an empty row. With `facet_scales = "free_y"` or `"free"` every panel shows its own categories, so the labels stay in every panel, and `facet_labels = TRUE` gives a message.
* **Breaking:** new argument `bold_zero` in `cpb_boxplot_extended()`, `TRUE` by default. The tick label `0` of the value axis is printed in bold when there is a tick at zero, on both axes with `value_axis = "both"`. Every other label and the axis keep their place. `bold_zero = FALSE` keeps every label in the usual type.
* **Breaking:** grouped horizontal plots of `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()` are laid out closer to the group names and with more room between the categories. The first category stands 0.7 rows below its bold group name. `group_gap`, the space between the groups, is `NULL` by default, which is `0.3` here where it was `0.7`. The new argument `group_cat_gap` is the distance in rows between the categories inside a group, `1.2` by default. Give `group_gap = 0.7` and `group_cat_gap = 1` for the old layout, apart from the heading, which now stands closer. `cpb_col()` keeps its layout.
* **Breaking:** grouped vertical plots of `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()` have their categories in blocks from left to right, in the order of the data, with the bold group name below the category labels of its block, as in `cpb_col()`. Before, the group names stood on the category axis between the categories, could overlap their labels, and the order ran from right to left. A group of one category with the name of that category has no name below it. `group_gap` is `0.8` here by default, as in `cpb_col()`, and a number given applies in both orientations. `group_cat_gap` applies to horizontal plots only.
* The bold group names below the category labels of a vertical chart stand 0.53 cm below the tick marks, 0.03 cm lower than before. This applies to `cpb_col()`, `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()`.
* The text of `value_labels` and `bar_end_label` has the size of the other text of the figure (7 points). Before, it was one p
* `sec_y` and `extra_y` take several columns, written `sec_y = c(a, b)` in R and `a;b` in `params.csv`. Each column is a series of its own with the next colour of the palette and a name in the legend. `sec_type`, `sec_colour`, `sec_legend_label` and `sec_linewidth` of `sec_y`, and `extra_y_legend_label`, `extra_y_symbol` and `extra_y_colour` of `extra_y`, take one value for all series or one value per series, such as `sec_type = c("col", "line")`. A single column works as before.
* **Breaking:** in `cpb_line()` the columns of `sec_type = "col"` are drawn first, so the lines run over them. Before, the columns covered the lines.
* New argument `x_acc` in `cpb_col()`, `cpb_area()`, `cpb_line()`, `cpb_box()`, `cpb_dot()` and `cpb_boxplot_extended()`. It is the step between the ticks of a numeric x-axis, so `x_acc = 5` labels a monthly year axis 2000, 2005, 2010 where it had 1999.083, 2004.5 and so on. The ticks are the multiples of the step inside the axis.
* **Breaking:** when the value axis has a gridline at zero and the series of `sec_y` runs both below and above zero, the second axis gets the same number of gridlines with zero on the same one. A column then starts at the zero line of both axes. Before, the second axis was fitted to its own range and the zeros could differ. Give `sec_limits`, `sec_at` or `sec_scale_auto = FALSE` to keep a range of your own.
* **Breaking:** the second axis of `sec_y` has a gridline at zero whenever its range reaches zero. When the value axis has a zero too, both zeros share one gridline, also when zero is at the end of the value axis or the series of `sec_y` stays on one side of zero. When that series needs room past its zero, the value axis gets extra gridlines, in its own step or twice that step, at most 8 unless the figure had more. Before, the second axis could lack a zero, such as -50, -30, -10, 10, 30, or have it one gridline away from the zero of the value axis. Give `sec_limits`, `sec_at` or `sec_scale_auto = FALSE` to keep a range of your own.
* **Breaking:** the columns of `sec_type = "col"` start at zero of the second axis, and that axis takes zero into its range. Before, they started at the zero of the value axis, which stands for another value on the second axis. A `sec_limits` or `sec_at` that leaves out zero is kept, with a message. In the legend, the square of the columns stands only by the columns, and the lines and points of `sec_y` keep their own key.
* **Breaking:** `value_limits` that run across zero, such as `c(-2.5, 4)`, give a tick at zero and a value at both ends of the axis. The axis runs on to the next round tick, here -3 to 4 in steps of 1. Before, the ticks were an even split from end to end, -2.5, -1.2, 0.1, 1.4, 2.7, 4, without zero. When a step from zero reaches both ends, such as 1.5 for `c(-3, 4.5)`, the axis keeps the limits. With `value_crop = TRUE` the window stays exactly `value_limits`: the ends have a tick of their own, with round ticks from zero in between, such as -2.5, -1, 0, 1, 2, 3, 4. The distance from an end to the next tick may then differ from the other steps.
* A message says when `value_breaks` has no tick at zero while the value axis reaches zero. The ticks stay as given.

* The bold group names under the category labels of a vertical `cpb_col()` keep 0.18 cm clear of the legend, as wrapped category labels do. With category labels of two lines, or a larger `axis_text_size`, the plot area ends a little higher and the legend keeps its place. Before, the names could touch the legend.
* The bold group names of `cpb_col()`, `cpb_box()` and `cpb_dot()` have the size of the category labels, `axis_text_size`. Before, they were always 7 points, so with `axis_text_size = 5` a name stood left of the title, and with `axis_text_size = 10` it overlapped the category labels of a vertical chart.
* A message says when the data runs past `value_breaks` and the ticks are extended to cover it, as `value_limits` already did. Before, the axis was extended without a word. When the data also runs past `value_limits`, only the message about `value_limits` appears.
* `cpb_box()` and `cpb_dot()` with `group` and `facet` work in both orientations, and the same category in the same group may stand in several panels. Before, this was an error that said boxes cannot be stacked.
* `figures_from_csv()` reads a `params.csv` and datasets that Excel saved as plain "CSV" (Windows-1252), such as with a euro sign or an accent. Before, the import stopped with "invalid UTF-8". A "CSV UTF-8" reads as before.
* The file `parameter_settings.csv` in `inst/extdata` is removed. Table A1 in the vignette `generate_figures_with_excel` lists every parameter, with the plot types, its default, an example and a description.
* `save_cpb()` no longer closes the current graphics device. It used to close RStudio's plot pane and leave its own ragg device current, so plots printed afterwards did not show (#97).
* New argument `legend_spacing` in every wrapper. The default `"standard"` keeps the layout of nicerplot: the plot area 2.3 cm above the bottom edge, the first legend row centred 1.3 cm above it. `"compact"` takes less room, as in "Zicht op zzp'ers": the plot area 1.6 cm above the bottom edge, or 1.8 cm for a legend of 3 rows. A number from 0 to 3, such as `legend_spacing = 3`, keeps the compact room of that many legend rows with or without a legend, so the plot areas of figures side by side line up. A compact legend is centred vertically in its room, so a single item is not cramped against the x-axis. `options(ggcpb.legend_spacing = "compact")` sets it for every figure of a project. A legend has at most 3 rows. X tick labels taller than one line (wrapped or rotated) push the x-title down, and the legend when the labels would reach it.
* **Breaking:** `print()` of a figure of ggcpb no longer draws an approximate version when drawing its fixed figure layout fails. It is an error with the message of the failure, as in `save_cpb()`. Before, it was a warning and an approximate figure.
* The text of a figure no longer has spaces added for a gap. The bold group names of a horizontal chart end where the category labels end, 1.5% of the figure width from the plot area. The category labels of a horizontal chart stand that far too, where they stood a fixed 0.15 cm before. The value labels at the base of a vertical bar stand a share of the value axis from it, as in a horizontal chart. The numbers of `cpb_box()` stand 0.06 cm (vertical) or 0.02 cm (horizontal) from the median line or the box on any number of categories. Before, that distance was a share of the distance between two categories, so it shrank with more categories.
* **Breaking:** `cpb_box()` with `box_style = "modern"` has a narrower default `width`, `0.35` in a horizontal chart and `0.25` in a vertical one. Before, it was `0.5`. The other styles keep `0.5`. In a vertical modern box the median value stands to the right of the median line, and both quartile values stand to the left of the box, so they no longer overlap the boxes. `save_cpb()` says when the values may overlap, with the height or page that gives them room.
* **Breaking:** the category axis of a horizontal chart (`cpb_col()`, `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()`) has no tick marks any more, only its axis line. `ticks = TRUE` brings the ticks back. `ticks` is now `NULL` by default, which means ticks in a vertical chart and none in a horizontal one. The bold group names of a horizontal chart end where the category labels end.
* **Breaking:** `value_labels` of `cpb_col()` is now a column that is printed inside the bars, such as `value_labels = y` for the values of `y`, or a column with numbers or text. Numbers get a decimal comma and thousands separators, and a label past the end of the value axis is still drawn. `value_labels_colour` sets their colour. Without `value_labels` there are no labels, so `value_labels = FALSE` is no longer needed and is an error. `value_labels_text` is removed, use `value_labels` for it. This also holds in `params.csv`.
* **Breaking:** `value_labels` of `cpb_col()` with `position = "dodge"` now stand inside the bar at its start, all at the same distance from it, and no longer on the end of the bar. In a vertical chart the text is written upwards, along the bar. `stack` and `fill` keep the labels in the middle of each part. The text on the bars (`value_labels`) and at the end of the bars (`bar_end_label`) is now 6 pt, one point smaller, and stands in the middle of the bar across its width. Before, the end label was larger and stood a little low.
* In a horizontal chart with `group` (`cpb_col()`, `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()`) the category labels now get room for a group name that is wider than they are. The widest name starts where the title starts. Before, such a name stood left of the title and could be cut off at the edge of the figure.
* **Breaking:** `forecast_x` is renamed to `forecast_from` in `cpb_col()`, `cpb_line()`, `cpb_area()` and `cpb_scatter()`, and in `params.csv`. There is no alias: `forecast_x` is now an unknown parameter.
* `cpb_col()` has `bar_end_label`, a column printed in bold at the end of each bar in the colour of the bar, such as a share next to a number. `bar_end_label_symbol` adds `"%"` or `"€"`. `group` now also works for horizontal bars, and in both orientations the same category may be in several groups. All of this also works in `params.csv`.
* `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()` with `group` now let the same category stand in several groups, such as "man" and "vrouw" under both "Bevolkingsaantal" and "Bevolkingsdichtheid". Each group gets its own box for it. Before, this was an error. The same category twice in one group (and fill level or colour) is an error that names the group and the category, since boxes cannot be stacked.
* `cpb_box()` with `group` and a `palette` of your own gives the boxes of a group one colour of that palette, in the order of the groups (the order for fewer than four series applies). This holds in every box style except `"dot"`, also in the default style `"ggcpb"`. Without `palette` or `colour_index` all boxes keep one colour. Also in `params.csv`.
* **Breaking:** the palette `"discr"` is removed, and with it `colors_discr` of `cpb_tokens()`. It was a second palette for categories that nicerplot does not have. Use `"qualitative"`. The word `"discrete"` in `colour_index` still means `"qualitative"`.
* A position in `colour_index` beyond the palette, such as 12 for `"qualitative"`, is now an error that names the number of colours. Before, that series got no colour, without a message. The same holds for `index` in `scale_fill_cpb_manual()` and `scale_colour_cpb_manual()`.
* `cpb_col()` has `extra_y`, a series drawn as a line on the same axis as the columns, such as the total of a decomposition. It counts as one more series and takes the next colour. `extra_y_legend_label` names it and `extra_y_colour` sets its colour. It also works in `params.csv`. `extra_y_symbol` draws it as a `"line"` (default), as `"dot"` (points only) or as `"dot-line"`.
* **Breaking:** a map with categories gets the house colours, as the other figures do: two classes are blue and magenta. Before, every map had the pink ramp. Numbers and ordered classes, such as those of `cpb_cut()` and of `cut` in `params.csv`, keep the ramp. Set `palette = "sequential"` for the ramp with other classes. The default of `palette` in `cpb_map()` is now `NULL`, which chooses.
* **Breaking:** in `cpb_donut()` the first series starts at 12 o'clock and the others follow clockwise, in the order of the legend. Before, they ran the other way round.
* `cpb_box()` with `fill` moves the whiskers along with their box. Before, they stayed in the middle of the category, unless you passed a `position` yourself. This also holds for `params.csv`.
* `cpb_area()` with `position = "fill"` dropped every value higher than 1, as `cpb_col()` did. It now shows shares, with percentages on the axis when `pct_axis = TRUE`.
* `cpb_col()` with `position = "fill"` showed only the bars with a value of 1 or less, and dropped the others with a warning of ggplot2. Every value now becomes its share of the total of its category.
* **Breaking:** the order in a figure follows nicerplot. A horizontal chart (`cpb_col()`, `cpb_box()`, `cpb_boxplot_extended()` and `cpb_dot()`) has the first category at the top and, in a dodge, the first series at the top. A stack (`cpb_col()`, `cpb_area()` and `cpb_hist()`) starts with the first series, at the bottom or at the left. Before, it was the other way round. The legend always follows the order of the series. If your data or factor levels were turned around to get this order, turn them back. A horizontal chart with `x_lim` or `forecast_from` keeps its old category direction.
* New palette `"kansrijk"`, the 8 colours of the palette "kansrijk" in nicerplot, in its order. Choose it with `palette = "kansrijk"` or `colour_index = "kansrijk"`, also in `params.csv`. It is not the default.
* **Breaking:** the series on the second axis (`sec_y`) counts as one more series and takes the next colour, as in nicerplot. Before, it was always magenta in `cpb_col()`, `cpb_area()`, `cpb_box()` and `cpb_dot()`, so it could have the colour of a column. So a figure with one column series and a second axis looks as before, with a blue column and a magenta line. This holds for every palette, also `"sequential"` and `"blues"`. Set `sec_colour` to choose its colour yourself.
* A warning while `generate_figures_with_excel()` saves a figure now also goes in `params_log.txt`, under "Warnings while saving the figures". It is listed once. Before, it was only shown in the window of the `.bat` file, twice for the warning about repeated colours.
* **Breaking:** one series in `cpb_dot()` is blue, as in nicerplot and the other figure types. Before, it was magenta. Use `symbol_colour = cpb_cols("rose")` for the old colour.
* **Breaking:** the series colours follow the order of nicerplot, in every figure type. Fewer than four series are blue, magenta and taupe, as before. Four or more series are blue, light blue, magenta, light pink, taupe, beige, wine red, dark blue and dark brown. A figure with four or more series and no `colour_index` gets other colours. Adding a fourth series also changes the colours of the second and third. The palette `"extended"` follows.
* In `cpb_map()` the legend of classes on a ramp (`palette = "sequential"` or `"blues"`) runs from high at the top to low at the bottom when it is vertical, like a colourbar. The default of `reverse_legend` is now `NULL`, which chooses. A legend along the bottom and the other palettes keep the order of the classes, and `TRUE` or `FALSE` overrules the choice. The key for regions without data stays last.
* A warning while a figure is built from `params.csv` now has the figure number, in the window of the `.bat` file and in `params_log.txt`. This includes the warning for the extended palette. Before, the log said "no issues" for such a figure.
* `colour_index` takes colour names, such as `c("siren", "cold_turkey")`, in every figure type and in `params.csv` (`siren;cold_turkey`). `cpb_cols()` finds the colours of the qualitative palette by name too, and the figure of the extended palette in the introduction shows the name and the position of each colour.
* Any use of the extended palette warns: "palette = \"extended\" is only for testing, not for publication." Use the qualitative palette for a published figure.
* **Breaking:** `cpb_import_csv()` is now `figures_from_csv()`, and `cpb_import_run()` is now `generate_figures_with_excel()`. The vignette `import` is now `generate_figures_with_excel`. The code is in `R/figures_from_csv.R`.
* The HTML of the vignettes is in `inst/doc`, the only copy. The installed package shows it in the help, also after `install_github()`. The folder `doc/` is removed, and the README links to `inst/doc`.
* The column `general_settings` in `params.csv` holds the settings of all figures. A figure takes them when its own cell is blank, and its own value wins. The column is not a figure.
* Options set the legend and the saving of a whole publication at once, as `ggcpb.style` does. The wrappers take `ggcpb.legend`. `save_cpb()` takes `ggcpb.page`, `ggcpb.preset` and `ggcpb.dpi`. An argument in the call wins.
* A figure without a required parameter, such as `y` for a line, says so: "`y` is required for plot_type = \"line\"". When an invalid value comes from `general_settings`, the message ends with "(from general_settings)".

# ggcpb 0.3.0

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
