#!/bin/bash
# What every cluster job runs: load R, then run one R script. run_on_cluster.sh
# submits this file once per step, with the step's script as the argument. In a
# job array, SLURM gives each task its number, which is passed on to the script.

cd "$SLURM_SUBMIT_DIR" || exit 1
source config/cluster_settings.sh
module load $MODULES

# Stan writes temporary files while it samples. Put them on the node's own
# disk, not on the shared file system.
export TMPDIR="${SLURM_TMPDIR:-${TMPDIR:-/tmp}}"

echo "$1, task ${SLURM_ARRAY_TASK_ID:--}, on $(hostname), $(date)"
Rscript "$1" ${SLURM_ARRAY_TASK_ID:-}
status=$?
echo "Exit $status at $(date)"
exit $status
