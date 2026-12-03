# Statistics quoted in the text of the paper.

# Write a string to a file with no newline at the end.
write.text = function(text, file) {
  writeLines(
    toString(text), 
    file,
    sep=""
  )
}

# Statistics quoted in the text of the paper. Each one is a short LaTeX math
# snippet saved to text_output/<name>.tex, which main.tex pulls in with
# \input{text_output/<name>} in place of the numbers. write.text() (from
# code/utilities) writes the string with no trailing newline, so \input adds
# no stray space inside a parenthesis.
# Notation: the study (or a contrast between studies) is always the subscript;
# the superscript is for everything else (attribute type, range, predictor...).
save_text <- function(text, name) {
  write.text(text, file.path(text_dir, paste0(name, ".tex")))
  cat(text, "\n")
}

# "0.013\ [0.003, 0.023]": an estimate with its 95% interval.
fmt_ci <- function(est, lo, hi, digits = 3) {
  z <- function(x) round(x, digits) + 0   # so a bound that rounds to 0 prints as 0.000, not -0.000
  sprintf("%.*f\\ [%.*f, %.*f]", digits, z(est), digits, z(lo), digits, z(hi))
}

# p-values: three decimals, or scientific notation below .001 (e.g. "p = 3e-15").
fmt_p <- function(p) {
  if (p < 0.001) paste0("p = ", formatC(p, format = "e", digits = 0)) else sprintf("p = %.3f", p)
}

# Estimate and 95% Wald CI of a linear combination of fixed effects, e.g. the
# Study 2 slope = b_slope + b_slope:Study2. `terms` are coefficient names and
# `weights` their multipliers (by default they are just added up). lmer
# returns fixef() and vcov() directly; glmmTMB wraps them in a list with a
# $cond element. With tens of thousands of trials the 1.96 normal cutoff gives
# the same intervals as the tables (to three decimals).
coef_ci <- function(fit, terms, weights = rep(1, length(terms))) {
  b <- fixef(fit); if (is.list(b)) b <- b$cond
  V <- vcov(fit);  if (is.list(V)) V <- V$cond
  V <- as.matrix(V)
  est <- sum(weights * b[terms])
  se  <- sqrt(as.numeric(t(weights) %*% V[terms, terms] %*% weights))
  c(estimate = est, lo = est - 1.96 * se, hi = est + 1.96 * se)
}

# The same, already formatted, so one snippet is one line of code.
fmt_coef <- function(fit, terms, weights = rep(1, length(terms)), digits = 3) {
  ci <- coef_ci(fit, terms, weights)
  fmt_ci(ci[["estimate"]], ci[["lo"]], ci[["hi"]], digits)
}

# Posterior median and 95% HDI of a vector of draws, formatted like fmt_ci.
fmt_post <- function(draws, digits = 3) {
  h <- bayestestR::hdi(draws, ci = 0.95)
  fmt_ci(median(draws), h$CI_low, h$CI_high, digits)
}

# t-test between two vectors of subject means, in the format
# "$\Delta^{sup}_{sub} = 2.59$, $d = 0.39$, $t(1298.3) = 7.1$, $p = 2e-12$",
# where `sup` says what is compared (e.g. "\\text{Wide - Narrow}") and `sub`
# the study (e.g. "Study 1"; left out if NULL). Welch's test by default;
# paired = TRUE when both vectors come from the same subjects in the same
# order. Cohen's d uses the pooled SD (Welch) or the SD of the paired
# differences. `unit` is appended to Delta (e.g. "\\ \\text{s}").
fmt_ttest <- function(x, y, sup, sub = NULL, unit = "", paired = FALSE, digits = 2) {
  tt    <- t.test(x, y, paired = paired)
  delta <- mean(x) - mean(y)
  if (paired) {
    d <- delta / sd(x - y)
  } else {
    sp <- sqrt(((length(x) - 1) * var(x) + (length(y) - 1) * var(y)) / (length(x) + length(y) - 2))
    d  <- delta / sp
  }
  df   <- tt$parameter
  df   <- if (df == round(df)) sprintf("%d", df) else sprintf("%.1f", df)   # paired tests: whole df
  name <- paste0("\\Delta^{", sup, "}", if (!is.null(sub)) paste0("_{\\text{", sub, "}}"))
  sprintf("$%s = %.*f%s$, $d = %.2f$, $t(%s) = %.1f$, $%s$",
          name, digits, delta, unit, d, df, tt$statistic, fmt_p(tt$p.value))
}

# "$1.2 \times 10^{-3}$": the size of a small number, in scientific notation.
fmt_sci <- function(x) { x <- abs(x); e <- floor(log10(x)); sprintf("$%.1f \\times 10^{%d}$", x / 10^e, e) }

# -----------------------------------------------------------------------------
# Attention weights in the paper's notation. `draws` is a list with one table
# of population-level draws per range condition (see aw_draws() in
# brms_helpers.R).
# -----------------------------------------------------------------------------

# One attention weight in the paper's notation: range condition in the
# superscript, attribute type in the subscript, the value in parentheses, e.g.
# omega_label("\\text{Narrow}", "N_neg30") -> \omega^{\text{Narrow}}_{\text{N}}(-30).
omega_label <- function(sup, cell) {
  v <- str_extract(cell, "[0-9]+$")
  if (str_detect(cell, "_neg")) v <- paste0("-", v)
  paste0("\\omega^{", sup, "}_{\\text{", str_sub(cell, 1, 1), "}}(", v, ")")
}

# One snippet from the cells of each range, e.g.
# list(Narrow = c("N_neg30", "N_neg25"), Wide = c("N_neg50", "N_neg40")) ->
# "$\omega^{\text{Narrow}}_{\text{N}}(-30) = -0.211\ [-0.287, -0.134]$, ...",
# the Narrow cells first, each range's cells in the order given. A named
# vector with one cell per range works too.
omega_text <- function(draws, cells, digits = 3) {
  out <- c()
  for (rng in names(cells)) {
    for (cell in cells[[rng]]) {
      out <- c(out, paste0("$", omega_label(paste0("\\text{", rng, "}"), cell), " = ",
                           fmt_post(aw_draws(draws, rng, cell), digits), "$"))
    }
  }
  paste(out, collapse = ", ")
}

# The Narrow minus Wide difference of one cell's weight: the two fits are
# independent, so the difference of draws is the posterior of the difference.
omega_diff_text <- function(draws, cell, digits = 3) {
  paste0("$", omega_label("\\text{Narrow} - \\text{Wide}", cell), " = ",
         fmt_post(aw_draws(draws, "Narrow", cell) - aw_draws(draws, "Wide", cell), digits), "$")
}

# The difference between two attribute types at the values they share, e.g.
# omega_type_diff_text("B", "P") -> "$\omega^{\text{Narrow}}_{\text{B} - \text{P}}(5) = ...$, ...":
# type a minus type b, at every value both types take in a range (from the
# design), Narrow first. Both weights come from the same range's fit, so the
# difference of draws is the posterior of the difference.
cell_name <- function(type, value) paste0(type, "_", if_else(value < 0, "neg", "pos"), abs(value))
omega_type_diff_text <- function(draws, boxes, a, b, digits = 3) {
  out <- c()
  for (rng in c("Narrow", "Wide")) {
    vals <- boxes %>% filter(WN == rng) %>% distinct(type, value)
    shared <- sort(intersect(vals$value[vals$type == a], vals$value[vals$type == b]))
    for (v in shared) {
      d <- aw_draws(draws, rng, cell_name(a, v)) - aw_draws(draws, rng, cell_name(b, v))
      out <- c(out, paste0("$\\omega^{\\text{", rng, "}}_{\\text{", a, "} - \\text{", b, "}}(", v, ") = ",
                           fmt_post(d, digits), "$"))
    }
  }
  paste(out, collapse = ", ")
}
