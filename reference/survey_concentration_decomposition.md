# Design-based decomposition of the concentration index

Decomposes the survey-weighted concentration index (standard,
generalized, Erreygers or Wagstaff) into contributions from explanatory
variables using a weighted linear model fitted with
[`survey::svyglm()`](https://rdrr.io/pkg/survey/man/svyglm.html),
following Wagstaff, van Doorslaer and Watanabe (2003) and O'Donnell et
al. (2008). Standard errors and confidence intervals propagate
design-based uncertainty simultaneously from the regression slopes, the
wealth fractional ranks and factor concentration indices, and (for
`"CI"` and `"wagstaff"`) the outcome mean.

## Usage

``` r
survey_concentration_decomposition(
  design,
  formula,
  wealth,
  type = c("CI", "generalized", "erreygers", "wagstaff"),
  bounds = NULL,
  conf.level = 0.95
)
```

## Arguments

- design:

  A survey design object (`survey.design` or `svyrep.design`).

- formula:

  A two-sided linear model formula (e.g.
  `dm ~ age + wealth_score + sex`).

- wealth:

  Unquoted name of the socioeconomic ranking variable.

- type:

  One of `"CI"` (default), `"generalized"`, `"erreygers"`, `"wagstaff"`.

- bounds:

  Numeric vector `c(a, b)` of the outcome's bounds, required for
  `"erreygers"` and `"wagstaff"` unless the outcome is binary `c(0, 1)`.

- conf.level:

  Confidence level for factor contribution intervals.

## Value

A tibble of class `surveyncd_decomp` with columns `term`, `beta`,
`mean`, `factor_ci`, `elasticity`, `contribution`, `se`, `lower`,
`upper`, and `pct_contribution`, including a `"Residual"` row so
`sum(contribution)` equals the overall index. Metadata (`overall_ci`,
`overall_se`, `outcome_mean`, `type`, `n`) are stored as attributes and
printed by default.

## Details

Given the linear model \\y_i = \alpha + \sum_k \beta_k x\_{ki} +
\varepsilon_i\\, the generalized concentration index decomposes
additively as \$\$GC = \sum_k \hat{\beta}\_k \\ GC_k +
GC\_\varepsilon,\$\$ where \\GC_k = 2\\\mathrm{cov}\_w(x\_{ki}, R_i)\\
is the generalized concentration index of determinant \\x_k\\ across the
tie-aware weighted fractional rank \\R_i\\ (Lerman and Yitzhaki 1989).
Writing factor contributions in terms of \\GC_k\\ avoids division by
zero when a predictor has mean zero (such as a standardized score). For
index type `"CI"`, contributions are scaled by \\1/\hat{\mu}\\; for
`"erreygers"` by \\4/(b - a)\\; and for `"wagstaff"` by \\(b - a)/((b -
\hat{\mu})(\hat{\mu} - a))\\.

Standard errors for each factor contribution and the residual are
obtained by evaluating the complex-design variance of the joint
influence function combining the `svyglm()` score residual influence
function for \\\hat{\beta}\_k\\, the tie-aware Deville (1999) influence
function for \\GC_k\\, and (where applicable) the influence function for
\\\hat{\mu}\\. Works on Taylor (`survey.design`),
calibrated/post-stratified, and replicate-weight (`svyrep.design`)
objects. Confidence intervals use a Student's \\t\\ distribution with
design degrees of freedom `survey::degf(design)`.

## References

Wagstaff, A., van Doorslaer, E., & Watanabe, N. (2003). On decomposing
the causes of health sector inequalities with an application to
malnutrition inequalities in Vietnam. *Journal of Econometrics*, 112(1),
207-223.
[doi:10.1016/S0304-4076(02)00161-6](https://doi.org/10.1016/S0304-4076%2802%2900161-6)

O'Donnell, O., van Doorslaer, E., Wagstaff, A., & Lindelow, M. (2008).
*Analyzing Health Equity Using Household Survey Data*. Washington, DC:
World Bank.
[doi:10.1596/978-0-8213-6933-3](https://doi.org/10.1596/978-0-8213-6933-3)

## Examples

``` r
d <- ncd_survey
d$dm <- suppressWarnings(recode_binary(d$dm_raw, yes = 1, no = 2))
des <- steps_design(d, weight = "wt")
survey_concentration_decomposition(
  des, dm ~ age + wealth_score + sex + residence, wealth = wealth_score
)
#> Concentration index decomposition (CI): overall = 0.3136 (SE = 0.0493, n = 2332)
#> # A tibble: 5 × 10
#>   term            beta   mean factor_ci elasticity contribution      se    lower
#>   <chr>          <dbl>  <dbl>     <dbl>      <dbl>        <dbl>   <dbl>    <dbl>
#> 1 age          0.00367 34.0     0.00809     1.75       0.0142   0.00920 -0.00409
#> 2 wealth_sco…  0.0321   0.356   2.00        0.160      0.319    0.0464   0.227  
#> 3 sexMale     -0.00344  0.477   0.0152     -0.0230    -0.000348 0.00114 -0.00261
#> 4 residenceU… -0.0115   0.302   0.244      -0.0487    -0.0119   0.0159  -0.0434 
#> 5 Residual    NA       NA      NA          NA         -0.00742  0.0121  -0.0313 
#> # ℹ 2 more variables: upper <dbl>, pct_contribution <dbl>
```
