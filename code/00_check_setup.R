# Run before anything is started (by run_on_cluster.sh and
# run_on_this_computer.sh): can R load every package the pipeline needs, and
# is CmdStan installed? Stops with a message if not, so that a missing piece
# is found now and not hours into a run.

needed <- c("tidyverse", "glmmTMB", "lme4", "brms", "bayestestR", "patchwork", "modelsummary",
            "cmdstanr", "posterior", "cowplot", "ggh4x", "Rcpp", "here", "knitr", "rmarkdown")

missing <- c()
for (p in needed) {
  if (!requireNamespace(p, quietly = TRUE)) {
    missing <- c(missing, p)
  }
}
if (length(missing) > 0) {
  cat("These R packages are missing:", paste(missing, collapse = ", "), "\n")
  cat("Run `make setup` first (on a cluster: on the login node). See the README.\n")
  quit(save = "no", status = 1)
}

cmdstan <- tryCatch(as.character(cmdstanr::cmdstan_version()), error = function(e) NA)
if (is.na(cmdstan)) {
  cat("CmdStan is not installed. Run `make setup` first. See the README.\n")
  quit(save = "no", status = 1)
}

cat(sprintf("Setup ok: %s, brms %s, CmdStan %s, library %s\n", R.version.string,
            packageVersion("brms"), cmdstan, .libPaths()[1]))
