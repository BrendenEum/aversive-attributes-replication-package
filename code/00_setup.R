# Step 00: install the R packages at the versions listed in renv.lock into a
# library inside this folder (renv/library), and CmdStan, the program brms
# samples with. On a cluster this is the first job that `make all` and
# `make smoke` submit. `make setup` runs it by hand.
#
#   Rscript code/00_setup.R
#
# It needs internet. Compiling everything on Linux takes one to two hours the
# first time. After that it finds everything installed and takes a minute, and
# it finishes whatever an interrupted run left undone.

CMDSTAN_VERSION <- "2.36.0"   # the version the paper's fits were sampled with

# Turn on renv, the R package that manages the library, for this R session.
# (The .Rprofile in the package folder does this by itself once the library
# exists, which it does not the first time. renv installs itself here.)
Sys.setenv(RENV_PATHS_PREFIX_AUTO = "FALSE")   # one library folder for every node, as in the .Rprofile
source("renv/activate.R")

# Compile on as many cores as the job has. Run by hand: 4 (SETUP_CORES
# changes that).
cores <- Sys.getenv("SLURM_CPUS_PER_TASK", unset = Sys.getenv("SETUP_CORES", unset = "4"))
cores <- suppressWarnings(as.integer(cores))
if (is.na(cores) || cores < 1) cores <- 1
Sys.setenv(MAKEFLAGS = paste0("-j", cores))
options(Ncpus = cores)

# 1. The R packages, at the versions in renv.lock.
#
# renv's default is to install four packages at a time and, if one fails, to
# remove all of them again. On a cluster's shared disk the four-at-a-time mode
# can lose the result of a large package (the error reads "error reading from
# connection"). So: one package at a time, and keep what is installed.
options(renv.config.install.jobs = 1L)
options(renv.config.install.transactional = FALSE)

# Up to three tries. A package that is already installed is not built again,
# so a second try only does what the first one could not.
installed <- FALSE
for (attempt in 1:3) {
  cat("\nInstalling the R packages, try", attempt, "of 3\n")
  result <- tryCatch(renv::restore(prompt = FALSE), error = function(e) e)
  if (!inherits(result, "error")) {
    installed <- TRUE
    break
  }
  cat("Try", attempt, "stopped with:", conditionMessage(result), "\n")
}
if (!installed) {
  stop("The R packages could not be installed. The messages above name the package that failed.")
}

# 2. CmdStan, into cmdstanr's usual folder (~/.cmdstan). An interrupted build
#    leaves a folder without the example program that the installer compiles
#    last, so look for that and rebuild if it is missing.
cmdstan_dir <- file.path(cmdstanr::cmdstan_default_install_path(), paste0("cmdstan-", CMDSTAN_VERSION))
example     <- list.files(file.path(cmdstan_dir, "examples", "bernoulli"), pattern = "^bernoulli$|^bernoulli\\.exe$")
complete    <- file.exists(file.path(cmdstan_dir, "bin", "stanc")) && length(example) > 0
if (!complete) {
  if (dir.exists(cmdstan_dir)) {
    cat("Removing incomplete CmdStan build:", cmdstan_dir, "\n")
    unlink(cmdstan_dir, recursive = TRUE)
  }
  cmdstanr::install_cmdstan(version = CMDSTAN_VERSION, cores = cores)
}
cmdstanr::set_cmdstan_path(cmdstan_dir)

# 3. Compile one tiny Stan model in each of the two ways the pipeline compiles
#    its models: plain (steps 05 to 07) and with several cores per chain (step
#    09). The first compilation of each kind writes shared files into the
#    CmdStan folder. If that first time happens inside the pipeline, many jobs
#    do it at the same moment and overwrite each other's files, and some of
#    them fail. Done here once, the jobs only read those files.
stan_code   <- "parameters { real y; } model { y ~ normal(0, 1); }"
dir_plain   <- file.path(tempdir(), "stan_plain")
dir_threads <- file.path(tempdir(), "stan_threads")
dir.create(dir_plain)
dir.create(dir_threads)
plain   <- cmdstanr::cmdstan_model(cmdstanr::write_stan_file(stan_code, dir = dir_plain))
threads <- cmdstanr::cmdstan_model(cmdstanr::write_stan_file(stan_code, dir = dir_threads),
                                   cpp_options = list(stan_threads = TRUE))

cat(sprintf("\nSetup ok: %s, brms %s, CmdStan %s, library %s\n", R.version.string,
            packageVersion("brms"), cmdstanr::cmdstan_version(), .libPaths()[1]))
