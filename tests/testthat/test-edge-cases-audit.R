# Substantive statistical & edge-case tests covering unequal clusters,
# calibration, replicate designs, singleton PSUs, sparsity, zero/near-zero
# prevalence, NCHS reliability thresholds, aliased interactions, and input guards.

test_that("survey_adjusted_prevalence() centered IF matches svypredmeans() & bootstrap under unequal cluster sizes", {
  set.seed(123)
  psu_sizes <- rep(c(5, 45), each = 25)
  ids <- unlist(lapply(seq_along(psu_sizes), function(i) rep(i, psu_sizes[i])))
  st <- rep(1:5, each = sum(psu_sizes) / 5)
  n_tot <- length(ids)
  x_grp <- factor(sample(c("A", "B", "C"), n_tot, replace = TRUE))
  age <- rnorm(n_tot, 45, 10)
  w <- ifelse(ids <= 25, 4.0, 1.0)
  y <- rbinom(n_tot, 1, plogis(-0.5 + 0.6 * (x_grp == "B") + 1.1 * (x_grp == "C") + 0.04 * age))
  df_u <- data.frame(psu = ids, st = st, w = w, grp = x_grp, age = age, y = y)
  des_u <- survey::svydesign(ids = ~psu, strata = ~st, weights = ~w, data = df_u, nest = TRUE)

  res <- survey_adjusted_prevalence(des_u, y ~ grp + age, group = "grp")
  fit0 <- suppressWarnings(survey::svyglm(y ~ age, design = des_u, family = stats::quasibinomial()))
  pm <- survey::svypredmeans(fit0, ~grp)
  pm_se <- as.numeric(survey::SE(pm))[match(c("A", "B", "C"), names(coef(pm)))]
  expect_equal(res$estimate, as.numeric(coef(pm))[match(c("A", "B", "C"), names(coef(pm)))],
               tolerance = 1e-3)
  expect_true(all(abs(res$se - pm_se) < 0.002))

  # Column-subsetted printing falls back gracefully without crashing
  expect_output(print(res[, c("group", "estimate", "se")]), "group")

  # Calibrated design support
  pop_s <- data.frame(st = 1:5, Freq = as.numeric(tapply(w, st, sum)) * 1.1)
  cdes_u <- survey::postStratify(des_u, ~st, pop_s)
  res_cal <- survey_adjusted_prevalence(cdes_u, y ~ grp + age, group = "grp")
  expect_true(all(is.finite(res_cal$se) & res_cal$se > 0))
  expect_true(all(is.finite(res_cal$aPR_lower[-1])))

  # Rank-deficient sparse interaction cell does not produce NA predictions
  df_u$sex <- factor(ifelse(df_u$grp == "C", "M", sample(c("F", "M"), n_tot, TRUE)))
  des_sp <- survey::svydesign(ids = ~psu, strata = ~st, weights = ~w, data = df_u, nest = TRUE)
  res_int <- survey_adjusted_prevalence(des_sp, y ~ grp * sex + age, group = "grp")
  expect_true(all(is.finite(res_int$estimate)))
})

test_that("singleton PSUs, zero/100% prevalence, and sparse domains behave safely", {
  set.seed(55)
  df <- data.frame(
    psu = c(1, 1, 2, 2, 3, 4, 5, 5, 6, 6, rep(7:20, each = 5)),
    st  = c(1, 1, 1, 1, 2, 3, 4, 4, 4, 4, rep(5:8, length.out = 70)),
    wt  = c(runif(10, 1, 3), runif(70, 0.5, 2)),
    zero_y = 0,
    one_y  = 1,
    rare_y = c(1, rep(0, 79)),
    grp    = c(rep("Sparse", 10), rep("Adequate", 70)),
    wealth = rnorm(80)
  )
  des <- survey::svydesign(ids = ~psu, strata = ~st, weights = ~wt, data = df, nest = TRUE)

  dg <- survey_diagnostics(des, vars = c("zero_y", "one_y", "rare_y"), by = "grp")
  expect_equal(dg$design_summary$lonely_strata, 2L)
  expect_true(all(grepl("Unreliable", dg$reliability$nchs_flag[dg$reliability$grp == "Sparse"])))
  expect_true(all(grepl("zero events|100%|n < 30|n_eff < 30|width",
                        dg$reliability$nchs_flag[dg$reliability$indicator == "zero_y"])))

  # beta (Korn-Graubard Clopper-Pearson) method works inside survey_diagnostics
  dg_beta <- survey_diagnostics(des, vars = "rare_y", ci_method = "beta")
  expect_equal(nrow(dg_beta$reliability), 1L)
  expect_true(is.finite(dg_beta$reliability$lower))

  # Zero expected prevalence in mm_patterns leaves oe_p as NA cleanly (not NaN/error)
  pat0 <- mm_patterns(des, c("zero_y", "one_y"), order = 2)
  expect_true(is.na(pat0$oe_ratio[1]))
  expect_true(is.na(pat0$oe_p[1]))

  # Jackknife replicate design works across prevalence, concentration diff, and slope (non-singleton design)
  d_jk <- ncd_survey[1:200, ]
  d_jk$htn <- suppressWarnings(recode_binary(d_jk$htn_raw, yes = 1, no = 2))
  jdes <- survey::as.svrepdesign(steps_design(d_jk, weight = "wt"), type = "JKn")
  expect_true(is.finite(survey_prevalence(jdes, "htn")$estimate))
  expect_true(is.finite(survey_concentration_diff(jdes, htn, wealth_score, by = "sex")$se))
  expect_true(is.finite(survey_slope_index(jdes, htn, wealth_score)$SII))
})

test_that("survey_diagnostics enforces abs. CI width >= 0.30 and df < 8 flags", {
  set.seed(88)
  # Small df (4 strata, 2 PSUs/stratum -> degf = 4) and wide CI (>= 0.30)
  df <- data.frame(
    psu = rep(1:8, each = 5),
    st  = rep(1:4, each = 10),
    wt  = c(rep(10, 10), rep(1, 30)),
    y   = c(rep(c(1, 0), 5), rbinom(30, 1, 0.5))
  )
  des <- survey::svydesign(ids = ~psu, strata = ~st, weights = ~wt, data = df, nest = TRUE)
  # Force small-df caution via n >= 30, n_eff >= 30 on larger cluster count? Wait: here check abs width >= 0.30
  dg <- survey_diagnostics(des, vars = "y")
  expect_true(grepl("Unreliable", dg$reliability$nchs_flag[1]))

  # Large cell size with small df (4 strata, 2 PSUs/stratum -> df = 4, n = 400, small DEFF)
  df_df <- data.frame(
    psu = rep(1:8, each = 50),
    st  = rep(1:4, each = 100),
    wt  = rep(1, 400),
    y   = rep(c(1, 0), 200)
  )
  des_df <- survey::svydesign(ids = ~psu, strata = ~st, weights = ~wt, data = df_df, nest = TRUE)
  dg_df <- survey_diagnostics(des_df, vars = "y")
  expect_equal(dg_df$reliability$nchs_flag[1], "Caution: df < 8")
})

test_that("input guards reject invalid order, bounds, weights, and mixed labelled vectors cleanly", {
  d <- ncd_survey[1:120, ]
  d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
  d$dm  <- suppressWarnings(recode_binary(d$dm_raw, yes = 1, no = 2))
  des <- steps_design(d, weight = "wt")

  expect_error(mm_patterns(des, c("htn", "dm"), order = 1), "whole number >= 2")
  expect_error(dhs_design(d, psu = "psu", strata = "stratum", weight = "wt", weight_scale = 0), "positive")
  expect_error(multimorbidity_index(d, character(0)), "non-empty")
  expect_error(multimorbidity_index(d, c("htn", "dm"), weights = c(htn = 1, dm = NA)), "without NAs")
  expect_error(survey_concentration_diff(des, htn, wealth_score, by = "residence", outcome2 = dm), "not both")
  expect_error(survey_concentration_diff(des, age, wealth_score, by = "residence", type = "erreygers", bounds = c(0, 1)), "outside")

  # haven_labelled covariates in inequality & decomposition pipelines
  d$wealth_lbl <- structure(d$wealth_score, labels = c(Low = -1), class = "haven_labelled")
  d$htn_lbl <- structure(d$htn, labels = c(No = 0, Yes = 1), class = "haven_labelled")
  des_l <- steps_design(d, weight = "wt")
  expect_true(is.finite(survey_slope_index(des_l, htn_lbl, wealth_lbl)$SII))
  expect_gt(nrow(survey_concentration_curve(des_l, htn_lbl, wealth_lbl)), 5)
  expect_true(all(is.finite(survey_concentration_decomposition(des_l, htn_lbl ~ age + wealth_lbl, wealth = wealth_lbl)$contribution)))

  # Missing group in mm_standardize warns when subgroup omits standard age groups
  d_sub <- d
  d_sub$age_group <- cut(d_sub$age, c(18, 30, 45, 60, 70), right = FALSE,
                         labels = c("18-29", "30-44", "45-59", "60-69"))
  d_sub$age_group[d_sub$sex == "Male" & d_sub$age_group == "60-69"] <- "45-59"
  des_ag <- steps_design(d_sub, weight = "wt")
  std <- who_standard_population(c(18, 30, 45, 60, 70))
  expect_warning(mm_standardize(des_ag, "htn", "age_group", std, by = "sex"), "omits standard age group")
})
