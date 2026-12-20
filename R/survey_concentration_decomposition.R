#' Design-based decomposition of the concentration index
#'
#' Decomposes the survey-weighted concentration index (standard, generalized,
#' Erreygers or Wagstaff) into contributions from explanatory variables using a
#' weighted linear model fitted with [survey::svyglm()], following Wagstaff,
#' van Doorslaer and Watanabe (2003) and O'Donnell et al. (2008). Standard errors
#' and confidence intervals propagate design-based uncertainty simultaneously
#' from the regression slopes, the wealth fractional ranks and factor
#' concentration indices, and (for `"CI"` and `"wagstaff"`) the outcome mean.
#'
#' @details
#' Given the linear model \eqn{y_i = \alpha + \sum_k \beta_k x_{ki} + \varepsilon_i},
#' the generalized concentration index decomposes additively as
#' \deqn{GC = \sum_k \hat{\beta}_k \, GC_k + GC_\varepsilon,}
#' where \eqn{GC_k = 2\,\mathrm{cov}_w(x_{ki}, R_i)} is the generalized
#' concentration index of determinant \eqn{x_k} across the tie-aware weighted
#' fractional rank \eqn{R_i} (Lerman and Yitzhaki 1989). Writing factor
#' contributions in terms of \eqn{GC_k} avoids division by zero when a
#' predictor has mean zero (such as a standardized score). For index type `"CI"`,
#' contributions are scaled by \eqn{1/\hat{\mu}}; for `"erreygers"` by
#' \eqn{4/(b - a)}; and for `"wagstaff"` by
#' \eqn{(b - a)/((b - \hat{\mu})(\hat{\mu} - a))}.
#'
#' Standard errors for each factor contribution and the residual are obtained by
#' evaluating the complex-design variance of the joint influence function combining
#' the `svyglm()` score residual influence function for \eqn{\hat{\beta}_k}, the
#' tie-aware Deville (1999) influence function for \eqn{GC_k}, and (where
#' applicable) the influence function for \eqn{\hat{\mu}}. Works on Taylor
#' (`survey.design`), calibrated/post-stratified, and replicate-weight
#' (`svyrep.design`) objects. Confidence intervals use a Student's \eqn{t}
#' distribution with design degrees of freedom `survey::degf(design)`.
#'
#' @param design A survey design object (`survey.design` or `svyrep.design`).
#' @param formula A two-sided linear model formula (e.g. `dm ~ age + wealth_score + sex`).
#' @param wealth Unquoted name of the socioeconomic ranking variable.
#' @param type One of `"CI"` (default), `"generalized"`, `"erreygers"`,
#'   `"wagstaff"`.
#' @param bounds Numeric vector `c(a, b)` of the outcome's bounds, required for
#'   `"erreygers"` and `"wagstaff"` unless the outcome is binary `c(0, 1)`.
#' @param conf.level Confidence level for factor contribution intervals.
#'
#' @return A tibble of class `surveyncd_decomp` with columns `term`, `beta`,
#'   `mean`, `factor_ci`, `elasticity`, `contribution`, `se`, `lower`, `upper`,
#'   and `pct_contribution`, including a `"Residual"` row so `sum(contribution)`
#'   equals the overall index. Metadata (`overall_ci`, `overall_se`,
#'   `outcome_mean`, `type`, `n`) are stored as attributes and printed by default.
#'
#' @references
#' Wagstaff, A., van Doorslaer, E., & Watanabe, N. (2003). On decomposing
#' the causes of health sector inequalities with an application to malnutrition
#' inequalities in Vietnam. \emph{Journal of Econometrics}, 112(1), 207-223.
#' \doi{10.1016/S0304-4076(02)00161-6}
#'
#' O'Donnell, O., van Doorslaer, E., Wagstaff, A., & Lindelow, M. (2008).
#' \emph{Analyzing Health Equity Using Household Survey Data}. Washington, DC:
#' World Bank. \doi{10.1596/978-0-8213-6933-3}
#'
#' @examples
#' d <- ncd_survey
#' d$dm <- suppressWarnings(recode_binary(d$dm_raw, yes = 1, no = 2))
#' des <- steps_design(d, weight = "wt")
#' survey_concentration_decomposition(
#'   des, dm ~ age + wealth_score + sex + residence, wealth = wealth_score
#' )
#'
#' @importFrom rlang enquo eval_tidy
#' @importFrom dplyr as_tibble
#' @importFrom stats model.frame model.matrix model.response na.pass complete.cases coef
#' @importFrom survey svyglm svymean SE
#' @export
survey_concentration_decomposition <- function(design,
                                               formula,
                                               wealth,
                                               type = c("CI", "generalized", "erreygers", "wagstaff"),
                                               bounds = NULL,
                                               conf.level = 0.95) {
  .check_design(design)
  if (!inherits(formula, "formula") || length(formula) != 3L) {
    stop("`formula` must be a two-sided model formula (e.g. y ~ x1 + x2).", call. = FALSE)
  }
  type <- match.arg(type)
  old_opts <- .lonely_adjust()
  on.exit(options(old_opts), add = TRUE)

  x_all <- as.numeric(.strip_labelled(rlang::eval_tidy(rlang::enquo(wealth), design$variables)))
  d_clean <- design
  for (nm in all.vars(formula)) {
    if (nm %in% names(d_clean$variables)) {
      d_clean$variables[[nm]] <- .strip_labelled(d_clean$variables[[nm]])
    }
  }
  mf_all <- stats::model.frame(formula, data = d_clean$variables, na.action = stats::na.pass)
  y_all <- as.numeric(stats::model.response(mf_all))
  w_all <- .design_weights(d_clean)

  keep <- stats::complete.cases(mf_all) & !is.na(x_all) & !is.na(w_all) & (w_all > 0)
  n_keep <- sum(keep)
  if (n_keep == 0L) {
    stop("No complete observations found for the specified model and wealth variable.", call. = FALSE)
  }

  if (type %in% c("erreygers", "wagstaff")) {
    yy <- y_all[keep]
    if (is.null(bounds)) {
      if (all(yy %in% c(0, 1))) bounds <- c(0, 1) else
        stop("`bounds = c(lower, upper)` is required for type = '", type,
             "' unless the outcome is binary.", call. = FALSE)
    }
    if (length(bounds) != 2L || bounds[1] >= bounds[2]) {
      stop("`bounds` must be c(lower, upper) with lower < upper.", call. = FALSE)
    }
    if (any(yy < bounds[1] | yy > bounds[2])) {
      stop("The outcome has values outside `bounds`.", call. = FALSE)
    }
  }

  # Subsetting preserves design variance; mask outcome outside `keep` so calibrated
  # and replicate designs omit non-keep rows consistently inside svyglm().
  resp_name <- as.character(formula[[2L]])
  d_sub <- d_clean
  if (resp_name %in% names(d_sub$variables)) {
    d_sub$variables[[resp_name]][!keep] <- NA_real_
  }
  dc <- d_sub[keep, ]

  fit <- suppressWarnings(survey::svyglm(formula, design = dc))
  betas_raw <- stats::coef(fit)
  mf_keep <- stats::model.frame(formula, data = d_clean$variables[keep, , drop = FALSE])
  X_full <- stats::model.matrix(formula, mf_keep)
  keep_nms <- intersect(names(betas_raw)[!is.na(betas_raw)], colnames(X_full))
  if (length(keep_nms) < 2L) {
    stop("Model has no non-collinear predictor terms to decompose.", call. = FALSE)
  }
  X <- X_full[, keep_nms, drop = FALSE]
  betas <- as.numeric(betas_raw[keep_nms])
  y <- y_all[keep]
  x <- x_all[keep]
  w <- w_all[keep]
  W <- sum(w)

  mu_y <- sum(w * y) / W
  if (type == "CI" && mu_y == 0) {
    stop("Outcome mean is 0; standard concentration index decomposition is undefined.", call. = FALSE)
  }
  if (type == "wagstaff" && (mu_y == bounds[1] || mu_y == bounds[2])) {
    stop("Outcome mean equals bound; Wagstaff decomposition is undefined.", call. = FALSE)
  }

  # Exact score influence function for svyglm OLS/WLS slopes: psi_beta = W (X'WX)^{-1} x_i e_i
  resid <- y - as.numeric(X %*% betas)
  XtWX_inv <- tryCatch(
    solve(crossprod(X, X * w)),
    error = function(e) stop("Design matrix is singular after subsetting.", call. = FALSE)
  )
  psi_beta <- t(XtWX_inv %*% t(X * resid)) * W

  # Tie-aware mid-ranks and cumulative weighted shares for outcome and predictors
  o <- order(x)
  xs <- x[o]; ws <- w[o]
  rl <- rle(xs)
  ends <- cumsum(rl$lengths)
  cw <- cumsum(ws)
  hi_w <- cw[ends]; lo_w <- c(0, hi_w[-length(hi_w)])
  R <- numeric(n_keep)
  R[o] <- rep((lo_w + hi_w) / (2 * W), rl$lengths)

  cum_mid <- function(vec) {
    cwy <- cumsum(ws * vec[o])
    hi <- cwy[ends]; lo <- c(0, hi[-length(hi)])
    out <- numeric(n_keep)
    out[o] <- rep((lo + hi) / (2 * W), rl$lengths)
    out
  }

  Qy <- cum_mid(y)
  GC_y <- 2 * sum(w * y * (R - 0.5)) / W
  u_GCy <- y * (2 * R - 1) - 2 * Qy + mu_y - 2 * GC_y

  scale_info <- function(val, u_val) {
    if (type == "generalized") {
      list(est = val, u = u_val)
    } else if (type == "CI") {
      s_est <- val / mu_y
      list(est = s_est, u = (u_val - s_est * (y - mu_y)) / mu_y)
    } else if (type == "erreygers") {
      B <- bounds[2] - bounds[1]
      list(est = 4 * val / B, u = 4 * u_val / B)
    } else {
      a <- bounds[1]; b <- bounds[2]; B <- b - a; denom <- (b - mu_y) * (mu_y - a)
      s_est <- B * val / denom
      list(est = s_est, u = (B / denom) * u_val + s_est * ((2 * mu_y - a - b) / denom) * (y - mu_y))
    }
  }

  tot_scaled <- scale_info(GC_y, u_GCy)
  dc_se <- .set_kept_var(d_sub, dc, keep, ".sncd_u", tot_scaled$u)
  overall_se <- as.numeric(survey::SE(suppressWarnings(survey::svymean(~.sncd_u, dc_se, na.rm = TRUE))))
  overall_ci <- tot_scaled$est
  dc_crit <- .design_crit(dc, conf.level)

  # Exclude intercept when present
  pred_idx <- which(colnames(X) != "(Intercept)")
  u_sum_factors <- numeric(n_keep)

  rows <- lapply(pred_idx, function(j) {
    xk <- X[, j]
    mu_k <- sum(w * xk) / W
    Qk <- cum_mid(xk)
    GC_k <- 2 * sum(w * xk * (R - 0.5)) / W
    u_GCk <- xk * (2 * R - 1) - 2 * Qk + mu_k - 2 * GC_k

    # Contribution on GC scale: beta_k * GC_k
    ck_GC <- betas[j] * GC_k
    u_ck_GC <- GC_k * psi_beta[, j] + betas[j] * u_GCk

    ck_scaled <- scale_info(ck_GC, u_ck_GC)
    u_sum_factors <<- u_sum_factors + ck_scaled$u

    dc_se <- .set_kept_var(d_sub, dc, keep, ".sncd_u", ck_scaled$u)
    se_k <- as.numeric(survey::SE(suppressWarnings(survey::svymean(~.sncd_u, dc_se, na.rm = TRUE))))

    factor_ci_k <- if (abs(mu_k) < 1e-12) NA_real_ else GC_k / mu_k
    elast_k <- switch(type,
      CI          = betas[j] * mu_k / mu_y,
      generalized = betas[j] * mu_k,
      erreygers   = 4 * betas[j] * mu_k / (bounds[2] - bounds[1]),
      wagstaff    = (bounds[2] - bounds[1]) * betas[j] * mu_k / ((bounds[2] - mu_y) * (mu_y - bounds[1]))
    )

    data.frame(
      term             = colnames(X)[j],
      beta             = betas[j],
      mean             = mu_k,
      factor_ci        = factor_ci_k,
      elasticity       = elast_k,
      contribution     = ck_scaled$est,
      se               = se_k,
      lower            = ck_scaled$est - dc_crit$crit * se_k,
      upper            = ck_scaled$est + dc_crit$crit * se_k,
      pct_contribution = if (abs(overall_ci) < 1e-12) NA_real_ else 100 * ck_scaled$est / overall_ci,
      stringsAsFactors = FALSE
    )
  })

  out <- do.call(rbind, rows)
  resid_contrib <- overall_ci - sum(out$contribution)
  u_resid <- tot_scaled$u - u_sum_factors
  dc_se <- .set_kept_var(d_sub, dc, keep, ".sncd_u", u_resid)
  resid_se <- as.numeric(survey::SE(suppressWarnings(survey::svymean(~.sncd_u, dc_se, na.rm = TRUE))))

  out <- rbind(out, data.frame(
    term             = "Residual",
    beta             = NA_real_,
    mean             = NA_real_,
    factor_ci        = NA_real_,
    elasticity       = NA_real_,
    contribution     = resid_contrib,
    se               = resid_se,
    lower            = resid_contrib - dc_crit$crit * resid_se,
    upper            = resid_contrib + dc_crit$crit * resid_se,
    pct_contribution = if (abs(overall_ci) < 1e-12) NA_real_ else 100 * resid_contrib / overall_ci,
    stringsAsFactors = FALSE
  ))

  out <- dplyr::as_tibble(out)
  attr(out, "overall_ci")   <- overall_ci
  attr(out, "overall_se")   <- overall_se
  attr(out, "outcome_mean") <- mu_y
  attr(out, "type")         <- type
  attr(out, "n")            <- n_keep
  class(out) <- c("surveyncd_decomp", class(out))
  out
}

#' @export
print.surveyncd_decomp <- function(x, ...) {
  cat(sprintf(
    "Concentration index decomposition (%s): overall = %.4f (SE = %.4f, n = %d)\n",
    attr(x, "type"), attr(x, "overall_ci"), attr(x, "overall_se"), attr(x, "n")
  ))
  NextMethod()
}
