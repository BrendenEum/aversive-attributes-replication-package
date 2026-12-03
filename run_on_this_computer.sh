#!/bin/bash
# Run every step on this computer, one after the other, without a cluster
# (`make all` and `make smoke` call this when the machine has no SLURM). The
# tasks of a step run side by side on CORES cores (default 8).
#
# A full run this way takes two to three weeks. It is meant for the smoke
# test and for readers without a cluster. Finished fits are kept, so a run
# that was interrupted picks up where it stopped when started again.

set -e
cd "$(dirname "$0")"

CORES="${CORES:-8}"

# The smoke test (SMOKE=1) runs the same steps on a few participants, with
# fewer recovery data sets and simulated-choice fits and two short chains per
# brms fit.
if [ "${SMOKE:-0}" = "1" ]; then
  LOGS=smoke/intermediate/logs
  N_RECOVERY=2
  N_SIM=20
  FIT_CORES=2      # cores for one brms fit of the data
  SIM_CORES=2      # cores for one brms fit of simulated choices
else
  LOGS=intermediate/logs
  N_RECOVERY=20
  N_SIM=100
  FIT_CORES=4      # four chains, one core each
  SIM_CORES=8      # four chains, two cores each
fi
mkdir -p "$LOGS"

# Check that the R packages and CmdStan are installed.
Rscript code/00_check_setup.R

stop_with_message() {
  echo ""
  echo "$1 failed. Its log is in $LOGS/ (the file or files named $(basename "$1" .R))."
  echo "Fix the problem and run the same make command again: finished work is kept."
  exit 1
}

# run_one <script>: a step that is a single run, with all the cores.
run_one() {
  local script=$1
  echo "[$(date '+%H:%M:%S')] $script"
  PIPELINE_CORES=$CORES Rscript "$script" > "$LOGS/$(basename "$script" .R).log" 2>&1 || stop_with_message "$script"
}

# run_tasks <script> <number of tasks> <cores per task>: a step with many
# tasks, as many at a time as the cores allow. Task k writes to its own log.
run_tasks() {
  local script=$1 tasks=$2 cores_each=$3
  local at_once=$(( CORES / cores_each ))
  if [ "$at_once" -lt 1 ]; then at_once=1; fi
  local log="$LOGS/$(basename "$script" .R)"
  echo "[$(date '+%H:%M:%S')] $script: $tasks tasks, $at_once at a time"
  seq 1 "$tasks" | PIPELINE_CORES=$cores_each xargs -P "$at_once" -I TASK \
    sh -c "Rscript $script TASK > ${log}_TASK.log 2>&1" || stop_with_message "$script"
}

run_one   code/01_merge_data.R
run_tasks code/02_fit_bayesian_model.R                   53            1
run_tasks code/03_recover_parameters.R                   "$N_RECOVERY" 1
run_one   code/04_collect_bayesian_model.R
run_tasks code/05_fit_attention_weights_main.R           2             "$FIT_CORES"
run_tasks code/06_fit_attention_weights_by_study.R       2             "$FIT_CORES"
run_tasks code/07_fit_attention_weights_preregistered.R  2             "$FIT_CORES"
run_one   code/08_simulate_choices.R
run_tasks code/09_fit_attention_weights_simulated.R      "$N_SIM"      "$SIM_CORES"
run_one   code/10_render_notebook.R
run_one   code/11_check_outputs.R

echo "[$(date '+%H:%M:%S')] done"
tail -n 1 "$LOGS/11_check_outputs.log"
