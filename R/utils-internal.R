# Internal helpers shared across SurveyNCD functions. Not exported.

.check_design <- function(design, arg = "design") {
  if (!inherits(design, "survey.design") && !inherits(design, "svyrep.design")) {
    stop("`", arg, "` must be a survey design object created by survey::svydesign(), ",
         "survey::svrepdesign(), srvyr::as_survey_design() or one of dhs_design(), ",
         "mics_design(), steps_design().", call. = FALSE)
  }
  invisible(design)
}

.check_vars <- function(design, vars, what = "Column") {
  miss <- setdiff(vars, names(design$variables))
  if (length(miss) > 0) {
    stop(what, "(s) not found in the design data: ", paste(miss, collapse = ", "),
         call. = FALSE)
  }
  invisible(vars)
}

.strip_labelled <- function(x) {
  if (inherits(x, "haven_labelled") || !is.null(attr(x, "labels", exact = TRUE))) {
    x <- as.vector(unclass(x))
  }
  x
}

.check_binary <- function(x, name) {
  x <- .strip_labelled(x)
  if (is.logical(x)) x <- as.numeric(x)
  if (!is.numeric(x)) {
    stop("`", name, "` must be numeric 0/1 (or logical). Use recode_binary() first.",
         call. = FALSE)
  }
  bad <- setdiff(unique(x[!is.na(x)]), c(0, 1))
  if (length(bad) > 0) {
    stop("`", name, "` must contain only 0, 1 or NA. Found: ",
         paste(utils::head(bad, 5), collapse = ", "), call. = FALSE)
  }
  x
}

# Positive design weights (0 for rows outside a domain created by subset())
.design_weights <- function(design) {
  w <- stats::weights(design)
  if (is.matrix(w)) w <- design$pweights   # replicate designs: sampling weights
  as.numeric(w)
}

# Add or replace a column in the design's data
.set_var <- function(design, name, value) {
  design$variables[[name]] <- value
  design
}

.formula <- function(var) stats::as.formula(paste0("~`", var, "`"))

# Split a design into domains defined by one or more grouping variables.
# Domains are formed with `[` on the design, which keeps the full design for
# variance estimation (the same mechanism as survey::subset()).
.domains <- function(design, by) {
  if (is.null(by) || length(by) == 0) {
    return(list(list(key = NULL, design = design)))
  }
  .check_vars(design, by, "Grouping column")
  vars <- design$variables
  for (b in by) vars[[b]] <- .strip_labelled(vars[[b]])
  keys <- unique(vars[, by, drop = FALSE])
  keys <- keys[stats::complete.cases(keys), , drop = FALSE]
  keys <- keys[do.call(order, unname(as.list(keys))), , drop = FALSE]
  rownames(keys) <- NULL
  lapply(seq_len(nrow(keys)), function(i) {
    k <- keys[i, , drop = FALSE]
    sel <- rep(TRUE, nrow(vars))
    for (b in by) sel <- sel & !is.na(vars[[b]]) & vars[[b]] == k[[b]]
    list(key = k, design = design[sel, ])
  })
}

.bind_key <- function(key, df) {
  if (is.null(key)) return(df)
  key <- key[rep(1, nrow(df)), , drop = FALSE]
  rownames(key) <- NULL
  cbind(key, df)
}

# Tie-aware weighted fractional rank (Lerman & Yitzhaki 1989): the mid-point of
# each respondent's interval of the cumulative weight distribution; respondents
# tied on x share the mid-point of their tied group's interval.
.frac_rank <- function(x, w) {
  n <- length(x)
  if (n == 0L) return(numeric(0L))
  W <- sum(w)
  o <- order(x)
  rl <- rle(x[o])
  ends <- cumsum(rl$lengths)
  cw <- cumsum(w[o])
  hi <- cw[ends]
  lo <- c(0, hi[-length(hi)])
  r <- numeric(n)
  r[o] <- rep((lo + hi) / (2 * W), rl$lengths)
  r
}

# Tie-aware fractional rank R and cumulative outcome share Q = int y dM_x / W
# evaluated at tie-group midpoints for Deville influence-function linearization.
.frac_rq <- function(x, y, w) {
  n <- length(x)
  W <- sum(w)
  o <- order(x)
  xs <- x[o]; ws <- w[o]; ys <- y[o]
  rl <- rle(xs)
  ends <- cumsum(rl$lengths)
  cw <- cumsum(ws)
  hi_w <- cw[ends]; lo_w <- c(0, hi_w[-length(hi_w)])
  cwy <- cumsum(ws * ys)
  hi_wy <- cwy[ends]; lo_wy <- c(0, hi_wy[-length(hi_wy)])
  R <- numeric(n); Q <- numeric(n)
  R[o] <- rep((lo_w + hi_w) / (2 * W), rl$lengths)
  Q[o] <- rep((lo_wy + hi_wy) / (2 * W), rl$lengths)
  list(R = R, Q = Q, W = W)
}

# Exact tie-invariant Deville (1999) / Kakwani et al. (1997) Gateaux influence
# function variates for bivariate concentration indices (shared across CI and diff).
.ci_lin_variates <- function(y, x, w, type, bounds = NULL) {
  rq <- .frac_rq(x, y, w)
  R <- rq$R; Q <- rq$Q; W <- rq$W
  mu <- sum(w * y) / W
  GC <- 2 * sum(w * y * (R - 0.5)) / W

  if (type == "CI" && mu == 0) {
    return(list(ok = FALSE, reason = "zero_mean", mu = mu, W = W))
  }
  if (type == "wagstaff" && (mu == bounds[1] || mu == bounds[2])) {
    return(list(ok = FALSE, reason = "bound_mean", mu = mu, W = W))
  }

  u_GC <- y * (2 * R - 1) - 2 * Q + mu - 2 * GC
  if (type == "generalized") {
    est <- GC
    u <- u_GC
  } else if (type == "CI") {
    est <- GC / mu
    u <- (u_GC - est * (y - mu)) / mu
  } else if (type == "erreygers") {
    B <- bounds[2] - bounds[1]
    est <- 4 * GC / B
    u <- 4 * u_GC / B
  } else {
    a <- bounds[1]; b <- bounds[2]
    B <- b - a; denom <- (b - mu) * (mu - a)
    est <- B * GC / denom
    u <- (B / denom) * u_GC + est * ((2 * mu - a - b) / denom) * (y - mu)
  }
  list(ok = TRUE, est = est, u = u, mu = mu, W = W, R = R, GC = GC)
}

# Finite-sample critical value and two-sided p-value helper using design
# degrees of freedom (survey::degf()), falling back to normal if df <= 0.
.design_crit <- function(design, conf.level) {
  df <- tryCatch(suppressWarnings(survey::degf(design)), error = function(e) Inf)
  alpha <- (1 - conf.level) / 2
  use_t <- is.numeric(df) && length(df) == 1L && is.finite(df) && df > 0
  list(
    df = if (use_t) df else Inf,
    crit = if (use_t) stats::qt(1 - alpha, df = df) else stats::qnorm(1 - alpha),
    pval = function(stat) {
      if (use_t) 2 * stats::pt(-abs(stat), df = df) else 2 * stats::pnorm(-abs(stat))
    }
  )
}

# Safely attach a vector computed on `keep` rows to a design subset `dc <- d[keep, ]`
# across uncalibrated survey.design2 (where `[` drops rows) and calibrated/PPS/
# svyrep.design objects (where `[` keeps full nrow with Inf weights outside `keep`).
.set_kept_var <- function(d, dc, keep, name, value) {
  if (nrow(dc$variables) == sum(keep)) {
    .set_var(dc, name, value)
  } else {
    tmp <- rep(NA_real_, nrow(dc$variables))
    tmp[keep] <- value
    .set_var(dc, name, tmp)
  }
}

.lonely_adjust <- function() options(survey.lonely.psu = "adjust")
