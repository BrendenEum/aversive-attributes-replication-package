# Step 09: fit the main attention-weight regression (the model of step 05) to
# the choices simulated in step 08. One task = one fit.
#
#   Rscript code/09_fit_attention_weights_simulated.R <task number, 1 to 100>
#
# 100 fits: 5 variants of the Bayesian model x 2 range conditions x 10
# replicates of the simulated choices. The model, its priors and its sampler
# settings are those of step 05, so the attention weights of a model variant
# and of the data are estimated in the same way. With 8 cores a fit takes 2
# to 5.5 hours (four chains, two cores each).
#
# A fit is about 1.4 GB, so it is not kept. What is kept, in
# intermediate/brm_fits/attention_weights_simulated_<variant>_<range>_rep<k>_draws.rds,
# is what the notebook needs: the draws of the population-level coefficients,
# their convergence diagnostics, and the sampler's warnings. A task whose file
# already exists does nothing, so the pipeline can be restarted.

library(tidyverse)
library(brms)
library(posterior)
source(here::here("code/settings.R"))   # folders, sampler settings, main_model_formula(), N_SIM_REPLICATES

# -----------------------------------------------------------------------------
# The tasks
# -----------------------------------------------------------------------------
# Replicate 1 of every variant and range condition first, then replicate 2,
# and so on.
tasks <- tibble()
for (k in 1:N_SIM_REPLICATES) {
  for (v in c("cond_lam", "cond_lam1", "type_lam", "zero", "flat")) {
    for (r in c("Narrow", "Wide")) {
      tasks <- bind_rows(tasks, tibble(variant = v, range = r, replicate = k))
    }
  }
}

task <- as.integer(commandArgs(trailingOnly = TRUE)[1])
if (is.na(task) || task < 1 || task > nrow(tasks)) {
  print(as.data.frame(tasks))
  stop("Give a task number from 1 to ", nrow(tasks), " (the rows above).")
}
variant_name <- tasks$variant[task]
range        <- tasks$range[task]
k            <- tasks$replicate[task]

stem       <- paste0(variant_name, "_", tolower(range), "_rep", k)
in_file    <- file.path(sim_dir, paste0("sim_", stem, ".rds"))
draws_file <- file.path(fit_dir, paste0("attention_weights_simulated_", stem, "_draws.rds"))
if (file.exists(draws_file)) {
  cat("Already done:", draws_file, "\n")
  quit(save = "no")
}

# -----------------------------------------------------------------------------
# The regression
# -----------------------------------------------------------------------------
dat           <- readRDS(in_file)            # from step 08
model_formula <- main_model_formula(dat)     # the main model's formula

# Weakly informative priors (the same as in step 05).
priors <- c(
  prior(normal(0, 2.5), class = "b"),
  prior(normal(0, 2),   class = "Intercept")
)

# One core per chain. Cores beyond that speed up each chain (brms calls this
# threading): with 8 cores and 4 chains, 2 threads per chain. It gives the
# same posterior, faster.
cores   <- n_cores()
threads <- max(1L, cores %/% BRMS_CHAINS)
cat(sprintf("Fitting %s, %s, replicate %d: %d trials, %d participants, %d cores, %d chains x %d iterations, %d thread(s) per chain\n",
            variant_name, range, k, nrow(dat), n_distinct(dat$Subject), cores, BRMS_CHAINS, BRMS_ITER, threads))

start <- Sys.time()
fit <- brm(
  formula = model_formula,
  data    = dat,
  family  = bernoulli(),
  prior   = priors,
  chains  = BRMS_CHAINS, iter = BRMS_ITER, seed = BRMS_SEED,
  cores   = min(BRMS_CHAINS, cores),
  control = list(adapt_delta = 0.95, max_treedepth = 12),
  threads = threading(threads),
  backend = "cmdstanr"
)
hours <- as.numeric(difftime(Sys.time(), start, units = "hours"))

# -----------------------------------------------------------------------------
# What is kept from the fit
# -----------------------------------------------------------------------------
# The draws of the population-level coefficients (the intercept, the Study 2
# term, the utilities, the attention weights), their Rhat and effective
# sample sizes, and how often the sampler ran into trouble.
draws   <- as_draws_df(fit, variable = "^b_", regex = TRUE)
summary <- summarise_draws(draws, "mean", "sd", ~quantile2(.x, probs = c(0.025, 0.975)), "rhat", "ess_bulk", "ess_tail")
sampler <- nuts_params(fit)

kept <- list(
  variant = variant_name, range = range, rep = k,
  draws   = draws,
  summary = summary,
  n_divergent     = sum(sampler$Value[sampler$Parameter == "divergent__"]),
  n_max_treedepth = sum(sampler$Value[sampler$Parameter == "treedepth__"] >= 12),
  n_trials = nrow(dat), n_subjects = n_distinct(dat$Subject),
  elapsed_hours = hours
)
saveRDS(kept, draws_file)

cat(sprintf("Done in %.2f h: %d divergent transitions, %d max-treedepth hits, largest Rhat %.3f, smallest bulk ESS %.0f\n",
            hours, kept$n_divergent, kept$n_max_treedepth, max(summary$rhat, na.rm = TRUE), min(summary$ess_bulk, na.rm = TRUE)))
