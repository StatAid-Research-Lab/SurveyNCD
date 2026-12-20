# Official national survey benchmark & v0.4.0 complex-design showcase.
# Uses local restricted DHS/MICS microdata when present (never bundled in the
# CRAN tarball or repository) and saves ONLY aggregated summary tables and
# figures to analysis/output/ and rjournal/.
# Run from the package root:  Rscript analysis/05_official_surveys_benchmark.R

source("analysis/00_helpers.R")
library(dplyr)

# Set SURVEYNCD_BDHS_PATH and SURVEYNCD_MICS_PATH in your session or .Renviron
# to point to your authorized local copies of BDPR81FL.DTA and ch.sav.
bdhs_path <- Sys.getenv("SURVEYNCD_BDHS_PATH", "")
mics_path <- Sys.getenv("SURVEYNCD_MICS_PATH", "")

if (requireNamespace("haven", quietly = TRUE) &&
    nzchar(bdhs_path) && file.exists(bdhs_path) &&
    nzchar(mics_path) && file.exists(mics_path)) {

# ==============================================================================
# 1. BDHS 2022 Adult Biomarker Validation (Tables 14.3 & 14.6 of Official Report)
# ==============================================================================
message("Loading BDHS 2022 BDPR81FL.DTA...")
pr <- haven::read_dta(
  bdhs_path,
  col_select = any_of(c(
    "hv005", "hv021", "hv022", "hv024", "hv025", "hv104", "hv105",
    "hv270", "hv271", "wbp19", "wbp26", "mbp19", "mbp26",
    "sb240", "sb267g", "sb340", "sb367g"
  ))
)

pr$age <- as.numeric(pr$hv105)
pr$adult <- pr$age >= 18
pr$sex <- factor(as.numeric(pr$hv104), levels = c(1, 2), labels = c("Men", "Women"))
pr$residence <- factor(as.numeric(pr$hv025), levels = c(1, 2), labels = c("Urban", "Rural"))
pr$division <- factor(as.numeric(pr$hv024), levels = 1:8, labels = c(
  "Barishal", "Chattogram", "Dhaka", "Khulna", "Mymensingh", "Rajshahi", "Rangpur", "Sylhet"
))
pr$wealth_q <- factor(as.numeric(pr$hv270), levels = 1:5, labels = c(
  "Lowest", "Second", "Middle", "Fourth", "Highest"
))
pr$wealth_score <- as.numeric(pr$hv271) / 1e5
pr$age_group <- cut(
  pr$age, breaks = c(17, 34, 49, 64, 120),
  labels = c("18-34", "35-49", "50-64", "65+"), right = TRUE
)

# Hypertension using official DHS final BP classification (wbp26/mbp26 >= 3 or med == 1)
# Demonstrate recode_binary() natively on haven_labelled vectors
med_w <- suppressWarnings(recode_binary(pr$wbp19, yes = 1, no = 0))
med_m <- suppressWarnings(recode_binary(pr$mbp19, yes = 1, no = 0))
med_bp <- ifelse(as.numeric(pr$hv104) == 2, !is.na(med_w) & med_w == 1, !is.na(med_m) & med_m == 1)
bp_cat <- ifelse(as.numeric(pr$hv104) == 2, as.numeric(pr$wbp26), as.numeric(pr$mbp26))
pr$htn <- ifelse(pr$adult & (!is.na(bp_cat) | med_bp), as.integer((!is.na(bp_cat) & bp_cat >= 3) | med_bp), NA_integer_)

# Fasting plasma glucose >= 7.0 mmol/L or currently taking diabetes medication
med_dm_w <- suppressWarnings(recode_binary(pr$sb240, yes = 1, no = 0))
med_dm_m <- suppressWarnings(recode_binary(pr$sb340, yes = 1, no = 0))
med_dm <- ifelse(as.numeric(pr$hv104) == 2, !is.na(med_dm_w) & med_dm_w == 1, !is.na(med_dm_m) & med_dm_m == 1)
fbg <- ifelse(as.numeric(pr$hv104) == 2, as.numeric(pr$sb267g), as.numeric(pr$sb367g))
fbg <- ifelse(!is.na(fbg) & fbg > 0 & fbg < 90, fbg, NA_real_)
# Follow BDHS Table 14.6.1/14.6.2 denominator (adults with valid measured FPG)
pr$dm <- ifelse(pr$adult & !is.na(fbg), as.integer(fbg >= 7.0 | med_dm), NA_integer_)

# Construct full-household design without dropping rows pre-design (domain estimation)
des_bdhs <- dhs_design(pr, psu = "hv021", strata = "hv022", weight = "hv005")

bdhs_htn_sex <- survey_prevalence(des_bdhs, "htn", by = "sex")
bdhs_dm_sex  <- survey_prevalence(des_bdhs, "dm",  by = "sex")
bdhs_htn_all <- survey_prevalence(des_bdhs, "htn")
bdhs_dm_all  <- survey_prevalence(des_bdhs, "dm")

# Weighted counts matching DHS report tables
wt_b <- weights(des_bdhs)
wtN_htn_w <- sum(wt_b[!is.na(pr$htn) & pr$sex == "Women"])
wtN_htn_m <- sum(wt_b[!is.na(pr$htn) & pr$sex == "Men"])
wtN_dm_w  <- sum(wt_b[!is.na(pr$dm)  & pr$sex == "Women"])
wtN_dm_m  <- sum(wt_b[!is.na(pr$dm)  & pr$sex == "Men"])

# v0.4.0 showcases on BDHS 2022
bdhs_diff_res <- survey_concentration_diff(
  des_bdhs, htn, wealth_score, by = "residence", ref = "Rural", type = "erreygers"
)
bdhs_diff_dm_sex <- survey_concentration_diff(
  des_bdhs, dm, wealth_score, by = "sex", ref = "Men", type = "erreygers"
)
bdhs_pat <- mm_patterns(des_bdhs, c("htn", "dm"), order = 2)
bdhs_dm_margins <- survey_adjusted_prevalence(
  des_bdhs, dm ~ wealth_q + age_group + sex + residence, group = "wealth_q", ref = "Lowest"
)
bdhs_diag <- survey_diagnostics(des_bdhs, vars = c("htn", "dm"), by = "division")

# ==============================================================================
# 2. MICS7 Bangladesh 2025 Child Malnutrition Validation (Table TC.8.1)
# ==============================================================================
message("Loading MICS7 2025 ch.sav...")
ch <- haven::read_spss(
  mics_path,
  col_select = any_of(c(
    "HH1", "stratum", "chweight", "HAZ2", "WAZ2", "WHZ2",
    "HAZFLAG", "WAZFLAG", "WHZFLAG", "windex5", "wscore", "HH6", "HH7", "HL4", "CAGE"
  ))
)

# Direct MICS support in who_anthro_score() + who_anthro_ciaf() (zero manual ifelse loops!)
haz_cat <- who_anthro_score(ch$HAZ2, "stunting",    scaled_by_100 = FALSE, flag = ch$HAZFLAG)
waz_cat <- who_anthro_score(ch$WAZ2, "underweight", scaled_by_100 = FALSE, flag = ch$WAZFLAG)
whz_cat <- who_anthro_score(ch$WHZ2, "wasting",     scaled_by_100 = FALSE, flag = ch$WHZFLAG)

ch$stunting    <- ifelse(is.na(haz_cat), NA_real_, as.numeric(haz_cat != "Normal stunting"))
ch$underweight <- ifelse(is.na(waz_cat), NA_real_, as.numeric(waz_cat != "Normal underweight"))
ch$wasting     <- ifelse(is.na(whz_cat), NA_real_, as.numeric(whz_cat != "Normal wasting"))
ciaf_df <- who_anthro_ciaf(haz_cat, whz_cat, waz_cat)
ch$ciaf <- ciaf_df$ciaf
ch$maf  <- ciaf_df$maf

ch$sex <- factor(as.numeric(ch$HL4), levels = c(1, 2), labels = c("Male", "Female"))
ch$residence <- factor(as.numeric(ch$HH6), levels = c(1, 2), labels = c("Urban", "Rural"))
ch$division <- factor(
  as.numeric(ch$HH7),
  levels = c(10, 20, 30, 40, 45, 50, 55, 60),
  labels = c("Barishal", "Chattogram", "Dhaka", "Khulna", "Mymensingh", "Rajshahi", "Rangpur", "Sylhet")
)
ch$wealth_q <- factor(as.numeric(ch$windex5), levels = 1:5,
                      labels = c("Poorest", "Second", "Middle", "Fourth", "Richest"))
ch$age_grp <- cut(as.numeric(ch$CAGE), breaks = c(-1, 5, 11, 23, 35, 47, 59),
                  labels = c("0-5m", "6-11m", "12-23m", "24-35m", "36-47m", "48-59m"), right = TRUE)
ch$wscore <- as.numeric(ch$wscore)

des_mics <- mics_design(ch, weight = "chweight", psu = "HH1", strata = "stratum")

mics_all <- survey_prevalence(des_mics, c("stunting", "underweight", "wasting", "ciaf", "maf"))
mics_st_wq <- survey_prevalence(des_mics, "stunting", by = "wealth_q")
mics_st_sex <- survey_prevalence(des_mics, "stunting", by = "sex")
wt_m <- weights(des_mics)
wtN_mics_haz <- sum(wt_m[!is.na(des_mics$variables$stunting)])

# v0.4.0 showcases on MICS7 2025
mics_diff_res <- survey_concentration_diff(
  des_mics, stunting, wscore, by = "residence", ref = "Rural", type = "erreygers"
)
mics_diff_out <- survey_concentration_diff(
  des_mics, stunting, wscore, outcome2 = wasting, type = "erreygers"
)
mics_ciaf_margins <- survey_adjusted_prevalence(
  des_mics, ciaf ~ wealth_q + residence + sex + age_grp, group = "wealth_q", ref = "Poorest"
)
mics_diag <- survey_diagnostics(des_mics, vars = c("stunting", "ciaf"), by = "division")

# ==============================================================================
# 3. Export Official Parity Table & v0.4.0 Feature Showcase Table
# ==============================================================================
tab_parity <- data.frame(
  Survey = c(
    "BDHS 2022 (Adults 18+)", "BDHS 2022 (Adults 18+)",
    "BDHS 2022 (Adults 18+)", "BDHS 2022 (Adults 18+)",
    "MICS7 2025 (Children 0-59m)", "MICS7 2025 (Children 0-59m)",
    "MICS7 2025 (Children 0-59m)", "MICS7 2025 (Children 0-59m)",
    "MICS7 2025 (Children 0-59m)",
    "WHO STEPS 2018 (Adults 18-69)*", "WHO STEPS 2018 (Adults 18-69)*"
  ),
  Indicator = c(
    "Hypertension: Women", "Hypertension: Men",
    "Diabetes (FPG >= 7.0 or med): Women", "Diabetes (FPG >= 7.0 or med): Men",
    "Stunting (HAZ < -2)", "Underweight (WAZ < -2)", "Wasting (WHZ < -2)",
    "Stunting: Poorest quintile", "Stunting: Richest quintile",
    "Hypertension (STEPS Women vs Men)", "Diabetes / Raised glucose"
  ),
  `Official report` = c(
    "23.3% (7,724)", "16.9% (6,242)", "16.8% (7,533)", "15.3% (6,082)",
    "24.0% (22,274)", "23.0% (22,530)", "12.9% (22,247)", "32.3% (4,461)", "16.1% (4,323)",
    "24.1% / 17.9%", "8.3% (overall)"
  ),
  `SurveyNCD % (95% CI)` = c(
    fmt_ci(bdhs_htn_sex$estimate[bdhs_htn_sex$sex == "Women"],
           bdhs_htn_sex$lower[bdhs_htn_sex$sex == "Women"],
           bdhs_htn_sex$upper[bdhs_htn_sex$sex == "Women"]),
    fmt_ci(bdhs_htn_sex$estimate[bdhs_htn_sex$sex == "Men"],
           bdhs_htn_sex$lower[bdhs_htn_sex$sex == "Men"],
           bdhs_htn_sex$upper[bdhs_htn_sex$sex == "Men"]),
    fmt_ci(bdhs_dm_sex$estimate[bdhs_dm_sex$sex == "Women"],
           bdhs_dm_sex$lower[bdhs_dm_sex$sex == "Women"],
           bdhs_dm_sex$upper[bdhs_dm_sex$sex == "Women"]),
    fmt_ci(bdhs_dm_sex$estimate[bdhs_dm_sex$sex == "Men"],
           bdhs_dm_sex$lower[bdhs_dm_sex$sex == "Men"],
           bdhs_dm_sex$upper[bdhs_dm_sex$sex == "Men"]),
    fmt_ci(mics_all$estimate[mics_all$indicator == "stunting"],
           mics_all$lower[mics_all$indicator == "stunting"],
           mics_all$upper[mics_all$indicator == "stunting"]),
    fmt_ci(mics_all$estimate[mics_all$indicator == "underweight"],
           mics_all$lower[mics_all$indicator == "underweight"],
           mics_all$upper[mics_all$indicator == "underweight"]),
    fmt_ci(mics_all$estimate[mics_all$indicator == "wasting"],
           mics_all$lower[mics_all$indicator == "wasting"],
           mics_all$upper[mics_all$indicator == "wasting"]),
    fmt_ci(mics_st_wq$estimate[mics_st_wq$wealth_q == "Poorest"],
           mics_st_wq$lower[mics_st_wq$wealth_q == "Poorest"],
           mics_st_wq$upper[mics_st_wq$wealth_q == "Poorest"]),
    fmt_ci(mics_st_wq$estimate[mics_st_wq$wealth_q == "Richest"],
           mics_st_wq$lower[mics_st_wq$wealth_q == "Richest"],
           mics_st_wq$upper[mics_st_wq$wealth_q == "Richest"]),
    "Triangulation only", "Triangulation only"
  ),
  `Weighted N (DEFF)` = c(
    sprintf("%s (%.2f)", format(round(wtN_htn_w), big.mark = ","), bdhs_htn_sex$deff[bdhs_htn_sex$sex == "Women"]),
    sprintf("%s (%.2f)", format(round(wtN_htn_m), big.mark = ","), bdhs_htn_sex$deff[bdhs_htn_sex$sex == "Men"]),
    sprintf("%s (%.2f)", format(round(wtN_dm_w), big.mark = ","), bdhs_dm_sex$deff[bdhs_dm_sex$sex == "Women"]),
    sprintf("%s (%.2f)", format(round(wtN_dm_m), big.mark = ","), bdhs_dm_sex$deff[bdhs_dm_sex$sex == "Men"]),
    sprintf("%s (%.2f)", format(round(wtN_mics_haz), big.mark = ","), mics_all$deff[mics_all$indicator == "stunting"]),
    sprintf("%s (%.2f)", format(round(sum(wt_m[!is.na(des_mics$variables$underweight)])), big.mark = ","), mics_all$deff[mics_all$indicator == "underweight"]),
    sprintf("%s (%.2f)", format(round(sum(wt_m[!is.na(des_mics$variables$wasting)])), big.mark = ","), mics_all$deff[mics_all$indicator == "wasting"]),
    sprintf("%s (%.2f)", format(round(sum(wt_m[!is.na(des_mics$variables$stunting) & des_mics$variables$wealth_q == "Poorest"])), big.mark = ","), mics_st_wq$deff[mics_st_wq$wealth_q == "Poorest"]),
    sprintf("%s (%.2f)", format(round(sum(wt_m[!is.na(des_mics$variables$stunting) & des_mics$variables$wealth_q == "Richest"])), big.mark = ","), mics_st_wq$deff[mics_st_wq$wealth_q == "Richest"]),
    "n = 8,019 (Table NCD.10.1)", "n = 7,056 (Table NCD.11.1)"
  ),
  check.names = FALSE
)
save_tab(tab_parity, "tab_official_parity",
         "Official published report benchmarks vs. SurveyNCD replications across BDHS 2022 (BDPR81FL.DTA), MICS7 2025 (ch.sav), and WHO STEPS 2018 (Tables NCD.10.1 & NCD.11.1).* WHO STEPS 2018 figures are published summary benchmarks (raised BP/glucose or medication, adults 18-69) used for cross-survey triangulation rather than raw microdata.",
         align = "llrrr")

# Also run NHANES v0.4.0 showcase cleanly to combine across BDHS, MICS7, NHANES
data("nhanes_ncd", package = "SurveyNCD")
nh <- nhanes_ncd
nh$htn <- suppressWarnings(recode_binary(nh$htn_raw, yes = 1, no = 2))
nh$dm  <- suppressWarnings(recode_binary(nh$dm_raw, yes = 1, no = c(2, 3)))
des_nh <- steps_design(nh, psu = "sdmvpsu", strata = "sdmvstra", weight = "wtint2yr")
nh_diff_sex <- survey_concentration_diff(des_nh, dm, pir, by = "sex", ref = "Female", type = "erreygers")
nh_pat <- mm_patterns(des_nh, c("htn", "dm"), order = 2)
nh_diag <- survey_diagnostics(des_nh, vars = c("htn", "dm"), by = "race_eth")

# Save clean raw outputs for figures & manuscript narrative
utils::write.csv(bdhs_dm_margins, file.path(out_dir, "tables", "bdhs_dm_margins_raw.csv"), row.names = FALSE)
utils::write.csv(mics_ciaf_margins, file.path(out_dir, "tables", "mics_ciaf_margins_raw.csv"), row.names = FALSE)
utils::write.csv(rbind(
  cbind(survey = "BDHS 2022", bdhs_diff_res),
  cbind(survey = "BDHS 2022", bdhs_diff_dm_sex),
  cbind(survey = "MICS7 2025", mics_diff_res),
  cbind(survey = "MICS7 2025", mics_diff_out),
  cbind(survey = "NHANES 2017-18", nh_diff_sex)
), file.path(out_dir, "tables", "official_ci_diffs_raw.csv"), row.names = FALSE)
utils::write.csv(rbind(
  cbind(survey = "BDHS 2022", bdhs_pat),
  cbind(survey = "NHANES 2017-18", nh_pat)
), file.path(out_dir, "tables", "official_patterns_raw.csv"), row.names = FALSE)

# Summary table showcasing all new v0.4.0 functions on real BDHS, MICS7 & NHANES data
tab_v040 <- data.frame(
  Dataset = c(
    "BDHS 2022 (n = 13,848 BP / 13,550 FBG)",
    "BDHS 2022",
    "BDHS 2022",
    "BDHS 2022",
    "MICS7 2025 (n = 22,188 complete CIAF)",
    "MICS7 2025",
    "MICS7 2025",
    "NHANES 2017-18 (n = 5,569)"
  ),
  Analysis = c(
    "survey_concentration_diff(): HTN Urban - Rural (EI)",
    "mm_patterns(): Comorbid HTN + DM clustering (O/E)",
    "survey_adjusted_prevalence(): DM Highest vs Lowest aPR",
    "survey_diagnostics(): Kish UWE & NCHS division audit",
    "who_anthro_ciaf(): Overall CIAF & MAF (>= 2)",
    "survey_concentration_diff(): Stunting Urban - Rural (EI)",
    "survey_adjusted_prevalence(): CIAF Richest vs Poorest aPR",
    "mm_patterns() & survey_diagnostics(): HTN + DM O/E & UWE"
  ),
  Result = c(
    sprintf("diff = %+.3f (%.3f, %.3f), p = %s",
            bdhs_diff_res$diff, bdhs_diff_res$lower, bdhs_diff_res$upper,
            format.pval(bdhs_diff_res$p_value, digits = 3, eps = 1e-4)),
    sprintf("O/E = %.2f (%.2f, %.2f), p = %s",
            bdhs_pat$oe_ratio[1], bdhs_pat$oe_lower[1], bdhs_pat$oe_upper[1],
            format.pval(bdhs_pat$oe_p[1], digits = 3, eps = 1e-4)),
    sprintf("aPR = %.2f (%.2f, %.2f), aPD = %+.1f pp",
            bdhs_dm_margins$aPR[5], bdhs_dm_margins$aPR_lower[5], bdhs_dm_margins$aPR_upper[5],
            bdhs_dm_margins$aPD[5] * 100),
    sprintf("UWE = %.2f, df = %.0f; %d/%d reliable cells",
            bdhs_diag$design_summary$uwe, bdhs_diag$design_summary$degf,
            sum(bdhs_diag$reliability$nchs_flag == "Reliable"), nrow(bdhs_diag$reliability)),
    sprintf("CIAF = %.1f%% (%.1f-%.1f%%), MAF = %.1f%%",
            mics_all$estimate[mics_all$indicator == "ciaf"] * 100,
            mics_all$lower[mics_all$indicator == "ciaf"] * 100,
            mics_all$upper[mics_all$indicator == "ciaf"] * 100,
            mics_all$estimate[mics_all$indicator == "maf"] * 100),
    sprintf("diff = %+.3f (%.3f, %.3f), p = %s",
            mics_diff_res$diff, mics_diff_res$lower, mics_diff_res$upper,
            format.pval(mics_diff_res$p_value, digits = 3, eps = 1e-4)),
    sprintf("aPR = %.2f (%.2f, %.2f), aPD = %+.1f pp",
            mics_ciaf_margins$aPR[5], mics_ciaf_margins$aPR_lower[5], mics_ciaf_margins$aPR_upper[5],
            mics_ciaf_margins$aPD[5] * 100),
    sprintf("O/E = %.2f (%.2f, %.2f); UWE = %.2f (%d/%d reliable)",
            nh_pat$oe_ratio[1], nh_pat$oe_lower[1], nh_pat$oe_upper[1],
            nh_diag$design_summary$uwe,
            sum(nh_diag$reliability$nchs_flag == "Reliable"), nrow(nh_diag$reliability))
  ),
  check.names = FALSE
)
save_tab(tab_v040, "tab_v040_real_features",
         "Empirical demonstration of new v0.4.0 SurveyNCD estimators across BDHS 2022, MICS7 2025, and U.S. CDC NHANES 2017-2018.",
         align = "lll")

# Figure: Adjusted prevalence margins & official concordance across BDHS 2022 and MICS7 2025
mg_plot <- rbind(
  transform(bdhs_dm_margins,
            panel = "BDHS 2022: Adult Diabetes\n(adjusted for age, sex, residence)",
            group = factor(group, levels = bdhs_dm_margins$group)),
  transform(mics_ciaf_margins,
            panel = "MICS7 2025: Child CIAF\n(adjusted for age, sex, residence)",
            group = factor(group, levels = mics_ciaf_margins$group))
)
mg_plot$x_idx <- c(1:5, 1:5)
p_mg <- ggplot(mg_plot, aes(x = factor(x_idx, labels = c("Q1\nPoorest", "Q2", "Q3", "Q4", "Q5\nRichest")),
                            y = estimate, colour = panel, group = panel)) +
  geom_line(linewidth = 0.7) +
  geom_pointrange(aes(ymin = lower, ymax = upper), size = 0.35, linewidth = 0.65) +
  facet_wrap(~panel, scales = "free_y") +
  scale_colour_manual(values = c(pal[["blue"]], pal[["orange"]])) +
  scale_y_continuous(labels = function(z) sprintf("%.0f%%", z * 100)) +
  labs(x = "Household wealth quintile", y = "Model-adjusted prevalence (95% design CI)") +
  theme_paper() +
  theme(legend.position = "none")
save_fig(p_mg, "fig_official_margins", height = 3.4)

message("Official surveys benchmark done.")
} else {
  message("Local BDHS/MICS files or haven package unavailable; skipping private microdata validation.")
}
