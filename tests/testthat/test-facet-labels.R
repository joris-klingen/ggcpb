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

test_that("the tick label at zero of the value axis is bold", {
  d <- facet_box_data()
  d$p5 <- -1
  labs <- function(...) {
    p <- facet_box(d, ...)
    p$scales$get_scales("y")$labels(c(-1, 0, 1))
  }
  out <- labs()
  expect_true(is.expression(out))
  expect_equal(deparse(out[[2]]), "bold(\"0\")")
  expect_equal(as.character(out[[1]]), "-1")
  expect_false(is.expression(labs(bold_zero = FALSE)))
})

test_that("no tick at zero leaves the labels as they are", {
  d <- facet_box_data()
  p <- facet_box(d)
  expect_false(is.expression(p$scales$get_scales("y")$labels(c(1, 2, 3))))
})
