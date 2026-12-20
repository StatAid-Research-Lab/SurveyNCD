# Copy figures and tables from analysis/output/ into rjournal/ for the rjtools article.
# Run from the package source root after run_all.R:  Rscript analysis/04_export_to_rjournal.R
figs <- c("workflow", "mm_by_wealth", "concentration_indices", "nhanes_decomp", "official_margins", "simulation_coverage")
dir.create("rjournal/figures", showWarnings = FALSE, recursive = TRUE)
dir.create("rjournal/tables",  showWarnings = FALSE, recursive = TRUE)

for (f in figs) {
  src_pdf <- file.path("analysis/output/figures", paste0("fig_", f, ".pdf"))
  src_png <- file.path("analysis/output/figures", paste0("fig_", f, ".png"))
  if (file.exists(src_pdf)) file.copy(src_pdf, "rjournal/figures", overwrite = TRUE)
  if (file.exists(src_png)) file.copy(src_png, "rjournal/figures", overwrite = TRUE)
}

tabs <- c("tab_dataset", "tab_condition_prevalence", "tab_multimorbidity", "tab_patterns",
          "tab_bounds", "tab_anthropometry", "tab_concentration_indices",
          "tab_nhanes_summary", "tab_nhanes_patterns", "tab_nhanes_decomp",
          "tab_official_parity", "tab_v040_real_features",
          "tab_validation_rineq", "tab_validation_ties", "tab_simulation")

for (t in tabs) {
  src <- file.path("analysis/output/tables", paste0(t, ".csv"))
  if (file.exists(src)) file.copy(src, "rjournal/tables", overwrite = TRUE)
}
# Copy auxiliary summary files for inline citations
extra_files <- c(
  "validation_decomp_raw.csv", "validation_v040_raw.csv",
  "nhanes_bounds_raw.csv", "sim_standardized_raw.csv",
  "bdhs_dm_margins_raw.csv", "mics_ciaf_margins_raw.csv",
  "official_ci_diffs_raw.csv", "official_patterns_raw.csv"
)
for (ef in extra_files) {
  src <- file.path("analysis/output/tables", ef)
  if (file.exists(src)) file.copy(src, "rjournal/tables", overwrite = TRUE)
}
if (file.exists("analysis/output/convey_parity.txt")) {
  file.copy("analysis/output/convey_parity.txt", "rjournal/tables", overwrite = TRUE)
}

message("Exported ", length(figs), " figures and ", length(tabs), " tables to rjournal/.")
