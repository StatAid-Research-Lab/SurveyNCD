# Tests for 0.3.0 statistical methodology upgrades:
# - Exact influence-function linearized variance for concentration index
# - Replicate-weight and calibrated/post-stratified design support
# - Design-based Wagstaff-van Doorslaer-Watanabe factor decomposition
# - Real public-domain NHANES 2017-2018 dataset integrity

make_des_030 <- function(seed = 11, n = 600) {
  set.seed(seed)
  df <- data.frame(
    psu = rep(1:60, each = n / 60),
    stratum = rep(1:6, each = n / 6),
    wt = runif(n, 0.5, 3),
    sex = sample(c("Female", "Male"), n, TRUE),
    area = sample(c("Urban", "Rural"), n, TRUE),
    age = sample(20:75, n, TRUE),
    wealth = round(rnorm(n), 2)
  )
  df$dm <- rbinom(n, 1, plogis(-2.2 + 0.03 * (df$age - 40) + 0.7 * df$wealth))
  df$dm[sample(n, 25)] <- NA
  df$wealth_pos <- exp(df$wealth) + seq_len(n) * 1e-8
  survey::svydesign(ids = ~psu, strata = ~stratum, weights = ~wt, data = df, nest = TRUE)
}

test_that("linearized concentration index matches design bootstrap SEs closely across all types", {
  des <- make_des_030()
  set.seed(101)
  rdes <- survey::as.svrepdesign(des, type = "bootstrap", replicates = 200)

  for (tp in c("CI", "generalized", "erreygers", "wagstaff")) {
    est_lin <- survey_concentration_index(des, dm, wealth, type = tp, se_method = "linearized")
    est_rep <- survey_concentration_index(rdes, dm, wealth, type = tp, se_method = "linearized")
    expect_equal(est_lin$Concentration_Index, est_rep$Concentration_Index, tolerance = 1e-10)
    # Taylor linearized SE and 200-rep bootstrap SE on svyrep should agree closely
    expect_true(abs(est_lin$Standard_Error - est_rep$Standard_Error) / est_lin$Standard_Error < 0.20)
  }
})

test_that("concentration index and slope index work on calibrated and replicate designs", {
  des <- make_des_030()
  pop_sex <- data.frame(sex = c("Female", "Male"), Freq = c(300, 300))
  des_cal <- survey::postStratify(des, ~sex, pop_sex)
  rdes <- survey::as.svrepdesign(des, type = "bootstrap", replicates = 50)

  r_cal <- survey_concentration_index(des_cal, dm, wealth, type = "erreygers")
  r_rep <- survey_concentration_index(rdes, dm, wealth, type = "wagstaff")
  s_cal <- survey_slope_index(des_cal, dm, wealth)
  s_rep <- survey_slope_index(rdes, dm, wealth)

  expect_true(is.finite(r_cal$Standard_Error) && r_cal$Standard_Error > 0)
  expect_true(is.finite(r_rep$Standard_Error) && r_rep$Standard_Error > 0)
  expect_true(is.finite(s_cal$SII) && is.finite(s_cal$SII_lower))
  expect_true(is.finite(s_rep$SII) && is.finite(s_rep$SII_lower))
})

test_that("linearized concentration index matches convey::svygini when outcome equals positive wealth", {
  skip_if_not_installed("convey")
  des <- make_des_030()
  d_u <- des$variables
  d_u$wt_one <- 1
  d_u$wealth_untied <- exp(rnorm(nrow(d_u)))
  des_u <- survey::svydesign(ids = ~psu, strata = ~stratum, weights = ~wt_one,
                             data = d_u, nest = TRUE)
  ci_self <- survey_concentration_index(des_u, wealth_untied, wealth_untied, se_method = "linearized")
  g_conv <- convey::svygini(~wealth_untied, convey::convey_prep(des_u))
  expect_equal(ci_self$Concentration_Index, as.numeric(coef(g_conv)), tolerance = 1e-12)
  # Linearized SEs agree up to O(1/n) boundary difference in rank endpoint vs midpoint
  expect_lt(abs(ci_self$Standard_Error - as.numeric(survey::SE(g_conv))), 1e-4)
})

test_that("survey_concentration_decomposition() is exact additive across index types and handles zero-mean terms", {
  des <- make_des_030()

  for (tp in c("CI", "generalized", "erreygers", "wagstaff")) {
    dec <- survey_concentration_decomposition(
      des, dm ~ age + wealth + sex + area, wealth = wealth, type = tp
    )
    expect_s3_class(dec, "surveyncd_decomp")
    ci_ref <- survey_concentration_index(des, dm, wealth, type = tp)
    expect_equal(sum(dec$contribution), ci_ref$Concentration_Index, tolerance = 1e-10)
    expect_equal(attr(dec, "overall_ci"), ci_ref$Concentration_Index, tolerance = 1e-10)
    expect_equal(attr(dec, "overall_se"), ci_ref$Standard_Error, tolerance = 1e-10)
    expect_true(all(is.finite(dec$se) & dec$se >= 0))
    expect_true("Residual" %in% dec$term)
  }

  # Zero-mean term on complete cases should have NA factor_ci (not Inf/NaN) while preserving valid contribution
  des_cc <- subset(des, !is.na(dm))
  des_cc$variables$age_centered <- des_cc$variables$age -
    stats::weighted.mean(des_cc$variables$age, stats::weights(des_cc))
  dec0 <- survey_concentration_decomposition(des_cc, dm ~ age_centered + wealth, wealth = wealth)
  expect_true(is.na(dec0$factor_ci[dec0$term == "age_centered"]))
  expect_true(is.finite(dec0$contribution[dec0$term == "age_centered"]))
  expect_s3_class(ggplot2::autoplot(dec0), "ggplot")
  expect_output(print(dec0), "Concentration index decomposition")
})

test_that("survey_concentration_decomposition() works on calibrated and replicate designs even when wealth has NAs", {
  des <- make_des_030()
  des$variables$wealth[1:30] <- NA
  des_cal <- survey::postStratify(des, ~sex, data.frame(sex = c("Female", "Male"), Freq = c(300, 300)))
  rdes <- survey::as.svrepdesign(des, type = "bootstrap", replicates = 40)

  dec_cal <- survey_concentration_decomposition(des_cal, dm ~ age + sex, wealth = wealth)
  dec_rep <- survey_concentration_decomposition(rdes, dm ~ age + sex, wealth = wealth)
  expect_equal(sum(dec_cal$contribution), attr(dec_cal, "overall_ci"), tolerance = 1e-10)
  expect_equal(sum(dec_rep$contribution), attr(dec_rep, "overall_ci"), tolerance = 1e-10)
  expect_true(all(is.finite(dec_cal$se)))
  expect_true(all(is.finite(dec_rep$se)))
})

test_that("nhanes_ncd dataset is clean, documented, and supports the full SurveyNCD workflow", {
  data("nhanes_ncd", package = "SurveyNCD")
  expect_equal(nrow(nhanes_ncd), 5569L)
  expect_true(all(c("sdmvpsu", "sdmvstra", "wtint2yr", "pir", "htn_raw", "dm_raw") %in% names(nhanes_ncd)))
  expect_true(all(nhanes_ncd$wtint2yr > 0))

  d <- nhanes_ncd
  d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
  # Treat diabetes code 3 (borderline) as non-diabetic for strict diagnosed prevalence
  d$dm  <- suppressWarnings(recode_binary(d$dm_raw,  yes = 1, no = c(2, 3)))
  des <- steps_design(d, psu = "sdmvpsu", strata = "sdmvstra", weight = "wtint2yr")
  prev <- survey_prevalence(des, c("htn", "dm"))
  expect_equal(nrow(prev), 2L)
  expect_true(all(prev$estimate > 0 & prev$estimate < 1))
  ci_dm <- survey_concentration_index(des, dm, pir, type = "erreygers")
  expect_true(is.finite(ci_dm$Concentration_Index) && is.finite(ci_dm$Standard_Error))
})
