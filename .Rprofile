# Use the package library that step 00 (code/00_setup.R) builds from renv.lock
# (renv/library). Until it has been built, R uses the packages that are
# already installed on this machine.
if (dir.exists("renv/library")) {
  # By default renv puts the operating system's name and version in the
  # library's folder name. On a cluster the node that installs the packages
  # and the nodes that run the jobs may report different versions, and the
  # jobs would then look in the wrong folder. This keeps one folder for all.
  Sys.setenv(RENV_PATHS_PREFIX_AUTO = "FALSE")
  source("renv/activate.R")
}
