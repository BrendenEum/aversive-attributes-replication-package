# Plot pieces that more than one figure uses. plot_options.R (sizes, colors,
# the .myPlot theme) must be sourced first.

# Layout conventions for every figure:
#   - Narrow vs Wide is shown with color AND marker shape (wn_scales below).
#   - Attribute type (N / B / P) is shown by faceting, so it needs no color.
#   - Study is a title over each half of a combined figure, or a facet strip in
#     figures that have no other faceting.
#   - Size: every figure is 2 * .figw wide and (number of rows) * .figh tall,
#     and all text sizes come from .tick_pt / .title_pt / .strip_pt in
#     MyPlotOptions.
study_labels <- as_labeller(c("1" = "Study 1", "2" = "Study 2"))
type_labels  <- as_labeller(c("N" = "Aversive (N)", "B" = "Ambivalent (B)", "P" = "Appetitive (P)"))

# Strips that say Study 1 / Study 2 (same look as the Study titles).
strip_style <- theme(
  strip.background = element_blank(),
  strip.text       = element_text(size = .title_pt * .fontscale, face = "bold")
)
# Strips that say Aversive / Ambivalent / Appetitive. Small and not bold so
# that all three fit on one line over a facet.
type_strip_style <- theme(
  strip.background = element_blank(),
  strip.text       = element_text(size = .strip_pt * .fontscale)
)
no_strip <- theme(strip.text = element_blank())

# Title over each study's half of a combined figure.
study_title <- theme(plot.title = element_text(hjust = 0.5, face = "bold", size = .title_pt * .fontscale))

# Narrow / Wide colors and markers. Both scales are named "Range", so ggplot
# merges them into a single legend.
wn_scales <- list(
  scale_color_manual(name = "Range", values = .wn_colors),
  scale_shape_manual(name = "Range", values = .wn_shapes)
)

# Nudge Narrow and Wide points apart slightly so they don't sit on top of each
# other (the two ranges share most of their x-values).
wn_dodge <- position_dodge(width = 2)

# x-axis ticks for the N / B / P facets, where x is an attribute value. At this
# text size, labeling every value ("-50 -40 -30 -20 -10") makes the labels run
# into each other, so we label every other value of the Wide range instead.
# With free x scales, ggplot calls this once per facet with that facet's limits.
x_attr_breaks <- function(limits) {
  if (limits[2] < 0) return(c(-50, -30, -10))   # aversive facet
  if (limits[1] > 0) return(c(10, 30, 50))      # appetitive facet
  c(-20, 0, 20)                                 # ambivalent facet
}

# Legends. .myPlot hides legends by default, so every plot with a Range legend
# turns it on with legend_bottom. In a combined figure, guide_area() at the
# bottom collects the identical legends into one centered legend.
legend_bottom <- theme(legend.position = "bottom")
legend_right <- theme(legend.position = "right")

# Point and error-bar sizes for the means +/- SE in every figure. Fitted lines
# use .linewidth from MyPlotOptions.
pt_size      <- 0
pt_linewidth <- 0.7

# -----------------------------------------------------------------------------
# Attention weights by attribute type and value
# -----------------------------------------------------------------------------

# One quantity (attention weight or utility) by type and value, Narrow and
# Wide overlaid.
plot_by_range <- function(d, title, ylab, ylim = NULL) {
  ggplot(d, aes(x = value, y = estimate, color = WN, shape = WN)) +
    facet_wrap(~ type, scales = "free_x", labeller = type_labels) +
    geom_hline(yintercept = 0, linetype = "dotted", color = "grey50") +
    geom_line(linewidth = .linewidth, position = wn_dodge) +
    geom_pointrange(aes(ymin = lo, ymax = hi), size = pt_size, linewidth = .linewidth, position = wn_dodge) +
    wn_scales +
    labs(x = "Attribute Value", y = ylab, title = title) +
    .myPlot + type_strip_style + study_title + legend_right + theme(legend.direction = "vertical") +
    coord_cartesian(ylim = ylim) +
    scale_x_continuous(breaks = x_attr_breaks)
}

# Background of the attention-weight figure. The plot area is shaded by what
# the sign of a weight means. Above zero, looking at a value makes its option
# more likely to be chosen (green). Below zero, it makes the option less likely
# to be chosen (red). Both the shading and its labels are faint, so that the
# data and the model stay in front.
attract_color <- "#2E7D32"   # green
repel_color   <- "#C0392B"   # red
shade_alpha   <- 0.08        # how strong the green and red backgrounds are
density_alpha <- 0.33        # opacity of the posterior fills (the vertical lines are drawn over the fills)
label_alpha   <- density_alpha   # how strong the two labels are: the same as the posteriors, so that their red and green match
prior_alpha   <- 0.2         # opacity of the prior's fill: lighter than the posteriors, so that it tints them less where they overlap
noise_alpha   <- 0.25        # opacity of the sampling-noise fills
shade_pt      <- 7           # printed size of the two labels, in points

# The two labels go in the aversive facet only (the first one): "Attracts" in
# its top right corner and "Repels" in its bottom right corner. Each is written
# on three lines ("\n" starts a new line), so that it is narrow enough to stay
# to the right of that facet's data and of the lines at the prior means.
# x = Inf and y = +/-Inf pin a label to a corner, and hjust / vjust move it
# just inside.
shade_labels <- tibble(
  type  = factor("N", levels = c("N", "B", "P")),
  label = c("Attention\nAttracts\nChoice", "Attention\nRepels\nChoice"),
  y     = c(Inf, -Inf),
  vjust = c(1.15, -0.15),
  color = c(attract_color, repel_color)
)

# The layers, in the order they are drawn. Add them to a plot right after the
# facets, so that everything else is drawn on top of them.
weight_shading <- list(
  annotate("rect", xmin = -Inf, xmax = Inf, ymin = 0,    ymax = Inf, fill = attract_color, alpha = shade_alpha),
  annotate("rect", xmin = -Inf, xmax = Inf, ymin = -Inf, ymax = 0,   fill = repel_color,   alpha = shade_alpha),
  geom_text(data = shade_labels, aes(x = Inf, y = y, label = label, vjust = vjust),
            hjust = 1.08, color = shade_labels$color, alpha = label_alpha, fontface = "bold",
            lineheight = 0.9, size = shade_pt * .fontscale / .pt, inherit.aes = FALSE)
)

# Data (points with their intervals, no connecting lines) and a model (lines,
# no points) in the same panels, Narrow and Wide overlaid: geometry tells data
# from model, color tells the range condition. The model's simulation error is
# not drawn; it shrinks with the number of simulated choices. The background is
# shaded by the sign of the weight (weight_shading above). Every facet has the
# same x-axis (attr_xlim and attr_breaks below), so that slopes can be compared
# across the attribute types. If `prior_mean` is given, a line marks it in
# every facet, from a weight of zero down to the bottom of the panel. It is a
# vector named by range condition, e.g. c(Narrow = -17, Wide = -31), and each
# condition's line has its own line type (prior_linetypes), as in the belief
# panels.
# The legend is titled "Range". Its first two keys are the range conditions,
# and the lines at the prior means add one key each ("Narrow Prior Mean",
# "Wide Prior Mean").
attr_xlim       <- c(-55, 55)          # the x-axis ends exactly here (no padding)
attr_breaks     <- seq(-40, 40, 20)    # x-axis ticks
# The model's prior and the line at its mean are mustard in both range
# conditions. Only the line type of the line at the mean tells them apart:
# dotted for the Narrow condition, long-dashed for the Wide condition.
prior_color     <- "#C99700"
prior_linetypes <- c("Narrow" = "dotted", "Wide" = "longdash")
# Both lines are thinner than the data's lines. The dotted one is a little
# wider than the long-dashed one, because dots are harder to see than dashes.
prior_linewidths <- c("Narrow" = 0.9 * .linewidth, "Wide" = 0.6 * .linewidth)

plot_overlay <- function(data_w, model_w, title, ylab, ylim = NULL, prior_mean = NULL) {
  # The lines at the prior means: one row per range condition, with the name of
  # its legend key. With no prior means the table is empty and nothing is drawn.
  prior_lines <- tibble(key = character(0), x = numeric(0), linewidth = numeric(0))
  for (rng in names(prior_mean)) {
    prior_lines <- bind_rows(prior_lines, tibble(key = paste(rng, "Prior Mean"), x = prior_mean[[rng]],
                                                 linewidth = prior_linewidths[[rng]]))
  }

  # One legend for everything. Its keys, in order: the two range conditions
  # (drawn by the data and model layers, in the range colors), then one key per
  # prior-mean line (drawn by that layer: mustard, with its line type). The
  # color and the line type scales have the same name and the same keys
  # (limits), so ggplot merges them into a single legend.
  keys            <- c("Narrow", "Wide", prior_lines$key)
  key_colors      <- c(.wn_colors[c("Narrow", "Wide")], setNames(rep(prior_color, nrow(prior_lines)), prior_lines$key))
  key_linetypes   <- c("Narrow" = "solid", "Wide" = "solid",
                       setNames(prior_linetypes[str_remove(prior_lines$key, " Prior Mean")], prior_lines$key))
  key_linewidths  <- c(.linewidth, .linewidth, prior_lines$linewidth)

  ggplot(mapping = aes(x = value, color = WN)) +
    facet_wrap(~ type, labeller = type_labels) +
    weight_shading +
    geom_hline(yintercept = 0, linetype = "dotted", color = "grey50") +
    geom_segment(data = prior_lines, aes(x = x, xend = x, y = -Inf, yend = 0, color = key, linetype = key, linewidth = linewidth),
                 inherit.aes = FALSE) +
    geom_line(data = model_w, aes(y = estimate, group = WN), linewidth = .linewidth, position = wn_dodge) +
    geom_pointrange(data = data_w, aes(y = estimate, ymin = lo, ymax = hi),
                    size = pt_size, linewidth = .linewidth, position = wn_dodge) +
    scale_color_manual(name = "Range", values = key_colors, limits = keys) +
    scale_linetype_manual(name = "Range", values = key_linetypes, limits = keys) +
    scale_linewidth_identity() +
    guides(color = guide_legend(override.aes = list(linewidth = key_linewidths))) +
    labs(x = "Attribute Value", y = ylab, title = title) +
    .myPlot + type_strip_style + study_title + legend_right + theme(legend.direction = "vertical") +
    # Facet titles at the size of the axis titles. This figure has one row of
    # three wide facets, so they fit (type_strip_style is smaller because the
    # other figures squeeze three facets into half the width).
    theme(strip.text = element_text(size = .title_pt * .fontscale)) +
    # The x-axis ends exactly at attr_xlim (no padding); y keeps its usual padding.
    coord_cartesian(xlim = attr_xlim, ylim = ylim,
                    expand = c(top = TRUE, right = FALSE, bottom = TRUE, left = FALSE)) +
    scale_x_continuous(breaks = attr_breaks)
}

# Data (points with 95% intervals, no connecting lines) and one model (lines,
# no points) in the same panels, Narrow and Wide overlaid: geometry tells data
# from model, color tells the range condition. The model's own 95% HDIs are
# not drawn. (plot_overlay(), above, is the main figure's version of this plot,
# with the shaded background and the prior means.)
plot_variant_overlay <- function(data_w, model_w, title, ylim = c(-0.5, 0.5)) {
  ggplot(mapping = aes(x = value, color = WN)) +
    facet_wrap(~ type, scales = "free_x", labeller = type_labels) +
    geom_hline(yintercept = 0, linetype = "dotted", color = "grey50") +
    geom_line(data = model_w, aes(y = estimate, group = WN), linewidth = .linewidth, position = wn_dodge) +
    geom_pointrange(data = data_w, aes(y = estimate, ymin = lo, ymax = hi, shape = WN),
                    size = pt_size, linewidth = .linewidth, position = wn_dodge) +
    wn_scales +
    labs(x = "Attribute Value", y = "Attention Weight", title = title) +
    .myPlot + type_strip_style + study_title + legend_right + theme(legend.direction = "vertical") +
    scale_x_continuous(breaks = x_attr_breaks) +
    coord_cartesian(ylim = ylim)
}

# A column of three stacked panels (aversive, ambivalent, appetitive), each a
# plot of its own so that each has an x-axis. Only the top panel keeps the
# title (the range condition), only the middle one the y-axis title, and only
# the bottom one the x-axis title.
stack_panels <- function(top, middle, bottom) {
  (top + labs(x = NULL, y = NULL)) /
    (middle + labs(title = NULL, x = NULL)) /
    (bottom + labs(title = NULL, y = NULL))
}

# -----------------------------------------------------------------------------
# Belief distributions of the Bayesian model (rows 2 and 3 of the
# attribute-level figure, and its supplementary version)
# -----------------------------------------------------------------------------

demo_time  <- 1.05       # seconds of looking in the demonstration
null_level <- 0.95       # a posterior is "null" if its HDI of this level contains the prior mean
null_color <- "grey45"   # posteriors with a null attentional effect

# The four kinds of curve, in the order of the legend, and their legend labels
# (the long names go on two lines so that the legend fits in one column).
belief_levels <- c("Prior", "Posterior (Attentional Repulsion)", "Posterior (Null Attentional Effect)", "Posterior (Attentional Attraction)")
belief_labels <- setNames(c("Prior", "Posterior\n(Attentional Repulsion)", "Posterior\n(Null Attentional Effect)",
                            "Posterior\n(Attentional Attraction)"), belief_levels)

# The belief panels of one range condition ("Narrow" or "Wide"), given the fit
# of the main Bayesian model (`bayes_fit`, for its prior position q and its
# median sampling noise exp(mu)) and the box-level data (`boxlong`, for the
# values of the design). Returns a
# list with the plot, its legend as a separate object, the prior mean, and the
# table of the demonstration boxes. `legend_keys` says which kinds of curve get
# a key in the legend (all of them by default). `demo_boxes` says which boxes
# get a posterior: a table with one row per box and the columns type ("N", "B"
# or "P") and value. Without it, the boxes are the lowest and the highest value
# of each attribute type in this condition. `stacked` picks the layout:
#   FALSE (a row of the main figure): the three attribute types side by side,
#         without facet titles, each with x ticks at its own boxes, and a line
#         at the prior mean.
#   TRUE  (the supplementary figure): each attribute type titled, under the
#         name of the range condition, with x ticks at the values of the
#         boxes. Besides the line at the prior mean, an opaque line marks the
#         mean of every posterior, in the posterior's color. The supplementary
#         figure asks for one attribute type at a time (`types`) and stacks the
#         panels itself, so that every panel has an x-axis of its own. Stacking
#         puts a value at the same horizontal position in every attribute type,
#         so posterior means can be compared down a column.
# `types` says which attribute types get a panel (all three by default).
make_belief_panels <- function(range, bayes_fit, boxlong, legend_keys = belief_levels, demo_boxes = NULL, stacked = FALSE,
                               types = c("N", "B", "P")) {
  # The prior of the condition: the 18 values of its design (6 per attribute
  # type, each counted once), a mean a fraction q of the way from their minimum
  # to their maximum, and their SD.
  design     <- boxlong %>% filter(WN == range) %>% distinct(type, value)
  prior_mean <- min(design$value) + bayes_fit$q[[range]] * (max(design$value) - min(design$value))
  prior_sd   <- sd(design$value)

  # Looking for demo_time seconds with the median sampling noise: the relative
  # precision of the sample (pi in the paper) and the SD of the posterior.
  demo_noise <- exp(bayes_fit$mu[[range]])
  demo_pi    <- (demo_time / demo_noise^2) / (1 / prior_sd^2 + demo_time / demo_noise^2)
  post_sd    <- sqrt(1 / (1 / prior_sd^2 + demo_time / demo_noise^2))

  # Half the width of a posterior's HDI. The posterior is normal, so its HDI is
  # centered on its mean: mean +/- 1.96 SDs at the 95% level.
  hdi_half <- qnorm(1 - (1 - null_level) / 2) * post_sd

  # The boxes of the demonstration: by default the lowest and the highest
  # value of each attribute type in this condition, otherwise the boxes that
  # were asked for.
  if (is.null(demo_boxes)) {
    demo_boxes <- design %>%
      group_by(type) %>%
      filter(value == min(value) | value == max(value)) %>%
      ungroup()
  }

  # The posterior mean moves from the prior mean toward the true value. The
  # attentional effect is null if the prior mean is still inside the
  # posterior's HDI. If not, attention repels when the posterior is below the
  # prior mean and attracts when it is above.
  belief_demo <- demo_boxes %>%
    filter(type %in% types) %>%
    mutate(type = factor(as.character(type), levels = c("N", "B", "P"))) %>%
    arrange(type, value) %>%
    mutate(
      post_mean = prior_mean + demo_pi * (value - prior_mean),
      hdi_lo    = post_mean - hdi_half,
      hdi_hi    = post_mean + hdi_half,
      belief    = case_when(
        prior_mean >= hdi_lo & prior_mean <= hdi_hi ~ belief_levels[3],
        post_mean < prior_mean                      ~ belief_levels[2],
        TRUE                                        ~ belief_levels[4]
      )
    )

  # The curves. The prior is the same in every panel. Each posterior goes in
  # the panel of its attribute type and is only drawn within 4 SDs of its mean,
  # so that its line doesn't run along the x-axis for the rest of the panel.
  prior_curves <- tibble()
  for (ty in types) {
    x <- seq(attr_xlim[1], attr_xlim[2], length.out = 400)
    prior_curves <- bind_rows(prior_curves, tibble(type = ty, belief = "Prior", x = x, density = dnorm(x, prior_mean, prior_sd)))
  }
  post_curves <- tibble()
  for (i in 1:nrow(belief_demo)) {
    x <- seq(max(attr_xlim[1], belief_demo$post_mean[i] - 4 * post_sd),
             min(attr_xlim[2], belief_demo$post_mean[i] + 4 * post_sd), length.out = 200)
    post_curves <- bind_rows(post_curves, tibble(type = as.character(belief_demo$type[i]), belief = belief_demo$belief[i],
                                                 curve = paste("Posterior", belief_demo$value[i]),
                                                 x = x, density = dnorm(x, belief_demo$post_mean[i], post_sd)))
  }
  # A kind of posterior that should have a key in the legend, but that this
  # range condition doesn't have, still needs something in the data: ggplot
  # only draws a key for a value that is in the data. It gets a curve of zero
  # height along the x-axis, which draws nothing in the panel.
  for (key in setdiff(legend_keys, c("Prior", post_curves$belief))) {
    post_curves <- bind_rows(post_curves, tibble(type = types[1], belief = key, curve = paste("No", key),
                                                 x = attr_xlim, density = 0))
  }
  prior_curves <- prior_curves %>% mutate(type = factor(type, levels = c("N", "B", "P")), belief = factor(belief, levels = belief_levels))
  post_curves  <- post_curves  %>% mutate(type = factor(type, levels = c("N", "B", "P")), belief = factor(belief, levels = belief_levels))

  # Colors. The prior is mustard, like the line at its mean. The posteriors
  # use the red and green of the shading in the
  # attention-weight panels, and grey for a null effect. shown_levels are the
  # kinds of curve that are actually drawn, and shown_keys those of them that
  # get a key in the legend.
  belief_colors <- setNames(c(prior_color, repel_color, null_color, attract_color), belief_levels)
  shown_levels  <- belief_levels[belief_levels %in% c("Prior", as.character(post_curves$belief))]
  shown_keys    <- shown_levels[shown_levels %in% legend_keys]

  # The x-axis of each panel has ticks only at the true values of its two
  # boxes. ggplot gives all facets the same ticks, so each panel gets its own
  # x scale through ggh4x (which needs scales = "free_x" in facet_wrap). The
  # panels still show the same range, because coord_cartesian() sets it.
  x_scales <- list()
  for (ty in types) {
    x_scales[[ty]] <- scale_x_continuous(breaks = belief_demo$value[belief_demo$type == ty])
  }

  # The line at the prior mean, in both layouts: mustard, with the line type of
  # the range condition.
  mean_lines <- list(geom_vline(xintercept = prior_mean, linetype = prior_linetypes[[range]],
                                color = prior_color, linewidth = prior_linewidths[[range]]))

  # What differs between the two layouts (see `stacked` above): the facets and
  # their x ticks, the lines at the posterior means, the titles, and the
  # legend's title.
  if (!stacked) {
    facets       <- list(facet_wrap(~ type, scales = "free_x"),
                         ggh4x::facetted_pos_scales(x = unname(x_scales)))
    titles       <- list(no_strip, theme(strip.background = element_blank()))
    legend_title <- range
  } else {
    facets       <- list(facet_wrap(~ type, ncol = 1, labeller = type_labels),
                         scale_x_continuous(breaks = sort(unique(belief_demo$value))))
    # A solid, opaque line at the mean of every posterior, in its color, drawn
    # after (on top of) the line at the prior mean. These lines have no key of
    # their own in the legend.
    mean_lines   <- c(mean_lines,
                      list(geom_vline(data = belief_demo, aes(xintercept = post_mean, color = belief),
                                      linewidth = prior_linewidths[["Narrow"]]),
                           scale_color_manual(values = belief_colors, guide = "none")))
    titles       <- list(labs(title = range), study_title,
                         theme(strip.background = element_blank(),
                               strip.text = element_text(size = .title_pt * .fontscale)))
    legend_title <- NULL
  }

  # The layers, from back to front: the prior, the posteriors, and the vertical
  # lines, which are drawn last so that the posteriors don't cover them. All
  # densities are filled areas with no outline (opacity prior_alpha for the
  # prior and density_alpha for the posteriors). Same x range as the
  # attention-weight panels. The areas sit on the x-axis: the y-axis starts at
  # exactly 0, with no padding at the bottom.
  p <- ggplot(mapping = aes(x = x, y = density)) +
    facets +
    geom_area(data = prior_curves, aes(fill = belief), alpha = prior_alpha) +
    geom_area(data = post_curves, aes(fill = belief, group = curve), alpha = density_alpha, position = "identity") +
    mean_lines +
    scale_fill_manual(name = legend_title, values = belief_colors, limits = shown_levels,
                      breaks = shown_keys, labels = unname(belief_labels[shown_keys])) +
    scale_y_continuous(limits = c(0, NA)) +
    labs(x = "Attribute Value", y = "Probability") +
    .myPlot + titles +
    coord_cartesian(xlim = attr_xlim, expand = c(top = TRUE, right = FALSE, bottom = FALSE, left = FALSE))

  # The legend of these panels, as an object of its own, so that the figure can
  # put it in the fourth column (.myPlot hides legends, so the panels
  # themselves are drawn without it). Its title is the range condition. With no
  # keys to show there is no legend to take, so the title is written on its own
  # instead, where a legend's title would be (it still says which range
  # condition the row is).
  if (length(shown_keys) > 0) {
    legend <- cowplot::get_legend(
      p + theme(legend.position = "right", legend.direction = "vertical",
                legend.justification = c(0, 0.5), legend.key.spacing.y = unit(0.3, "cm"))
    )
  } else {
    legend <- grid::textGrob(range, x = unit(0.2, "cm"), hjust = 0,
                             gp = grid::gpar(fontsize = .title_pt * .fontscale))
  }

  list(plot = p, legend = legend, prior_mean = prior_mean, demo = belief_demo)
}
