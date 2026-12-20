# SurveyNCD: Survey-Weighted Analysis of Self-Reported Health Indicators

**SurveyNCD** provides specialized tools for analysing population health
survey data from the World Health Organization (WHO) Stepwise Approach
to Non-Communicable Disease (NCD) Risk Factor Surveillance (STEPS),
Demographic and Health Surveys (DHS), Multiple Indicator Cluster Surveys
(MICS), and similar complex sample surveys.

In population surveys, chronic conditions are typically self-reported
rather than coded using the International Classification of Diseases
(ICD). Standard statistical functions (like
[`mean()`](https://rdrr.io/r/base/mean.html) or unweighted regression)
produce biased estimates and misleading p-values because they ignore the
survey design. **SurveyNCD** bridges this gap by accounting for
stratification, clustering (PSUs), and sampling weights throughout the
analytical workflow.

------------------------------------------------------------------------

## Installation

### Released version from CRAN (Recommended)

You can install the published version directly from
[CRAN](https://CRAN.R-project.org/package=SurveyNCD):

``` r

install.packages("SurveyNCD")
```

### Development version from GitHub

To install the latest development build from GitHub:

``` r

# install.packages("remotes")
remotes::install_github("StatAid-Research-Lab/SurveyNCD")
```

------------------------------------------------------------------------

## What SurveyNCD does

Four steps cover a typical analysis: build the design once, clean and
score the answers, estimate, then report.

| Step | Functions |
|----|----|
| **1. Design & audit** | [`dhs_design()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/design_helpers.md), [`mics_design()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/design_helpers.md), [`steps_design()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/design_helpers.md): build designs from programme-specific names (or pass any `survey`/`srvyr` design); [`survey_diagnostics()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_diagnostics.md): Kish UWE, lonely PSUs, `n_eff`, NCHS reliability flags |
| **2. Clean and score** | [`recode_binary()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/recode_binary.md) (1/2/9 or labelled codes to 0/1/NA), [`multimorbidity_index()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/multimorbidity_index.md) (condition count, adjustable threshold), [`fci_items()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/fci_items.md), [`who_anthro_score()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/who_anthro_score.md) (DHS & MICS child z-scores + flags), [`who_anthro_ciaf()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/who_anthro_ciaf.md) (Svedberg-Nandy 7-group CIAF) |
| **3. Estimate & standardize** | [`survey_prevalence()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_prevalence.md), [`mm_prevalence()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/mm_prevalence.md), [`survey_adjusted_prevalence()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_adjusted_prevalence.md) (Graubard-Korn predictive margins, `aPD`, `aPR`), [`mm_standardize()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/mm_standardize.md) + [`who_standard_population()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/who_standard_population.md) (WHO age standardisation), [`mm_patterns()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/mm_patterns.md) (pairs/triads with log-scale `O/E` SEs and *p*-values), [`mm_bounds()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/mm_bounds.md) (“don’t know” sensitivity bounds) |
| **4. Inequality** | [`survey_concentration_index()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_concentration_index.md) (standard, generalized, Erreygers, Wagstaff with Deville influence-function variance), [`survey_concentration_diff()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_concentration_diff.md) (correlated-domain / two-outcome contrasts), [`survey_concentration_decomposition()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_concentration_decomposition.md) (joint-SE Wagstaff-van Doorslaer-Watanabe decomposition), [`survey_concentration_curve()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_concentration_curve.md), [`survey_slope_index()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_slope_index.md) (SII and RII) |
| **Report** | [`ncd_table()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/ncd_table.md) (publication-ready table), `autoplot()` methods for every analytical result |
| *Experimental* | [`survey_map_indicator()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_map_indicator.md), [`survey_xgboost()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_xgboost.md), [`survey_shap()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_shap.md), [`plot_shap_summary()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/plot_shap_summary.md) |

All variance estimation is done by the
[survey](https://CRAN.R-project.org/package=survey) package, so every
standard error reflects strata, clusters and weights. Each estimator is
tested against an independent calculation.

> **Experimental functions.** The machine-learning functions apply
> sampling weights as case weights but do not carry strata and clusters
> into any measure of uncertainty. Use them to explore patterns, not for
> inference. Their interface may change.

------------------------------------------------------------------------

## Quick start

``` r

library(SurveyNCD)

d <- ncd_survey                                   # simulated STEPS-style data
d$htn <- recode_binary(d$htn_raw, yes = 1, no = 2)
d$dm  <- recode_binary(d$dm_raw,  yes = 1, no = 2)
d$dep <- recode_binary(d$dep_raw, yes = "Yes", no = "No")
d <- multimorbidity_index(d, c("htn", "dm", "dep"), na_action = "na")

des <- steps_design(d, weight = "wt")             # psu / stratum / weight

ncd_table(des, c("htn", "dm", "dep"), by = "sex")             # formatted table
survey_prevalence(des, "htn", by = c("sex", "residence"))     # numbers behind it
mm_prevalence(des, by = "residence")                          # multimorbidity
mm_patterns(des, c("htn", "dm", "dep"))                       # common pairs
survey_concentration_index(des, dm, wealth_score, type = "erreygers")
ggplot2::autoplot(survey_concentration_curve(des, dm, wealth_score))
```

With DHS data:

``` r

des <- dhs_design(ir_data)    # PSU v021, strata v023, weight v005 / 1e6
```

## Example data and a complete worked analysis

Three documented datasets ship with the package so every function can be
run immediately: two **simulated** datasets (`ncd_survey`, 2,400 adults,
STEPS-style raw codes, 12 strata, 120 PSUs, unequal weights;
`child_anthro`, 1,034 children with DHS-coded z-scores) drawn from a
known synthetic population (`data-raw/`), and `nhanes_ncd`, a real
public-domain extract of 5,569 adults aged 20+ from U.S. CDC NHANES
2017-2018.

``` r

vignette("full-workflow", package = "SurveyNCD")   # simulated data, full workflow
vignette("real-data-nhanes", package = "SurveyNCD") # real NHANES 2017-2018 data
```

The repository’s `analysis/` folder reproduces every table and figure in
the papers describing the package, including cross-package parity
against `convey` and `rineq`, 500–1,000-replicate Rao-Wu bootstraps, a
1,000-sample Monte Carlo simulation study
(`Rscript analysis/run_all.R`), and optional external replications on
authorized local BDHS 2022 and MICS7 2025 files
(`analysis/05_official_surveys_benchmark.R`).

------------------------------------------------------------------------

## Limitations

- **Complete-case handling.** With `na_action = "na"`, any respondent
  with a missing condition gets a missing score and is excluded from
  [`mm_prevalence()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/mm_prevalence.md)
  (the number excluded is reported). No weight adjustment for this
  exclusion is made, which can bias estimates when missingness is
  common.
- **“Multimorbid” is a convention.** It means at least `threshold`
  (default 2) of the conditions you supply. With fewer than the 18 FCI
  conditions this is a condition count, not the validated FCI.
  [`mm_bounds()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/mm_bounds.md)
  shows how much the “don’t know” answers could matter.
- [`who_anthro_score()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/who_anthro_score.md)
  categorises undernutrition tiers only (no overweight category).
- The gradient-boosting module applies case weights only; it does not
  propagate strata and clusters into uncertainty and is not design-based
  inference.
- [`survey_concentration_index()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_concentration_index.md)
  defaults to `se_method = "linearized"` (exact Deville
  influence-function variance propagating rank and mean uncertainty); by
  contrast,
  [`survey_slope_index()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_slope_index.md)
  still treats weighted fractional ranks as fixed regressors inside
  `svyglm()`.
- Validated on simulated superpopulations (`data-raw/`), U.S. CDC NHANES
  2017-2018 (`nhanes_ncd`), cross-package parity against `convey` and
  `rineq`, and external Bangladesh DHS 2022 and MICS7 2025 replications
  (restricted microdata not bundled; reported alongside published WHO
  STEPS 2018 summary benchmarks in the manuscript).

------------------------------------------------------------------------

## Citation

If you use **SurveyNCD** in your research, academic publications, or
policy reports, please cite it:

``` r

citation("SurveyNCD")
```

``` bibtex
@Manual{,
  title = {SurveyNCD: Survey-Weighted Analysis of Self-Reported Health Indicators},
  author = {Sujon Mia},
  year = {2026},
  note = {R package version 0.4.0},
  url = {https://CRAN.R-project.org/package=SurveyNCD},
  doi = {10.32614/CRAN.package.SurveyNCD}
}
```

------------------------------------------------------------------------

## Acknowledgments

The development of the `SurveyNCD` package and the establishment of
StatAid Research Lab were conducted under the academic mentorship and
guidance of **Dr. Md. Atiqul Islam**, Professor in the Department of
Statistics, Jagannath University. The author is deeply grateful for his
continuous guidance, statistical advice, and support of this research
initiative.

------------------------------------------------------------------------

## License

MIT (c) [Sujon Mia](https://github.com/StatAid-Research-Lab)
