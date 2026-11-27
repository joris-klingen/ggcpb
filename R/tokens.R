# tokens.R ----
#
# Canonical CPB design tokens: the single source of truth for the CPB
# house style, stored as internal package data -- they are not exported
# directly. Use the exported accessors cpb_tokens(), cpb_pal() and
# cpb_cols() to read them from outside the package.

# qualitative / categorical (primary discrete palette) ----
cpb_colors <- c(
  "#F596AF", "#e6006e", "#820050", "#d7c8c8", "#87d2ff",
  "#005faf", "#193c69", "#96827d", "#64504b", "lightgrey"
)

# The order of the series colours, as in nicerplot (james-base-settings.xlsx,
# sheet "color"). Fewer than four series take its palette "cpb_3": blue,
# magenta, taupe. Four or more take its palette "cpb": blue, light blue,
# magenta, light pink, taupe, beige, wine red, dark blue, dark brown. The
# swatch vector above stays in its own order, because cpb_cols() and the
# `index =` argument address it by position and CPB source scripts write
# cpb_colors[c(6, 2)]. Only the *cycling* order of the palette follows this.
cpb_series_order_few <- c(6, 2, 8)
cpb_series_order <- c(6, 5, 2, 1, 8, 4, 3, 7, 9)

# extended categorical palette: 22 colours ----
# The nine house colours in exactly the order of cpb_colors, so position
# n is the same colour in both palettes, then thirteen more, ordered so the
# next series stay easy to tell apart. Series cycle through the first nine
# in the same order as in the qualitative palette.
# Named, so cpb_cols("apple", palette = "extended") works; the NA colour
# is last, as in the other palettes. Used when a chart has more than nine
# series (palette = "extended").
cpb_colors_extended <- c(
  mauvelous = "#F596AF", rose = "#e6006e", siren = "#820050",
  cold_turkey = "#d7c8c8", anakiwa = "#87d2ff", endeavour = "#005faf",
  biscay = "#193c69", brown = "#96827d", dorado = "#64504b",
  sun = "#FBAD1D", apple = "#43B546", scarlet_gum = "#401663",
  orange = "#FA6B09", turquoise = "#16A08C", purple1 = "#5A5895",
  cerulean = "#00aeef", crimson = "#DC143C", green2 = "#A1C720",
  leather = "#8B5E4F", kaitoke_green = "#00421C", flirt = "#B6006D",
  wewak = "#F099C1",
  na = "lightgrey"
)

# kansrijk: 8 colours ----
# The palette "kansrijk" of nicerplot (james-base-settings.xlsx, sheet
# "color"), in its order. All of them are in the extended palette too.
cpb_colors_kansrijk <- c(
  cpb_colors_extended[c("cerulean", "flirt", "sun", "scarlet_gum", "apple",
                        "leather", "kaitoke_green", "wewak")],
  na = "lightgrey"
)

# alternate discrete ordering (blue/pink lead) ----
cpb_colors_discr <- c(
  "#eb0073", "#005795", "#fad1e8", "#b7e4ff",
  "#820050", "#97cafb", "#00a5ff", "lightgrey"
)

# sequential (light pink -> dark) ----
cpb_colors_scale <- c(
  "#fff1f8", "#fad1e8", "#f08bb8", "#e93a8d", "#a81256", "#4f0a2a", "lightgrey"
)

# sequential blues (light -> dark) ----
# The 6-step blue ramp used for classed fills in CPB publications
# (colours pixel-sampled from the classed bar/map figures in
# "Erfbelasting in beeld", 2026). Ramped to any n by cpb_pal().
cpb_colors_blues <- c(
  "#c6dff5", "#87d2ff", "#4aaee0", "#1a75ba", "#0a4a8a", "#083e76", "lightgrey"
)

# structural ----
cpb_bg   <- "#eef8ff" # plot background
cpb_grid <- "#c9d1da" # gridline colour
cpb_na   <- "lightgrey" # NA fill/colour -- always the last entry above

# table accents (exposed for completeness; used by other CPB tooling) ----
cpb_table_header <- "#a81256"
cpb_table_total  <- "#f08bb8"

#' Look up a named CPB palette, excluding the trailing NA colour
#'
#' Internal helper used by [cpb_pal()], [cpb_cols()] and the CPB scales.
#' The last entry of each raw token vector is always the NA colour
#' (`"lightgrey"`), not a data colour, so it is dropped here.
#'
#' @param palette One of `"qualitative"`, `"discr"`, `"sequential"`,
#'   `"blues"`, `"extended"` or `"kansrijk"`.
#' @return A character vector of hex colours (data colours only); named
#'   for `"extended"` and `"kansrijk"`, unnamed for the others.
#' @noRd
cpb_palette_colours <- function(palette = c("qualitative", "discr",
                                            "sequential", "blues",
                                            "extended", "kansrijk")) {
  palette <- match.arg(palette)
  raw <- switch(
    palette,
    qualitative = cpb_colors,
    discr       = cpb_colors_discr,
    sequential  = cpb_colors_scale,
    blues       = cpb_colors_blues,
    extended    = cpb_colors_extended,
    kansrijk    = cpb_colors_kansrijk
  )
  # drop the trailing NA colour ("lightgrey") -- it is never a data colour
  utils::head(raw, -1L)
}

#' Read-only access to the CPB design tokens
#'
#' Returns the canonical CPB colour tokens as a list. Use this to
#' inspect the raw hex values, e.g. when building a custom scale that
#' the package does not provide directly. The palette vectors are
#' returned without their trailing NA colour; the NA colour is
#' available separately as `na`.
#'
#' Accessing an unknown token with `$` is an error rather than a silent
#' `NULL` (so a typo like `cpb_tokens()$background` -- the token is
#' `bg` -- fails loudly instead of propagating `NULL` into a plot).
#'
#' A note on spelling: the token *keys* keep the historical American
#' `colors*` names of the internal CPB scripts, while all ggcpb
#' *function arguments* follow the ggplot2 convention of British
#' spelling (`colour`, `fill_colour`, `grid_colour`, ...).
#'
#' @return A named list (classed `"cpb_tokens"`) with elements
#'   `colors`, `colors_discr`, `colors_scale`, `colors_blues`,
#'   `colors_extended`, `colors_kansrijk` (character vectors of data
#'   colours), `bg`, `grid`, `na`, `table_header`, `table_total` (single
#'   hex strings).
#' @examples
#' cpb_tokens()$colors
#' cpb_tokens()$bg
#' @export
cpb_tokens <- function() {
  structure(
    list(
      colors       = cpb_palette_colours("qualitative"),
      colors_discr = cpb_palette_colours("discr"),
      colors_scale = cpb_palette_colours("sequential"),
      colors_blues = cpb_palette_colours("blues"),
      colors_extended = cpb_palette_colours("extended"),
      colors_kansrijk = cpb_palette_colours("kansrijk"),
      bg           = cpb_bg,
      grid         = cpb_grid,
      na           = cpb_na,
      table_header = cpb_table_header,
      table_total  = cpb_table_total
    ),
    class = "cpb_tokens"
  )
}

#' @export
`$.cpb_tokens` <- function(x, name) {
  if (!name %in% names(x)) {
    stop("unknown CPB token `", name, "`; available tokens: ",
         paste(names(x), collapse = ", "), ".", call. = FALSE)
  }
  .subset2(x, name)
}

#' @export
`[[.cpb_tokens` <- function(x, i, ...) {
  if (is.character(i) && length(i) == 1 && !i %in% names(x)) {
    stop("unknown CPB token `", i, "`; available tokens: ",
         paste(names(x), collapse = ", "), ".", call. = FALSE)
  }
  .subset2(x, i)
}
