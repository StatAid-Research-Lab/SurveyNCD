# Validation of SurveyNCD v0.3.0 against independent implementations:
# 1. rineq 0.3.0 (point estimates, rank_wt vs rank_gwt, IID robust SE) & 1000-rep bootstrap
# 2. v0.2.0 ("fixed" svyglm SE) vs v0.3.0 ("linearized" influence-function SE)
# 3. convey 1.0.1 (svygini SE when outcome == wealth)
# 4. Row-order tie invariance across 50 shuffles on simulated quintiles AND real NHANES pir
# 5. 500-replicate bootstrap verification of survey_concentration_decomposition() SEs
# Run from the package root:  Rscript analysis/02_validation.R
source("analysis/00_helpers.R")
set.seed(99)

has_rineq  <- requireNamespace("rineq", quietly = TRUE)
has_convey <- requireNamespace("convey", quietly = TRUE)

d <- ncd_survey
for (v in c("htn_raw", "dm_raw", "arth_raw", "asthma_raw", "angina_raw", "stroke_raw"))
  d[[sub("_raw", "", v)]] <- suppressWarnings(recode_binary(d[[v]], yes = 1, no = 2))
d$dep <- suppressWarnings(recode_binary(d$dep_raw, yes = "Yes", no = "No"))
s <- multimorbidity_index(d, c("htn", "dm", "arth", "asthma", "angina", "stroke", "dep"), na_action = "na")
s <- s[!is.na(s$mm_n_conditions), ]
s$multimorbid <- s$mm_multimorbid
s$wealth_untied <- s$wealth_score + rank(s$wealth_score, ties.method = "first") * 1e-9

des <- steps_design(s, weight = "wt")
rep_des <- as.svrepdesign(des, type = "bootstrap", replicates = 1000)

ci_plain <- function(y, x, w) {
  o <- order(x); y <- y[o]; w <- w[o]; x <- x[o]
  rl <- rle(x); ends <- cumsum(rl$lengths); cw <- cumsum(w)
  hi <- cw[ends]; lo <- c(0, hi[-length(hi)])
  R <- rep((lo + hi) / (2 * sum(w)), rl$lengths)
  mu <- stats::weighted.mean(y, w)
  2 / mu * sum(w * (y - mu) * (R - 0.5)) / sum(w)
}

outcomes <- c(Hypertension = "htn", Diabetes = "dm", Depression = "dep",
              `Number of conditions` = "mm_n_conditions", Multimorbidity = "multimorbid")

val <- do.call(rbind, lapply(names(outcomes), function(nm) {
  v <- outcomes[[nm]]
  r_lin <- eval(substitute(survey_concentration_index(des, outcome = V, wealth = wealth_score, se_method = "linearized"),
                           list(V = as.name(v))))
  r_fix <- eval(substitute(survey_concentration_index(des, outcome = V, wealth = wealth_score, se_method = "fixed"),
                           list(V = as.name(v))))
  bt <- withReplicates(rep_des, function(w, data) ci_plain(data[[v]], data$wealth_score, w))

  ri_def <- if (has_rineq) rineq::ci(ineqvar = s$wealth_score, outcome = s[[v]], weights = s$wt, type = "CI",
                                     method = "linreg_delta", robust_se = TRUE, df_correction = FALSE) else NULL
  ri_gwt <- if (has_rineq) rineq::ci(ineqvar = s$wealth_score, outcome = s[[v]], weights = s$wt, type = "CI",
                                     method = "linreg_delta", robust_se = TRUE, df_correction = FALSE,
                                     rank_function = rineq::rank_gwt) else NULL

  data.frame(
    Outcome = nm,
    `SurveyNCD CI` = f3(r_lin$Concentration_Index),
    `rineq (rank_gwt) diff` = if (has_rineq) formatC(abs(r_lin$Concentration_Index - ri_gwt$concentration_index), format = "e", digits = 1) else NA,
    `SE: v0.3.0 linearized` = f3(r_lin$Standard_Error),
    `SE: v0.2.0 fixed` = f3(r_fix$Standard_Error),
    `SE: 1000-rep bootstrap` = f3(as.numeric(SE(bt))),
    `SE: rineq HC3 (iid)` = if (has_rineq) f3(sqrt(ri_gwt$variance)) else NA,
    check.names = FALSE
  )
}))
save_tab(val, "tab_validation_rineq",
         sprintf("Concentration index validation (n = 2,054): SurveyNCD v0.3.0 exact linearized SE vs v0.2.0 fixed-rank convenient-regression SE, a 1,000-replicate design bootstrap recomputing ranks and means in every replicate, and rineq %s (rank\\_gwt, linreg\\_delta with HC3 robust SE ignoring strata and clusters).",
                 if (has_rineq) as.character(utils::packageVersion("rineq")) else "n/a"),
         align = "lrrrrrr")

# Tie handling across 50 random row orders:
# Panel A: Simulated wealth quintiles (SurveyNCD 0.1.0 vs 0.3.0 vs rineq 0.3.0 default)
shuffle_vals <- function(dat, fun_lib, des_build = TRUE) {
  vapply(1:50, function(i) {
    ss <- dat[sample(nrow(dat)), ]
    if (des_build) {
      dd <- steps_design(ss, weight = "wt")
      fun_lib(dd)
    } else {
      fun_lib(ss)
    }
  }, numeric(1))
}
ci_v010_quint <- function(dd) {
  x <- dd$variables$wealth_quintile; y <- dd$variables$mm_n_conditions; w <- weights(dd)
  o <- order(x); y <- y[o]; w <- w[o]
  R <- (cumsum(w) - 0.5 * w) / sum(w); mu <- weighted.mean(y, w)
  2 / mu * sum(w * (y - mu) * (R - 0.5)) / sum(w)
}
set.seed(99)
sncd_q <- shuffle_vals(s, function(dd) survey_concentration_index(dd, mm_n_conditions, wealth_quintile)$Concentration_Index)
set.seed(99)
v010_q <- shuffle_vals(s, ci_v010_quint)
set.seed(99)
ri_q <- if (has_rineq) shuffle_vals(s, function(ss) rineq::ci(ss$wealth_quintile, ss$mm_n_conditions, ss$wt, df_correction = FALSE)$concentration_index, FALSE) else NA

# Panel B: Real NHANES 2017-2018 poverty-income ratio (838 exact ties at pir = 5.00)
data("nhanes_ncd", package = "SurveyNCD")
nh <- nhanes_ncd
nh$dm <- suppressWarnings(recode_binary(nh$dm_raw, yes = 1, no = c(2, 3)))
nh <- nh[!is.na(nh$dm) & !is.na(nh$pir), ]
set.seed(99)
sncd_pir <- vapply(1:50, function(i) {
  ss <- nh[sample(nrow(nh)), ]
  dd <- steps_design(ss, psu = "sdmvpsu", strata = "sdmvstra", weight = "wtint2yr")
  survey_concentration_index(dd, dm, pir, type = "erreygers")$Concentration_Index
}, numeric(1))
set.seed(99)
ri_pir <- if (has_rineq) vapply(1:50, function(i) {
  ss <- nh[sample(nrow(nh)), ]
  rineq::ci(ss$pir, ss$dm, ss$wtint2yr, type = "CIc", df_correction = FALSE)$concentration_index
}, numeric(1)) else NA

tie_tab <- data.frame(
  Dataset = c("ncd_survey (wealth_quintile)", "ncd_survey (wealth_quintile)", "ncd_survey (wealth_quintile)",
              "nhanes_ncd (pir, 838 ties at 5.00)", "nhanes_ncd (pir, 838 ties at 5.00)"),
  Method = c("SurveyNCD 0.1.0 (row-order)", "rineq 0.3.0 (default rank_wt)", "SurveyNCD 0.3.0 (mid-rank)",
             "rineq 0.3.0 (default rank_wt)", "SurveyNCD 0.3.0 (mid-rank)"),
  `Min est.` = f3(c(min(v010_q), min(ri_q), min(sncd_q), min(ri_pir), min(sncd_pir))),
  `Max est.` = f3(c(max(v010_q), max(ri_q), max(sncd_q), max(ri_pir), max(sncd_pir))),
  Spread = c(
    formatC(diff(range(v010_q)), format = "g", digits = 2),
    formatC(diff(range(ri_q)), format = "g", digits = 2),
    formatC(diff(range(sncd_q)), format = "g", digits = 2),
    formatC(diff(range(ri_pir)), format = "g", digits = 2),
    formatC(diff(range(sncd_pir)), format = "g", digits = 2)
  ),
  check.names = FALSE
)
save_tab(tie_tab, "tab_validation_ties",
         "Sensitivity of concentration index estimates to 50 random row permutations on tied socioeconomic data (synthetic quintiles in ncd\\_survey and real U.S. NHANES 2017-2018 poverty-income ratio pir).",
         align = "llrrr")

# Decomposition bootstrap validation
vars_dec <- c("dm", "age", "wealth_score", "sex", "residence")
des_dec <- des[stats::complete.cases(s[, vars_dec]), ]
dec_est <- survey_concentration_decomposition(des_dec, dm ~ age + wealth_score + sex + residence,
                                            wealth = wealth_score, type = "CI")
set.seed(123)
rep_dec <- as.svrepdesign(des_dec, type = "bootstrap", replicates = 500)
bt_dec <- withReplicates(rep_dec, function(w, data) {
  W <- sum(w)
  X <- stats::model.matrix(dm ~ age + wealth_score + sex + residence, data)
  y <- data$dm
  b <- as.numeric(solve(crossprod(X, X * w), crossprod(X, y * w)))
  mu_y <- sum(w * y) / W
  x <- data$wealth_score
  o <- order(x); rl <- rle(x[o]); cw <- cumsum(w[o]); hi <- cw[cumsum(rl$lengths)]; lo <- c(0, hi[-length(hi)])
  R <- numeric(length(x)); R[o] <- rep((lo + hi)/(2*W), rl$lengths)
  vapply(2:ncol(X), function(j) {
    GC_k <- 2 * sum(w * X[, j] * (R - 0.5)) / W
    b[j] * GC_k / mu_y
  }, numeric(1))
})
dec_val_df <- data.frame(
  Term = dec_est$term[dec_est$term != "Residual"],
  Contribution = f3(dec_est$contribution[dec_est$term != "Residual"]),
  `SE (joint IF)` = f3(dec_est$se[dec_est$term != "Residual"]),
  `SE (500-rep boot)` = f3(as.numeric(SE(bt_dec))),
  check.names = FALSE
)
utils::write.csv(dec_val_df, file.path(out_dir, "tables", "validation_decomp_raw.csv"), row.names = FALSE)

# convey::svygini exact check when outcome == wealth (unit weights)
if (has_convey) {
  set.seed(11)
  df_u <- s
  df_u$wt_one <- 1
  df_u$wealth_pos <- exp(df_u$wealth_score) + seq_len(nrow(df_u)) * 1e-8
  des_u <- svydesign(ids = ~psu, strata = ~stratum, weights = ~wt_one, data = df_u, nest = TRUE)
  g_conv <- convey::svygini(~wealth_pos, convey::convey_prep(des_u))
  ci_conv <- survey_concentration_index(des_u, wealth_pos, wealth_pos, se_method = "linearized")
  writeLines(sprintf("convey_est=%.8f sncd_est=%.8f diff_est=%.2e | convey_se=%.8f sncd_se=%.8f diff_se=%.2e",
                     as.numeric(coef(g_conv)), ci_conv$Concentration_Index,
                     abs(as.numeric(coef(g_conv)) - ci_conv$Concentration_Index),
                     as.numeric(SE(g_conv)), ci_conv$Standard_Error,
                     abs(as.numeric(SE(g_conv)) - ci_conv$Standard_Error)),
             file.path(out_dir, "convey_parity.txt"))
}

# v0.4.0 estimator bootstrap validation (500 Rao-Wu subbootstrap replicates)
set.seed(404)
rep_v040 <- as.svrepdesign(des, type = "subbootstrap", replicates = 500)
diff_htn <- survey_concentration_diff(des, htn, wealth_score, by = "residence", type = "erreygers")
diff_boot <- survey_concentration_diff(rep_v040, htn, wealth_score, by = "residence", type = "erreygers")

pat_hd <- mm_patterns(des, c("htn", "dm"), order = 2)
pat_rw <- stats::weights(rep_v040, "analysis")
oe_boot <- vapply(seq_len(ncol(pat_rw)), function(r) {
  wr <- pat_rw[, r]
  ph <- stats::weighted.mean(s$htn[!is.na(s$htn)], wr[!is.na(s$htn)])
  pd <- stats::weighted.mean(s$dm[!is.na(s$dm)], wr[!is.na(s$dm)])
  ok <- !is.na(s$htn) & !is.na(s$dm)
  phd <- stats::weighted.mean(as.numeric(s$htn[ok] == 1 & s$dm[ok] == 1), wr[ok])
  phd / (ph * pd)
}, numeric(1))

s$res_fac <- factor(s$residence, levels = c("Rural", "Urban"))
des$variables$res_fac <- s$res_fac
rep_v040$variables$res_fac <- s$res_fac
mg_lin  <- survey_adjusted_prevalence(des, htn ~ res_fac + age + sex, group = "res_fac")
mg_boot <- survey_adjusted_prevalence(rep_v040, htn ~ res_fac + age + sex, group = "res_fac")

val_v040 <- data.frame(
  Estimand = c(
    "survey_concentration_diff(): HTN Erreygers (Urban - Rural)",
    "mm_patterns(): Comorbid HTN + DM O/E ratio",
    "survey_adjusted_prevalence(): Urban adjusted HTN margin",
    "survey_adjusted_prevalence(): Urban vs. Rural aPD"
  ),
  Estimate = f3(c(diff_htn$diff, pat_hd$oe_ratio[1], mg_lin$estimate[2], mg_lin$aPD[2])),
  `Analytical IF SE` = f3(c(diff_htn$se, pat_hd$oe_se[1], mg_lin$se[2], mg_lin$aPD_se[2])),
  `500-rep Rao-Wu Boot SE` = f3(c(diff_boot$se, stats::sd(oe_boot), mg_boot$se[2], mg_boot$aPD_se[2])),
  check.names = FALSE
)
utils::write.csv(val_v040, file.path(out_dir, "tables", "validation_v040_raw.csv"), row.names = FALSE)

message("Validation done.")
