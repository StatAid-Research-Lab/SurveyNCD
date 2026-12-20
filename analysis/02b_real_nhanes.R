# Real-world complex survey benchmark: U.S. CDC NHANES 2017-2018 (nhanes_ncd).
# Demonstrates recoding 1/2/3/9 questionnaire codes, multimorbidity patterns,
# missingness bounds, WHO direct age standardisation, tie-invariant inequality
# on top-coded poverty-income ratio (838 exact ties at pir = 5.00), and
# design-based concentration-index factor decomposition.
# Run from the package root:  Rscript analysis/02b_real_nhanes.R
source("analysis/00_helpers.R")
data("nhanes_ncd", package = "SurveyNCD")

d <- nhanes_ncd
d$htn    <- suppressWarnings(recode_binary(d$htn_raw,    yes = 1, no = 2))
d$dm     <- suppressWarnings(recode_binary(d$dm_raw,     yes = 1, no = c(2, 3)))
d$arth   <- suppressWarnings(recode_binary(d$arth_raw,   yes = 1, no = 2))
d$asthma <- suppressWarnings(recode_binary(d$asthma_raw, yes = 1, no = 2))
d$chd    <- suppressWarnings(recode_binary(d$chd_raw,    yes = 1, no = 2))
d$angina <- suppressWarnings(recode_binary(d$angina_raw, yes = 1, no = 2))
d$stroke <- suppressWarnings(recode_binary(d$stroke_raw, yes = 1, no = 2))
d$copd   <- suppressWarnings(recode_binary(d$copd_raw,   yes = 1, no = 2))

conds <- c("htn", "dm", "arth", "asthma", "chd", "angina", "stroke", "copd")
labels <- c(
  htn = "Hypertension", dm = "Diabetes (strict)", arth = "Arthritis",
  asthma = "Asthma", chd = "Coronary heart disease",
  angina = "Angina", stroke = "Stroke", copd = "COPD",
  mm_multimorbid = "Multimorbidity (>= 2)"
)

d <- multimorbidity_index(d, conditions = conds, na_action = "na")
d$age_group <- cut(d$age, c(20, 40, 60, 85), right = FALSE,
                   labels = c("20-39", "40-59", "60+"))

des <- steps_design(d, psu = "sdmvpsu", strata = "sdmvstra", weight = "wtint2yr")

# ------------------------------------------- Crude + WHO age-standardised prevalence
who_us <- who_standard_population(breaks = c(20, 40, 60, 85),
                                  labels = c("20-39", "40-59", "60+"))
prev_nh <- survey_prevalence(des, c(conds, "mm_multimorbid"))
std_nh  <- mm_standardize(des, vars = c(conds, "mm_multimorbid"),
                          age_group = "age_group", standard = who_us)
ci_nh_list <- lapply(c(conds, "mm_multimorbid"), function(v) {
  r <- eval(substitute(survey_concentration_index(des, outcome = V, wealth = pir, type = "erreygers"),
                       list(V = as.name(v))))
  cbind(indicator = v, r)
})
ci_nh <- do.call(rbind, ci_nh_list)

tab_nh <- data.frame(
  Condition = unname(labels[prev_nh$indicator]),
  `Crude % (95% CI)` = fmt_ci(prev_nh$estimate, prev_nh$lower, prev_nh$upper),
  `WHO age-std % (95% CI)` = fmt_ci(std_nh$standardized, std_nh$lower, std_nh$upper),
  DEFF = sprintf("%.2f", prev_nh$deff),
  `Erreygers CI (SE)` = sprintf("%s (%s)", f3(ci_nh$Concentration_Index), f3(ci_nh$Standard_Error)),
  check.names = FALSE
)
save_tab(tab_nh, "tab_nhanes_summary",
         "U.S. NHANES 2017-2018 adults (n = 5,569; 15 strata, 30 PSUs, 15 design degrees of freedom): crude and WHO age-standardised prevalence, Kish design effect (DEFF), and Erreygers income-related concentration index (ranking: poverty-income ratio pir, 838 tied values at 5.00).",
         align = "lrrrr")

# ------------------------------------------- Patterns & Bounds on NHANES
pat_nh <- mm_patterns(des, conds, order = 2, top = 5)
tab_nh_pat <- data.frame(
  Pair = pat_nh$combination,
  `Prevalence % (95% CI)` = fmt_ci(pat_nh$prevalence, pat_nh$lower, pat_nh$upper),
  `Expected %` = pct(pat_nh$expected, 2),
  `O/E ratio` = sprintf("%.2f", pat_nh$oe_ratio),
  check.names = FALSE
)
save_tab(tab_nh_pat, "tab_nhanes_patterns",
         "Top five chronic condition pairs in NHANES 2017-2018 with observed-to-expected clustering ratios from mm\\_patterns().",
         align = "lrrr")

bnd_nh <- mm_bounds(des, conds, threshold = 2)
utils::write.csv(bnd_nh, file.path(out_dir, "tables", "nhanes_bounds_raw.csv"), row.names = FALSE)

# ------------------------------------------- Decomposition of Erreygers diabetes inequality
dec_nh <- survey_concentration_decomposition(
  des, dm ~ age + sex + race_eth + pir, wealth = pir, type = "erreygers"
)
utils::write.csv(dec_nh, file.path(out_dir, "tables", "nhanes_decomp_raw.csv"), row.names = FALSE)

term_labs <- c(
  age = "Age (years)",
  sexMale = "Sex: Male (vs. Female)",
  `race_ethOther Hispanic` = "Other Hispanic (vs. Mexican Am.)",
  `race_ethNon-Hispanic White` = "Non-Hispanic White",
  `race_ethNon-Hispanic Black` = "Non-Hispanic Black",
  `race_ethNon-Hispanic Asian` = "Non-Hispanic Asian",
  `race_ethOther / Multi-racial` = "Other / Multi-racial",
  pir = "Poverty-income ratio (pir)",
  Residual = "Residual"
)
tab_dec <- data.frame(
  Determinant = ifelse(dec_nh$term %in% names(term_labs), unname(term_labs[dec_nh$term]), dec_nh$term),
  `Slope (beta)` = ifelse(is.na(dec_nh$beta), "-", sprintf("%.4f", dec_nh$beta)),
  `Factor CI` = ifelse(is.na(dec_nh$factor_ci), "-", f3(dec_nh$factor_ci)),
  `Contribution (95% CI)` = sprintf("%s (%s, %s)", f3(dec_nh$contribution), f3(dec_nh$lower), f3(dec_nh$upper)),
  `Design SE` = f3(dec_nh$se),
  check.names = FALSE
)
save_tab(tab_dec, "tab_nhanes_decomp",
         sprintf("Factor decomposition of Erreygers income-related diabetes inequality in NHANES 2017-2018 (overall Erreygers = %.4f, SE = %.4f, n = %d). Direct income inequality (-0.035) and age confounding (+0.028) cancel in the unadjusted marginal index.", attr(dec_nh, "overall_ci"), attr(dec_nh, "overall_se"), attr(dec_nh, "n")),
         align = "lrrrr")

# Figure: Decomposition plot
dec_plot_df <- as.data.frame(dec_nh)
dec_plot_df$Label <- tab_dec$Determinant
dec_plot_df$Label <- factor(dec_plot_df$Label, rev(dec_plot_df$Label))
dec_plot_df$dir <- ifelse(dec_plot_df$upper < 0, "Pro-poor contribution",
                          ifelse(dec_plot_df$lower > 0, "Pro-rich contribution", "95% CI includes zero"))
p_dec <- ggplot(dec_plot_df, aes(contribution, Label, colour = dir)) +
  geom_vline(xintercept = 0, colour = ink[["secondary"]], linewidth = 0.4, linetype = "dashed") +
  geom_pointrange(aes(xmin = lower, xmax = upper), size = 0.32, linewidth = 0.65) +
  scale_colour_manual(values = c("Pro-poor contribution" = pal[["orange"]],
                                 "Pro-rich contribution" = pal[["blue"]],
                                 "95% CI includes zero" = ink[["secondary"]])) +
  labs(x = "Contribution to Erreygers diabetes concentration index (95% design CI)", y = NULL) +
  theme_paper()
save_fig(p_dec, "fig_nhanes_decomp", height = 3.9)

message("Real-data NHANES benchmark done.")
