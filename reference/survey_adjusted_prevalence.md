# Design-based predictive margins, adjusted prevalence differences, and prevalence ratios

Estimates multivariable-adjusted prevalences (or covariate-standardized
predicted means), adjusted Prevalence Differences (`aPD`), and adjusted
Prevalence Ratios (`aPR`) across levels of an exposure or subgroup
variable, implementing the complex-survey predictive-margins estimator
of Graubard and Korn (1999). Unlike logistic regression odds
ratios—which overstate relative risk when chronic conditions or
multimorbidity exceed 10\\ single-factor age standardization
([`mm_standardize()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/mm_standardize.md)),
predictive margins standardize over the entire multivariate covariate
distribution of the target survey sample.

## Usage

``` r
survey_adjusted_prevalence(
  design,
  formula,
  group,
  family = stats::quasibinomial(),
  ref = NULL,
  conf.level = 0.95
)

# S3 method for class 'surveyncd_margins'
print(x, ...)
```

## Arguments

- design:

  A survey design object (`survey.design` or `svyrep.design`).

- formula:

  A two-sided model formula containing `group` on the right-hand side
  (e.g., `dm ~ wealth_quintile + age + sex + residence`). Interactions
  with `group` are supported.

- group:

  Character name of the categorical/grouping variable whose levels are
  standardized across the sample covariate distribution.

- family:

  A GLM error distribution family passed to
  [`survey::svyglm()`](https://rdrr.io/pkg/survey/man/svyglm.html)
  (default
  [`stats::quasibinomial()`](https://rdrr.io/r/stats/family.html) for
  binary health outcomes).

- ref:

  Optional reference level of `group` for `aPD` and `aPR` contrasts
  (defaults to the first level of `group`).

- conf.level:

  Confidence level for interval estimation (default `0.95`).

- x:

  A `surveyncd_margins` object.

- ...:

  Ignored.

## Value

A tibble of class `surveyncd_margins` with columns `group`, `n`,
`estimate`, `se`, `lower`, `upper`, `aPD`, `aPD_se`, `aPD_lower`,
`aPD_upper`, `aPD_p`, `aPR`, `aPR_lower`, `aPR_upper`, and `aPR_p`.

## Details

Standard errors, Student's \\t\\ confidence intervals
([`survey::degf()`](https://rdrr.io/pkg/survey/man/svychisq.html)), and
hypothesis tests for `estimate`, `aPD`, and `aPR` are computed via exact
joint Taylor-linearized influence functions combining finite-sample
prediction variability across weighted observations with the
[`survey::svyglm()`](https://rdrr.io/pkg/survey/man/svyglm.html) score
influence function \\\boldsymbol{\psi}\_{\beta, k}\\ in a single
[`survey::svytotal()`](https://rdrr.io/pkg/survey/man/surveysummary.html)
call (propagating cross-covariance across PSUs and strata on both
`survey.design` and `svyrep.design` objects).

Unlike
[`survey::svypredmeans()`](https://rdrr.io/pkg/survey/man/svypredmeans.html),
which adds covariates post-hoc to a main-effects model and sums
empirical and model variance components without cross-covariance,
`survey_adjusted_prevalence()` supports interactions with `group` inside
a single `formula`, evaluates exact joint influence variates (so
sampling covariance between the covariate distribution and regression
parameter estimates is preserved), and directly outputs design-based
`aPD` (Wald-\\t\\) and log-scale `aPR` (exponentiated Student's \\t\\)
contrasts against `ref`. Note that `estimate` and `aPD` confidence
limits use linear Wald-\\t\\ intervals following Bieler et al. (2010),
which can occasionally extend slightly outside \\\[0, 1\]\\ for rare
outcomes.

## References

Graubard, B. I., & Korn, E. L. (1999). Predictive margins with survey
data. *Biometrics*, 55(2), 652–659.
[doi:10.1111/j.0006-341X.1999.00652.x](https://doi.org/10.1111/j.0006-341X.1999.00652.x)

Bieler, G. S., Brown, G. G., Williams, R. L., & Brogan, D. J. (2010).
Estimating model-adjusted risks, risk differences, and risk ratios from
complex survey data. *American Journal of Epidemiology*, 171(5),
618–623. [doi:10.1093/aje/kwp440](https://doi.org/10.1093/aje/kwp440)

## Examples

``` r
d <- ncd_survey
d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
des <- steps_design(d, weight = "wt")
survey_adjusted_prevalence(des, htn ~ wealth_quintile + age + sex,
                           group = "wealth_quintile")
#> SurveyNCD Predictive Margins (group: wealth_quintile, ref: 1, n = 2308)
#>  group   n estimate     se               ci    aPD   aPR    aPR_p
#>      1 449   0.1132 0.0172 [0.0791, 0.1473] 0.0000 1.000        -
#>      2 467   0.1570 0.0234 [0.1107, 0.2033] 0.0438 1.387 0.062197
#>      3 455   0.2087 0.0228 [0.1636, 0.2538] 0.0955 1.843 0.000513
#>      4 445   0.1413 0.0186 [0.1044, 0.1782] 0.0281 1.248 0.235485
#>      5 492   0.2257 0.0208 [0.1845, 0.2669] 0.1125 1.994  < 1e-04
```
