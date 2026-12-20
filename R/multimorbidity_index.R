#' Calculate a self-reported multimorbidity index
#'
#' Computes an individual-level multimorbidity score from a set of
#' self-reported binary condition indicators (e.g. "Has a doctor ever told
#' you that you have hypertension?"). This is designed for population
#' health survey data (WHO STEPS, DHS, SAGE, etc.), where multimorbidity is
#' captured through self-report rather than ICD-coded diagnoses -- a data
#' shape that existing comorbidity packages (which all assume ICD claims
#' data) don't handle.
#'
#' @param data A data frame, one row per individual.
#' @param conditions A character vector of column names in `data`. Each
#'   column must already be coded 0/1/NA (1 = condition present). Use
#'   `recode_binary()` first if your raw data uses Yes/No, 1/2, etc.
#' @param weights Optional named numeric vector giving a weight for each
#'   condition (names must match `conditions`). If `NULL` (the default),
#'   every condition counts equally -- i.e. a simple unweighted sum, which
#'   is how the published Functional Comorbidity Index (Groll et al. 2005)
#'   is scored. See `fci_items()`.
#' @param na_action How to handle a row with at least one missing
#'   condition. `"ignore"` (default) sums whatever conditions are
#'   non-missing for that person. `"na"` returns NA for that person's
#'   index entirely, which is the safer choice once you move to
#'   population-level (survey-weighted) estimates, since silently treating
#'   missing as absent can bias prevalence downward.
#'
#' @param threshold Number of conditions at or above which a respondent is
#'   classified as multimorbid. The default, 2, is the most common definition;
#'   3 is often used for "complex multimorbidity".
#'
#' @return `data` with four columns appended: `mm_n_conditions` (raw
#'   count of conditions present), `mm_index` (the possibly weighted
#'   score), `mm_category` (factor: "None", "Single condition" or, when
#'   `threshold > 2`, "1-k conditions", and "Multimorbid") and
#'   `mm_multimorbid` (1 if the count is at least `threshold`, else 0).
#'
#' @references
#' Groll, D. L., To, T., Bombardier, C., & Wright, J. G. (2005). The
#' development of a comorbidity index with physical function as the outcome.
#' \emph{Journal of Clinical Epidemiology}, 58(6), 595-602.
#' \doi{10.1016/j.jclinepi.2004.10.018}
#'
#' @examples
#' df <- data.frame(
#'   id           = 1:5,
#'   hypertension = c(1, 0, 1, 1, 0),
#'   diabetes     = c(0, 0, 1, 1, 0),
#'   arthritis    = c(1, 0, 0, 1, NA)
#' )
#' multimorbidity_index(df, conditions = c("hypertension", "diabetes", "arthritis"))
#' @export
multimorbidity_index <- function(data,
                                  conditions,
                                  weights = NULL,
                                  na_action = c("ignore", "na"),
                                  threshold = 2) {

  na_action <- match.arg(na_action)
  if (!is.numeric(threshold) || length(threshold) != 1 || threshold < 1 ||
      threshold != round(threshold)) {
    stop("`threshold` must be a single positive whole number.", call. = FALSE)
  }

  # ---- 1. validate inputs --------------------------------------------------
  if (!is.data.frame(data)) {
    stop("`data` must be a data frame.", call. = FALSE)
  }
  if (!is.character(conditions) || length(conditions) < 1L) {
    stop("`conditions` must be a non-empty character vector of column names.", call. = FALSE)
  }

  missing_cols <- setdiff(conditions, names(data))
  if (length(missing_cols) > 0) {
    stop(
      "These condition columns are not in `data`: ",
      paste(missing_cols, collapse = ", "),
      call. = FALSE
    )
  }

  cond_df <- data[, conditions, drop = FALSE]
  for (nm in conditions) cond_df[[nm]] <- .strip_labelled(cond_df[[nm]])

  is_numeric <- vapply(cond_df, is.numeric, logical(1))
  if (!all(is_numeric)) {
    stop(
      "These condition columns are not numeric: ",
      paste(conditions[!is_numeric], collapse = ", "),
      ". Use recode_binary() to convert Yes/No, 1/2, or TRUE/FALSE ",
      "columns to 0/1 first.",
      call. = FALSE
    )
  }

  cond_mat <- as.matrix(cond_df)
  vals <- unique(as.vector(cond_mat))
  vals <- vals[!is.na(vals)]
  bad_vals <- setdiff(vals, c(0, 1))
  if (length(bad_vals) > 0) {
    stop(
      "Condition columns must contain only 0, 1, or NA. Found: ",
      paste(bad_vals, collapse = ", "),
      ". Use recode_binary() to clean these first.",
      call. = FALSE
    )
  }

  # ---- 2. build the weight vector ------------------------------------------
  if (is.null(weights)) {
    w <- stats::setNames(rep(1, length(conditions)), conditions)
  } else {
    if (!is.numeric(weights) || is.null(names(weights)) ||
        !all(conditions %in% names(weights)) || any(is.na(weights[conditions]))) {
      stop(
        "`weights` must be a named numeric vector without NAs covering every ",
        "name in `conditions`.",
        call. = FALSE
      )
    }
    w <- weights[conditions]
  }

  # ---- 3. compute the index -------------------------------------------
  weighted_mat <- sweep(cond_mat, 2, w, `*`)
  na_rm <- (na_action == "ignore")

  data$mm_n_conditions <- rowSums(cond_mat, na.rm = na_rm)
  data$mm_index        <- rowSums(weighted_mat, na.rm = na_rm)

  # Check if all conditions are missing for each respondent
  all_na <- rowSums(!is.na(cond_mat)) == 0

  if (threshold == 1) {
    data$mm_category <- cut(data$mm_n_conditions, breaks = c(-Inf, 0, Inf),
                            labels = c("None", "Multimorbid"))
  } else {
    mid <- if (threshold == 2) "Single condition" else paste0("1-", threshold - 1, " conditions")
    data$mm_category <- cut(
      data$mm_n_conditions,
      breaks = c(-Inf, 0, threshold - 1, Inf),
      labels = c("None", mid, "Multimorbid")
    )
  }

  if (na_action == "na") {
    has_na <- rowSums(is.na(cond_mat)) > 0
    data$mm_n_conditions[has_na] <- NA
    data$mm_index[has_na]        <- NA
    data$mm_category[has_na]     <- NA
  } else {
    # Even if ignoring individual NAs, a respondent with ALL conditions missing must be NA
    data$mm_n_conditions[all_na] <- NA
    data$mm_index[all_na]        <- NA
    data$mm_category[all_na]     <- NA
  }
  data$mm_multimorbid <- as.numeric(data$mm_category == "Multimorbid")

  data
}
