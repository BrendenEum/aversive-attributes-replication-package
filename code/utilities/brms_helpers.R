# Reading estimates out of the brms fits.

# Draws of one cell's attention weight, e.g. aw_draws(main_draws, "Narrow",
# "N_neg30"), and of one cell's utility, e.g. u_draws(main_draws, "Narrow",
# "P_pos10"). `draws` is a list with one table of population-level draws per
# range condition.
aw_draws <- function(draws, range, cell) draws[[range]][[paste0("b_", cell)]]
u_draws  <- function(draws, range, cell) draws[[range]][[paste0("b_U_", cell)]]

# Parse cell names such as "N_neg30" into a type and a value for plotting.
parse_cells <- function(df) {
  df %>% mutate(
    type  = factor(str_sub(cell, 1, 1), levels = c("N", "B", "P")),
    value = as.numeric(str_extract(cell, "[0-9]+$")) * if_else(str_detect(cell, "_neg"), -1, 1)
  )
}

# Population-level effects of a brms fit as a tidy table: posterior median and
# 95% HDI for every b_ parameter (the "b_" prefix is dropped from the names).
# `draws` are the fit's population-level draws,
# as_draws_df(fit, variable = "^b_", regex = TRUE).
tidy_brms <- function(draws) {
  pars  <- grep("^b_", names(draws), value = TRUE)

  out <- tibble()
  for (par in pars) {
    x <- draws[[par]]
    h <- bayestestR::hdi(x, ci = 0.95)
    out <- bind_rows(out, tibble(
      term = str_remove(par, "^b_"), estimate = median(x),
      conf.low = h$CI_low, conf.high = h$CI_high
    ))
  }
  out
}

# Posterior medians of the subject-level SDs of a brms fit, named by predictor
# like sds_freq ("sd_Subject__SV_P" -> "SV_P").
sds_brms <- function(fit) {
  draws <- as_draws_df(fit, variable = "^sd_", regex = TRUE)
  pars  <- grep("^sd_", names(draws), value = TRUE)
  sds   <- c()
  for (par in pars) {
    sds[str_remove(par, "^sd_Subject__")] <- median(draws[[par]])
  }
  sds[cell_order(names(sds))]   # same order as the table rows
}

# Fit statistics of a brms fit, like gof_freq. modelsummary would compute LOO
# for these big fits, which takes forever, so we compute the Bayesian R2
# ourselves: conditional on the subject effects, and marginal (without them).
# 1,000 evenly spaced posterior draws are plenty for a median.
gof_brms <- function(fit, estimation = "Bayesian (brms)") {
  ids <- round(seq(1, ndraws(fit), length.out = 1000))
  tibble(
    nobs           = nrow(fit$data),
    r2.marginal    = median(bayes_R2(fit, re_formula = NA, summary = FALSE, draw_ids = ids)),
    r2.conditional = median(bayes_R2(fit, summary = FALSE, draw_ids = ids)),
    estimation     = estimation
  )
}

# The attention weights that one variant of the Bayesian model produces. Step
# 09 fits the main regression to ten sets of choices simulated from the
# variant and keeps a small file per fit (the population-level draws). Here
# the ten sets of draws of a range condition are stacked, which averages
# their posteriors. For every cell: estimate = median and lo / hi = 95% HDI of
# the stacked draws; se = their SD / sqrt(number of fits), the standard error
# of an average over independent fits. Returns one row per cell, Narrow first.
sim_draws_files <- function(name, rng) {
  list.files(fit_dir, full.names = TRUE,
             pattern = paste0("^attention_weights_simulated_", name, "_", tolower(rng), "_rep[0-9]+_draws\\.rds$"))
}
read_simulated_weights <- function(name) {
  weights <- tibble()
  for (rng in c("Narrow", "Wide")) {
    files <- sim_draws_files(name, rng)
    draws <- tibble()
    for (f in files) {
      draws <- bind_rows(draws, as_tibble(readRDS(f)$draws) %>% select(matches("^b_")))
    }
    cells <- names(draws) %>% str_subset("^b_[PNB]_(neg|pos)[0-9]+$") %>% str_remove("^b_")
    for (cell in cells) {
      x <- draws[[paste0("b_", cell)]]
      h <- bayestestR::hdi(x, ci = 0.95)
      weights <- bind_rows(weights, tibble(
        WN = rng, cell = cell, reps = length(files), estimate = median(x), se = sd(x) / sqrt(length(files)),
        lo = h$CI_low, hi = h$CI_high
      ))
    }
  }
  weights %>% mutate(WN = factor(WN, levels = c("Narrow", "Wide"))) %>% parse_cells()
}
