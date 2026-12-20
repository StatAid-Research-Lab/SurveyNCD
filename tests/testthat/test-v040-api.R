test_that("survey_concentration_diff matches 500-rep Rao-Wu bootstrap across domains and outcomes", {
  d <- ncd_survey
  d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
  d$dm  <- suppressWarnings(recode_binary(d$dm_raw, yes = 1, no = 2))
  des <- steps_design(d, weight = "wt")

  diff_res <- survey_concentration_diff(
    des, outcome = htn, wealth = wealth_score, by = "residence", type = "erreygers"
  )
  expect_s3_class(diff_res, "surveyncd_ci_diff")
  expect_equal(nrow(diff_res), 1L)

  # Point estimates match subgroup calls
  by_res <- survey_concentration_index(
    des, outcome = htn, wealth = wealth_score, by = "residence", type = "erreygers"
  )
  expect_equal(diff_res$diff,
               by_res$Concentration_Index[by_res$residence == "Urban"] -
                 by_res$Concentration_Index[by_res$residence == "Rural"],
               tolerance = 1e-12)

  # Compare analytical SE against 250-rep Rao-Wu design bootstrap
  set.seed(401)
  rdes <- survey::as.svrepdesign(des, type = "subbootstrap", replicates = 250)
  rw <- stats::weights(rdes, "analysis")
  n_rep <- ncol(rw)
  boot_diffs <- vapply(seq_len(n_rep), function(r) {
    wr <- rw[, r]
    k_r <- d$residence == "Rural" & !is.na(d$htn) & !is.na(d$wealth_score) & wr > 0
    k_u <- d$residence == "Urban" & !is.na(d$htn) & !is.na(d$wealth_score) & wr > 0
    est_r <- SurveyNCD:::.ci_lin_variates(d$htn[k_r], d$wealth_score[k_r], wr[k_r], "erreygers", c(0, 1))$est
    est_u <- SurveyNCD:::.ci_lin_variates(d$htn[k_u], d$wealth_score[k_u], wr[k_u], "erreygers", c(0, 1))$est
    est_u - est_r
  }, numeric(1))
  expect_lt(abs(diff_res$se - stats::sd(boot_diffs)), 0.005)

  # Two-outcome contrast on the same sample
  diff_out <- survey_concentration_diff(
    des, outcome = htn, wealth = wealth_score, outcome2 = dm, type = "erreygers"
  )
  expect_equal(nrow(diff_out), 1L)
  expect_true(is.finite(diff_out$se) && diff_out$se > 0)

  # Replicate design works cleanly directly
  rep_diff <- survey_concentration_diff(
    rdes, outcome = htn, wealth = wealth_score, by = "residence", type = "erreygers"
  )
  expect_equal(rep_diff$diff, diff_res$diff, tolerance = 1e-12)
  expect_lt(abs(rep_diff$se - diff_res$se), 0.005)
})

test_that("mm_patterns returns design-based O/E SEs, CIs, and p-values", {
  d <- ncd_survey
  d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
  d$dm  <- suppressWarnings(recode_binary(d$dm_raw, yes = 1, no = 2))
  d$arth <- suppressWarnings(recode_binary(d$arth_raw, yes = 1, no = 2))
  des <- steps_design(d, weight = "wt")

  pat <- mm_patterns(des, c("htn", "dm", "arth"))
  expect_true(all(c("oe_se", "oe_lower", "oe_upper", "oe_p") %in% names(pat)))
  expect_true(all(pat$oe_lower < pat$oe_ratio & pat$oe_ratio < pat$oe_upper))

  # Compare O/E SE of htn + dm against 250-replicate Rao-Wu design bootstrap
  set.seed(402)
  rdes <- survey::as.svrepdesign(des, type = "subbootstrap", replicates = 250)
  rw <- stats::weights(rdes, "analysis")
  boot_oe <- vapply(seq_len(ncol(rw)), function(r) {
    wr <- rw[, r]
    p_h <- stats::weighted.mean(d$htn[!is.na(d$htn)], wr[!is.na(d$htn)])
    p_d <- stats::weighted.mean(d$dm[!is.na(d$dm)], wr[!is.na(d$dm)])
    ok  <- !is.na(d$htn) & !is.na(d$dm)
    p_hd <- stats::weighted.mean(as.numeric(d$htn[ok] == 1 & d$dm[ok] == 1), wr[ok])
    p_hd / (p_h * p_d)
  }, numeric(1))
  row_hd <- pat[pat$combination == "htn + dm", ]
  expect_lt(abs(row_hd$oe_se - stats::sd(boot_oe)), 0.08)
  expect_lt(row_hd$oe_p, 0.01)

  # Independent synthetic indicators yield O/E ~ 1 and p > 0.05
  set.seed(99)
  df_ind <- data.frame(
    psu = rep(1:40, each = 50),
    stratum = rep(1:4, each = 500),
    wt = runif(2000, 0.5, 2),
    a = rbinom(2000, 1, 0.25),
    b = rbinom(2000, 1, 0.30)
  )
  des_ind <- steps_design(df_ind, weight = "wt")
  p_ind <- mm_patterns(des_ind, c("a", "b"))
  expect_true(p_ind$oe_lower <= 1 && p_ind$oe_upper >= 1)
  expect_gt(p_ind$oe_p, 0.05)
})

test_that("survey_adjusted_prevalence computes Graubard-Korn predictive margins and matches bootstrap", {
  d <- ncd_survey
  d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
  d$res <- factor(d$residence, levels = c("Rural", "Urban"))
  des <- steps_design(d, weight = "wt")

  mg <- survey_adjusted_prevalence(des, htn ~ res + age + sex, group = "res")
  expect_s3_class(mg, "surveyncd_margins")
  expect_equal(nrow(mg), 2L)
  expect_equal(mg$aPD[1], 0)
  expect_equal(mg$aPR[1], 1)
  expect_equal(mg$aPD[2], mg$estimate[2] - mg$estimate[1], tolerance = 1e-12)
  expect_equal(mg$aPR[2], mg$estimate[2] / mg$estimate[1], tolerance = 1e-12)

  # Check exact match to svypredmeans marginal point estimates
  keep <- !is.na(d$htn) & !is.na(d$res) & !is.na(d$age) & !is.na(d$sex)
  fit_man <- suppressWarnings(survey::svyglm(htn ~ res + age + sex, design = des[keep, ],
                                             family = stats::quasibinomial()))
  df_r <- d[keep, ]; df_r$res <- factor("Rural", levels = c("Rural", "Urban"))
  df_u <- d[keep, ]; df_u$res <- factor("Urban", levels = c("Rural", "Urban"))
  w_k <- d$wt[keep]
  m_r <- stats::weighted.mean(stats::predict(fit_man, newdata = df_r, type = "response"), w_k)
  m_u <- stats::weighted.mean(stats::predict(fit_man, newdata = df_u, type = "response"), w_k)
  expect_equal(mg$estimate, c(m_r, m_u), tolerance = 1e-12)

  # Verify SEs against 250-replicate Rao-Wu design bootstrap
  set.seed(403)
  rdes <- survey::as.svrepdesign(des, type = "subbootstrap", replicates = 250)
  rep_mg <- survey_adjusted_prevalence(rdes, htn ~ res + age + sex, group = "res")
  expect_equal(rep_mg$estimate, mg$estimate, tolerance = 1e-12)
  expect_lt(max(abs(rep_mg$se - mg$se)), 0.005)
  expect_lt(abs(rep_mg$aPD_se[2] - mg$aPD_se[2]), 0.005)

  p <- ggplot2::autoplot(mg)
  expect_s3_class(p, "ggplot")
})

test_that("survey_diagnostics computes exact UWE, lonely PSUs, and NCHS reliability flags", {
  d <- ncd_survey
  d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
  d$stroke <- suppressWarnings(recode_binary(d$stroke_raw, yes = 1, no = 2))
  d$age_grp <- cut(d$age, c(18, 40, 60, 100), right = FALSE)
  des <- steps_design(d, weight = "wt")

  dg <- survey_diagnostics(des, vars = c("htn", "stroke"), by = c("region", "age_grp"))
  expect_s3_class(dg, "surveyncd_diag")
  expected_uwe <- 1 + (stats::sd(d$wt) / mean(d$wt))^2
  expect_equal(dg$design_summary$uwe, expected_uwe, tolerance = 1e-12)
  expect_equal(dg$design_summary$lonely_strata, 0L)
  expect_true(all(dg$reliability$n_eff <= dg$reliability$n + 1e-8))
  expect_true(any(dg$reliability$nchs_flag == "Reliable"))
  expect_true(any(grepl("Unreliable", dg$reliability$nchs_flag)))

  # Lonely PSU detection: keep only the first PSU in stratum 1
  s1 <- d$stratum[1]
  p1 <- min(d$psu[d$stratum == s1])
  d_lone <- d[!(d$stratum == s1 & d$psu != p1), ]
  des_lone <- steps_design(d_lone, weight = "wt")
  expect_equal(survey_diagnostics(des_lone)$design_summary$lonely_strata, 1L)
})

test_that("who_anthro_ciaf, MICS flag handling, and haven_labelled stripping work seamlessly", {
  # Mock haven_labelled class without needing haven attached
  lbl_num <- structure(c(1, 2, 9, 1, 2), labels = c(Yes = 1, No = 2, DK = 9),
                       class = "haven_labelled")
  expect_warning(rc <- recode_binary(lbl_num, yes = 1, no = 2), "leaving them as NA")
  expect_equal(rc, c(1, 0, NA_real_, 1, 0))

  # MICS unscaled z-scores with 99.99 sentinel and explicit HAZFLAG column
  haz_mics <- c(-3.2, -2.1, -0.5, 99.99, -2.5)
  haz_flag <- c(0, 0, 0, 1, 1)
  cat_mics <- who_anthro_score(haz_mics, indicator = "stunting",
                               scaled_by_100 = FALSE, flag = haz_flag)
  expect_equal(as.character(cat_mics),
               c("Severe stunting", "Moderate stunting", "Normal stunting", NA, NA))

  # Svedberg / Nandy CIAF exhaustive disjoint groups
  s <- c(0, 0, 0, 1, 1, 1, 0, NA)
  w <- c(0, 1, 1, 1, 0, 0, 0, 0)
  u <- c(0, 0, 1, 1, 1, 0, 1, 0)
  cf <- who_anthro_ciaf(s, w, u)
  expect_equal(cf$ciaf, c(0, 1, 1, 1, 1, 1, 1, NA))
  expect_equal(cf$maf,  c(0, 0, 1, 1, 1, 0, 0, NA))
  expect_equal(as.character(cf$ciaf_group)[1:7], c(
    "A: No failure", "B: Wasting only", "C: Wasting & underweight",
    "D: Wasting, stunting & underweight", "E: Stunting & underweight",
    "F: Stunting only", "Y: Underweight only"
  ))
  expect_true(is.na(cf$ciaf_group[8]))

  # Integration with who_anthro_score factor outputs on child_anthro
  ca <- child_anthro
  s_ca <- who_anthro_score(ca$hw70, "stunting")
  u_ca <- who_anthro_score(ca$hw71, "underweight")
  w_ca <- who_anthro_score(ca$hw72, "wasting")
  cf_ca <- who_anthro_ciaf(s_ca, w_ca, u_ca)
  expect_true(mean(cf_ca$ciaf, na.rm = TRUE) >= mean(s_ca != "Normal stunting", na.rm = TRUE))
})
