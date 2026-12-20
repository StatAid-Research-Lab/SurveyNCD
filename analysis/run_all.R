# Reproduce every table and figure in the SurveyNCD R Journal manuscript.
# From the package source root:   Rscript analysis/run_all.R
# Requirements: SurveyNCD (>= 0.3.0), survey, ggplot2, knitr, rineq (>= 0.3.0), convey
t0 <- Sys.time()
source("analysis/diagram/make_workflow_fig.R")
source("analysis/01_worked_example.R")
source("analysis/02b_real_nhanes.R")
source("analysis/02_validation.R")
source("analysis/03_simulation_study.R")
source("analysis/05_official_surveys_benchmark.R")
source("analysis/04_export_to_rjournal.R")
message(sprintf("All analyses finished in %.1f minutes.",
                as.numeric(difftime(Sys.time(), t0, units = "mins"))))
