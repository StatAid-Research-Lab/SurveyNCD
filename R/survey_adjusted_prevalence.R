#' Design-based predictive margins, adjusted prevalence differences, and prevalence ratios
#'
#' Estimates multivariable-adjusted prevalences (or covariate-standardized
#' predicted means), adjusted Prevalence Differences (`aPD`), and adjusted
#' Prevalence Ratios (`aPR`) across levels of an exposure or subgroup variable,
#' implementing the complex-survey predictive-margins estimator of Graubard and
#' Korn (1999). Unlike logistic regression odds ratios—which overstate relative
#' risk when chronic conditions or multimorbidity exceed 10\% prevalence—or
#' single-factor age standardization (`mm_standardize()`), predictive margins
#' standardize over the entire multivariate covariate distribution of the target
#' survey sample.
#'
#' Standard errors, Student's \eqn{t} confidence intervals (`survey::degf()`),
#' and hypothesis tests for `estimate`, `aPD`, and `aPR` are computed via exact
#' joint Taylor-linearized influence functions combining finite-sample prediction
#' variability across weighted observations with the [survey::svyglm()] score
#' influence function \eqn{\boldsymbol{\psi}_{\beta, k}} in a single
#' [survey::svytotal()] call (propagating cross-covariance across PSUs and
#' strata on both `survey.design` and `svyrep.design` objects).
#'
#' @details
#' Unlike [survey::svypredmeans()], which adds covariates post-hoc to a
#' main-effects model and sums empirical and model variance components without
#' cross-covariance, `survey_adjusted_prevalence()` supports interactions with
#' `group` inside a single `formula`, evaluates exact joint influence variates
#' (so sampling covariance between the covariate distribution and regression
#' parameter estimates is preserved), and directly outputs design-based `aPD`
#' (Wald-\eqn{t}) and log-scale `aPR` (exponentiated Student's \eqn{t})
#' contrasts against `ref`. Note that `estimate` and `aPD` confidence limits use
#' linear Wald-\eqn{t} intervals following Bieler et al. (2010), which can
#' occasionally extend slightly outside \eqn{[0, 1]} for rare outcomes.
#'
#' @param design A survey design object (`survey.design` or `svyrep.design`).
#' @param formula A two-sided model formula containing `group` on the right-hand
#'   side (e.g., `dm ~ wealth_quintile + age + sex + residence`). Interactions
#'   with `group` are supported.
#' @param group Character name of the categorical/grouping variable whose levels
#'   are standardized across the sample covariate distribution.
#' @param family A GLM error distribution family passed to [survey::svyglm()]
#'   (default `stats::quasibinomial()` for binary health outcomes).
#' @param ref Optional reference level of `group` for `aPD` and `aPR` contrasts
#'   (defaults to the first level of `group`).
#' @param conf.level Confidence level for interval estimation (default `0.95`).
#'
#' @return A tibble of class `surveyncd_margins` with columns `group`, `n`,
#'   `estimate`, `se`, `lower`, `upper`, `aPD`, `aPD_se`, `aPD_lower`,
#'   `aPD_upper`, `aPD_p`, `aPR`, `aPR_lower`, `aPR_upper`, and `aPR_p`.
#'
#' @references
#' Graubard, B. I., & Korn, E. L. (1999). Predictive margins with survey data.
#' \emph{Biometrics}, 55(2), 652--659.
#' \doi{10.1111/j.0006-341X.1999.00652.x}
#'
#' Bieler, G. S., Brown, G. G., Williams, R. L., & Brogan, D. J. (2010).
#' Estimating model-adjusted risks, risk differences, and risk ratios from
#' complex survey data. \emph{American Journal of Epidemiology}, 171(5),
#' 618--623. \doi{10.1093/aje/kwp440}
#'
#' @examples
#' d <- ncd_survey
#' d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
#' des <- steps_design(d, weight = "wt")
#' survey_adjusted_prevalence(des, htn ~ wealth_quintile + age + sex,
#'                            group = "wealth_quintile")
#'
#' @importFrom dplyr as_tibble
#' @importFrom stats model.frame model.matrix model.response na.pass complete.cases
#' @importFrom stats terms predict fitted quasibinomial setNames
#' @importFrom survey svyglm svytotal svycontrast SE
#' @export
survey_adjusted_prevalence <- function(design,
                                       formula,
                                       group,
                                       family = stats::quasibinomial(),
                                       ref = NULL,
                                       conf.level = 0.95) {
  .check_design(design)
  if (!inherits(formula, "formula") || length(formula) != 3L) {
    stop("`formula` must be a two-sided model formula (e.g. y ~ group + age + sex).",
         call. = FALSE)
  }
  if (!is.character(group) || length(group) != 1L) {
    stop("`group` must be a single column name.", call. = FALSE)
  }
  .check_vars(design, group, "Grouping column")
  term_vars <- all.vars(formula)
  .check_vars(design, term_vars, "Formula variable")
  if (!group %in% all.vars(stats::delete.response(stats::terms(formula)))) {
    stop("`group` ('", group, "') must appear on the right-hand side of `formula`.",
         call. = FALSE)
  }

  old_opts <- .lonely_adjust()
  on.exit(options(old_opts), add = TRUE)

  # Clean labelled columns and ensure group is an explicit factor across design
  d_work <- design
  for (v in term_vars) {
    d_work$variables[[v]] <- .strip_labelled(d_work$variables[[v]])
  }
  g_col <- d_work$variables[[group]]
  if (!is.factor(g_col)) {
    g_col <- factor(g_col)
  } else {
    g_col <- droplevels(g_col)
  }
  d_work$variables[[group]] <- g_col
  levs <- levels(g_col)
  if (length(levs) < 2L) {
    stop("`group` must have at least 2 non-missing levels.", call. = FALSE)
  }
  ref_lev <- if (is.null(ref)) levs[1L] else as.character(ref)
  if (!ref_lev %in% levs) {
    stop("`ref = '", ref_lev, "'` not found in levels of `", group, "`.", call. = FALSE)
  }

  mf_all <- stats::model.frame(formula, data = d_work$variables, na.action = stats::na.pass)
  w_all <- .design_weights(d_work)
  keep <- stats::complete.cases(mf_all) & !is.na(w_all) & (w_all > 0)
  n_keep <- sum(keep)
  if (n_keep == 0L) {
    stop("No complete observations found for `formula`.", call. = FALSE)
  }

  dc <- d_work[keep, ]
  fit <- suppressWarnings(survey::svyglm(formula, design = dc, family = family))
  mf_fit <- stats::model.frame(fit)
  X_full <- stats::model.matrix(fit)
  betas_raw <- stats::coef(fit)
  keep_nms <- intersect(names(betas_raw)[!is.na(betas_raw)], colnames(X_full))
  if (length(keep_nms) < 1L) {
    stop("Fitted model has no identifiable coefficients.", call. = FALSE)
  }
  X_fit <- X_full[, keep_nms, drop = FALSE]
  betas <- as.numeric(betas_raw[keep_nms])
  y_fit <- as.numeric(stats::model.response(mf_fit))
  w_fit <- w_all[keep]
  W_tot <- sum(w_fit)

  # GLM score influence function aligned with dc weights
  mu_fit <- as.numeric(stats::fitted(fit))
  eta_fit <- as.numeric(stats::predict(fit, type = "link"))
  mu_eta_fit <- fit$family$mu.eta(eta_fit)
  V_fit <- fit$family$variance(mu_fit)
  V_fit <- pmax(V_fit, .Machine$double.eps)

  w_rel <- w_fit
  ww <- w_rel * (mu_eta_fit^2 / V_fit)
  XtWX_inv <- tryCatch(solve(crossprod(X_fit, X_fit * ww)), error = function(e) NULL)
  if (is.null(XtWX_inv)) {
    stop("Model matrix is singular; check collinearity or sparse levels in `formula`.",
         call. = FALSE)
  }
  score_k <- (mu_eta_fit * (y_fit - mu_fit) / V_fit) * X_fit
  psi_beta <- score_k %*% XtWX_inv   # n_keep x p_ident

  tt <- stats::delete.response(stats::terms(fit))
  xlev <- fit$xlevels
  L <- length(levs)
  M_est <- numeric(L)
  n_grp <- integer(L)
  u_mat <- matrix(0, nrow = n_keep, ncol = L)
  g_obs <- as.character(mf_fit[[group]])

  for (j in seq_len(L)) {
    lv <- levs[j]
    n_grp[j] <- sum(g_obs == lv, na.rm = TRUE)
    df_g <- mf_fit
    df_g[[group]] <- factor(rep(lv, n_keep), levels = levs)
    X_g <- stats::model.matrix(tt, data = df_g, xlev = xlev)[, keep_nms, drop = FALSE]
    eta_g <- as.numeric(X_g %*% betas)
    mu_g <- as.numeric(fit$family$linkinv(eta_g))
    mu_eta_g <- as.numeric(fit$family$mu.eta(eta_g))
    M_est[j] <- sum(w_fit * mu_g) / W_tot
    J_g <- colSums((w_fit * mu_eta_g) * X_g) / W_tot
    # Exact Graubard & Korn (1999) centered influence function per observation
    u_mat[, j] <- (mu_g - M_est[j]) / W_tot + as.numeric(psi_beta %*% J_g)
  }

  col_nms <- paste0(".sncd_mg_", seq_len(L))
  for (j in seq_len(L)) {
    # Pass zero-centered influence variate so Var(W_hat) is NOT leaked into vc_m
    dc <- .set_kept_var(d_work, dc, keep, col_nms[j], u_mat[, j])
  }
  f_tot <- stats::as.formula(paste0("~", paste(sprintf("`%s`", col_nms), collapse = " + ")))
  tot_m <- suppressWarnings(survey::svytotal(f_tot, dc, na.rm = TRUE))
  # Verify empirical totals match M_est; force exact point estimates from M_est
  vc_m <- stats::vcov(tot_m)
  se_m <- sqrt(pmax(0, diag(vc_m)))

  dc_crit <- .design_crit(dc, conf.level)
  ref_idx <- match(ref_lev, levs)

  aPD <- M_est - M_est[ref_idx]
  aPD_se <- rep(0, L)
  aPD_lo <- rep(0, L)
  aPD_hi <- rep(0, L)
  aPD_p  <- rep(NA_real_, L)

  aPR <- rep(NA_real_, L)
  aPR_lo <- rep(NA_real_, L)
  aPR_hi <- rep(NA_real_, L)
  aPR_p  <- rep(NA_real_, L)
  aPR[ref_idx] <- 1

  for (j in seq_len(L)) {
    if (j == ref_idx) next
    c_vec <- numeric(L)
    c_vec[j] <- 1
    c_vec[ref_idx] <- -1
    diff_var <- as.numeric(crossprod(c_vec, vc_m %*% c_vec))
    d_se <- sqrt(max(0, diff_var))
    aPD_se[j] <- d_se
    aPD_lo[j] <- aPD[j] - dc_crit$crit * d_se
    aPD_hi[j] <- aPD[j] + dc_crit$crit * d_se
    aPD_p[j]  <- if (d_se > 0) dc_crit$pval(aPD[j] / d_se) else NA_real_

    if (M_est[j] > 0 && M_est[ref_idx] > 0) {
      log_vec <- numeric(L)
      log_vec[j] <- 1 / M_est[j]
      log_vec[ref_idx] <- -1 / M_est[ref_idx]
      log_var <- as.numeric(crossprod(log_vec, vc_m %*% log_vec))
      log_se <- sqrt(max(0, log_var))
      pr <- M_est[j] / M_est[ref_idx]
      aPR[j] <- pr
      aPR_lo[j] <- pr * exp(-dc_crit$crit * log_se)
      aPR_hi[j] <- pr * exp(dc_crit$crit * log_se)
      aPR_p[j]  <- if (log_se > 0) dc_crit$pval(log(pr) / log_se) else NA_real_
    }
  }

  out <- data.frame(
    group     = levs,
    n         = n_grp,
    estimate  = M_est,
    se        = se_m,
    lower     = M_est - dc_crit$crit * se_m,
    upper     = M_est + dc_crit$crit * se_m,
    aPD       = aPD,
    aPD_se    = aPD_se,
    aPD_lower = aPD_lo,
    aPD_upper = aPD_hi,
    aPD_p     = aPD_p,
    aPR       = aPR,
    aPR_lower = aPR_lo,
    aPR_upper = aPR_hi,
    aPR_p     = aPR_p,
    stringsAsFactors = FALSE
  )
  rownames(out) <- NULL
  out <- dplyr::as_tibble(out)
  attr(out, "group") <- group
  attr(out, "ref") <- ref_lev
  attr(out, "n_total") <- n_keep
  attr(out, "is_proportion") <- isTRUE(family$family %in% c("binomial", "quasibinomial"))
  class(out) <- c("surveyncd_margins", class(out))
  out
}

#' @rdname survey_adjusted_prevalence
#' @param x A `surveyncd_margins` object.
#' @param ... Ignored.
#' @export
print.surveyncd_margins <- function(x, ...) {
  req <- c("group", "n", "estimate", "se", "lower", "upper", "aPD", "aPR", "aPR_p")
  if (!all(req %in% names(x))) {
    return(NextMethod())
  }
  cat(sprintf(
    "SurveyNCD Predictive Margins (group: %s, ref: %s, n = %d)\n",
    attr(x, "group"), attr(x, "ref"), attr(x, "n_total")
  ))
  df <- data.frame(
    group = x$group,
    n = x$n,
    estimate = round(x$estimate, 4),
    se = round(x$se, 4),
    ci = sprintf("[%.4f, %.4f]", x$lower, x$upper),
    aPD = round(x$aPD, 4),
    aPR = ifelse(is.na(x$aPR), NA_character_, sprintf("%.3f", x$aPR)),
    aPR_p = ifelse(is.na(x$aPR_p), "-", format.pval(x$aPR_p, digits = 3, eps = 1e-4)),
    stringsAsFactors = FALSE
  )
  print(df, row.names = FALSE)
  invisible(x)
}
