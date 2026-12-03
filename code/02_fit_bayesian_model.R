# Step 02: fit the Bayesian model. One task = one piece of work for one
# variant of the model: its fit to all trials, or one fold of its
# cross-validation (a refit without that fold's trials, to predict them).
#
#   Rscript code/02_fit_bayesian_model.R <task number, 1 to 53>
#
# The model is in code/model/bayesian_model.R and the fitting procedure in
# code/model/fit_bayesian_model.R. Results go to intermediate/bayesian_model/:
# fit_<variant>.rds for a full fit, and cv_<variant>_folds/fold_<k>.rds for a
# fold. Step 04 puts the folds of each variant together. A full fit or a fold
# takes half an hour to a few hours. A task whose result already exists does
# nothing, so the pipeline can be restarted.

library(tidyverse)
source(here::here("code/settings.R"))                    # folders, build_pas(), build_boxlong()
source(here::here("code/model/bayesian_model.R"))        # the model
source(here::here("code/model/fit_bayesian_model.R"))    # fitting it

# -----------------------------------------------------------------------------
# The tasks
# -----------------------------------------------------------------------------
# Four variants fit loss aversion. Each of their fits takes long, so each
# gets 13 tasks: the full fit, then one task per fold (12 folds). The variant
# without loss aversion (cond_lam1) is quick, so its full fit and all of its
# folds are a single task.
tasks <- tibble()
for (v in c("cond_lam", "type_lam", "zero", "flat")) {
  tasks <- bind_rows(tasks, tibble(variant = v, what = "full fit", fold = NA))
  for (k in 1:12) {
    tasks <- bind_rows(tasks, tibble(variant = v, what = "one fold", fold = k))
  }
}
tasks <- bind_rows(tasks, tibble(variant = "cond_lam1", what = "full fit and all folds", fold = NA))

task <- as.integer(commandArgs(trailingOnly = TRUE)[1])
if (is.na(task) || task < 1 || task > nrow(tasks)) {
  print(as.data.frame(tasks))
  stop("Give a task number from 1 to ", nrow(tasks), " (the rows above).")
}
variant_name <- tasks$variant[task]
what         <- tasks$what[task]
cat("Task", task, ":", variant_name, ",", what, if (!is.na(tasks$fold[task])) tasks$fold[task], format(Sys.time()), "\n")

# -----------------------------------------------------------------------------
# The data, prepared for this variant
# -----------------------------------------------------------------------------
pas_raw <- read_csv(file.path(data_dir, "main_data.csv"), show_col_types = FALSE)
pas     <- build_pas(pas_raw)        # one row per trial
boxlong <- build_boxlong(pas)        # one row per box

variant <- bayesian_variants()[[variant_name]]
prep    <- prepare_boxes(boxlong, variant)

# Where this variant's results go.
fit_file <- file.path(bayes_dir, paste0("fit_", variant_name, ".rds"))
fold_dir <- file.path(bayes_dir, paste0("cv_", variant_name, "_folds"))
dir.create(fold_dir, showWarnings = FALSE, recursive = TRUE)

# -----------------------------------------------------------------------------
# The full fit: the model fit to all trials
# -----------------------------------------------------------------------------
if (what == "full fit" || what == "full fit and all folds") {
  if (file.exists(fit_file)) {
    cat("Already done:", fit_file, "\n")
  } else {
    fit <- fit_profile(prep)
    saveRDS(fit, fit_file)
  }
}

# -----------------------------------------------------------------------------
# Cross-validation folds
# -----------------------------------------------------------------------------
# Which folds this task does: one, all of them, or none.
if (what == "one fold") {
  folds_to_do <- tasks$fold[task]
} else if (what == "full fit and all folds") {
  folds_to_do <- 1:cv_n_folds(prep)
} else {
  folds_to_do <- c()
}

for (k in folds_to_do) {
  fold_file <- file.path(fold_dir, sprintf("fold_%02d.rds", k))
  if (file.exists(fold_file)) {
    cat("Already done:", fold_file, "\n")
    next
  }
  # A small sample (the smoke test) can have fewer folds than 12.
  if (k > cv_n_folds(prep)) {
    cat("These data have only", cv_n_folds(prep), "folds. Nothing to do for fold", k, "\n")
    next
  }
  fold <- fit_fold(prep, k)
  saveRDS(fold, fold_file)
  cat("Fold", k, "done", format(Sys.time()), "\n")
}

cat("Done", format(Sys.time()), "\n")
