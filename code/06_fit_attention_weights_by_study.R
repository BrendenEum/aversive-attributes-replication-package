# Step 06: the by-study attention-weight regression (supplement, "Attentional
# Weights by Study"), fit to the data. One task per range condition.
#
#   Rscript code/06_fit_attention_weights_by_study.R <task number: 1 = Narrow, 2 = Wide>
#
# The main model of step 05 with every population-level coefficient (the
# intercept, the utilities and the attention weights) crossed with study, to
# check that pooling the two studies in the main model is reasonable. Study 1
# is the reference level, so a Study 2 coefficient is the Study 1 coefficient
# plus its `:Study2` interaction. The formula is built by
# by_study_model_formula() in code/utilities/attention_weight_models.R.
#
# The fit is saved to
# intermediate/brm_fits/attention_weights_by_study_<range>.rds. If the file already exists, brm() loads it
# instead of fitting again.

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

# The regression. Its data frame is the main model's without the Study 2
# indicator S2: here study enters through the interactions with `Study`.
dat           <- main_model_data(range, boxlong, pas) %>% select(-S2)
model_formula <- by_study_model_formula(dat)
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
  file    = file.path(fit_dir, paste0("attention_weights_by_study_", tolower(range)))
)

cat("Done", format(Sys.time()), "\n")
