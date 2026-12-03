# Plot theme, figure sizes and colors shared by every figure.

# Figure size.
.figw = 9
.figh = 6.5

# Text size.
.print_width = 6.5
.fontscale   = (2 * .figw) / .print_width
.tick_pt     = 8     # axis tick labels and legend labels
.title_pt    = 10    # axis titles, legend title, Study titles and Study strips
.strip_pt    = 7     # attribute-type facet labels (Aversive (N), ...), not bold

.myPlot = list(
  theme_bw(),
  coord_cartesian(expand=T, default=T),
  theme(
    legend.position="None",
    legend.background=element_blank(),
    legend.key = element_rect(fill = NA),
    legend.key.size = unit(1.5 * .tick_pt * .fontscale, "pt"),
    #legend.spacing.x = unit(0.1, 'cm'),
    #legend.spacing.y = unit(0.1, 'cm'),
    plot.margin = unit(c(.5,.5,.5,.5), "cm"),
    panel.grid.major = element_blank(),
    panel.grid.minor = element_blank(),
    plot.title = element_text(size = .title_pt * .fontscale),
    axis.title = element_text(size = .title_pt * .fontscale),
    axis.text = element_text(size = .tick_pt * .fontscale),
    legend.title = element_text(size = .title_pt * .fontscale),
    legend.text = element_text(size = .tick_pt * .fontscale)
  )
)


.linewidth = 1.5

# Colors and marker shapes of the two range conditions.
# Pass directly to scale_*_manual(values = ...).
.wn_colors    = c("Narrow" = "#5DADE2", "Wide" = "#004990")             # light and dark blue (darker = wider range)
.wn_shapes    = c("Narrow" = 16,        "Wide" = 17)                    # filled circle / triangle
