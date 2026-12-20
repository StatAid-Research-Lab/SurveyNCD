# Survey-weighted concentration index

Computes the concentration index of a health variable across a
socioeconomic ranking (for example a wealth score), with design-based
standard errors, confidence intervals and p-values that account for
stratification, clustering, post-stratification/calibration and
replicate weights. The standard, generalized, Erreygers and Wagstaff
indices are available.

## Usage

``` r
survey_concentration_index(
  design,
  outcome,
  wealth,
  conf.level = 0.95,
  type = c("CI", "generalized", "erreygers", "wagstaff"),
  bounds = NULL,
  by = NULL,
  se_method = c("linearized", "fixed")
)
```

## Arguments

- design:

  A survey design object (`survey.design` or `svyrep.design`, including
  [`dhs_design()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/design_helpers.md),
  [`steps_design()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/design_helpers.md),
  [`survey::svydesign()`](https://rdrr.io/pkg/survey/man/svydesign.html),
  [`survey::svrepdesign()`](https://rdrr.io/pkg/survey/man/svrepdesign.html)
  and srvyr designs).

- outcome:

  Unquoted name of the health variable.

- wealth:

  Unquoted name of the ranking variable.

- conf.level:

  Confidence level.

- type:

  One of `"CI"` (default), `"generalized"`, `"erreygers"`, `"wagstaff"`.

- bounds:

  Numeric vector `c(a, b)` of the outcome's bounds, needed for
  `"erreygers"` and `"wagstaff"`. Defaults to `c(0, 1)` when the outcome
  is binary.

- by:

  Optional character vector of grouping columns; ranks are computed
  within each group.

- se_method:

  Variance estimation method: `"linearized"` (default, accounts for
  estimated \\\hat{\mu}\\ and \\\hat{R}\_i\\) or `"fixed"` (Kakwani
  convenient regression treating ranks and mean as fixed).

## Value

A tibble of class `surveyncd_ci` with any `by` columns,
`Concentration_Index`, `Standard_Error`, `Lower_CI`, `Upper_CI`,
`p_value`, `Outcome_Mean`, `n` and `Type`.

## Details

The standard concentration index is \$\$C = \frac{2}{\mu}
\mathrm{cov}\_w(y_i, R_i),\$\$ where \\\mu\\ is the weighted mean of
\\y\\ and \\R_i\\ the weighted fractional rank: the mid-point of each
respondent's interval of the cumulative weight distribution (Lerman and
Yitzhaki 1989). Respondents tied on the ranking variable share the
mid-point of their tied group's interval, so results do not depend on
the order of the data.

With bounds \\a \le y \le b\\ (O'Donnell et al. 2016):

- `"CI"` (standard): \\C = GC / \mu\\, where \\GC =
  2\\\mathrm{cov}\_w(y_i, R_i)\\.

- `"generalized"`: \\GC = \mu C\\.

- `"erreygers"`: \\C_E = 4\\GC / (b - a)\\ (Erreygers 2009).

- `"wagstaff"`: \\C_W = (b - a)\\GC / ((b - \mu)(\mu - a))\\; for binary
  outcomes \\C / (1 - \mu)\\ (Wagstaff 2005).

For bounded outcomes such as binary indicators the Erreygers or Wagstaff
index is usually preferred.

Two variance estimators are provided via `se_method`:

- `"linearized"` (default): evaluates the complex-design variance of the
  exact tie-aware influence function (Deville 1999; Kakwani et al. 1997)
  via
  [`survey::svymean()`](https://rdrr.io/pkg/survey/man/surveysummary.html),
  propagating sampling uncertainty from the outcome mean \\\hat{\mu}\\
  and the cumulative-weight ranks \\\hat{R}\_i\\ as well as the design
  structure. For unit \\k\\, the generalized influence variable is
  \\u_k^{(GC)} = y_k(2R_k - 1) - 2Q_k + \hat{\mu} - 2\\\widehat{GC}\\,
  where \\Q_k\\ is the weighted cumulative outcome share at tie-group
  mid-points, and the chain rule gives the corresponding linearized
  variable for `"CI"`, `"erreygers"` and `"wagstaff"`. Works seamlessly
  on Taylor, calibrated and replicate-weight (`svyrep.design`) objects.

- `"fixed"`: fits the convenient regression of Kakwani, Wagstaff and van
  Doorslaer (1997), \\2\sigma_R^2 \\ h(y_i) = \alpha + \beta R_i +
  \varepsilon_i\\, with
  [`survey::svyglm()`](https://rdrr.io/pkg/survey/man/svyglm.html),
  treating \\\hat{R}\_i\\ and \\\hat{\mu}\\ as fixed.

Confidence intervals and p-values use a Student's \\t\\ reference
distribution with design degrees of freedom `survey::degf(design)`
(falling back to normal quantiles when degrees of freedom are
non-positive or infinite).

## References

Kakwani, N., Wagstaff, A., & van Doorslaer, E. (1997). Socioeconomic
inequalities in health: Measurement, computation, and statistical
inference. *Journal of Econometrics*, 77(1), 87-103.
[doi:10.1016/S0304-4076(96)01807-6](https://doi.org/10.1016/S0304-4076%2896%2901807-6)

Deville, J.-C. (1999). Variance estimation for complex statistics and
estimators: Linearization and residual techniques. *Survey Methodology*,
25(2), 193-203.

Lerman, R. I., & Yitzhaki, S. (1989). Improving the accuracy of
estimates of Gini coefficients. *Journal of Econometrics*, 42(1), 43-47.
[doi:10.1016/0304-4076(89)90074-2](https://doi.org/10.1016/0304-4076%2889%2990074-2)

Erreygers, G. (2009). Correcting the concentration index. *Journal of
Health Economics*, 28(2), 504-515.
[doi:10.1016/j.jhealeco.2008.02.003](https://doi.org/10.1016/j.jhealeco.2008.02.003)

Wagstaff, A. (2005). The bounds of the concentration index when the
variable of interest is binary, with an application to immunization
inequality. *Health Economics*, 14(4), 429-432.
[doi:10.1002/hec.953](https://doi.org/10.1002/hec.953)

O'Donnell, O., O'Neill, S., Van Ourti, T., & Walsh, B. (2016). conindex:
Estimation of concentration indices. *The Stata Journal*, 16(1),
112-138.
[doi:10.1177/1536867X1601600112](https://doi.org/10.1177/1536867X1601600112)

## Examples

``` r
set.seed(42)
n <- 50
df <- data.frame(
  wealth  = rnorm(n, 50, 15),
  outcome = pmax(0, 0.3 * rnorm(n, 50, 15) + rnorm(n, 0, 5)),
  sick    = rbinom(n, 1, 0.3),
  wt      = sample(1:5, n, replace = TRUE)
)
design <- survey::svydesign(ids = ~1, weights = ~wt, data = df)
survey_concentration_index(design, outcome = outcome, wealth = wealth)
#> # A tibble: 1 × 8
#>   Concentration_Index Standard_Error Lower_CI Upper_CI p_value Outcome_Mean
#>                 <dbl>          <dbl>    <dbl>    <dbl>   <dbl>        <dbl>
#> 1             -0.0242         0.0385   -0.102   0.0532   0.532         15.1
#> # ℹ 2 more variables: n <int>, Type <chr>
survey_concentration_index(design, outcome = sick, wealth = wealth,
                           type = "erreygers")
#> # A tibble: 1 × 8
#>   Concentration_Index Standard_Error Lower_CI Upper_CI p_value Outcome_Mean
#>                 <dbl>          <dbl>    <dbl>    <dbl>   <dbl>        <dbl>
#> 1             -0.0101          0.192   -0.396    0.376   0.958        0.336
#> # ℹ 2 more variables: n <int>, Type <chr>
```
