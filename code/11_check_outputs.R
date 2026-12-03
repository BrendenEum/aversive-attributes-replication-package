# Step 11: check that the run produced every figure, table and in-text
# statistic that the paper uses. The list is config/expected_outputs.txt, one
# file per line.
#
#   Rscript code/11_check_outputs.R        (or: make check)
#
# Stops with an error if anything is missing.

library(tidyverse)
source(here::here("code/settings.R"))   # folders, SMOKE

expected <- readLines(file.path(root_dir, "config", "expected_outputs.txt"))
expected <- expected[expected != "" & !startsWith(expected, "#")]

missing <- c()
for (f in expected) {
  # figures/task.pdf is a drawing that ships with the package, so it is always
  # in figures/. Everything else is where this run wrote (out_dir).
  if (f == "figures/task.pdf") {
    path <- file.path(root_dir, f)
  } else {
    path <- file.path(out_dir, f)
  }
  if (!file.exists(path)) {
    missing <- c(missing, f)
  }
}

if (length(missing) == 0) {
  cat("All", length(expected), "expected outputs are in", out_dir, "\n")
} else {
  cat(length(missing), "of", length(expected), "expected outputs are missing from", out_dir, ":\n")
  for (f in missing) cat("  ", f, "\n")
  quit(save = "no", status = 1)
}
