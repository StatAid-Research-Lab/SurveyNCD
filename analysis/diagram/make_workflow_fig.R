# Generates publication-grade workflow diagram for SurveyNCD v0.3.0
# Outputs: analysis/output/figures/fig_workflow.pdf and fig_workflow.png
suppressPackageStartupMessages({
  library(ggplot2)
})

dir.create("analysis/output/figures", recursive = TRUE, showWarnings = FALSE)

boxes <- data.frame(
  id = c("raw", "clean", "score", "design", "prev", "ineq", "out", "aux"),
  xmin = c(0.2, 3.0, 5.8, 8.6,   1.8, 6.2,   1.8, 6.2),
  xmax = c(2.5, 5.3, 8.1, 11.1,  5.6, 10.6,  5.6, 10.6),
  ymin = c(6.6, 6.6, 6.6, 6.6,   3.2, 3.2,   0.4, 0.4),
  ymax = c(8.6, 8.6, 8.6, 8.6,   5.4, 5.4,   2.2, 2.2),
  fill = c("#F2F1EE", "#EEF4FC", "#EEF4FC", "#EBF7F1", "#EBF7F1", "#EBF7F1", "#EEF4FC", "#F2F1EE"),
  col  = c("#52514E", "#2A78D6", "#2A78D6", "#1B8A5A", "#1B8A5A", "#1B8A5A", "#2A78D6", "#52514E"),
  ltype = c("dashed", "solid", "solid", "solid", "solid", "solid", "solid", "dashed"),
  title = c(
    "Raw Survey Microdata",
    "Clean & Harmonise",
    "Score Burden & Growth",
    "Design & Audit",
    "Prevalence, Patterns & Margins",
    "Inequality & Decomposition",
    "Publication Outputs",
    "Auxiliary & Exploratory"
  ),
  body = c(
    "STEPS, DHS, MICS, NHANES\nCodes 1/2/3/9, 'Yes'/'No',\nhaven_labelled, z-scores",
    "recode_binary()\nwho_anthro_score()\n[DHS/MICS flags]",
    "multimorbidity_index()\nfci_items()\nwho_anthro_ciaf()",
    "dhs_design(), mics_design(),\nsteps_design(), svydesign\nsurvey_diagnostics() [UWE/NCHS]",
    "survey_prevalence(), mm_bounds()\nmm_patterns() [O/E CI & p]\nsurvey_adjusted_prevalence()\nmm_standardize()",
    "survey_concentration_index() [IF SE]\nsurvey_concentration_diff()\nsurvey_concentration_decomposition()\nsurvey_concentration_curve(), SII/RII",
    "ncd_table()\nautoplot() S3 methods",
    "survey_map_indicator() (sf)\nsurvey_xgboost(), survey_shap()\n[case weights only; exploratory]"
  ),
  stringsAsFactors = FALSE
)

boxes$xmid <- (boxes$xmin + boxes$xmax) / 2
boxes$ymid <- (boxes$ymin + boxes$ymax) / 2

arrows <- data.frame(
  x    = c(2.5, 5.3, 8.1,  9.85, 9.85,  3.7, 8.4, 5.6),
  y    = c(7.6, 7.6, 7.6,  6.6,  6.6,   3.2, 3.2, 1.3),
  xend = c(3.0, 5.8, 8.6,  3.7,  8.4,   3.7, 8.4, 6.2),
  yend = c(7.6, 7.6, 7.6,  5.4,  5.4,   2.2, 2.2, 1.3),
  ltype = c(rep("solid", 7), "dashed")
)

p <- ggplot() +
  geom_rect(data = boxes,
            aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax,
                fill = fill, colour = col, linetype = ltype),
            linewidth = 0.7) +
  scale_fill_identity() +
  scale_colour_identity() +
  scale_linetype_identity() +
  # Horizontal spine segments
  geom_segment(aes(x = 2.5, y = 7.6, xend = 3.0, yend = 7.6),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65) +
  geom_segment(aes(x = 5.3, y = 7.6, xend = 5.8, yend = 7.6),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65) +
  geom_segment(aes(x = 8.1, y = 7.6, xend = 8.6, yend = 7.6),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65) +
  # Branch down from design constructor
  geom_segment(aes(x = 9.85, y = 6.6, xend = 9.85, yend = 6.0),
               colour = "#52514E", linewidth = 0.65) +
  geom_segment(aes(x = 3.7, y = 6.0, xend = 9.85, yend = 6.0),
               colour = "#52514E", linewidth = 0.65) +
  geom_segment(aes(x = 3.7, y = 6.0, xend = 3.7, yend = 5.4),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65) +
  geom_segment(aes(x = 8.4, y = 6.0, xend = 8.4, yend = 5.4),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65) +
  # Down to outputs / aux
  geom_segment(aes(x = 3.7, y = 3.2, xend = 3.7, yend = 2.2),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65) +
  geom_segment(aes(x = 7.6, y = 3.2, xend = 4.6, yend = 2.2),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65) +
  geom_segment(aes(x = 8.4, y = 3.2, xend = 8.4, yend = 2.2),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65, linetype = "dashed") +
  geom_segment(aes(x = 5.6, y = 3.8, xend = 6.2, yend = 1.6),
               arrow = arrow(length = unit(2.2, "mm"), type = "closed"),
               colour = "#52514E", linewidth = 0.65, linetype = "dashed") +
  # Labels
  geom_text(data = boxes, aes(x = xmid, y = ymax - 0.34, label = title),
            fontface = "bold", size = 3.25, colour = "#0b0b0b") +
  geom_text(data = boxes, aes(x = xmid, y = (ymin + ymax - 0.42) / 2, label = body),
            size = 2.45, colour = "#222222", lineheight = 1.15) +
  coord_cartesian(xlim = c(0, 11.3), ylim = c(0.1, 8.9)) +
  theme_void() +
  theme(plot.background = element_rect(fill = "white", colour = NA))

ggsave("analysis/output/figures/fig_workflow.pdf", p, width = 8.5, height = 4.9, device = grDevices::pdf)
ggsave("analysis/output/figures/fig_workflow.png", p, width = 8.5, height = 4.9, dpi = 300, bg = "white")
message("Saved fig_workflow.pdf and fig_workflow.png.")
