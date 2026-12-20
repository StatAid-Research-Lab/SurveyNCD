#' Calculate WHO Anthropometric Categories from DHS/MICS Data
#'
#' Cleans raw DHS/MICS z-score variables (e.g., hw70, hw71, hw72), adjusts the
#' decimal scaling if needed, handles DHS-specific missing flags, applies WHO
#' biologically implausible flagging rules, and categorizes them into WHO severity tiers.
#'
#' @param x A numeric vector of raw DHS/MICS z-scores.
#' @param indicator The type of indicator for labeling and flagging: `"stunting"`
#'   (height-for-age, HAZ), `"wasting"` (weight-for-height, WHZ), or
#'   `"underweight"` (weight-for-age, WAZ).
#' @param scaled_by_100 Logical. If `TRUE` (default), divides input values by
#'   100 (standard for DHS raw recode files like `hw70`). If `FALSE`, assumes values
#'   are already on the standard z-score scale (like MICS or cleaned DHS data).
#' @param remove_implausible Logical. If `TRUE` (default), applies WHO child growth
#'   standard flagging rules to set biologically implausible values to `NA`.
#'   WHO flags are:
#'   \itemize{
#'     \item Stunting (HAZ): < -6.0 or > 6.0
#'     \item Wasting (WHZ): < -5.0 or > 5.0
#'     \item Underweight (WAZ): < -6.0 or > 5.0
#'   }
#' @param flag Optional numeric/integer flag vector (such as MICS `HAZFLAG`,
#'   `WHZFLAG`, `WAZFLAG` where non-zero indicates a flagged measurement). Values
#'   where `flag != 0` are set to `NA`.
#'
#' @return A factor vector of WHO categories (Severe, Moderate, Normal) with the
#'   indicator label appended.
#'
#' @references
#' World Health Organization (2006). \emph{WHO Child Growth Standards:
#' Length/height-for-age, weight-for-age, weight-for-length, weight-for-height
#' and body mass index-for-age: Methods and development}. Geneva: WHO.
#'
#' @examples
#' # DHS-style raw z-scores (scaled by 100)
#' raw <- c(-310, -254, 50, 9999)
#' who_anthro_score(raw, indicator = "stunting")
#'
#' # Already on standard z-score scale (e.g. MICS HAZ2 / WHZ2 / WAZ2)
#' who_anthro_score(c(-3.1, -2.5, 0.5, 99.99), indicator = "wasting",
#'                  scaled_by_100 = FALSE)
#'
#' @export
who_anthro_score <- function(x, indicator = c("stunting", "wasting", "underweight"),
                             scaled_by_100 = TRUE, remove_implausible = TRUE,
                             flag = NULL) {
  # Ensure the user picks a valid indicator
  indicator <- match.arg(indicator)
  x <- as.numeric(.strip_labelled(x))

  # 1. Handle DHS (999, 9996-9999) and MICS (99.9, 99.96-99.99) sentinel flags
  x_clean <- ifelse(
    x %in% c(9996, 9998, 9999, 999, 9997) | abs(x - 99.9) < 1e-4 |
      (x >= 99.955 & x <= 99.995),
    NA_real_,
    x
  )

  # 2. Convert scale if needed
  z_score <- if (scaled_by_100) x_clean / 100 else x_clean

  # 2b. Apply external MICS/WHO flag indicator if supplied
  if (!is.null(flag)) {
    if (length(flag) != length(x)) {
      stop("`flag` must have the same length as `x`.", call. = FALSE)
    }
    flag_num <- as.numeric(.strip_labelled(flag))
    z_score[!is.na(flag_num) & flag_num != 0] <- NA_real_
  }

  # 3. Apply WHO child growth standards flagging rules (biologically implausible values)
  if (remove_implausible) {
    if (indicator == "stunting") {
      # HAZ flags: < -6.0 or > 6.0
      z_score[z_score < -6.0 | z_score > 6.0] <- NA_real_
    } else if (indicator == "wasting") {
      # WHZ flags: < -5.0 or > 5.0
      z_score[z_score < -5.0 | z_score > 5.0] <- NA_real_
    } else if (indicator == "underweight") {
      # WAZ flags: < -6.0 or > 5.0
      z_score[z_score < -6.0 | z_score > 5.0] <- NA_real_
    }
  }

  # 4. Categorize according to strict WHO thresholds
  # < -3.0 is Severe | -3.0 to -2.0 is Moderate | >= -2.0 is Normal
  category <- cut(
    z_score,
    breaks = c(-Inf, -3.0, -2.0, Inf),
    labels = c("Severe", "Moderate", "Normal"),
    right = FALSE
  )

  # Attach the indicator name for cleaner table outputs
  levels(category) <- paste(levels(category), indicator)

  return(category)
}

#' Composite Index of Anthropometric Failure (CIAF)
#'
#' Classifies children aged under 5 years according to the mutually exclusive
#' Svedberg (2000) and Nandy et al. (2005) Composite Index of Anthropometric
#' Failure (CIAF) from stunting, wasting, and underweight indicators, alongside
#' binary indicators of single-or-multiple failure (`ciaf`) and multiple
#' anthropometric failure (`maf`, >= 2 deficits).
#'
#' @param stunting,wasting,underweight Either factors returned by
#'   [who_anthro_score()] (where `"Severe ..."` and `"Moderate ..."` denote
#'   undernutrition) or binary numeric/logical indicators (`1`/`TRUE` = deficit,
#'   `0`/`FALSE` = normal). Any child with `NA` on any of the three inputs
#'   receives `NA` across all CIAF outputs so survey denominators match complete
#'   three-index assessments.
#'
#' @return A `data.frame` with columns:
#' \describe{
#'   \item{ciaf}{Numeric `0`/`1` indicator of experiencing at least one failure
#'     (groups B--Y).}
#'   \item{maf}{Numeric `0`/`1` indicator of multiple anthropometric failure
#'     (>= 2 concurrent deficits).}
#'   \item{ciaf_group}{Factor with Svedberg/Nandy subgroups:
#'     `"A: No failure"`, `"B: Wasting only"`, `"C: Wasting & underweight"`,
#'     `"D: Wasting, stunting & underweight"`, `"E: Stunting & underweight"`,
#'     `"F: Stunting only"`, `"Y: Underweight only"` (and `"G: Stunting & wasting"`
#'     if biologically rare isolated combination occurs).}
#' }
#'
#' @references
#' Svedberg, P. (2000). \emph{Poverty and Undernutrition: Theory, Measurement,
#' and Policy}. Oxford University Press.
#'
#' Nandy, S., Irving, M., Gordon, D., Subramanian, S. V., & Smith, G. D.
#' (2005). Poverty, child undernutrition and morbidity: new evidence from India.
#' \emph{Bulletin of the World Health Organization}, 83(3), 210--216.
#'
#' @examples
#' s <- who_anthro_score(child_anthro$hw70, "stunting")
#' u <- who_anthro_score(child_anthro$hw71, "underweight")
#' w <- who_anthro_score(child_anthro$hw72, "wasting")
#' cf <- who_anthro_ciaf(s, w, u)
#' mean(cf$ciaf, na.rm = TRUE)
#'
#' @export
who_anthro_ciaf <- function(stunting, wasting, underweight) {
  to_bin <- function(x, nm) {
    x <- .strip_labelled(x)
    if (is.factor(x) || is.character(x)) {
      xc <- as.character(x)
      out <- ifelse(is.na(xc), NA_real_,
                    ifelse(grepl("^(Severe|Moderate)", xc), 1,
                           ifelse(grepl("^Normal", xc), 0, NA_real_)))
      bad <- is.na(out) & !is.na(xc)
      if (any(bad)) {
        stop("Unrecognised category labels in `", nm, "`. Expected who_anthro_score() output or 0/1 binary.",
             call. = FALSE)
      }
      return(out)
    }
    .check_binary(x, nm)
  }

  s <- to_bin(stunting, "stunting")
  w <- to_bin(wasting, "wasting")
  u <- to_bin(underweight, "underweight")
  n <- length(s)
  if (length(w) != n || length(u) != n) {
    stop("`stunting`, `wasting`, and `underweight` must have the same length.", call. = FALSE)
  }

  ok <- !is.na(s) & !is.na(w) & !is.na(u)
  n_fail <- s + w + u
  ciaf <- ifelse(ok, as.numeric(n_fail >= 1), NA_real_)
  maf  <- ifelse(ok, as.numeric(n_fail >= 2), NA_real_)

  levs <- c(
    "A: No failure",
    "B: Wasting only",
    "C: Wasting & underweight",
    "D: Wasting, stunting & underweight",
    "E: Stunting & underweight",
    "F: Stunting only",
    "Y: Underweight only",
    "G: Stunting & wasting"
  )
  grp_chr <- rep(NA_character_, n)
  grp_chr[ok & s == 0 & w == 0 & u == 0] <- levs[1]
  grp_chr[ok & s == 0 & w == 1 & u == 0] <- levs[2]
  grp_chr[ok & s == 0 & w == 1 & u == 1] <- levs[3]
  grp_chr[ok & s == 1 & w == 1 & u == 1] <- levs[4]
  grp_chr[ok & s == 1 & w == 0 & u == 1] <- levs[5]
  grp_chr[ok & s == 1 & w == 0 & u == 0] <- levs[6]
  grp_chr[ok & s == 0 & w == 0 & u == 1] <- levs[7]
  grp_chr[ok & s == 1 & w == 1 & u == 0] <- levs[8]

  ciaf_group <- factor(grp_chr, levels = levs)
  data.frame(ciaf = ciaf, maf = maf, ciaf_group = ciaf_group, stringsAsFactors = FALSE)
}



