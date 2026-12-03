# Replication package: every command, run from this folder. See README.md.
#
#   make all      the real run: every fit, figure, table and in-text statistic
#   make smoke    rehearsal of every step on a few participants (about half an hour)
#   make setup    install the R packages (versions in renv.lock) and CmdStan by hand
#   make check    list any expected output that a finished run did not produce
#   make status   the jobs in the SLURM queue and how many outputs exist so far
#
# On a machine with SLURM, `make all` and `make smoke` submit every step as
# jobs (run_on_cluster.sh), starting with the setup:
#
#   make all ACCOUNT=def-yourpi EMAIL=you@university.edu
#
# ACCOUNT is your allocation. EMAIL is optional: you get an email when the run
# is finished or a job fails. On a machine without SLURM they run every step
# here (run_on_this_computer.sh), on CORES cores (default 8); run `make setup`
# first, or R uses the packages already installed.

SHELL := /bin/bash
.PHONY: help setup smoke all check status clean-smoke

export ACCOUNT
export EMAIL
export CORES

help:
	@sed -n '1,17p' Makefile

setup:
	@source config/cluster_settings.sh; if type module > /dev/null 2>&1; then module load $$MODULES; fi; \
	Rscript code/00_setup.R

smoke:
	@if command -v sbatch > /dev/null 2>&1; then SMOKE=1 bash run_on_cluster.sh; else SMOKE=1 bash run_on_this_computer.sh; fi

all:
	@if command -v sbatch > /dev/null 2>&1; then bash run_on_cluster.sh; else bash run_on_this_computer.sh; fi

check:
	Rscript code/11_check_outputs.R

status:
	@if command -v squeue > /dev/null 2>&1; then squeue -u $$USER; fi
	@echo "Outputs so far: $$(ls figures/*.pdf 2>/dev/null | wc -l) figures, $$(ls tables/*.tex 2>/dev/null | wc -l) tables, $$(ls text_output/*.tex 2>/dev/null | wc -l) in-text statistics (a finished run has 14, 10 and 35)"

# Remove everything the smoke test wrote.
clean-smoke:
	rm -rf smoke
