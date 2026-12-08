# render_vignettes.R ----
#
# Renders the vignettes to HTML in inst/doc/, so there is a readable copy with
# the CPB layout (figures next to their parameters) without installing the
# package.
#
# Re-run after editing a vignette:
#
#   Rscript tools/render_vignettes.R
#
# and commit the updated inst/doc/*.html. This is the only copy: the README
# links to it, and the installed package shows it in the help, also after
# install_github(), which does not build vignettes.
#
# devtools::check() builds the vignettes itself and removes inst/doc. For a
# quick check in between, use devtools::check(vignettes = FALSE), which keeps
# inst/doc. After a full check, run this script again before committing.

pkg_root <- normalizePath(file.path(dirname(sub(
  "^--file=", "",
  grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[[1]]
)), ".."))

devtools::load_all(pkg_root, quiet = TRUE)

# Dutch figures carry accented characters. Under a non-UTF-8 locale R
# reads each of those as two undefined bytes, and the graphics device
# silently draws them as missing glyphs, so the rendered figures look fine
# to the build and wrong to the reader. Fail loudly instead of committing
# that.
if (!ggcpb:::cpb_utf8_locale()) {
  for (loc in c("C.UTF-8", "en_US.UTF-8", "nl_NL.UTF-8",
                "English_United States.utf8")) {
    if (suppressWarnings(Sys.setlocale("LC_CTYPE", loc)) != "") break
  }
}
if (!ggcpb:::cpb_utf8_locale()) {
  stop("LC_CTYPE is '", Sys.getlocale("LC_CTYPE"), "', which cannot ",
       "represent the accented characters in the figures, and no UTF-8 ",
       "locale is available to switch to. Install one, or re-run with e.g. ",
       "LC_ALL=C.UTF-8 Rscript tools/render_vignettes.R", call. = FALSE)
}

# A figure in the HTML is the file save_cpb() writes, so it is exact. A bare
# print() draws a donut ring or a map only approximately, and has no say in
# the height of a map. The chunk gives the page (its width) and, when it is
# not the standard one, the height of the figure.
knit_dir <- tempfile("figures")
dir.create(knit_dir)
knit_print_cpb_plot <- function(x, options, ...) {
  file <- tempfile(tmpdir = knit_dir, fileext = ".png")
  args <- list(
    filename = file, plot = x,
    page = if (options$fig.width * 2.54 > 10) "full" else "half"
  )
  if (!is.null(options$dev.args$background)) args$bg <- options$dev.args$background
  if (abs(options$fig.height - 7.5 / 2.54) > 1e-6 && ggcpb:::cpb_facet_rows(x) == 1) {
    args$height <- options$fig.height
  }
  # save_cpb() reports the file it wrote, which must not end up in the HTML
  utils::capture.output(suppressMessages(do.call(ggcpb::save_cpb, args)))
  knitr::include_graphics(file)
}
registerS3method("knit_print", "cpb_plot", knit_print_cpb_plot,
                 envir = asNamespace("knitr"))

doc_dir <- file.path(pkg_root, "inst", "doc")
dir.create(doc_dir, showWarnings = FALSE, recursive = TRUE)

for (rmd in list.files(file.path(pkg_root, "vignettes"),
                       pattern = "\\.Rmd$", full.names = TRUE)) {
  message("rendering ", basename(rmd))
  rmarkdown::render(rmd, output_dir = doc_dir, quiet = TRUE)
}

message("rendered vignettes written to ", doc_dir)
