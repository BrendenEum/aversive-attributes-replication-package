# Replication package

**Attention to aversive attributes can attract or repel choice depending on beliefs and context**

Brenden Eum and Stephanie Smith (2026)

This folder reproduces all figures, all tables, and every statistic quoted in the text and supplementary, using trial-level and dwell-level data from Study 1 and Study 2. Running the replication package starts with four data files in `data/` (a trial-level and a dwell-level dataset per study) and outputs to `figures/`, `tables/`, and `text_outputs/`. Thanks to Matt Backus for the idea of putting statistics quoted in the text as output.

This code is computationally expensive. It includes 106 Bayesian regressions using brms and 85 fits of the computational model. For a standard CPU core in 2026, this comes out to about 3,000 total core-hours. This replication package is meant to be run on a SLURM cluster. I've tested it on Digital Research Alliance of Canada's Nibi cluster, and it took about 9 hours (Intel 6972P @ 2.4 GHz; Intel 6972P @ 2.4 GHz; Intel 8570 @ 2.1 GHz; AMD MI300A @ 2.1GHz).

## TLDR

I'm quite proud of this! If you put this replication_package on a SLURM cluster, you can run the ENTIRE replication pacakge with one command:

```bash
make all ACCOUNT=def-account EMAIL=you@university.edu
```

`ACCOUNT` is your account on that cluster. If you don't need to specify an account, you dont have to include this. `EMAIL` is optional: you'll get an email when the run is finished or if a job fails. 

**Three things to know on any cluster:**

- The line that loads R 4.5.0 and a C++ compiler is in `config/cluster_settings.sh` (`module load StdEnv/2023 r/4.5.0` on Nibi).
- The first job needs internet to download the packages. If the cluster's compute nodes dont have internet, run `make setup` on the login node first.
- Each step's cores, memory and time limit are in `run_on_cluster.sh`.

## Other features

Makefile has other commands you can run in the command line. For example, `make status` shows the job queue and how many outputs have been completed so far.

Before running `make all`, I'd highly recommend running `make smoke ACCOUNT=def-account`. This is a light-weight version of the replication-package that should run in 20 minutes or less. It's only purpose is to check that the package will run all the way through without errors. It's outputs mean nothing, and it writes everything to a folder called `smoke/` that you can delete. Use this to check for replication package incompatibilities with your cluster before spending a bunch of time running the whole pacakge!

You can use an LLM to figure out what the other commands in Makefile are.

## What's in this replication package?

"What's in the box?!" -Detective Mills, Se7en (1995)

| Path | Contents |
|---|---|
| `data/` | The four data files (see Data below) |
| `code/01_...R` to `code/11_...R` | The steps of the analysis, in the order they run (next section) |
| `notebooks/Main_Analysis.Rmd` | Step 10: every regression, figure, table and in-text statistic |
| `code/settings.R` | Folder names and settings shared by every script and the notebook |
| `code/model/` | The computational model: its choice probabilities and how it is fit |
| `code/simulation/` | The four value-normalization models simulated in the supplement |
| `code/utilities/` | Helper functions: data preparation, the regression designs, plots, tables, in-text statistics |
| `run_on_cluster.sh`, `run_on_this_computer.sh` | Run all steps, on a SLURM cluster or on one computer. `make all` picks the right one |
| `cluster_job.sh`, `config/cluster_settings.sh` | What every cluster job runs, and the cluster's account and modules |
| `config/expected_outputs.txt` | The list of files a finished run must have produced |
| `figures/`, `tables/`, `text_output/` | The outputs. `figures/task.pdf` (the task illustration, a drawing) ships with the package. Everything else is written by a run |
| `intermediate/` | Created by a run: merged data, model fits, logs, the rendered notebook |
| `renv.lock`, `renv/`, `.Rprofile` | The R package versions |

## What does `make all` do?

| Step | Script | Jobs | Cores per job | Est. time per job | What do?! |
|---|---|---|---|---|---|
| 00 | `00_setup.R` | 1 | 8 | 0.5 to 1 h the first time | Installs the R packages and CmdStan (a minute once they are installed) |
| 01 | `01_merge_data.R` | 1 | 1 | a minute | Stacks the two studies, drops six Study 2 participants with corrupted attribute labels, converts units |
| 02 | `02_fit_bayesian_model.R` | 53 | 1 | 6 to 50 min | The computational model: for each variant, the fit to all trials and the 12 cross-validation folds |
| 03 | `03_recover_parameters.R` | 20 | 1 | 0.5 to 2.5 h | Parameter recovery: one simulated data set per task |
| 04 | `04_collect_bayesian_model.R` | 1 | 1 | a minute | Puts the folds and the recovery data sets together |
| 05 | `05_fit_attention_weights_main.R` | 2 | 4 | 6 to 7.5 h | The paper's main attention-weight regression (brms), Narrow and Wide |
| 06 | `06_fit_attention_weights_by_study.R` | 2 | 4 | about 7 h | The same regression with every coefficient crossed with study |
| 07 | `07_fit_attention_weights_preregistered.R` | 2 | 4 | 4 to 5.5 h | The pre-registered regression |
| 08 | `08_simulate_choices.R` | 1 | 1 | minutes | Simulates choices from the held-out predictions of five model variants |
| 09 | `09_fit_attention_weights_simulated.R` | 100 | 8 | 1.5 to 5.5 h | The main regression on each set of simulated choices (5 variants x 2 conditions x 10 replicates) |
| 10 | `10_render_notebook.R` | 1 | 4 | about 45 min | Renders the notebook, which loads all fits and writes the outputs |
| 11 | `11_check_outputs.R` | 1 | 1 | seconds | Checks that all 59 outputs exist |

The brms fits use four chains of 4,000 iterations with seed 1234. A fit of the data runs its chains on four cores. A fit of simulated choices gets eight cores, two per chain.

## Outputs

`figures/` and `tables/` hold the files that the paper includes. `text_output/` is full of small `.tex` files, one per statistic quoted in the text. Each is written by `notebooks/Main_Analysis.Rmd`.

| Notebook section | Figures | Tables | In-text statistics |
|---|---|---|---|
| Basic Psychometrics | `basic_psychometrics` (main), `range_sensitivity_simulations` (supplement) | `basic_psychometrics` | `choice_*`, `rt_*` |
| Dwell Properties | `dwell_properties` (main) | `dwell_properties` | `dwelldur_*`, `share_*` |
| Option-Level Attention | `option_level_attention` (main) | `option_level_attention` | `netfix_*`, `lastseen_bias` |
| Attribute-Level Attention | `attribute_level_attention` (main), `attribute_level_attention_by_same_values` (supp), `better_option_share_by_value` (supp), `sampling_noise` (supp), `attribute_level_attention_by_study` (supp), `attribute_level_attention_preregistered` (supp) | `attribute_level_attention`, `attribute_level_attention_by_study_*`, `attribute_level_attention_weights_preregistered_*` | `attn_N_*`, `attn_P_*`, `attn_B_*`, `attn_bystudy_*`, `attn_prereg_agreement` |
| Bayesian Sequential Sampling | `parameter_recovery_bayesian` (supp), `bayesian_model_supp` (supp) | `bayesian_model_fits` | `bayes_*` |
| Range Sensitivity | `range_sensitivity` (supp) | `range_sensitivity` | `range_sensitivity_diff` |

All tables are in the supplement. The complete list of 59 files is `config/expected_outputs.txt`.

## Data

The four files in `data/` are the anonymised data of the two pre-registered studies, after the pre-registered participant exclusions. Study 1 is `PAS3` (981 participants, 28,646 trials) and Study 2 is `PAS4` (531 participants, 30,872 trials). The merge step removes six more Study 2 participants whose attribute labels were swapped on some trials, which leaves the 1,506 participants of the paper.

`PAS3.csv` and `PAS4.csv` have one row per trial. `PAS3long.csv` and `PAS4long.csv` have one row per dwell (a mouse hover over a box) and repeat the trial's columns on every row.

| Column | Meaning |
|---|---|
| `SubjectNumber` | Participant ID within a study (the merge step builds IDs that are unique across studies) |
| `Trial` | Trial number (1 to 30 in Study 1, 1 to 60 in Study 2) |
| `Block` | Block number (1 to 3) |
| `Trial10` / `Trial20` | Trial counter within a block (Study 1 / Study 2). Not used |
| `order` | Counterbalancing condition. Not used |
| `WN` | Range condition: `Narrow` or `Wide` (between participants) |
| `BPN` | Trial type, the two attribute types on screen: `PN`, `PB` or `NB` |
| `BPNWN` | Trial type and range condition as one label, e.g. `PB Narrow` |
| `AttT`, `AttB` | Attribute type of the top and of the bottom row: `P` (appetitive), `N` (aversive) or `B` (ambivalent) |
| `VLT`, `VLB`, `VRT`, `VRB` | Attribute value in each of the four boxes (left/right option, top/bottom row), in points |
| `VL`, `VR` | Value of the left and of the right option (the sum of its two attributes) |
| `Diff` | `VL - VR` |
| `EqualTrial` | 1 if the two options have the same value |
| `ChooseL` | `TRUE` if the left option was chosen |
| `Chosen1`, `Chosen2`, `UnChosen1`, `UnChosen2` | The two attribute values of the chosen and of the unchosen option |
| `Correct` | 1 if the higher-valued option was chosen |
| `RT` | Response time in seconds |
| `DwellLT`, `DwellLB`, `DwellRT`, `DwellRB` | Total dwell time on each box in seconds (empty if the box was never hovered) |
| `DwellL`, `DwellR`, `DwellDiff` | Dwell time on the left option, on the right option, and their difference |
| `FixROI` (long files) | The box of this dwell: `LT`, `LB`, `RT` or `RB` |
| `FixDur` (long files) | Duration of this dwell in units of 10 ms (the merge step converts it to ms) |

## Licence

Code: MIT (see `LICENSE`).

## System requirements

- **Operating system:** tested on Linux (AlmaLinux 9.8, x86-64) on the Nibi cluster. It needs `bash` and `make`.
- **Software:** R 4.5.0, a C++ compiler (both loaded by `module load StdEnv/2023 r/4.5.0` on Nibi), SLURM to run it on a cluster. See `renv.lock` for list of R packages and versions.
- **Hardware:** The largest job requested 24 GB of memory and a single brms fit used up to 16 GB. The memory each step asks for is in `run_on_cluster.sh`.
