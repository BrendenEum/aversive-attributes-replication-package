# LaTeX regression tables: from a fitted model to tables/<name>.tex.

# Regression tables. Every regression crosses its predictors with range
# (WNWide) and study (Study2), so each predictor has four coefficients: its
# value at the reference levels (Narrow, Study 1) and its interactions with
# Wide, with Study 2, and with both. Listed as rows, those ran the tables off
# the page, so each predictor gets one row and its four coefficients go in
# four columns. The column headers, keyed by moderator:
range_study_columns <- c("ref"           = "Narrow, Study 1",
                         "WNWide"        = "× Wide",
                         "Study2"        = "× Study 2",
                         "WNWide:Study2" = "× Wide × Study 2")
# The attention-weight models are fit within one range, so they only have study.
study_columns <- c("ref" = "Study 1", "Study2" = "× Study 2")

# Split coefficient names such as "Diff10:WNWide:Study2" into the predictor
# ("Diff10") and its moderators ("WNWide:Study2"). A coefficient with no
# moderator gets "ref"; a moderator on its own (e.g. "WNWide") is the
# intercept's interaction.
split_moderators <- function(term) {
  out <- tibble()
  for (tm in term) {
    pieces <- str_split(tm, ":")[[1]]
    is_mod <- pieces %in% c("WNWide", "Study2")
    out <- bind_rows(out, tibble(
      predictor = if (all(is_mod)) "(Intercept)" else paste(pieces[!is_mod], collapse = ":"),
      moderator = if (any(is_mod)) paste(pieces[is_mod], collapse = ":") else "ref"
    ))
  }
  out
}

# Readable names for the predictors. Values are in units of 10 points and
# dwell times in seconds.
term_labels <- c(
  "(Intercept)"    = "Intercept",
  "Intercept"      = "Intercept",        # brms spells it without parentheses
  "Diff10"         = "Value Diff.",      # left minus right
  "Difficulty10"   = "Abs. Value Diff.", # best minus worst
  "DwellDiff"      = "Net Dwell",        # left minus right
  "RelDiff10_last" = "Value Diff.",      # last-seen minus other option
  "LastTypeN"      = "Last N",
  "LastTypeB"      = "Last B",
  "fix_typeN"      = "Type N",
  "fix_typeB"      = "Type B",
  "fix_value10"    = "Value",
  "typeN"          = "Type N",
  "typeB"          = "Type B",
  "value10"        = "Value",
  "SV_P"           = "Value Diff. (P)",
  "SV_N"           = "Value Diff. (N)",
  "SV_B"           = "Value Diff. (B)",
  "S2"             = "Study 2"          # Study 2 term on the intercept (pooled attention-weight models)
)

# Label predictors with term_labels, piece by piece for interactions
# ("Diff10:DwellDiff" -> "Value Diff. × Net Dwell"). Attention-weight cells
# read like the figures ("N_neg50" -> "N, -50"), and so do their utilities
# ("U_N_neg50" -> "N, -50"). Anything else passes through.
label_term <- function(term) {
  labels <- c()
  for (tm in term) {
    pieces <- str_split(tm, ":")[[1]]
    for (k in seq_along(pieces)) {
      cell <- str_remove(pieces[k], "^U_")   # a utility is labeled like its cell
      if (pieces[k] %in% names(term_labels)) {
        pieces[k] <- term_labels[[pieces[k]]]
      } else if (str_detect(cell, "^[PNB]_(neg|pos)[0-9]+$")) {
        sign <- if (str_detect(cell, "_neg")) "-" else ""
        pieces[k] <- paste0(str_sub(cell, 1, 1), ", ", sign, str_extract(cell, "[0-9]+$"))
      }
    }
    labels <- c(labels, paste(pieces, collapse = " × "))
  }
  labels
}

# Fixed effects of an lme4 or glmmTMB fit with 95% Wald CIs.
tidy_freq <- function(fit) {
  get_estimates(fit) %>%
    filter(effect == "fixed") %>%
    select(term, estimate, conf.low, conf.high)
}

# Random-effect SDs of an lme4 or glmmTMB fit, named by predictor. modelsummary
# calls them "SD (Diff10 Subject)", and the residual SD of a linear model
# "SD (Observations)".
sds_freq <- function(fit) {
  re  <- get_estimates(fit) %>% filter(str_detect(term, "^SD \\("))
  nms <- re$term %>%
    str_remove("^SD \\(") %>%
    str_remove(" Subject\\)$") %>%
    str_replace("^Observations\\)$", "Residual")
  setNames(re$estimate, nms)
}

# Fit statistics for the bottom of a table: number of trials, marginal and
# conditional R2 (Nakagawa's, as computed by modelsummary through the
# performance package), and how the model was estimated ("Frequentist (lme4)").
gof_freq <- function(fit, estimation) {
  g <- get_gof(fit)
  tibble(
    nobs           = g$nobs,
    r2.marginal    = if (is.null(g$r2.marginal))    NA_real_ else g$r2.marginal,
    r2.conditional = if (is.null(g$r2.conditional)) NA_real_ else g$r2.conditional,
    estimation     = estimation
  )
}

# One model as the columns of a regression table: a modelsummary_list per
# moderator in `columns`, holding that moderator's coefficient for every
# predictor (the rows). The fit statistics go under the first column only.
# Numbers are formatted here, to `digits` decimals, so that one panel of a
# table can show more decimals than another.
table_columns <- function(coefs, gof, columns, digits = 3) {
  coefs <- bind_cols(coefs, split_moderators(coefs$term))
  # `+ 0` turns a rounded negative zero into a plain zero ("0.000", not "-0.000").
  # A missing bound stays missing: a row fixed by construction has no interval.
  fmt   <- function(x) ifelse(is.na(x), NA_character_, formatC(round(x, digits) + 0, format = "f", digits = digits))

  out <- list()
  for (m in names(columns)) {
    rows <- coefs %>% filter(moderator == m)
    tidy <- tibble(
      term      = label_term(rows$predictor),
      estimate  = fmt(rows$estimate),
      conf.low  = fmt(rows$conf.low),
      conf.high = fmt(rows$conf.high)
    )
    # A `text` column in coefs prints verbatim in place of the estimate, e.g.
    # "0 (reference)" for a utility that is fixed at zero by construction.
    if ("text" %in% names(rows)) tidy$estimate[!is.na(rows$text)] <- rows$text[!is.na(rows$text)]
    glance <- if (m == names(columns)[1]) gof else tibble(nobs = NA_real_)
    out[[columns[[m]]]] <- structure(list(tidy = tidy, glance = glance), class = "modelsummary_list")
  }
  out
}

# The same for an lme4 / glmmTMB fit crossed with range and study, which is
# every frequentist model in the paper.
freq_columns <- function(fit, estimation, digits = 3) {
  table_columns(tidy_freq(fit), gof_freq(fit, estimation), range_study_columns, digits)
}

# Table note with the random-effect SDs. `sds` is a list with one named vector
# per panel (from sds_freq or sds_brms), named by panel ("Panel A") or unnamed
# for a table with one model. Entries are separated by semicolons because cell
# labels ("N, -30") have commas in them.
sd_note <- function(sds, intro = "Random-effect SDs across subjects.") {
  parts <- c()
  for (p in seq_along(sds)) {
    x       <- sds[[p]]
    entries <- paste(label_term(names(x)), formatC(x, format = "f", digits = 3), collapse = "; ")
    panel   <- names(sds)[p]
    if (is.null(panel) || panel == "") {
      parts <- c(parts, paste0(entries, "."))
    } else {
      parts <- c(parts, paste0(panel, ": ", entries, "."))
    }
  }
  paste("\\textit{Note.}", intro, paste(parts, collapse = " "))
}

# Write a regression table to tables/<name>.tex as a booktabs tabular
# plus an optional note under it (so it can be \input into a table environment
# in the paper), and echo the LaTeX so it also shows up in the knitted
# notebook. `tab` is either one model's columns (from table_columns) or a named
# list of them, one per panel ("Panel A: Choice" = ...), which modelsummary
# stacks with shape = "rbind". Intervals go on a line of their own under each
# estimate, unless `ci_inline` is TRUE, which puts them next to the estimate
# (halving the length of a table that has room to spare in width).
# `coef_order` (row labels, in order) fixes the row order when the models in a
# table have different rows; otherwise rows follow their first appearance.
save_tex <- function(tab, name, note = NULL, ci_inline = FALSE, coef_order = NULL) {
  file      <- file.path(tab_dir, paste0(name, ".tex"))
  coef_map  <- if (is.null(coef_order)) NULL else setNames(coef_order, coef_order)
  is_panels <- !inherits(tab[[1]], "modelsummary_list")
  if (ci_inline) {
    # Put the interval next to the estimate here rather than through
    # modelsummary's glue template, so that a row without an interval (a
    # reference fixed at zero) prints its estimate alone.
    inline <- function(m) {
      t      <- m$tidy
      has_ci <- !is.na(t$conf.low) & !is.na(t$conf.high)
      t$estimate <- ifelse(has_ci, paste0(t$estimate, " [", t$conf.low, ", ", t$conf.high, "]"), t$estimate)
      m$tidy <- t %>% select(-conf.low, -conf.high)
      m
    }
    if (is_panels) {
      for (p in seq_along(tab)) for (k in seq_along(tab[[p]])) tab[[p]][[k]] <- inline(tab[[p]][[k]])
    } else {
      for (k in seq_along(tab)) tab[[k]] <- inline(tab[[k]])
    }
    estimate  <- "{estimate}"
    statistic <- NULL
  } else {
    estimate  <- "{estimate}"
    statistic <- "conf.int"
  }

  # The only fit statistics we report (in this order). "estimation" is the
  # label from gof_freq / gof_brms, so the reader can tell which models were
  # fit by maximum likelihood and which by MCMC.
  gof_map <- list(
    list(raw = "nobs",           clean = "Num.Obs.",   fmt = 0),
    list(raw = "r2.marginal",    clean = "R2 Marg.",   fmt = 3),
    list(raw = "r2.conditional", clean = "R2 Cond.",   fmt = 3),
    list(raw = "estimation",     clean = "Estimation", fmt = identity)
  )
  if (is_panels) {
    tex <- modelsummary(tab, shape = "rbind", estimate = estimate, statistic = statistic,
                        gof_map = gof_map, coef_map = coef_map, output = "latex_tabular")
  } else {
    tex <- modelsummary(tab, estimate = estimate, statistic = statistic,
                        gof_map = gof_map, coef_map = coef_map, output = "latex_tabular")
  }
  tex   <- strsplit(paste(as.character(tex), collapse = "\n"), "\n")[[1]]
  n_col <- nchar(str_match(tex[1], "\\{(l+)\\}")[, 2])

  # modelsummary's bare tabular has no horizontal rules and writes a panel's
  # title into every column. Go through it line by line and add the usual
  # booktabs rules, one title per panel, and a single Estimation label per
  # model spread over all the coefficient columns.
  out <- c()
  for (i in seq_along(tex)) {
    line  <- tex[i]
    cells <- str_trim(str_split(str_remove(str_trim(line), "\\\\\\\\$"), "&")[[1]])
    if (str_detect(line, "^\\\\begin\\{tabular\\}")) {
      out <- c(out, line, "\\toprule")
    } else if (i == 2) {
      # the header; a panel title below it brings its own rule
      out <- c(out, line)
      if (!is_panels) out <- c(out, "\\midrule")
    } else if (str_detect(line, "^\\\\end\\{tabular\\}")) {
      out <- c(out, "\\bottomrule", line)
    } else if (length(cells) == n_col && cells[1] != "" && all(cells == cells[1])) {
      out <- c(out, "\\midrule", paste0("\\multicolumn{", n_col, "}{l}{\\textit{", cells[1], "}} \\\\"))
    } else if (str_detect(line, "^Num.Obs.")) {
      out <- c(out, if (is_panels) "\\addlinespace" else "\\midrule", line)
    } else if (str_detect(line, "^R2 ")) {
      out <- c(out, paste0("$R^2$", str_remove(line, "^R2")))
    } else if (str_detect(line, "^Estimation")) {
      out <- c(out, paste0("Estimation & \\multicolumn{", n_col - 1, "}{l}{", cells[2], "} \\\\"))
    } else {
      out <- c(out, line)
    }
  }

  # The note spans the text width, in script size, under the table.
  if (!is.null(note)) {
    out <- c(out, "\\par\\medskip",
             paste0("\\begin{minipage}{\\linewidth}\\scriptsize ", note, "\\end{minipage}"))
  }

  writeLines(out, file)
  cat(out, sep = "\n")
}




# Order for the attention-weight tables: the intercept and other predictors
# as they come, then the cells sorted like the figures, by type (N, B, P) and
# then by value. `pred` are predictor names such as "SV_P", "N_neg50" or
# "U_N_neg50" (a utility sorts like its cell).
cell_order <- function(pred) {
  pred    <- str_remove(pred, "^U_")
  is_cell <- str_detect(pred, "^[PNB]_(neg|pos)[0-9]+$")
  type    <- match(str_sub(pred, 1, 1), c("N", "B", "P"))
  value   <- as.numeric(str_extract(pred, "[0-9]+$")) * if_else(str_detect(pred, "_neg"), -1, 1)
  # order() is stable, so the non-cells (all ties here) keep their order
  order(is_cell, ifelse(is_cell, type, 0), ifelse(is_cell, value, 0))
}

# Rows of a tidy coefficient table in that order.
order_cells <- function(coefs) {
  coefs[cell_order(split_moderators(coefs$term)$predictor), ]
}
