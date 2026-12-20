#' Design-based difference test for concentration indices across domains or outcomes
#'
#' Tests whether socioeconomic inequality differs significantly between two or
#' more subpopulations (`by`, such as Urban vs. Rural, Men vs. Women, or survey
#' waves) or between two health outcomes (`outcome` vs. `outcome2`) on the same
#' complex survey sample. Because subgroups typically share primary sampling
#' units and strata, independent-sample standard errors
#' \eqn{\sqrt{\mathrm{SE}_1^2 + \mathrm{SE}_2^2}} omit cross-domain covariance
#' and are systematically biased. `survey_concentration_diff()` stacks the exact
#' tie-invariant Deville influence functions for both estimates into a single
#' [survey::svytotal()] call and takes exact contrasts via
#' [survey::svycontrast()], using Student's \eqn{t} intervals with design degrees
#' of freedom `survey::degf(design)`.
#'
#' @param design A survey design object (`survey.design` or `svyrep.design`).
#' @param outcome Unquoted (or string) name of the primary health outcome.
#' @param wealth Unquoted (or string) name of the socioeconomic ranking variable.
#' @param by Optional single grouping column name comparing all levels against
#'   `ref` (default: first sorted level). Ignored if `outcome2` is supplied and
#'   `by = NULL`.
#' @param ref Optional character label of the reference level in `by` (defaults
#'   to the first level/sorted unique value).
#' @param outcome2 Optional second outcome variable to compare `outcome - outcome2`
#'   across the same sample when `by = NULL`.
#' @param conf.level Confidence level for interval estimation (default `0.95`).
#' @param type Concentration index normalization: `"CI"` (default),
#'   `"generalized"`, `"erreygers"`, or `"wagstaff"`.
#' @param bounds Numeric vector `c(lower, upper)` for bounded indices (defaults
#'   to `c(0, 1)` when outcomes are binary).
#'
#' @return A tibble of class `surveyncd_ci_diff` with columns `contrast`,
#'   `estimate`, `reference`, `diff` (`estimate - reference`), `se`,
#'   `lower`, `upper`, `p_value`, `n_group`, `n_ref`, and `type`.
#'
#' @references
#' Deville, J.-C. (1999). Variance estimation for complex statistics and
#' estimators: Linearization and residual techniques. \emph{Survey Methodology},
#' 25(2), 193--203.
#'
#' Lumley, T. (2010). \emph{Complex Surveys: A Guide to Analysis Using R}.
#' John Wiley & Sons. \doi{10.1002/9780470580066}
#'
#' @examples
#' d <- ncd_survey
#' d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
#' d$dm  <- suppressWarnings(recode_binary(d$dm_raw, yes = 1, no = 2))
#' des <- steps_design(d, weight = "wt")
#' survey_concentration_diff(des, htn, wealth_score, by = "residence", type = "erreygers")
#' survey_concentration_diff(des, htn, wealth_score, outcome2 = dm, type = "erreygers")
#'
#' @importFrom rlang enquo quo_is_null eval_tidy as_label
#' @importFrom dplyr as_tibble
#' @importFrom survey svytotal svycontrast SE
#' @export
survey_concentration_diff <- function(design,
                                      outcome,
                                      wealth,
                                      by = NULL,
                                      ref = NULL,
                                      outcome2 = NULL,
                                      conf.level = 0.95,
                                      type = c("CI", "generalized", "erreygers", "wagstaff"),
                                      bounds = NULL) {
  .check_design(design)
  type <- match.arg(type)
  old_opts <- .lonely_adjust()
  on.exit(options(old_opts), add = TRUE)

  extract_col <- function(q) {
    val <- rlang::eval_tidy(q, design$variables)
    if (is.character(val) && length(val) == 1L && val %in% names(design$variables)) {
      val <- design$variables[[val]]
    }
    as.numeric(.strip_labelled(val))
  }

  oq <- rlang::enquo(outcome)
  wq <- rlang::enquo(wealth)
  oq2 <- rlang::enquo(outcome2)
  has_o2 <- !rlang::quo_is_null(oq2)

  if (is.null(by) && !has_o2) {
    stop("Supply either a grouping variable `by` or a second outcome `outcome2`.", call. = FALSE)
  }
  if (!is.null(by) && has_o2) {
    stop("Supply either `by` OR `outcome2`, not both.", call. = FALSE)
  }
  if (!is.null(by) && length(by) != 1L) {
    stop("`by` must be a single column name.", call. = FALSE)
  }

  y1 <- extract_col(oq)
  x <- extract_col(wq)
  y2 <- if (has_o2) extract_col(oq2) else NULL
  w_all <- .design_weights(design)

  if (type %in% c("erreygers", "wagstaff")) {
    yy <- c(y1[!is.na(y1)], if (!is.null(y2)) y2[!is.na(y2)] else numeric())
    if (is.null(bounds)) {
      if (all(yy %in% c(0, 1))) bounds <- c(0, 1) else {
        stop("`bounds = c(lower, upper)` is required for type = '", type,
             "' unless outcomes are binary.", call. = FALSE)
      }
    }
    if (!is.numeric(bounds) || length(bounds) != 2L || any(!is.finite(bounds)) ||
        bounds[1] >= bounds[2]) {
      stop("`bounds` must be finite numeric c(lower, upper) with lower < upper.", call. = FALSE)
    }
    if (any(yy < bounds[1] | yy > bounds[2])) {
      stop("Outcome(s) contain values outside `bounds`.", call. = FALSE)
    }
  }

  n_rows <- nrow(design$variables)
  dc_crit <- .design_crit(design, conf.level)

  build_z <- function(y_vec, mask) {
    keep <- mask & !is.na(y_vec) & !is.na(x) & !is.na(w_all) & (w_all > 0)
    if (!any(keep)) return(list(ok = FALSE, n = 0L, z = numeric(n_rows), est = NA_real_))
    lv <- .ci_lin_variates(y_vec[keep], x[keep], w_all[keep], type, bounds)
    if (!lv$ok) return(list(ok = FALSE, n = sum(keep), z = numeric(n_rows), est = NA_real_))
    z <- numeric(n_rows)
    z[keep] <- lv$u / lv$W
    list(ok = TRUE, n = sum(keep), z = z, est = lv$est)
  }

  contrast_pair <- function(z_ref, z_grp, label) {
    if (!z_ref$ok || !z_grp$ok) {
      return(data.frame(
        contrast = label, estimate = z_grp$est, reference = z_ref$est,
        diff = NA_real_, se = NA_real_, lower = NA_real_, upper = NA_real_,
        p_value = NA_real_, n_group = z_grp$n, n_ref = z_ref$n, type = type,
        stringsAsFactors = FALSE
      ))
    }
    d_tmp <- .set_var(design, ".sncd_zref", z_ref$z)
    d_tmp <- .set_var(d_tmp, ".sncd_zgrp", z_grp$z)
    tot <- suppressWarnings(survey::svytotal(~.sncd_zref + .sncd_zgrp, d_tmp, na.rm = TRUE))
    ct <- survey::svycontrast(tot, c(.sncd_zref = -1, .sncd_zgrp = 1))
    diff_est <- z_grp$est - z_ref$est
    diff_se <- as.numeric(survey::SE(ct))
    pval <- if (is.na(diff_se) || diff_se == 0) NA_real_ else dc_crit$pval(diff_est / diff_se)
    data.frame(
      contrast  = label,
      estimate  = z_grp$est,
      reference = z_ref$est,
      diff      = diff_est,
      se        = diff_se,
      lower     = diff_est - dc_crit$crit * diff_se,
      upper     = diff_est + dc_crit$crit * diff_se,
      p_value   = pval,
      n_group   = z_grp$n,
      n_ref     = z_ref$n,
      type      = type,
      stringsAsFactors = FALSE
    )
  }

  if (has_o2 && is.null(by)) {
    all_mask <- rep(TRUE, n_rows)
    z1 <- build_z(y1, all_mask)
    z2 <- build_z(y2, all_mask)
    nm1 <- rlang::as_label(oq)
    nm2 <- rlang::as_label(oq2)
    out <- contrast_pair(z2, z1, paste0(nm1, " - ", nm2))
  } else {
    .check_vars(design, by, "Grouping column")
    g_raw <- .strip_labelled(design$variables[[by]])
    levs <- if (is.factor(g_raw)) levels(droplevels(g_raw)) else sort(unique(g_raw[!is.na(g_raw)]))
    g_chr <- as.character(g_raw)
    levs <- as.character(levs)
    if (length(levs) < 2L) {
      stop("Grouping column `", by, "` must have at least 2 non-missing levels.", call. = FALSE)
    }
    ref_lev <- if (is.null(ref)) levs[1L] else as.character(ref)
    if (!ref_lev %in% levs) {
      stop("`ref = '", ref_lev, "'` not found in levels of `", by, "`.", call. = FALSE)
    }
    others <- setdiff(levs, ref_lev)
    z_ref <- build_z(y1, !is.na(g_chr) & g_chr == ref_lev)
    rows <- lapply(others, function(lv) {
      z_g <- build_z(y1, !is.na(g_chr) & g_chr == lv)
      contrast_pair(z_ref, z_g, paste0(lv, " - ", ref_lev))
    })
    out <- do.call(rbind, rows)
  }

  rownames(out) <- NULL
  out <- dplyr::as_tibble(out)
  class(out) <- c("surveyncd_ci_diff", class(out))
  out
}
