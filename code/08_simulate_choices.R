# Step 08: simulate choices from each variant of the Bayesian model, for step
# 09 to fit.
#
#   Rscript code/08_simulate_choices.R
#
# For each of the five variants, the cross-validation (steps 02 and 04) gives
# every trial a probability of choosing left from a fit that did not see that
# trial. Here we draw choices from those probabilities: ten replicates per
# variant, each replicate one simulated choice for every trial. A replicate is
# a full copy of the data with the simulated choices in place of the real
# ones, so the regression of step 09 sees exactly the data's design.
#
# For every variant, replicate and range condition, the data frame that the
# main attention-weight regression is fit to (main_model_data(), the same
# function step 05 uses for the real data) is saved to
# intermediate/simulated/sim_<variant>_<range>_rep<k>.rds.

library(tidyverse)
source(here::here("code/settings.R"))   # folders, build_pas(), build_boxlong(), main_model_data(), N_SIM_REPLICATES

# The data.
pas_raw <- read_csv(file.path(data_dir, "main_data.csv"), show_col_types = FALSE)
pas     <- build_pas(pas_raw)        # one row per trial
boxlong <- build_boxlong(pas)        # one row per box

# The five variants: the main model first, then the four of the supplement.
variants <- c("cond_lam", "cond_lam1", "type_lam", "zero", "flat")

for (variant_name in variants) {
  # The variant's held-out predictions: one row per trial, with
  # p_left_heldout, the probability of choosing left.
  cv_file <- file.path(bayes_dir, paste0("cv_", variant_name, ".rds"))
  if (!file.exists(cv_file)) {
    stop("Missing ", cv_file, ". Run steps 02 and 04 first.")
  }
  pred <- readRDS(cv_file)$pred

  # The same seed for every variant. The replicates are drawn one after the
  # other, so replicate k always uses the k-th block of random numbers.
  set.seed(1)
  for (k in 1:N_SIM_REPLICATES) {
    # One simulated choice per trial: left (1) with probability p_left_heldout.
    simulated_choice <- as.integer(runif(nrow(pred)) < pred$p_left_heldout)

    # The trial-level and the box-level data with the simulated choices.
    sim_trials <- tibble(Subject = pred$Subject, Trial = pred$Trial, WN = pred$WN, Study = pred$Study,
                         ChooseL = simulated_choice)
    sim_boxes  <- boxlong %>%
      select(-ChooseL) %>%
      inner_join(sim_trials %>% select(Subject, Trial, ChooseL), by = c("Subject", "Trial"))

    for (range in c("Narrow", "Wide")) {
      # The regression's data frame. (The main model does not use the Study
      # column that main_model_data() also returns.)
      dat <- main_model_data(range, sim_boxes, sim_trials) %>% select(-Study)
      stopifnot(!anyNA(dat))

      out_file <- file.path(sim_dir, paste0("sim_", variant_name, "_", tolower(range), "_rep", k, ".rds"))
      saveRDS(dat, out_file)
      cat(sprintf("%-10s %-6s replicate %2d: %6d trials, %4d participants, share of left choices %.3f\n",
                  variant_name, range, k, nrow(dat), n_distinct(dat$Subject), mean(dat$ChooseL)))
    }
  }
}

cat("Done", format(Sys.time()), "\n")
