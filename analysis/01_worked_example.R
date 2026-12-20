# Worked analysis of the simulated survey using the SurveyNCD v0.3.0 design-first API.
# Run from the package root:  Rscript analysis/01_worked_example.R
source("analysis/00_helpers.R")
source("data-raw/simulate_survey.R")
set.seed(2026)
truth <- population_truth(simulate_population(seed = 20261010))
truth_key <- c(htn = "hypertension", dm = "diabetes", arth = "arthritis", asthma = "asthma",
               angina = "angina", stroke = "stroke", dep = "depression")

# ---------------------------------------------------------------- 1. clean & score
d <- ncd_survey
items <- c(htn = "htn_raw", dm = "dm_raw", arth = "arth_raw",
           asthma = "asthma_raw", angina = "angina_raw", stroke = "stroke_raw")
for (k in names(items)) {
  d[[k]] <- suppressWarnings(recode_binary(d[[items[[k]]]], yes = 1, no = 2))
}
d$dep <- suppressWarnings(recode_binary(d$dep_raw, yes = "Yes", no = "No"))
conds <- c(names(items), "dep")
labels <- c(htn = "Hypertension", dm = "Diabetes", arth = "Arthritis",
            asthma = "Asthma", angina = "Angina / heart disease",
            stroke = "Stroke", dep = "Depression")

scored <- multimorbidity_index(d, conditions = conds, na_action = "na")
scored$age_group <- cut(scored$age, c(18, 30, 45, 60, 70), right = FALSE,
                        labels = c("18-29", "30-44", "45-59", "60-69"))
n_missing <- sum(is.na(scored$mm_n_conditions))

# ---------------------------------------------------------------- 2. design-first object
des <- steps_design(scored, weight = "wt")

# ------------------------------------------- Table: condition prevalence
prev_all <- survey_prevalence(des, conds)
cond_rows <- lapply(seq_along(conds), function(i) {
  k <- conds[i]
  r <- prev_all[prev_all$indicator == k, ]
  nv <- mean(scored[[k]], na.rm = TRUE)
  data.frame(
    Condition = labels[[k]],
    `Don't know (n)` = sum(is.na(scored[[k]])),
    `Design-based % (95% CI)` = fmt_ci(r$estimate, r$lower, r$upper),
    `Unweighted %` = pct(nv),
    `Population truth %` = pct(truth$condition_prevalence[[truth_key[[k]]]]),
    `Design effect` = round(r$deff, 2),
    check.names = FALSE
  )
})
tab_cond <- do.call(rbind, cond_rows); rownames(tab_cond) <- NULL
save_tab(tab_cond, "tab_condition_prevalence",
         "Self-reported condition prevalence in the simulated survey: design-based estimates from survey\\_prevalence() (logit 95\\% CI), unweighted percentages, true population values and Kish design effects.",
         align = "lrrrrr")

# ------------------------------------------- Table: multimorbidity & subgroups
overall <- suppressMessages(mm_prevalence(des))
groups <- list(Sex = "sex", Residence = "residence", `Wealth quintile` = "wealth_quintile",
               Region = "region")
rows <- list(data.frame(Characteristic = "All adults", Group = "", overall))
for (g in names(groups)) {
  r <- suppressMessages(mm_prevalence(des, by = groups[[g]]))
  lev <- as.character(r[[groups[[g]]]])
  if (g == "Wealth quintile") lev <- c("Q1 (poorest)", "Q2", "Q3", "Q4", "Q5 (richest)")
  rows[[g]] <- data.frame(Characteristic = g, Group = lev, r[, -1])
}
mm <- do.call(rbind, rows); rownames(mm) <- NULL
tab_mm <- data.frame(
  Characteristic = ifelse(duplicated(mm$Characteristic), "", mm$Characteristic),
  Group = mm$Group, n = mm$n,
  `Multimorbidity % (95% CI)` = fmt_ci(mm$prevalence, mm$prevalence_lower, mm$prevalence_upper),
  `Mean conditions (SE)` = sprintf("%.2f (%.3f)", mm$mean_conditions, mm$mean_conditions_se),
  check.names = FALSE)
save_tab(tab_mm, "tab_multimorbidity",
         sprintf("Design-based prevalence of multimorbidity (two or more of seven conditions) and mean condition count from mm\\_prevalence(). %d of %d respondents with any `don't know' answer were excluded. Population truth: %s\\%%, mean %.2f.", n_missing, nrow(scored), pct(truth$multimorbidity), truth$mean_conditions),
         align = "llrrr")
utils::write.csv(mm, file.path(out_dir, "tables", "mm_prevalence_raw.csv"), row.names = FALSE)

# Figure: multimorbidity by wealth quintile and residence (two-way design estimation)
by_res <- suppressMessages(mm_prevalence(des, by = c("residence", "wealth_quintile")))
by_all <- cbind(residence = "All", suppressMessages(mm_prevalence(des, by = "wealth_quintile")))
fig_df <- rbind(by_all, by_res)
fig_df$residence <- factor(fig_df$residence, c("All", "Urban", "Rural"))
p1 <- ggplot(fig_df, aes(factor(wealth_quintile), prevalence, colour = residence)) +
  geom_pointrange(aes(ymin = prevalence_lower, ymax = prevalence_upper),
                  position = position_dodge(width = 0.55), size = 0.35, linewidth = 0.6) +
  scale_colour_manual(values = unname(pal)) +
  scale_y_continuous(labels = function(x) paste0(100 * x, "%"), limits = c(0, NA)) +
  scale_x_discrete(labels = c("Q1\npoorest", "Q2", "Q3", "Q4", "Q5\nrichest")) +
  labs(x = "Wealth quintile", y = "Multimorbidity prevalence") +
  theme_paper()
save_fig(p1, "fig_mm_by_wealth")

# ------------------------------------------- Patterns, Bounds, Age Standardisation
pairs <- mm_patterns(des, conds, order = 2, top = 6)
tab_pat <- data.frame(
  Combination = pairs$combination,
  n = pairs$n,
  `Prevalence % (95% CI)` = fmt_ci(pairs$prevalence, pairs$lower, pairs$upper),
  `Expected %` = pct(pairs$expected, 2),
  `O/E ratio` = sprintf("%.2f", pairs$oe_ratio),
  check.names = FALSE
)
save_tab(tab_pat, "tab_patterns",
         "Top six self-reported condition pairs in the simulated survey from mm\\_patterns() with expected joint prevalence under independence and observed-to-expected (O/E) clustering ratios.",
         align = "lrrrr")

bounds_res <- mm_bounds(des, conds, threshold = 2)
tab_bnd <- data.frame(
  Scenario = bounds_res$scenario,
  n = bounds_res$n,
  `Prevalence % (95% CI)` = fmt_ci(bounds_res$estimate, bounds_res$lower, bounds_res$upper),
  SE = f3(bounds_res$se),
  check.names = FALSE
)
save_tab(tab_bnd, "tab_bounds",
         "Manski worst-case non-parametric bounds for missing condition answers from mm\\_bounds() (true population multimorbidity = 9.49\\%).",
         align = "lrrr")

who_std <- who_standard_population(breaks = c(18, 30, 45, 60, 70))
std_res <- mm_standardize(des, vars = c("htn", "mm_multimorbid"),
                          age_group = "age_group", standard = who_std, by = "sex")
utils::write.csv(std_res, file.path(out_dir, "tables", "sim_standardized_raw.csv"), row.names = FALSE)

# ------------------------------------------- Children: anthropometry
ch <- child_anthro
ch$stunt <- who_anthro_score(ch$hw70, "stunting")
ch$under <- who_anthro_score(ch$hw71, "underweight")
ch$waste <- who_anthro_score(ch$hw72, "wasting")
ch$stunted     <- ifelse(is.na(ch$stunt), NA_real_, as.numeric(ch$stunt %in% c("Severe stunting", "Moderate stunting")))
ch$underweight <- ifelse(is.na(ch$under), NA_real_, as.numeric(ch$under %in% c("Severe underweight", "Moderate underweight")))
ch$wasted      <- ifelse(is.na(ch$waste), NA_real_, as.numeric(ch$waste %in% c("Severe wasting", "Moderate wasting")))
cdes <- steps_design(ch, weight = "wt")

flag_codes <- function(x) sum(x %in% c(9996, 9997, 9998, 9999, 999))
implaus <- function(x, lo, hi) sum(!x %in% c(9996, 9997, 9998, 9999, 999) & (x / 100 < lo | x / 100 > hi))
anthro_row <- function(var, bin, raw, ind, lo, hi) {
  cat_tab <- svymean(stats::as.formula(paste0("~", var)), subset(cdes, !is.na(ch[[var]])), na.rm = TRUE)
  est <- as.numeric(cat_tab)
  pr <- survey_prevalence(cdes, bin)
  data.frame(Indicator = ind,
             `Flag codes (n)` = flag_codes(raw),
             `Implausible (n)` = implaus(raw, lo, hi),
             `Analysed (n)` = pr$n,
             `Severe %` = pct(est[1]), `Moderate %` = pct(est[2]),
             `Moderate or severe % (95% CI)` = fmt_ci(pr$estimate, pr$lower, pr$upper),
             check.names = FALSE)
}
tab_anthro <- rbind(
  anthro_row("stunt", "stunted", ch$hw70, "Stunting (HAZ < -2)", -6, 6),
  anthro_row("under", "underweight", ch$hw71, "Underweight (WAZ < -2)", -6, 5),
  anthro_row("waste", "wasted", ch$hw72, "Wasting (WHZ < -2)", -5, 5))
save_tab(tab_anthro, "tab_anthropometry",
         "Child undernutrition from DHS-coded z-scores using who\\_anthro\\_score() and survey\\_prevalence(): flag codes and WHO implausible values set to missing.",
         align = "lrrrrrr")

# ------------------------------------------- Concentration indices (Erreygers & Standard)
ci_specs <- c(setNames(conds, unname(labels[conds])),
              `Number of conditions` = "mm_n_conditions", `Multimorbidity` = "mm_multimorbid")
ci_rows <- lapply(names(ci_specs), function(nm) {
  v <- ci_specs[[nm]]
  tp <- if (v == "mm_n_conditions") "CI" else "erreygers"
  r <- eval(substitute(survey_concentration_index(des, outcome = V, wealth = wealth_score, type = TP),
                       list(V = as.name(v), TP = tp)))
  cbind(Outcome = nm, Group = "Adults", r)
})
child_specs <- c(Stunting = "stunted", Underweight = "underweight", Wasting = "wasted")
ci_rows <- c(ci_rows, lapply(names(child_specs), function(nm) {
  v <- child_specs[[nm]]
  r <- eval(substitute(survey_concentration_index(cdes, outcome = V, wealth = wealth_score, type = "erreygers"),
                       list(V = as.name(v))))
  cbind(Outcome = nm, Group = "Children", r)
}))
ci_all <- do.call(rbind, ci_rows)
utils::write.csv(ci_all, file.path(out_dir, "tables", "concentration_indices_raw.csv"), row.names = FALSE)

tab_ci <- data.frame(
  Outcome = ci_all$Outcome, Population = ci_all$Group,
  Index = ifelse(ci_all$Type == "erreygers", "Erreygers", "Standard"),
  `Estimate (95% CI)` = sprintf("%s (%s, %s)", f3(ci_all$Concentration_Index), f3(ci_all$Lower_CI), f3(ci_all$Upper_CI)),
  `Linearized SE` = f3(ci_all$Standard_Error),
  p = ifelse(ci_all$p_value < 0.001, "<0.001", sprintf("%.3f", ci_all$p_value)),
  n = ci_all$n, check.names = FALSE)
save_tab(tab_ci, "tab_concentration_indices",
         "Wealth-related concentration indices from survey\\_concentration\\_index() with tie-aware mid-ranks and exact linearized design-based SEs (Erreygers index for binary outcomes; standard CI for condition count).",
         align = "lllrrrr")

ci_all$Outcome <- factor(ci_all$Outcome, rev(ci_all$Outcome))
ci_all$dir <- ifelse(ci_all$Upper_CI < 0, "Pro-poor (concentrated among poorer)",
                     ifelse(ci_all$Lower_CI > 0, "Pro-rich (concentrated among richer)", "95% CI includes zero"))
p2 <- ggplot(ci_all, aes(Concentration_Index, Outcome, colour = dir)) +
  geom_vline(xintercept = 0, colour = ink[["secondary"]], linewidth = 0.4) +
  geom_pointrange(aes(xmin = Lower_CI, xmax = Upper_CI), size = 0.3, linewidth = 0.6) +
  facet_grid(Group ~ ., scales = "free_y", space = "free_y") +
  scale_colour_manual(values = c("Pro-poor (concentrated among poorer)" = pal[["orange"]],
                                 "Pro-rich (concentrated among richer)" = pal[["blue"]],
                                 "95% CI includes zero" = ink[["secondary"]])) +
  labs(x = "Concentration index (Erreygers for binary; standard for count; 95% design CI)", y = NULL) +
  guides(colour = guide_legend(nrow = 2)) +
  theme_paper()
save_fig(p2, "fig_concentration_indices", height = 4.6)

# ------------------------------------------- Dataset description (all 3 package datasets)
data("nhanes_ncd", package = "SurveyNCD")
desc <- data.frame(
  Dataset = c("ncd_survey (synthetic adults)", "child_anthro (synthetic under-5)", "nhanes_ncd (real CDC NHANES 2017-18)"),
  Rows = c(nrow(ncd_survey), nrow(child_anthro), nrow(nhanes_ncd)),
  Strata = c(length(unique(ncd_survey$stratum)), length(unique(child_anthro$stratum)), length(unique(nhanes_ncd$sdmvstra))),
  PSUs = c(length(unique(ncd_survey$psu)), length(unique(child_anthro$psu)), length(unique(nhanes_ncd$sdmvstra)) * 2L),
  `Weight ratio (max/min)` = c(
    sprintf("%.1f", max(ncd_survey$wt) / min(ncd_survey$wt)),
    sprintf("%.1f", max(child_anthro$wt) / min(child_anthro$wt)),
    sprintf("%.1f", max(nhanes_ncd$wtint2yr) / min(nhanes_ncd$wtint2yr))
  ),
  check.names = FALSE
)
save_tab(desc, "tab_dataset", "Datasets shipped with SurveyNCD v0.3.0: two synthetic datasets drawn from a known population and one real public-domain U.S. NHANES 2017-2018 extract.", align = "lrrrr")

writeLines(capture.output(sessionInfo()), file.path(out_dir, "sessionInfo_worked_example.txt"))
message("Worked example done.")
