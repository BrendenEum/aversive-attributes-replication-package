# Settings for running on a SLURM cluster. The values are the ones the package
# was tested with, on Nibi (Digital Research Alliance of Canada).

# Your allocation, e.g. def-yourpi. Give it on the command line:
#   make all ACCOUNT=def-yourpi
ACCOUNT="${ACCOUNT:-}"

# Optional: where to send an email when the run is finished or a job fails.
#   make all ACCOUNT=def-yourpi EMAIL=you@university.edu
EMAIL="${EMAIL:-}"

# What provides R 4.5 and a C++ compiler on the cluster. Loaded at the start of
# every job. On another cluster, change this line.
MODULES="StdEnv/2023 r/4.5.0"
