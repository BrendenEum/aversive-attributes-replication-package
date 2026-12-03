#!/bin/bash
# Run every step on a SLURM cluster (`make all` and `make smoke` call this
# when the machine has SLURM). One command submits everything. Each step is a
# job, or a job array with one task per fit, and waits for the steps it needs:
#
#   00 setup ─> 01 merge ─┬─> 02 model fits (53) ─┬─> 04 collect ─> 08 simulate ─> 09 fits of simulated choices (100) ─┐
#                         ├─> 03 recovery (20) ───┘                                                                     ├─> 10 notebook ─> 11 check
#                         └─> 05, 06, 07 fits of the data (2 each) ───────────────────────────────────────────────────┘
#
# A step starts only when every job it waits for has ended without an error.
# If a job fails, the jobs that wait for it are cancelled, and you get an
# email if you gave an address. Read the failed job's log, fix the problem,
# and run the same make command again. Finished fits are kept, so only the
# missing pieces are computed.
#
# Everything about the cluster is set in this file (cores, memory and time
# limit of every step) except the two things you give on the command line,
# ACCOUNT and EMAIL, and the line that loads R, in config/cluster_settings.sh.

set -e
cd "$(dirname "$0")"
source config/cluster_settings.sh

if [ -z "$ACCOUNT" ]; then
  echo "No SLURM account. Run: make all ACCOUNT=def-yourpi"
  exit 1
fi

# The smoke test (SMOKE=1) runs the same steps on a few participants, with
# fewer recovery data sets and simulated-choice fits.
if [ "${SMOKE:-0}" = "1" ]; then
  LOGS=smoke/intermediate/logs
  N_RECOVERY=2
  N_SIM=20
else
  LOGS=intermediate/logs
  N_RECOVERY=20
  N_SIM=100
fi
mkdir -p "$LOGS"

# submit <name> <script> <number of tasks> <cores> <memory> <time limit> [jobs to wait for]
#
# Submits one step and prints its job number. With more than one task the step
# is a job array, and the script gets the task number as its argument. The
# time limit is days-hours:minutes:seconds. In the smoke test every job but
# setup gets 2 cores, 8 GB and half an hour instead (on Nibi its slowest
# tasks took six minutes).
submit() {
  local name=$1 script=$2 tasks=$3 cores=$4 memory=$5 time=$6 wait_for=$7
  if [ "${SMOKE:-0}" = "1" ] && [ "$name" != "setup" ]; then cores=2; memory=8G; time=0-00:30:00; fi

  local options="--parsable --account=$ACCOUNT --job-name=$name --cpus-per-task=$cores --mem=$memory --time=$time"
  if [ "$tasks" -gt 1 ]; then
    options="$options --array=1-$tasks --output=$LOGS/${name}_%a_%A.log"
  else
    options="$options --output=$LOGS/${name}_%j.log"
  fi
  if [ -n "$wait_for" ]; then
    # Wait for those jobs, and cancel this one if any of them fails.
    options="$options --dependency=afterok:$wait_for --kill-on-invalid-dep=yes"
  fi
  if [ -n "$EMAIL" ]; then
    # An email when a job fails or runs out of time, and one when the last
    # job (check) ends.
    if [ "$name" = "check" ]; then
      options="$options --mail-user=$EMAIL --mail-type=END,FAIL,TIME_LIMIT"
    else
      options="$options --mail-user=$EMAIL --mail-type=FAIL,TIME_LIMIT"
    fi
  fi

  local job
  job=$(sbatch $options cluster_job.sh "$script")
  echo "${job%%;*}"      # some clusters print "number;cluster"
}

# The time limits are at least twice the longest run we saw (in brackets
# below). A job that hits its limit loses its work, but a shorter limit lets
# the scheduler start a job sooner, so they are not longer than that needs.
#   setup        about an hour and a half the first time (an estimate from a
#                partial install on Nibi), a few minutes after that
#   model        a fit or fold took 14 to 76 minutes
#   recovery     a data set took 0.8 to 5.5 hours
#   fit_main, fit_bystudy, fit_prereg   a fit took 4 to 7.4 hours
#   fit_sim      a fit took 2 to 5.25 hours
#   notebook     26 minutes
#
#                 name        script                                         tasks        cores memory time limit  waits for
SETUP=$(   submit setup       code/00_setup.R                                1            8     64G    0-03:00:00)
MERGE=$(   submit merge       code/01_merge_data.R                           1            1     8G     0-00:15:00  "$SETUP")
MODEL=$(   submit model       code/02_fit_bayesian_model.R                   53           1     8G     0-03:00:00  "$MERGE")
RECOVERY=$(submit recovery    code/03_recover_parameters.R                   "$N_RECOVERY" 1    8G     0-12:00:00  "$MERGE")
COLLECT=$( submit collect     code/04_collect_bayesian_model.R               1            1     8G     0-00:30:00  "$MODEL:$RECOVERY")
MAIN=$(    submit fit_main    code/05_fit_attention_weights_main.R           2            4     32G    1-00:00:00  "$MERGE")
BYSTUDY=$( submit fit_bystudy code/06_fit_attention_weights_by_study.R       2            4     32G    1-00:00:00  "$MERGE")
PREREG=$(  submit fit_prereg  code/07_fit_attention_weights_preregistered.R  2            4     32G    1-00:00:00  "$MERGE")
SIMULATE=$(submit simulate    code/08_simulate_choices.R                     1            1     16G    0-01:00:00  "$COLLECT")
SIMFITS=$( submit fit_sim     code/09_fit_attention_weights_simulated.R      "$N_SIM"     8     24G    0-12:00:00  "$SIMULATE")
NOTEBOOK=$(submit notebook    code/10_render_notebook.R                      1            4     64G    0-03:00:00  "$MAIN:$BYSTUDY:$PREREG:$SIMFITS")
CHECK=$(   submit check       code/11_check_outputs.R                        1            1     4G     0-00:10:00  "$NOTEBOOK")

echo "Submitted jobs $SETUP to $CHECK. The last one is $CHECK (check)."
echo ""
echo "Watch the queue:   squeue -u \$USER     (or: make status)"
echo "Logs:              $LOGS/"
echo "The run is finished when the queue is empty and the last log,"
echo "$LOGS/check_$CHECK.log, says \"All 59 expected outputs are in ...\"."
if [ -n "$EMAIL" ]; then
  echo "An email goes to $EMAIL when it is finished, and if a job fails."
fi
echo "If a job fails, the jobs waiting for it are cancelled. Read the failed job's"
echo "log, fix the problem, and run the same make command again."
