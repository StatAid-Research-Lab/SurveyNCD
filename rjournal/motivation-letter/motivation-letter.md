---
output: pdf_document
fontsize: 12pt
---

\thispagestyle{empty}
\today

Editor  
The R Journal  
\bigskip

Dear Editor,  
\bigskip

Please consider the article "SurveyNCD: Design-Based Multimorbidity, Health Inequality, and Concentration Index Inference in R" for publication in The R Journal as a contributed research article.

The manuscript introduces version 0.4.0 of **SurveyNCD**, an R package on CRAN (initially released at version 0.1.0, expanded in 0.2.0, extended with Deville influence-function inequality inference in 0.3.0, and completed with predictive margins, correlated concentration contrasts, design diagnostics, and CIAF anthropometry in 0.4.0) developed openly at https://github.com/StatAid-Research-Lab/SurveyNCD. **SurveyNCD** bridges the gap between general-purpose complex survey infrastructure (**survey**) and epidemiological/health-equity analysis of multi-condition household surveys such as WHO STEPS, Demographic and Health Surveys (DHS), Multiple Indicator Cluster Surveys (MICS), and U.S. CDC NHANES.

We believe the manuscript makes four substantive software and methodological contributions of broad interest to *The R Journal* readership:

1. **Exact tie-invariant Deville influence-function linearization for bivariate health concentration indices and correlated contrasts under arbitrary complex survey designs.** While **convey** linearizes univariate inequality measures and **rineq** treats rank and mean as fixed under simple or stratified regression approximations without tie averaging by default, **SurveyNCD** implements the exact Gateaux influence function accounting simultaneously for estimated population mean, cumulative-weight fractional mid-ranks, and rescaling derivatives across standard, Generalized, Erreygers, and Wagstaff concentration indices. Via `survey_concentration_diff()`, it further stacks influence functions on a shared design object so overlapping domains or two health outcomes share exact correlated variance.
2. **Joint Taylor-linearized Wagstaff--van Doorslaer--Watanabe factor decomposition.** Via `survey_concentration_decomposition()`, **SurveyNCD** is, to our knowledge, the first CRAN package to propagate joint variance across `svyglm` regression scores, predictor fractional-rank concentration indices, and the outcome mean within one influence-function calculation, rather than omitting regression and rank uncertainty.
3. **Design-consistent predictive margins, NCHS proportion reliability auditing, log-scale O/E co-occurrence testing, and CIAF anthropometry.** In version 0.4.0, `survey_adjusted_prevalence()` estimates Graubard--Korn predictive margins with joint Taylor-linearized adjusted prevalence differences (aPD) and prevalence ratios (aPR); `mm_patterns()` adds log-scale delta-method uncertainty for observed-to-expected multimorbidity excess co-occurrence; `survey_diagnostics()` evaluates Kish's Unequal Weighting Effect (UWE), effective sample sizes, and NCHS-inspired Data Presentation Standards reliability rules; and `who_anthro_score()` / `who_anthro_ciaf()` support MICS sentinel flags and the Svedberg--Nandy 7-group Composite Index of Anthropometric Failure.
4. **Rigorous official-survey replication, cross-package parity, and Monte Carlo validation.** Using the bundled 5,569-respondent complex-survey extract from U.S. CDC NHANES 2017--2018, direct microdata replications against official national reports from NIPORT/ICF Bangladesh DHS 2022 and BBS/UNICEF MICS7 2025 alongside WHO STEPS 2018 triangulation, and 1,000-replicate stratified two-stage cluster simulations, the paper benchmarks **SurveyNCD** against **convey**, **rineq** (v0.3.0), **stepssurvey**, and 500--1,000-replicate Rao--Wu design bootstraps, achieving machine-precision Gini parity with **convey**, analytical-vs-bootstrap SE agreement, zero tie-order spread, nominal 93.4--95.5% CI coverage, and 0.0--0.1 percentage-point agreement with official national estimates.

All analysis and validation scripts execute automatically and reproducibly in under ten minutes (with optional restricted DHS/MICS benchmarks neatly guarded for external reproduction via environment variables). The manuscript has not been published or submitted elsewhere. Version 0.4.0 is prepared for CRAN publication (building on CRAN release 0.2.0) alongside the public source repository ahead of peer review.

\bigskip
\bigskip

Regards,




Sujon Mia  
StatAid Research Lab  
Department of Statistics, Jagannath University  
Dhaka, Bangladesh  
sujonsgc@gmail.com  
ORCID: 0009-0001-1032-2818
