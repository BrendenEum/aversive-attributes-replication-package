# Step 03: parameter recovery for the main Bayesian model (variant cond_lam:
# one prior per range condition, shared loss aversion, per-subject noise a
# log-normal random effect with its mean and SD fitted per range condition;
# see code/model/fit_bayesian_model.R). One task = one simulated data set.
#
#   Rscript code/03_recover_parameters.R <task number, 1 to 20>
#
# For data set number <task>: draw true parameters (the subjects' sigmas from
# the true population distribution of their condition), simulate one choice
# per real trial (real stimuli, real dwell times), refit from scratch with the
# same procedure as the real data, and save the true and the recovered values
# (a subject's recovered sigma is the posterior mean) to
# intermediate/bayesian_model/parameter_recovery/dataset_<task>.rds. Trials
# with an unhovered box are dropped, as in the real fits. Step 04 collects the
# data sets.

library(tidyverse)
source(here::here("code/settings.R"))                    # folders, build_pas(), build_boxlong()
source(here::here("code/model/bayesian_model.R"))        # the model
source(here::here("code/model/fit_bayesian_model.R"))    # fitting it

N_DATASETS <- 20     # the true parameters of all 20 data sets are drawn below, whichever one this task fits
SEED       <- 2026
# Coarser profile grid than the real fit, to keep a dataset to ~1.5 minutes.
Q_GRID     <- c(-0.1, 0.1, 0.3, 0.5)


# Which data set this task does.
task <- as.integer(commandArgs(trailingOnly = TRUE)[1])
if (is.na(task) || task < 1 || task > N_DATASETS) stop("Give a task number from 1 to ", N_DATASETS)

# ---------------------------------------------------------------------------
# Real trial structure
# ---------------------------------------------------------------------------
pas_raw <- read_csv(file.path(data_dir, "main_data.csv"), show_col_types = FALSE)
pas     <- build_pas(pas_raw)
boxlong <- build_boxlong(pas)

variant  <- bayesian_variants()$cond_lam      # per-condition prior, shared loss aversion
prep     <- prepare_boxes(boxlong, variant)
subjects <- prep$subjects                      # Study, Subject, WN
conds    <- names(prep$cond)                   # "Narrow", "Wide"
# Sign of the true value difference per trial, to report simulated accuracy.
true_diff <- prep$all$trials %>% left_join(pas %>% select(Subject, Trial, Diff), by = c("Subject", "Trial"))

# ---------------------------------------------------------------------------
# True parameters of all data sets, drawn up front so that every task draws the same ones
# ---------------------------------------------------------------------------
set.seed(SEED)
true_params <- list()
for (d in seq_len(N_DATASETS)) {
  tp <- list(
    mu     = setNames(runif(length(conds), log(4), log(12)), conds),                    # population mean of log sigma per condition (fitted: exp(mu) ~ 6 Narrow, 9 Wide points per second)
    tau    = setNames(runif(length(conds), 0.3, 0.8), conds),                           # population SD of log sigma per condition (fitted ~0.5)
    s0     = setNames(rep(1, length(conds)), conds),                                    # prior SD fixed at the reference spread
    q      = setNames(runif(length(conds), -0.2, 0.6), conds),                          # prior position per condition
    lambda = setNames(rep(exp(runif(1, log(0.8), log(3))), length(conds)), conds)       # loss aversion, shared
  )
  # Noise per subject: a draw from their condition's population distribution.
  wn <- as.character(subjects$WN)
  tp$sigma <- setNames(exp(rnorm(nrow(subjects), tp$mu[wn], tp$tau[wn])), subjects$Subject)
  true_params[[d]] <- tp
}

# ---------------------------------------------------------------------------
# Simulate and refit this task's data set
# ---------------------------------------------------------------------------
set_dir  <- file.path(bayes_dir, "parameter_recovery")
set_file <- function(d) file.path(set_dir, sprintf("dataset_%02d.rds", d))
dir.create(set_dir, showWarnings = FALSE, recursive = TRUE)

d <- task
if (file.exists(set_file(d))) {
  cat("Already done:", set_file(d), "\n")
  quit(save = "no")
}
cat(sprintf("\n==== dataset %d of %d  %s\n", d, N_DATASETS, format(Sys.time())))
tp <- true_params[[d]]

# One simulated choice per real trial, from the model's choice probabilities.
set.seed(SEED + d)
pr  <- choice_probabilities(prep, tp$sigma, list(s0 = tp$s0, q = tp$q, lambda = tp$lambda))
sim <- as.integer(runif(nrow(pr)) < pr$p_left)
acc <- mean((sim == 1) == (true_diff$Diff > 0), na.rm = TRUE)
cat(sprintf("  true q = %s  lambda = %.3f  exp(mu) = %s  tau = %s  simulated accuracy = %.3f\n",
            paste(sprintf("%.3f", tp$q), collapse = " / "), tp$lambda[[1]],
            paste(sprintf("%.2f", exp(tp$mu)), collapse = " / "), paste(sprintf("%.2f", tp$tau), collapse = " / "), acc))

# Refit from scratch with the same three stages as the real data (only the
# stage-1 grid is coarser).
prep_d <- set_choices(prep, sim)
fit    <- fit_profile(prep_d, q_grid = Q_GRID, verbose = FALSE)
cat(sprintf("  recovered q = %s  lambda = %.3f  exp(mu) = %s  tau = %s  nll = %.1f  convergence = %s / %d\n",
            paste(sprintf("%.3f", fit$q), collapse = " / "), fit$lambda[[1]],
            paste(sprintf("%.2f", exp(fit$mu)), collapse = " / "), paste(sprintf("%.2f", fit$tau), collapse = " / "),
            fit$nll, paste(fit$convergence, collapse = " "), fit$convergence_inner))

saveRDS(list(
  dataset  = d,
  accuracy = acc,
  nll      = fit$nll,
  sigma = tibble(dataset = d, Study = subjects$Study, Subject = subjects$Subject, WN = subjects$WN,
                 true = unname(tp$sigma), recovered = unname(fit$sigma[subjects$Subject])),
  group = tibble(dataset = d, WN = conds,
                 true_s0 = unname(tp$s0), rec_s0 = unname(fit$s0[conds]),
                 true_q  = unname(tp$q),  rec_q  = unname(fit$q[conds]),
                 true_lambda = unname(tp$lambda[conds]), rec_lambda = unname(fit$lambda[conds]),
                 true_mu  = unname(tp$mu[conds]),  rec_mu  = unname(fit$mu[conds]),
                 true_tau = unname(tp$tau[conds]), rec_tau = unname(fit$tau[conds]))
), set_file(d))

cat("Done", format(Sys.time()), "\n")
