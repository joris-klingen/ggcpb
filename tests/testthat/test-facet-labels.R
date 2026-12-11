facet_box_data <- function(panels = c("a", "b", "c", "d")) {
  do.call(rbind, lapply(panels, function(pn) {
    data.frame(cat = factor(c("x", "y", "z"), levels = c("x", "y", "z")),
               grp = c("een", "twee", "twee"), panel = pn,
               p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5)
  }))
}

facet_box <- function(d, ...) {
  cpb_boxplot_extended(d, x = cat, group = grp, facet = panel, p5 = p5,
                       p25 = p25, p50 = p50, p75 = p75, p95 = p95, ...)
}

heading_panels <- function(p) {
  for (l in p$layers) {
    if (isTRUE(attr(l$geom_params$grob, "cpb_heading"))) {
      return(as.character(l$data$panel))
    }
  }
}

test_that("the category labels stand at the left of each row of panels", {
  p <- facet_box(facet_box_data(), facet_ncol = 2)
  expect_false(p$facet$params$axis_labels$y)
  expect_equal(heading_panels(p), c("a", "c"))
})

test_that("a single column keeps the labels in every panel it has", {
  p <- facet_box(facet_box_data(), facet_ncol = 1)
  expect_equal(heading_panels(p), c("a", "b", "c", "d"))
})

test_that("panels with other categories keep their own labels", {
  d <- facet_box_data()
  d <- d[!(d$panel == "b" & d$cat == "y"), ]
  p <- facet_box(d, facet_ncol = 2)
  expect_true(p$facet$params$axis_labels$y)
})

test_that("facet_labels forces either way", {
  d <- facet_box_data()
  expect_true(facet_box(d, facet_labels = FALSE)$facet$params$axis_labels$y)
  d <- d[!(d$panel == "b" & d$cat == "y"), ]
  p <- facet_box(d, facet_ncol = 2, facet_labels = TRUE)
  expect_false(p$facet$params$axis_labels$y)
  expect_equal(heading_panels(p), c("a", "c"))
})

test_that("free categories keep the labels in every panel", {
  d <- facet_box_data()
  p <- facet_box(d, facet_scales = "free_y")
  expect_true(p$facet$params$axis_labels$y)
  expect_message(p <- facet_box(d, facet_scales = "free", facet_labels = TRUE),
                 "is ignored")
  expect_true(p$facet$params$axis_labels$y)
})

# The faces of the labels of the value axis, from the axis guide.
value_label_faces <- function(p) {
  scale <- p$scales$get_scales("y")
  scale$guide$build_labels(
    key = data.frame(.value = c(-1, 0, 1), y = c(0.1, 0.5, 0.9),
                     .label = c("-1", "0", "1")),
    elements = list(text = ggplot2::calc_element("axis.text.x.top",
                                                 ggplot2::theme_grey())),
    params = list(aes = "y", vertical = FALSE)
  )
}

find_text <- function(g) {
  if (inherits(g, "text")) return(g)
  if (inherits(g, "gTree")) for (ch in g$children) {
    out <- find_text(ch)
    if (!is.null(out)) return(out)
  }
  NULL
}

test_that("the tick label at zero of the value axis is bold", {
  d <- facet_box_data()
  d$p5 <- -1
  p <- facet_box(d)
  text <- find_text(value_label_faces(p)[[1]])
  expect_equal(text$label, c("-1", "0", "1"))
  # 2 is the code grid gives to bold
  expect_equal(text$gp$font, c(plain = 1L, bold = 2L, plain = 1L))
  expect_equal(p$scales$get_scales("y")$labels(0), "0")
  p <- facet_box(d, bold_zero = FALSE)
  expect_false(inherits(p$scales$get_scales("y")$guide, "Guide"))
})

test_that("value_axis = \"both\" makes the zero bold on both axes", {
  d <- facet_box_data()
  d$p5 <- -1
  p <- facet_box(d, value_axis = "both")
  scale <- p$scales$get_scales("y")
  expect_true(inherits(scale$guide, "GuideAxis"))
  expect_true(inherits(scale$secondary.axis$guide, "GuideAxis"))
})

test_that("bold_zero keeps the height of the value axis", {
  d <- facet_box_data()
  d$p5 <- -1
  height <- function(bold) {
    g <- ggplot2::ggplotGrob(facet_box(d, bold_zero = bold))
    i <- grep("^axis-t", g$layout$name)[1]
    grid::convertHeight(g$heights[g$layout$t[i]], "mm", valueOnly = TRUE)
  }
  expect_equal(height(TRUE), height(FALSE))
})
