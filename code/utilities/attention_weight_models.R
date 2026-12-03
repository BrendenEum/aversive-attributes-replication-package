# -----------------------------------------------------------------------------
# Main model: a utility for every value and an attention weight for every cell
# -----------------------------------------------------------------------------
# Per trial: choice, a Study 2 indicator, the signed presence of every
# (type x value) cell except the three references (`U_*`), and the signed dwell
# time in every cell.
main_model_data <- function(range, boxes, trials) {
  boxes <- boxes %>% filter(WN == range)
  trials <- trials %>% filter(WN == range)

  # Signed dwell per cell. One column per cell, 0 where that cell wasn't on screen.
  dwell_design <- boxes %>%
    group_by(Subject, Trial, cell) %>%
    summarise(sd = sum(signed_dwell), .groups = "drop") %>%
    pivot_wider(names_from = cell, values_from = sd, values_fill = 0)

  # Signed presence per cell: +1 if the cell's box is on the left, -1 if on the
  # right, 0 if not on screen. Its coefficient is the utility of that value.
  # A type's six columns sum to zero on every trial (one box per side), so the
  # lowest value of each type is dropped: it is the reference with utility 0.
  util_design <- boxes %>%
    group_by(Subject, Trial, cell) %>%
    summarise(sp = sum(side_sign), .groups = "drop") %>%
    pivot_wider(names_from = cell, values_from = sp, values_fill = 0, names_prefix = "U_")
  ref_cells <- boxes %>%
    distinct(type, value, cell) %>%
    group_by(type) %>%
    slice_min(value, n = 1) %>%
    pull(cell)
  util_design <- util_design %>% select(-all_of(paste0("U_", ref_cells)))

  # S2 is the Study 2 indicator for the intercept. (It is not called "Study2"
  # because the table helpers treat a term named Study2 as an interaction.)
  trials %>%
    transmute(Subject, Trial, ChooseL, S2 = as.integer(Study == 2), Study = factor(Study)) %>%
    left_join(util_design,  by = c("Subject", "Trial")) %>%
    left_join(dwell_design, by = c("Subject", "Trial"))
}

# Names of the utility and dwell regressors in a design.
util_cols  <- function(dat) str_subset(names(dat), "^U_")
dwell_cols <- function(dat) str_subset(names(dat), "^[PNB]_(neg|pos)[0-9]+$")

# Population utility for every value and population weight for every cell,
# pooled over studies, plus subject-level random slopes on every utility
# (uncorrelated) and on every cell weight (correlated).
main_model_formula <- function(dat) {
  as.formula(paste(
    "ChooseL ~ 1 + S2 +", paste(util_cols(dat), collapse = " + "), "+", paste(dwell_cols(dat), collapse = " + "),
    "+ (0 +", paste(util_cols(dat),  collapse = " + "), "|| Subject)",
    "+ (0 +", paste(dwell_cols(dat), collapse = " + "), "| Subject)"
  ))
}

# -----------------------------------------------------------------------------
# By-study model: the main model with every coefficient crossed with study
# -----------------------------------------------------------------------------
# The main model's design matrix (main_model_data() keeps Study as a factor);
# the Study 2 intercept term S2 is replaced by the Study interactions.
by_study_model_formula <- function(dat) {
  as.formula(paste(
    "ChooseL ~ (1 +", paste(c(util_cols(dat), dwell_cols(dat)), collapse = " + "), ") * Study",
    "+ (0 +", paste(util_cols(dat),  collapse = " + "), "|| Subject)",
    "+ (0 +", paste(dwell_cols(dat), collapse = " + "), "| Subject)"
  ))
}

# -----------------------------------------------------------------------------
# Pre-registered model: linear value channels in place of the utilities
# -----------------------------------------------------------------------------
# Like main_model_data(), with the three signed value channels in place of
# the utility columns.
preregistered_model_data <- function(range, boxes, trials) {
  boxes <- boxes %>% filter(WN == range)
  trials <- trials %>% filter(WN == range)
  dwell_design <- boxes %>%
    group_by(Subject, Trial, cell) %>%
    summarise(sd = sum(signed_dwell), .groups = "drop") %>%
    pivot_wider(names_from = cell, values_from = sd, values_fill = 0)
  # Signed value per attribute type. These three sum to Diff / 10.
  value_design <- boxes %>%
    group_by(Subject, Trial, type) %>%
    summarise(SV = sum(signed_value), .groups = "drop") %>%
    pivot_wider(names_from = type, values_from = SV, names_prefix = "SV_", values_fill = 0)
  trials %>%
    transmute(Subject, Trial, ChooseL, Study = factor(Study)) %>%
    left_join(value_design, by = c("Subject", "Trial")) %>%
    left_join(dwell_design, by = c("Subject", "Trial"))
}

# Every value channel and cell weight crossed with study, plus subject-level
# random slopes on the value channels and on every cell.
preregistered_model_formula <- function(dat) {
  value_cols <- c("SV_P", "SV_N", "SV_B")
  as.formula(paste(
    "ChooseL ~ (", paste(c(value_cols, dwell_cols(dat)), collapse = " + "), ") * Study",
    "+ (0 + SV_P + SV_N + SV_B | Subject)",
    "+ (0 +", paste(dwell_cols(dat), collapse = " + "), "| Subject)"
  ))
}
