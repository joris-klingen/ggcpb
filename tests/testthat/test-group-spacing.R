test_that("a group heading stands 0.6 rows above its first category", {
  pos <- cpb_group_heading_positions(c("a", "b", "c"), c("g", "g", "g"),
                                     gap = 0.3, cat_gap = 1.2)
  # positions descend from the top: the heading, then the categories
  expect_equal(pos$heading, c(TRUE, FALSE, FALSE, FALSE))
  expect_equal(-diff(pos$pos), c(0.6, 1.2, 1.2))
})

test_that("the gap between groups is group_gap on top of one row", {
  pos <- cpb_group_heading_positions(c("a", "b", "c", "d"),
                                     c("g", "g", "h", "h"),
                                     gap = 0.3, cat_gap = 1.2)
  heads <- pos[pos$heading, ]
  last_g <- pos$pos[pos$cat %in% "b"]
  expect_equal(last_g - heads$pos[heads$grp == "h"], 1.3)
})

test_that("a one-category group named after itself stays on its heading row", {
  pos <- cpb_group_heading_positions(c("Totaal", "a", "b"),
                                     c("Totaal", "g", "g"))
  expect_equal(pos$heading[pos$grp == "Totaal"], TRUE)
  expect_equal(sum(pos$grp == "Totaal"), 1)
})

test_that("the box family takes group_gap and group_cat_gap", {
  d <- data.frame(cat = c("a", "b", "c"), grp = c("g", "g", "h"),
                  p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5)
  tall <- function(gap, cat_gap) {
    p <- cpb_box(d, x = cat, group = grp, p5 = p5, p25 = p25, p50 = p50,
                 p75 = p75, p95 = p95, orientation = "horizontal",
                 group_gap = gap, group_cat_gap = cat_gap)
    diff(range(ggplot2::ggplot_build(p)$layout$panel_scales_x[[1]]$range$range))
  }
  expect_gt(tall(0.3, 2), tall(0.3, 1.2))
  expect_gt(tall(1, 1.2), tall(0.3, 1.2))
})

vertical_groups <- function() {
  cats <- c("Totaal", "a", "b", "c", "d")
  data.frame(cat = factor(cats, levels = cats),
             grp = factor(c("Totaal", "g", "g", "h", "h"),
                          levels = c("Totaal", "g", "h")),
             p5 = 1, p25 = 2, p50 = 3, p75 = 4, p95 = 5)
}

test_that("a vertical chart has its groups as blocks from left to right", {
  rows <- cpb_group_columns(
    cpb_group_heading_positions(vertical_groups()$cat, vertical_groups()$grp),
    gap = 0.8
  )
  expect_equal(rows$cat, c("Totaal", "a", "b", "c", "d"))
  expect_equal(rows$pos, c(1, 2.8, 3.8, 5.6, 6.6))
  expect_false(any(rows$heading))
  # the group of one category with its own name has no name below it
  expect_equal(cpb_group_column_centres(rows), c(g = 3.3, h = 6.1))
})

test_that("vertical box and dot plots take group_gap, 0.8 by default", {
  d <- vertical_groups()
  pos <- function(p) sort(unique(ggplot2::layer_data(p, 1)$x))
  box <- function(...) {
    cpb_box(d, x = cat, group = grp, p5 = p5, p25 = p25, p50 = p50,
            p75 = p75, p95 = p95, orientation = "vertical", ...)
  }
  dot <- function(...) {
    cpb_dot(d, x = cat, y = p50, lower = p25, upper = p75, group = grp,
            orientation = "vertical", ...)
  }
  expect_equal(pos(box()), c(1, 2.8, 3.8, 5.6, 6.6))
  expect_equal(pos(dot()), c(1, 2.8, 3.8, 5.6, 6.6))
  expect_equal(pos(box(group_gap = 0.5)), c(1, 2.5, 3.5, 5, 6))
  # the group names stand below the categories, and the axis title line is
  # kept for them
  p <- box()
  expect_equal(p$labels$x, " ")
  expect_equal(attr(p, "cpb_legend_grid")$below_cm,
               cpb_group_labels_bottom_cm(as.character(d$cat)))
})
