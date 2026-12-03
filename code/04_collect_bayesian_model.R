# Step 04: collect the pieces that steps 02 and 03 computed as separate tasks.
#
#   Rscript code/04_collect_bayesian_model.R
#
# For every variant of the Bayesian model, the 12 cross-validation folds are
# put together into one file, intermediate/bayesian_model/cv_<variant>.rds:
# for every trial, the probability of choosing left that the model gave it
# when it was fit without that trial. The 20 parameter-recovery data sets go
# into intermediate/bayesian_model/parameter_recovery.rds.

library(tidyverse)
source(here::here("code/settings.R"))                    # folders, build_pas(), build_boxlong(), N_RECOVERY_DATASETS
source(here::here("code/model/bayesian_model.R"))        # the model
source(here::here("code/model/fit_bayesian_model.R"))    # fitting it

pas_raw <- read_csv(file.path(data_dir, "main_data.csv"), show_col_types = FALSE)
pas     <- build_pas(pas_raw)
boxlong <- build_boxlong(pas)

# -----------------------------------------------------------------------------
# Cross-validation: one file per variant
# -----------------------------------------------------------------------------
variants <- bayesian_variants()
for (variant_name in names(variants)) {
  prep     <- prepare_boxes(boxlong, variants[[variant_name]])
  fold_dir <- file.path(bayes_dir, paste0("cv_", variant_name, "_folds"))

  folds <- list()
  for (k in 1:cv_n_folds(prep)) {
    fold_file <- file.path(fold_dir, sprintf("fold_%02d.rds", k))
    if (!file.exists(fold_file)) {
      stop("Missing ", fold_file, ". Run step 02 for this fold first.")
    }
    folds[[k]] <- readRDS(fold_file)
  }

  cv <- combine_folds(prep, folds)
  saveRDS(cv, file.path(bayes_dir, paste0("cv_", variant_name, ".rds")))
  cat(variant_name, ":", length(folds), "folds,", nrow(cv$pred), "trials\n")
}

# -----------------------------------------------------------------------------
# Parameter recovery: one file with every data set
# -----------------------------------------------------------------------------
recovery <- list()
for (d in 1:N_RECOVERY_DATASETS) {
  set_file <- file.path(bayes_dir, "parameter_recovery", sprintf("dataset_%02d.rds", d))
  if (!file.exists(set_file)) {
    stop("Missing ", set_file, ". Run step 03 for this data set first.")
  }
  recovery[[d]] <- readRDS(set_file)
}
saveRDS(recovery, file.path(bayes_dir, "parameter_recovery.rds"))
cat("parameter recovery:", length(recovery), "data sets\n")

cat("Done", format(Sys.time()), "\n")
