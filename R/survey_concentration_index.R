#' Survey-weighted concentration index
#'
#' Computes the concentration index of a health variable across a
#' socioeconomic ranking (for example a wealth score), with design-based
#' standard errors, confidence intervals and p-values that account for
#' stratification, clustering, post-stratification/calibration and replicate
#' weights. The standard, generalized, Erreygers and Wagstaff indices are
#' available.
#'
#' @details
#' The standard concentration index is
#' \deqn{C = \frac{2}{\mu} \mathrm{cov}_w(y_i, R_i),}
#' where \eqn{\mu} is the weighted mean of \eqn{y} and \eqn{R_i} the weighted
#' fractional rank: the mid-point of each respondent's interval of the
#' cumulative weight distribution (Lerman and Yitzhaki 1989). Respondents
#' tied on the ranking variable share the mid-point of their tied group's
#' interval, so results do not depend on the order of the data.
#'
#' With bounds \eqn{a \le y \le b} (O'Donnell et al. 2016):
#' \itemize{
#'   \item `"CI"` (standard): \eqn{C = GC / \mu}, where \eqn{GC = 2\,\mathrm{cov}_w(y_i, R_i)}.
#'   \item `"generalized"`: \eqn{GC = \mu C}.
#'   \item `"erreygers"`: \eqn{C_E = 4\,GC / (b - a)} (Erreygers 2009).
#'   \item `"wagstaff"`: \eqn{C_W = (b - a)\,GC / ((b - \mu)(\mu - a))}; for
#'     binary outcomes \eqn{C / (1 - \mu)} (Wagstaff 2005).
#' }
#' For bounded outcomes such as binary indicators the Erreygers or Wagstaff
#' index is usually preferred.
#'
#' Two variance estimators are provided via `se_method`:
#' \itemize{
#'   \item `"linearized"` (default): evaluates the complex-design variance of
#'     the exact tie-aware influence function (Deville 1999; Kakwani et al.
#'     1997) via [survey::svymean()], propagating sampling uncertainty from
#'     the outcome mean \eqn{\hat{\mu}} and the cumulative-weight ranks
#'     \eqn{\hat{R}_i} as well as the design structure. For unit \eqn{k}, the
#'     generalized influence variable is
#'     \eqn{u_k^{(GC)} = y_k(2R_k - 1) - 2Q_k + \hat{\mu} - 2\,\widehat{GC}},
#'     where \eqn{Q_k} is the weighted cumulative outcome share at tie-group
#'     mid-points, and the chain rule gives the corresponding linearized
#'     variable for `"CI"`, `"erreygers"` and `"wagstaff"`. Works seamlessly on
#'     Taylor, calibrated and replicate-weight (`svyrep.design`) objects.
#'   \item `"fixed"`: fits the convenient regression of Kakwani, Wagstaff and
#'     van Doorslaer (1997),
#'     \eqn{2\sigma_R^2 \, h(y_i) = \alpha + \beta R_i + \varepsilon_i}, with
#'     [survey::svyglm()], treating \eqn{\hat{R}_i} and \eqn{\hat{\mu}} as
#'     fixed.
#' }
#' Confidence intervals and p-values use a Student's \eqn{t} reference
#' distribution with design degrees of freedom `survey::degf(design)` (falling
#' back to normal quantiles when degrees of freedom are non-positive or
#' infinite).
#'
#' @param design A survey design object (`survey.design` or `svyrep.design`,
#'   including [dhs_design()], [steps_design()], [survey::svydesign()],
#'   [survey::svrepdesign()] and \pkg{srvyr} designs).
#' @param outcome Unquoted name of the health variable.
#' @param wealth Unquoted name of the ranking variable.
#' @param conf.level Confidence level.
#' @param type One of `"CI"` (default), `"generalized"`, `"erreygers"`,
#'   `"wagstaff"`.
#' @param bounds Numeric vector `c(a, b)` of the outcome's bounds, needed for
#'   `"erreygers"` and `"wagstaff"`. Defaults to `c(0, 1)` when the outcome is
#'   binary.
#' @param by Optional character vector of grouping columns; ranks are
#'   computed within each group.
#' @param se_method Variance estimation method: `"linearized"` (default,
#'   accounts for estimated \eqn{\hat{\mu}} and \eqn{\hat{R}_i}) or `"fixed"`
#'   (Kakwani convenient regression treating ranks and mean as fixed).
#'
#' @return A tibble of class `surveyncd_ci` with any `by` columns,
#'   `Concentration_Index`, `Standard_Error`, `Lower_CI`, `Upper_CI`,
#'   `p_value`, `Outcome_Mean`, `n` and `Type`.
#' @references
#' Kakwani, N., Wagstaff, A., & van Doorslaer, E. (1997). Socioeconomic
#' inequalities in health: Measurement, computation, and statistical inference.
#' \emph{Journal of Econometrics}, 77(1), 87-103.
#' \doi{10.1016/S0304-4076(96)01807-6}
#'
#' Deville, J.-C. (1999). Variance estimation for complex statistics and
#' estimators: Linearization and residual techniques. \emph{Survey Methodology},
#' 25(2), 193-203.
#'
#' Lerman, R. I., & Yitzhaki, S. (1989). Improving the accuracy of estimates of
#' Gini coefficients. \emph{Journal of Econometrics}, 42(1), 43-47.
#' \doi{10.1016/0304-4076(89)90074-2}
#'
#' Erreygers, G. (2009). Correcting the concentration index.
#' \emph{Journal of Health Economics}, 28(2), 504-515.
#' \doi{10.1016/j.jhealeco.2008.02.003}
#'
#' Wagstaff, A. (2005). The bounds of the concentration index when the variable
#' of interest is binary, with an application to immunization inequality.
#' \emph{Health Economics}, 14(4), 429-432. \doi{10.1002/hec.953}
#'
#' O'Donnell, O., O'Neill, S., Van Ourti, T., & Walsh, B. (2016). conindex:
#' Estimation of concentration indices. \emph{The Stata Journal}, 16(1),
#' 112-138. \doi{10.1177/1536867X1601600112}
#'
#' @examples
#' set.seed(42)
#' n <- 50
#' df <- data.frame(
#'   wealth  = rnorm(n, 50, 15),
#'   outcome = pmax(0, 0.3 * rnorm(n, 50, 15) + rnorm(n, 0, 5)),
#'   sick    = rbinom(n, 1, 0.3),
#'   wt      = sample(1:5, n, replace = TRUE)
#' )
#' design <- survey::svydesign(ids = ~1, weights = ~wt, data = df)
#' survey_concentration_index(design, outcome = outcome, wealth = wealth)
#' survey_concentration_index(design, outcome = sick, wealth = wealth,
#'                            type = "erreygers")
#'
#' @importFrom rlang enquo eval_tidy as_name
#' @importFrom dplyr tibble
#' @importFrom stats weighted.mean weights coef qnorm pnorm qt pt
#' @importFrom survey svyglm svymean SE degf
#' @export
survey_concentration_index <- function(design, outcome, wealth, conf.level = 0.95,
                                       type = c("CI", "generalized", "erreygers", "wagstaff"),
                                       bounds = NULL, by = NULL,
                                       se_method = c("linearized", "fixed")) {
  .check_design(design)
  type <- match.arg(type)
  se_method <- match.arg(se_method)
  old_opts <- options(survey.lonely.psu = "adjust")
  on.exit(options(old_opts), add = TRUE)

  outcome_q <- rlang::enquo(outcome)
  wealth_q  <- rlang::enquo(wealth)
  y_all <- as.numeric(.strip_labelled(rlang::eval_tidy(outcome_q, design$variables)))
  x_all <- as.numeric(.strip_labelled(rlang::eval_tidy(wealth_q, design$variables)))
  design <- .set_var(design, ".sncd_y", y_all)
  design <- .set_var(design, ".sncd_x", x_all)

  if (type %in% c("erreygers", "wagstaff")) {
    yy <- y_all[!is.na(y_all)]
    if (is.null(bounds)) {
      if (all(yy %in% c(0, 1))) bounds <- c(0, 1) else
        stop("`bounds = c(lower, upper)` is required for type = '", type,
             "' unless the outcome is binary.", call. = FALSE)
    }
    if (length(bounds) != 2 || bounds[1] >= bounds[2]) {
      stop("`bounds` must be c(lower, upper) with lower < upper.", call. = FALSE)
    }
    if (any(yy < bounds[1] | yy > bounds[2])) {
      stop("The outcome has values outside `bounds`.", call. = FALSE)
    }
  }

  doms <- .domains(design, by)
  out <- do.call(rbind, lapply(doms, function(g) {
    .bind_key(g$key, as.data.frame(.ci_one(g$design, conf.level, type, bounds, se_method)))
  }))
  if (all(c("Concentration_Index", "n") %in% names(out)) && sum(out$n) == 0) {
    stop("No complete observations found for the specified variables.", call. = FALSE)
  }
  out <- dplyr::as_tibble(out)
  class(out) <- c("surveyncd_ci", class(out))
  out
}

.ci_one <- function(d, conf.level, type, bounds, se_method = "linearized") {
  y_all <- d$variables$.sncd_y; x_all <- d$variables$.sncd_x
  w_all <- .design_weights(d)
  keep <- !is.na(y_all) & !is.na(x_all) & w_all > 0
  na_row <- function(mu = NA_real_, n = 0L) data.frame(
    Concentration_Index = NA_real_, Standard_Error = NA_real_, Lower_CI = NA_real_,
    Upper_CI = NA_real_, p_value = NA_real_, Outcome_Mean = mu, n = n, Type = type)
  n_keep <- sum(keep)
  if (n_keep == 0L) return(na_row())

  dc <- d[keep, ]
  y <- y_all[keep]; x <- x_all[keep]; w <- w_all[keep]
  lv <- .ci_lin_variates(y, x, w, type, bounds)
  if (!lv$ok) {
    if (lv$reason == "zero_mean") {
      warning("Outcome mean is 0; concentration index cannot be calculated.", call. = FALSE)
    } else {
      warning("Outcome mean equals bound; Wagstaff index cannot be calculated.", call. = FALSE)
    }
    return(na_row(lv$mu, n_keep))
  }

  est <- lv$est; mu <- lv$mu; R <- lv$R

  if (se_method == "linearized") {
    dc <- .set_kept_var(d, dc, keep, ".sncd_u", lv$u)
    m  <- suppressWarnings(survey::svymean(~.sncd_u, dc, na.rm = TRUE))
    se <- as.numeric(survey::SE(m))
  } else {
    s2 <- stats::weighted.mean((R - stats::weighted.mean(R, w))^2, w)
    h <- switch(type,
      CI          = y / mu,
      generalized = y,
      erreygers   = 4 * y / (bounds[2] - bounds[1]),
      wagstaff    = (bounds[2] - bounds[1]) * y / ((bounds[2] - mu) * (mu - bounds[1]))
    )
    dc <- .set_kept_var(d, dc, keep, ".sncd_R", R)
    dc <- .set_kept_var(d, dc, keep, ".sncd_ystar", 2 * s2 * h)
    model <- suppressWarnings(survey::svyglm(.sncd_ystar ~ .sncd_R, design = dc))
    est <- as.numeric(stats::coef(model)[".sncd_R"])
    se  <- as.numeric(survey::SE(model)[".sncd_R"])
  }

  dc_crit <- .design_crit(dc, conf.level)
  pval <- if (is.na(se) || se == 0) NA_real_ else dc_crit$pval(est / se)
  data.frame(
    Concentration_Index = est,
    Standard_Error      = se,
    Lower_CI            = est - dc_crit$crit * se,
    Upper_CI            = est + dc_crit$crit * se,
    p_value             = pval,
    Outcome_Mean        = mu,
    n                   = n_keep,
    Type                = type
  )
}
