# Monte Carlo study: repeated samples from the known simulated population.
# Evaluates SurveyNCD v0.3.0 (exact influence-function linearized SE + design
# t degrees of freedom) against weights-only and unweighted iid analyses.
# Run from the package root:  Rscript analysis/03_simulation_study.R [reps]
source("analysis/00_helpers.R")
source("data-raw/simulate_survey.R")

args <- commandArgs(trailingOnly = TRUE)
REPS <- if (length(args)) as.integer(args[1]) else 1000L
cache <- file.path(out_dir, sprintf("simulation_results_v030_%d.rds", REPS))

pop   <- simulate_population(seed = 20261010)
truth <- population_truth(pop)

# True diabetes Erreygers CI and stunting standard CI in the finite population (mid-ranks)
ad <- pop$households; oa <- order(ad$wealth_score); ya <- ad$diabetes[oa]
rla <- rle(ad$wealth_score[oa]); ends_a <- cumsum(rla$lengths); lo_a <- c(0, ends_a[-length(ends_a)])
Ra <- rep((lo_a + ends_a) / (2 * length(ya)), rla$lengths)
truth$ci_erreygers_dm <- 4 * (2 * mean((ya - mean(ya)) * (Ra - 0.5)))

ch <- pop$children; o <- order(ch$wealth_score); y <- as.numeric(ch$haz[o] < -2)
rlc <- rle(ch$wealth_score[o]); ends_c <- cumsum(rlc$lengths); lo_c <- c(0, ends_c[-length(ends_c)])
R <- rep((lo_c + ends_c) / (2 * length(y)), rlc$lengths)
truth$ci_stunting <- 2 / mean(y) * mean((y - mean(y)) * (R - 0.5))

one_rep <- function(i) {
  hh <- draw_sample(pop, seed = 10000 + i)
  dd <- make_public_datasets(pop, hh, seed = 20000 + i)
  a <- dd$ncd_survey; k <- dd$child_anthro
  for (v in c("htn_raw", "dm_raw", "arth_raw", "asthma_raw", "angina_raw", "stroke_raw"))
    a[[sub("_raw", "", v)]] <- suppressWarnings(recode_binary(a[[v]], yes = 1, no = 2))
  a$dep <- suppressWarnings(recode_binary(a$dep_raw, yes = "Yes", no = "No"))
  sc <- multimorbidity_index(a, c("htn", "dm", "arth", "asthma", "angina", "stroke", "dep"), na_action = "na")
  sc$one <- 1
  st <- who_anthro_score(k$hw70, "stunting")
  k$stunted <- ifelse(is.na(st), NA_real_, as.numeric(st %in% c("Severe stunting", "Moderate stunting")))
  k$one <- 1

  mk <- function(dat, m) switch(m,
    design       = svydesign(ids = ~psu, strata = ~stratum, weights = ~wt, data = dat, nest = TRUE),
    weights_only = svydesign(ids = ~1, weights = ~wt, data = dat),
    naive        = svydesign(ids = ~1, weights = ~one, data = dat))

  out <- list()
  for (m in c("design", "weights_only", "naive")) {
    ad_des <- mk(sc, m)
    kd_des <- mk(k, m)
    p  <- suppressMessages(mm_prevalence(ad_des))
    cM <- survey_concentration_index(ad_des, outcome = mm_n_conditions, wealth = wealth_score,
                                     type = "CI", se_method = "linearized")
    cD <- survey_concentration_index(ad_des, outcome = dm, wealth = wealth_score,
                                     type = "erreygers", se_method = "linearized")
    sp <- survey_prevalence(kd_des, "stunted")
    cK <- survey_concentration_index(kd_des, outcome = stunted, wealth = wealth_score,
                                     type = "CI", se_method = "linearized")

    out[[m]] <- data.frame(
      rep = i, method = m,
      estimand = c("Multimorbidity prevalence", "CI: number of conditions",
                   "Erreygers CI: diabetes", "Stunting prevalence", "CI: stunting"),
      est = c(p$prevalence, cM$Concentration_Index, cD$Concentration_Index, sp$estimate, cK$Concentration_Index),
      se  = c(p$prevalence_se, cM$Standard_Error, cD$Standard_Error, sp$se, cK$Standard_Error),
      lo  = c(p$prevalence_lower, cM$Lower_CI, cD$Lower_CI, sp$lower, cK$Lower_CI),
      hi  = c(p$prevalence_upper, cM$Upper_CI, cD$Upper_CI, sp$upper, cK$Upper_CI)
    )
  }
  do.call(rbind, out)
}

if (file.exists(cache)) {
  res <- readRDS(cache)
} else {
  t0 <- Sys.time()
  res <- do.call(rbind, lapply(seq_len(REPS), one_rep))
  attr(res, "runtime_min") <- as.numeric(difftime(Sys.time(), t0, units = "mins"))
  saveRDS(res, cache)
}

tv <- c(`Multimorbidity prevalence` = truth$multimorbidity,
        `CI: number of conditions`  = truth$ci_conditions,
        `Erreygers CI: diabetes`    = truth$ci_erreygers_dm,
        `Stunting prevalence`       = truth$stunting,
        `CI: stunting`              = truth$ci_stunting)
res$truth <- tv[res$estimand]
res$cover <- res$lo <= res$truth & res$hi >= res$truth
agg <- do.call(rbind, lapply(split(res, list(res$estimand, res$method), drop = TRUE), function(z)
  data.frame(estimand = z$estimand[1], method = z$method[1], truth = z$truth[1],
             mean_est = mean(z$est), rel_bias = 100 * (mean(z$est) - z$truth[1]) / abs(z$truth[1]),
             emp_se = stats::sd(z$est), mean_se = mean(z$se),
             se_ratio = mean(z$se) / stats::sd(z$est),
             coverage = mean(z$cover), mc_se_cov = sqrt(mean(z$cover) * (1 - mean(z$cover)) / nrow(z)),
             reps = nrow(z))))
lab <- c(design = "Full design (SurveyNCD)", weights_only = "Weights only", naive = "Unweighted, iid")
agg$Method <- factor(lab[agg$method], lab)
agg$estimand <- factor(agg$estimand, names(tv))
agg <- agg[order(agg$estimand, agg$Method), ]
utils::write.csv(agg, file.path(out_dir, "tables", "simulation_summary_raw.csv"), row.names = FALSE)

tab_sim <- data.frame(
  Estimand = ifelse(duplicated(agg$estimand), "", as.character(agg$estimand)),
  Method = as.character(agg$Method),
  `True value` = ifelse(duplicated(agg$estimand), "", sprintf("%.4f", agg$truth)),
  `Mean estimate` = sprintf("%.4f", agg$mean_est),
  `Rel. bias %` = sprintf("%.1f", agg$rel_bias),
  `Empirical SE` = sprintf("%.4f", agg$emp_se),
  `Mean model SE` = sprintf("%.4f", agg$mean_se),
  `SE ratio` = sprintf("%.2f", agg$se_ratio),
  `Coverage %` = sprintf("%.1f", 100 * agg$coverage),
  check.names = FALSE)
save_tab(tab_sim, "tab_simulation",
         sprintf("Monte Carlo evaluation over %d independent samples from the synthetic population (142,133 adults; 64,169 children) using SurveyNCD v0.3.0 (exact linearized SEs and design t degrees of freedom). Monte Carlo SE of coverage is ~0.7 points.", REPS),
         align = "llrrrrrrr")

p5 <- ggplot(agg, aes(100 * coverage, estimand, colour = Method)) +
  annotate("rect", xmin = 100 * (0.95 - 1.96 * sqrt(0.95 * 0.05 / REPS)),
           xmax = 100 * (0.95 + 1.96 * sqrt(0.95 * 0.05 / REPS)),
           ymin = -Inf, ymax = Inf, fill = ink[["grid"]], alpha = 0.8) +
  geom_vline(xintercept = 95, colour = ink[["secondary"]], linewidth = 0.4) +
  geom_point(aes(group = factor(Method, rev(levels(Method)))), position = position_dodge(width = 0.6), size = 2.6) +
  scale_colour_manual(values = unname(pal)) +
  scale_y_discrete(limits = rev(levels(agg$estimand))) +
  labs(x = "Coverage of nominal 95% confidence intervals (%)", y = NULL,
       caption = sprintf("%d simulated samples. Grey band: Monte Carlo range expected if coverage were exactly 95%%.", REPS)) +
  guides(colour = guide_legend(nrow = 1)) +
  theme_paper()
save_fig(p5, "fig_simulation_coverage", height = 3.7)
writeLines(sprintf("replicates=%d runtime_minutes=%.2f", REPS, attr(res, "runtime_min")),
           file.path(out_dir, "simulation_runtime.txt"))
message("Simulation study done.")
