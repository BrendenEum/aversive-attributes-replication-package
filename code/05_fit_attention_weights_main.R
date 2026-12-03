# Step 05: the main attention-weight regression of the paper, fit to the data.
# One task per range condition.
#
#   Rscript code/05_fit_attention_weights_main.R <task number: 1 = Narrow, 2 = Wide>
#
# A hierarchical Bayesian logistic regression (brms) of the choice on a utility
# for every attribute value and an attention weight (the effect of a second of
# dwell) for every cell, pooled over the two studies, with a random slope per
# participant for every utility and every weight. The data frame it is fit to
# and its formula are built by main_model_data() and main_model_formula() in
# code/utilities/attention_weight_models.R.
#
# The fit is saved to intermediate/brm_fits/attention_weights_main_<range>.rds.
# If the file already exists, brm()
# loads it instead of fitting again, so the pipeline can be restarted.

library(tidyverse)
library(brms)
source(here::here("code/settings.R"))   # folders, sampler settings, build_pas(), build_boxlong()

task <- as.integer(commandArgs(trailingOnly = TRUE)[1])
if (is.na(task) || !(task %in% 1:2)) stop("Give a task number: 1 = Narrow, 2 = Wide.")
range <- c("Narrow", "Wide")[task]

# The data.
pas_raw <- read_csv(file.path(data_dir, "main_data.csv"), show_col_types = FALSE)
pas     <- build_pas(pas_raw)        # one row per trial
boxlong <- build_boxlong(pas)        # one row per box

# The regression: its data frame (one row per trial) and its formula.
dat           <- main_model_data(range, boxlong, pas)
model_formula <- main_model_formula(dat)
print(model_formula)

# Weakly informative priors.
priors <- c(
  prior(normal(0, 2.5), class = "b"),
  prior(normal(0, 2),   class = "Intercept")
)

fit <- brm(
  formula = model_formula,
  data    = dat,
  family  = bernoulli(),
  prior   = priors,
  chains  = BRMS_CHAINS, iter = BRMS_ITER, seed = BRMS_SEED,
  cores   = min(BRMS_CHAINS, n_cores()),      # one core per chain
  control = list(adapt_delta = 0.95, max_treedepth = 12),
  backend = "cmdstanr",
  file    = file.path(fit_dir, paste0("attention_weights_main_", tolower(range)))
)

cat("Done", format(Sys.time()), "\n")
