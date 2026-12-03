# -----------------------------------------------------------------------------
# Smoke test
# -----------------------------------------------------------------------------
# `make smoke` sets SMOKE=1. It is a rehearsal of the whole pipeline on a few
# participants with very short sampler runs, to check that everything is
# installed and runs. Its numbers mean nothing. Everything it writes goes to
# the folder smoke/.
SMOKE <- Sys.getenv("SMOKE") == "1"

# Participants kept per study and range condition in the smoke test.
SMOKE_SUBJECTS_PER_CELL <- 6

# -----------------------------------------------------------------------------
# Folders
# -----------------------------------------------------------------------------
root_dir <- here::here()

# Where a run writes: the package folder itself, or smoke/ in the smoke test.
if (SMOKE) {
  out_dir <- file.path(root_dir, "smoke")
} else {
  out_dir <- root_dir
}

raw_dir   <- file.path(root_dir, "data")                             # the four shared data files
data_dir  <- file.path(out_dir, "intermediate", "data")             # the two merged files
bayes_dir <- file.path(out_dir, "intermediate", "bayesian_model")   # fits of the Bayesian model
fit_dir   <- file.path(out_dir, "intermediate", "brm_fits")         # the brms fits
sim_dir   <- file.path(out_dir, "intermediate", "simulated")        # simulated choices
nb_dir    <- file.path(out_dir, "intermediate", "notebook")         # the rendered notebook

fig_dir   <- file.path(out_dir, "figures")       # the paper's figures
tab_dir   <- file.path(out_dir, "tables")        # the paper's tables
text_dir  <- file.path(out_dir, "text_output")   # the statistics quoted in the paper's text

for (d in c(data_dir, bayes_dir, fit_dir, sim_dir, nb_dir, fig_dir, tab_dir, text_dir)) {
  dir.create(d, showWarnings = FALSE, recursive = TRUE)
}

# -----------------------------------------------------------------------------
# Sampler settings of every brms fit (the data's and the simulated choices')
# -----------------------------------------------------------------------------
# Four chains of 4,000 iterations. The smoke test uses two short chains.
if (SMOKE) {
  BRMS_CHAINS <- 2
  BRMS_ITER   <- 300
} else {
  BRMS_CHAINS <- 4
  BRMS_ITER   <- 4000
}
BRMS_SEED <- 1234

# How much each of two repeated steps is done: 20 parameter-recovery data sets and 10 sets of simulated choices per model variant.
if (SMOKE) {
  N_RECOVERY_DATASETS <- 2
  N_SIM_REPLICATES    <- 2
} else {
  N_RECOVERY_DATASETS <- 20
  N_SIM_REPLICATES    <- 10
}

# dplyr prints a message every time summarise() drops a grouping level. Turn
# that off, so that the logs stay readable.
options(dplyr.summarise.inform = FALSE)

# -----------------------------------------------------------------------------
# Cores
# -----------------------------------------------------------------------------
# How many cores this R process may use. On a SLURM cluster that is the job's
# allocation (SLURM_CPUS_PER_TASK). run_on_this_computer.sh sets
# PIPELINE_CORES for every task it starts. Otherwise: all cores but one, at
# most 8.
n_cores <- function() {
  slurm <- Sys.getenv("SLURM_CPUS_PER_TASK")
  if (slurm != "") {
    return(as.integer(slurm))
  }
  local <- Sys.getenv("PIPELINE_CORES")
  if (local != "") {
    return(as.integer(local))
  }
  max(1, min(8, parallel::detectCores() - 1))
}

# -----------------------------------------------------------------------------
# CmdStan
# -----------------------------------------------------------------------------
# brms samples with CmdStan. Use the version that the paper's fits were sampled with. Otherwise cmdstanr uses whichever CmdStan it finds.
CMDSTAN_VERSION <- "2.36.0"
cmdstan_dir <- file.path(cmdstanr::cmdstan_default_install_path(), paste0("cmdstan-", CMDSTAN_VERSION))
if (dir.exists(cmdstan_dir)) {
  suppressMessages(cmdstanr::set_cmdstan_path(cmdstan_dir))
}

# -----------------------------------------------------------------------------
# Helper functions
# -----------------------------------------------------------------------------
# One file per topic, in code/utilities/. plot_options.R comes first because
# plot_helpers.R uses its sizes and colors.
utilities_dir <- file.path(root_dir, "code", "utilities")
source(file.path(utilities_dir, "data_helpers.R"))              # trial-level and box-level data
source(file.path(utilities_dir, "attention_weight_models.R"))   # design matrices and formulas of the brms regressions
source(file.path(utilities_dir, "brms_helpers.R"))              # reading estimates out of brms fits
source(file.path(utilities_dir, "plot_options.R"))              # plot theme, sizes, colors
source(file.path(utilities_dir, "plot_helpers.R"))              # plots used more than once
source(file.path(utilities_dir, "plot_parameter_recovery.R"))   # the parameter-recovery figure
source(file.path(utilities_dir, "table_helpers.R"))             # LaTeX regression tables
source(file.path(utilities_dir, "text_helpers.R"))              # statistics quoted in the text
