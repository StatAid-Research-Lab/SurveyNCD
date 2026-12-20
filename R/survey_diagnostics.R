#' Complex-survey design quality and NCHS proportion reliability audit
#'
#' Audits the structural health of a complex survey design and flags unstable
#' proportion estimates against U.S. National Center for Health Statistics (NCHS)
#' Data Presentation Standards for Proportions (Parker et al., 2017). Evaluates
#' Kish's Unequal Weighting Effect (\eqn{\mathrm{UWE} = 1 + \mathrm{CV}(w)^2}),
#' weight extremes, lonely-PSU strata, design degrees of freedom, Kish effective
#' sample size (\eqn{n_{\mathrm{eff}} = n / \mathrm{DEFF}}), Korn--Graubard
#' relative confidence-interval width, and relative standard error.
#'
#' @param design A survey design object (`survey.design` or `svyrep.design`).
#' @param vars Optional character vector of binary 0/1 indicator columns to
#'   audit for cell reliability.
#' @param by Optional character vector of grouping columns (e.g., `"region"` or
#'   `c("sex", "wealth_quintile")`).
#' @param level Confidence level for proportion interval auditing (default
#'   `0.95`).
#' @param ci_method Confidence-interval method passed to [survey_prevalence()]:
#'   `"logit"` (default, matching other SurveyNCD tables) or `"beta"` (exact
#'   Korn--Graubard Clopper--Pearson interval adapted to complex surveys as in
#'   Parker et al., 2017).
#'
#' @return A list of class `surveyncd_diag` containing:
#' \describe{
#'   \item{design_summary}{One-row data frame with `n_obs`, `n_positive_wt`,
#'     `n_strata`, `n_psu`, `degf`, `lonely_strata`, `wt_min`, `wt_median`,
#'     `wt_p99`, `wt_max`, `wt_ratio_max_min`, `wt_cv`, and `uwe`.}
#'   \item{reliability}{Data frame of per-cell prevalence, `n`, `deff`,
#'     `n_eff`, `ci_width`, `rel_ci_width_pct`, `rse_pct`, and `nchs_flag`
#'     (`NULL` if `vars = NULL`).}
#' }
#'
#' @details
#' Kish's Unequal Weighting Effect is reported as
#' \eqn{\mathrm{UWE} = 1 + (s_w / \bar{w})^2} over strictly positive sampling
#' weights. Notice that UWE summarizes weight dispersion across the whole design,
#' whereas outcome-specific cell effective sample size
#' \eqn{n_{\mathrm{eff}} = n / \max(1, \widehat{\mathrm{DEFF}})} uses the
#' clustering- and weighting-aware SRS-with-replacement design effect estimated
#' per indicator and domain by [survey_prevalence()].
#'
#' The NCHS-inspired `nchs_flag` adapts the multi-step data presentation
#' thresholds of Parker et al. (2017), flagging an estimate as unreliable if
#' \eqn{n < 30}, \eqn{n_{\mathrm{eff}} < 30}, estimated prevalence is `0` or
#' `1`, absolute confidence-interval width is \eqn{\ge 0.30}, or (when absolute
#' width exceeds `0.05`) relative width `ci_width / min(p, 1 - p)` exceeds
#' `130%` (conservatively combining both \eqn{\hat{p}} and complementary
#' \eqn{1 - \hat{p}} precision thresholds into one flag). Estimates satisfying
#' sample-size and width thresholds when \eqn{\mathrm{degf} < 8} receive
#' `"Caution: df < 8"`.
#'
#' @references
#' Kish, L. (1965). \emph{Survey Sampling}. John Wiley & Sons.
#'
#' Parker, J. D., Talih, M., Malec, D. J., et al. (2017). National Center for
#' Health Statistics data presentation standards for proportions. \emph{Vital
#' and Health Statistics}, Series 2, No. 175.
#'
#' @examples
#' d <- ncd_survey
#' d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
#' d$stroke <- suppressWarnings(recode_binary(d$stroke_raw, yes = 1, no = 2))
#' des <- steps_design(d, weight = "wt")
#' survey_diagnostics(des, vars = c("htn", "stroke"), by = "region")
#'
#' @importFrom stats median quantile sd
#' @importFrom survey degf
#' @export
survey_diagnostics <- function(design, vars = NULL, by = NULL, level = 0.95,
                               ci_method = c("logit", "beta")) {
  .check_design(design)
  ci_method <- match.arg(ci_method)
  old_opts <- .lonely_adjust()
  on.exit(options(old_opts), add = TRUE)

  w_all <- .design_weights(design)
  pos <- !is.na(w_all) & (w_all > 0)
  w_pos <- w_all[pos]
  n_pos <- length(w_pos)

  wt_mean <- if (n_pos > 0L) mean(w_pos) else NA_real_
  wt_sd   <- if (n_pos > 1L) stats::sd(w_pos) else if (n_pos == 1L) 0 else NA_real_
  wt_cv   <- if (!is.na(wt_mean) && wt_mean > 0) wt_sd / wt_mean else NA_real_
  uwe     <- if (!is.na(wt_cv)) 1 + wt_cv^2 else NA_real_
  wt_min  <- if (n_pos > 0L) min(w_pos) else NA_real_
  wt_max  <- if (n_pos > 0L) max(w_pos) else NA_real_

  degf_val <- tryCatch(suppressWarnings(as.numeric(survey::degf(design))),
                       error = function(e) NA_real_)

  if (inherits(design, "survey.design") && !is.null(design$cluster)) {
    psu_vec <- design$cluster[[1L]][pos]
    st_vec  <- if (!is.null(design$strata)) design$strata[[1L]][pos] else rep("1", n_pos)
    n_strata <- length(unique(st_vec))
    n_psu    <- length(unique(paste(st_vec, psu_vec, sep = "::")))
    psu_per_s <- tapply(psu_vec, st_vec, function(z) length(unique(z)))
    lonely_strata <- sum(psu_per_s == 1L, na.rm = TRUE)
  } else {
    n_strata <- NA_integer_
    n_psu    <- NA_integer_
    lonely_strata <- 0L
  }

  design_summary <- data.frame(
    n_obs = nrow(design$variables),
    n_positive_wt = n_pos,
    n_strata = n_strata,
    n_psu = n_psu,
    degf = degf_val,
    lonely_strata = lonely_strata,
    wt_min = wt_min,
    wt_median = if (n_pos > 0L) stats::median(w_pos) else NA_real_,
    wt_p99 = if (n_pos > 0L) as.numeric(stats::quantile(w_pos, 0.99, names = FALSE)) else NA_real_,
    wt_max = wt_max,
    wt_ratio_max_min = if (!is.na(wt_min) && wt_min > 0) wt_max / wt_min else NA_real_,
    wt_cv = wt_cv,
    uwe = uwe,
    stringsAsFactors = FALSE
  )

  reliability <- NULL
  if (!is.null(vars)) {
    prev <- survey_prevalence(design, vars = vars, by = by, level = level, method = ci_method)
    df_rel <- as.data.frame(prev)
    p <- df_rel$estimate
    deff_eff <- ifelse(is.finite(df_rel$deff) & df_rel$deff > 1, df_rel$deff, 1)
    n_eff <- df_rel$n / deff_eff
    ci_width <- df_rel$upper - df_rel$lower
    min_pq <- pmin(p, 1 - p)
    rel_ci_width_pct <- ifelse(min_pq > 0, 100 * ci_width / min_pq, Inf)
    rse_pct <- ifelse(p > 0, 100 * df_rel$se / p, NA_real_)

    flag <- vapply(seq_len(nrow(df_rel)), function(i) {
      if (is.na(df_rel$n[i]) || df_rel$n[i] < 30L) {
        return("Unreliable: n < 30")
      }
      if (!is.finite(n_eff[i]) || n_eff[i] < 30) {
        return("Unreliable: n_eff < 30")
      }
      if (is.na(p[i]) || p[i] <= 0 || p[i] >= 1) {
        return("Unreliable: zero events or 100%")
      }
      if (!is.na(ci_width[i]) && ci_width[i] >= 0.30) {
        return("Unreliable: abs. CI width >= 0.30")
      }
      if (!is.na(ci_width[i]) && ci_width[i] > 0.05 && rel_ci_width_pct[i] > 130) {
        return("Unreliable: rel. CI width > 130%")
      }
      if (is.finite(degf_val) && degf_val < 8) {
        return("Caution: df < 8")
      }
      "Reliable"
    }, character(1))

    df_rel$n_eff <- n_eff
    df_rel$ci_width <- ci_width
    df_rel$rel_ci_width_pct <- rel_ci_width_pct
    df_rel$rse_pct <- rse_pct
    df_rel$nchs_flag <- flag
    reliability <- df_rel
  }

  out <- list(design_summary = design_summary, reliability = reliability)
  class(out) <- "surveyncd_diag"
  out
}

#' @rdname survey_diagnostics
#' @param x A `surveyncd_diag` object.
#' @param ... Ignored.
#' @export
print.surveyncd_diag <- function(x, ...) {
  ds <- x$design_summary
  cat("SurveyNCD Design Audit\n")
  cat(sprintf(
    "  n = %d (wt > 0: %d) | strata = %s | PSUs = %s | df = %s | lonely strata = %d\n",
    ds$n_obs, ds$n_positive_wt,
    ifelse(is.na(ds$n_strata), "NA", ds$n_strata),
    ifelse(is.na(ds$n_psu), "NA", ds$n_psu),
    ifelse(is.finite(ds$degf), round(ds$degf, 1), "Inf"),
    ds$lonely_strata
  ))
  cat(sprintf(
    "  weights: max/min = %.1f | CV = %.3f | Kish UWE = %.2f\n",
    ds$wt_ratio_max_min, ds$wt_cv, ds$uwe
  ))
  if (!is.null(x$reliability)) {
    rel <- x$reliability
    n_unrel <- sum(rel$nchs_flag != "Reliable")
    cat(sprintf("  cells audited = %d | NCHS flagged (<> Reliable) = %d\n",
                nrow(rel), n_unrel))
    print(rel, digits = 3, row.names = FALSE)
  }
  invisible(x)
}
