#' Most common combinations of conditions (multimorbidity patterns)
#'
#' Design-based prevalence of every pair (or triad, ...) of conditions, with
#' the ratio of observed to expected prevalence. The expected prevalence is
#' the product of the single-condition prevalences, i.e. what would be seen if
#' the conditions occurred independently under marginal independence. Ratios
#' above 1 indicate excess co-occurrence relative to marginal independence
#' (which reflects shared demographic, socioeconomic, or clinical determinants
#' rather than proving biological or causal interaction).
#'
#' A respondent counts towards a combination only if all of its conditions
#' are answered; combinations are estimated by domain estimation on those
#' respondents. Single-condition prevalences for the expected value are each
#' estimated on respondents who answered that condition. Individual unadjusted
#' two-sided p-values (`oe_p`) test \eqn{H_0: O/E = 1}; apply
#' [stats::p.adjust()] when evaluating many combinations simultaneously.
#'
#' @param design A survey design containing the 0/1 condition columns.
#' @param conditions Character vector of 0/1 condition columns.
#' @param order Size of the combinations: 2 for pairs (default), 3 for triads.
#' @param top Keep only the `top` most prevalent combinations (`NULL` keeps all).
#' @param level Confidence level.
#'
#' @return A data frame of class `surveyncd_patterns` with columns
#'   `combination`, `n`, `prevalence`, `se`, `lower`, `upper`, `expected`,
#'   `oe_ratio`, `oe_se`, `oe_lower`, `oe_upper`, and `oe_p` (log-scale
#'   delta-method standard error, confidence interval, and two-sided test of
#'   \eqn{H_0: O/E = 1} via Deville/Taylor influence functions), sorted by
#'   prevalence.
#' @examples
#' d <- ncd_survey
#' for (v in c("htn", "dm", "arth", "angina"))
#'   d[[v]] <- suppressWarnings(recode_binary(d[[paste0(v, "_raw")]], yes = 1, no = 2))
#' des <- survey::svydesign(ids = ~psu, strata = ~stratum, weights = ~wt,
#'                          data = d, nest = TRUE)
#' mm_patterns(des, c("htn", "dm", "arth", "angina"))
#' @export
mm_patterns <- function(design, conditions, order = 2, top = NULL, level = 0.95) {
  .check_design(design)
  .check_vars(design, conditions, "Condition column")
  if (!is.numeric(order) || length(order) != 1L || is.na(order) ||
      order < 2 || order != round(order)) {
    stop("`order` must be a single whole number >= 2.", call. = FALSE)
  }
  order <- as.integer(order)
  if (length(conditions) < order) {
    stop("Need at least `order` (", order, ") conditions.", call. = FALSE)
  }
  old_opts <- .lonely_adjust()
  on.exit(options(old_opts), add = TRUE)

  for (v in conditions) design <- .set_var(design, v, .check_binary(design$variables[[v]], v))

  marg <- survey_prevalence(design, conditions, level = level)
  p1 <- stats::setNames(marg$estimate, marg$indicator)

  w_all <- .design_weights(design)
  n_rows <- nrow(design$variables)
  z_marg <- lapply(conditions, function(v) {
    yv <- design$variables[[v]]
    ok <- !is.na(yv) & w_all > 0
    z <- numeric(n_rows)
    if (any(ok) && p1[[v]] > 0) {
      W_v <- sum(w_all[ok])
      z[ok] <- (yv[ok] - p1[[v]]) / (W_v * p1[[v]])
    }
    z
  })
  names(z_marg) <- conditions

  combos <- utils::combn(conditions, order, simplify = FALSE)
  nm <- vapply(combos, paste, character(1), collapse = " + ")
  tmp <- paste0(".combo", seq_along(combos))
  for (i in seq_along(combos)) {
    m <- as.matrix(design$variables[, combos[[i]], drop = FALSE])
    design <- .set_var(design, tmp[i], ifelse(rowSums(is.na(m)) > 0, NA, as.numeric(rowSums(m) == order)))
  }
  est <- survey_prevalence(design, tmp, level = level)
  expected <- vapply(combos, function(cc) prod(p1[cc]), numeric(1))
  oe_ratio <- ifelse(!is.na(expected) & expected > 0, est$estimate / expected, NA_real_)

  dc_crit <- .design_crit(design, level)
  oe_se <- rep(NA_real_, length(combos))
  oe_lower <- rep(NA_real_, length(combos))
  oe_upper <- rep(NA_real_, length(combos))
  oe_p <- rep(NA_real_, length(combos))

  # Compute exact Taylor-linearized variance of log(O/E) across full PSUs/strata
  oe_lin_names <- character(length(combos))
  valid_oe <- rep(FALSE, length(combos))
  for (i in seq_along(combos)) {
    cc <- combos[[i]]
    p_c <- est$estimate[i]
    if (is.finite(p_c) && p_c > 0 && all(p1[cc] > 0)) {
      yc <- design$variables[[tmp[i]]]
      ok_c <- !is.na(yc) & w_all > 0
      if (any(ok_c)) {
        W_c <- sum(w_all[ok_c])
        z_c <- numeric(n_rows)
        z_c[ok_c] <- (yc[ok_c] - p_c) / (W_c * p_c)
        u_oe <- z_c - Reduce("+", z_marg[cc])
        nm_col <- paste0(".sncd_oe_", i)
        design <- .set_var(design, nm_col, u_oe)
        oe_lin_names[i] <- nm_col
        valid_oe[i] <- TRUE
      }
    }
  }
  if (any(valid_oe)) {
    f_oe <- stats::as.formula(paste0("~", paste(sprintf("`%s`", oe_lin_names[valid_oe]), collapse = " + ")))
    tot_oe <- suppressWarnings(survey::svytotal(f_oe, design, na.rm = TRUE))
    se_log <- as.numeric(survey::SE(tot_oe))
    idx <- which(valid_oe)
    oe_se[idx] <- oe_ratio[idx] * se_log
    oe_lower[idx] <- oe_ratio[idx] * exp(-dc_crit$crit * se_log)
    oe_upper[idx] <- oe_ratio[idx] * exp(dc_crit$crit * se_log)
    oe_p[idx] <- ifelse(se_log > 0, dc_crit$pval(log(oe_ratio[idx]) / se_log), NA_real_)
  }

  out <- data.frame(
    combination = nm,
    n           = est$n,
    prevalence  = est$estimate,
    se          = est$se,
    lower       = est$lower,
    upper       = est$upper,
    expected    = expected,
    oe_ratio    = oe_ratio,
    oe_se       = oe_se,
    oe_lower    = oe_lower,
    oe_upper    = oe_upper,
    oe_p        = oe_p,
    stringsAsFactors = FALSE
  )
  out <- out[order(-out$prevalence), , drop = FALSE]
  if (!is.null(top)) out <- utils::head(out, top)
  rownames(out) <- NULL
  structure(out, class = c("surveyncd_patterns", "data.frame"), order = order)
}
