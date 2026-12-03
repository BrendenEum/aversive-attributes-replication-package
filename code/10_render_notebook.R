# Step 10: render the notebook. It loads the fits that steps 02 to 09 left in
# intermediate/, runs every other analysis, and writes the paper's figures,
# tables and in-text statistics to figures/, tables/ and text_output/.
#
#   Rscript code/10_render_notebook.R
#
# The rendered notebook itself goes to intermediate/notebook/ (HTML if pandoc
# is installed, Markdown if not; the paper's outputs are the same either
# way). If a chunk fails, the render stops with its error message.

library(tidyverse)
source(here::here("code/settings.R"))   # folders

notebook <- file.path(root_dir, "notebooks", "Main_Analysis.Rmd")
cat("Rendering", notebook, format(Sys.time()), "\n")

if (rmarkdown::pandoc_available()) {
  rmarkdown::render(notebook, output_dir = nb_dir, intermediates_dir = nb_dir, knit_root_dir = root_dir)
} else {
  cat("pandoc not found: knitting to Markdown instead of HTML.\n")
  knitr::opts_knit$set(root.dir = root_dir)
  knitr::opts_chunk$set(error = FALSE, fig.path = file.path(nb_dir, "Main_Analysis_files", ""))
  knitr::knit(notebook, output = file.path(nb_dir, "Main_Analysis.md"))
}

# A record of the R session that made the outputs.
writeLines(capture.output(sessionInfo()), file.path(nb_dir, "sessionInfo.txt"))
cat("Done", format(Sys.time()), "\n")
