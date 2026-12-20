# Design-based difference test for concentration indices across domains or outcomes

Tests whether socioeconomic inequality differs significantly between two
or more subpopulations (`by`, such as Urban vs. Rural, Men vs. Women, or
survey waves) or between two health outcomes (`outcome` vs. `outcome2`)
on the same complex survey sample. Because subgroups typically share
primary sampling units and strata, independent-sample standard errors
\\\sqrt{\mathrm{SE}\_1^2 + \mathrm{SE}\_2^2}\\ omit cross-domain
covariance and are systematically biased. `survey_concentration_diff()`
stacks the exact tie-invariant Deville influence functions for both
estimates into a single
[`survey::svytotal()`](https://rdrr.io/pkg/survey/man/surveysummary.html)
call and takes exact contrasts via
[`survey::svycontrast()`](https://rdrr.io/pkg/survey/man/svycontrast.html),
using Student's \\t\\ intervals with design degrees of freedom
`survey::degf(design)`.

## Usage

``` r
survey_concentration_diff(
  design,
  outcome,
  wealth,
  by = NULL,
  ref = NULL,
  outcome2 = NULL,
  conf.level = 0.95,
  type = c("CI", "generalized", "erreygers", "wagstaff"),
  bounds = NULL
)
```

## Arguments

- design:

  A survey design object (`survey.design` or `svyrep.design`).

- outcome:

  Unquoted (or string) name of the primary health outcome.

- wealth:

  Unquoted (or string) name of the socioeconomic ranking variable.

- by:

  Optional single grouping column name comparing all levels against
  `ref` (default: first sorted level). Ignored if `outcome2` is supplied
  and `by = NULL`.

- ref:

  Optional character label of the reference level in `by` (defaults to
  the first level/sorted unique value).

- outcome2:

  Optional second outcome variable to compare `outcome - outcome2`
  across the same sample when `by = NULL`.

- conf.level:

  Confidence level for interval estimation (default `0.95`).

- type:

  Concentration index normalization: `"CI"` (default), `"generalized"`,
  `"erreygers"`, or `"wagstaff"`.

- bounds:

  Numeric vector `c(lower, upper)` for bounded indices (defaults to
  `c(0, 1)` when outcomes are binary).

## Value

A tibble of class `surveyncd_ci_diff` with columns `contrast`,
`estimate`, `reference`, `diff` (`estimate - reference`), `se`, `lower`,
`upper`, `p_value`, `n_group`, `n_ref`, and `type`.

## References

Deville, J.-C. (1999). Variance estimation for complex statistics and
estimators: Linearization and residual techniques. *Survey Methodology*,
25(2), 193–203.

Lumley, T. (2010). *Complex Surveys: A Guide to Analysis Using R*. John
Wiley & Sons.
[doi:10.1002/9780470580066](https://doi.org/10.1002/9780470580066)

## Examples

``` r
d <- ncd_survey
d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
d$dm  <- suppressWarnings(recode_binary(d$dm_raw, yes = 1, no = 2))
des <- steps_design(d, weight = "wt")
survey_concentration_diff(des, htn, wealth_score, by = "residence", type = "erreygers")
#> # A tibble: 1 × 11
#>   contrast  estimate reference   diff     se   lower upper p_value n_group n_ref
#>   <chr>        <dbl>     <dbl>  <dbl>  <dbl>   <dbl> <dbl>   <dbl>   <int> <int>
#> 1 Urban - …    0.148    0.0561 0.0923 0.0441 0.00492 0.180  0.0386    1151  1157
#> # ℹ 1 more variable: type <chr>
survey_concentration_diff(des, htn, wealth_score, outcome2 = dm, type = "erreygers")
#> # A tibble: 1 × 11
#>   contrast estimate reference     diff     se   lower  upper p_value n_group
#>   <chr>       <dbl>     <dbl>    <dbl>  <dbl>   <dbl>  <dbl>   <dbl>   <int>
#> 1 htn - dm   0.0835    0.0896 -0.00608 0.0234 -0.0525 0.0403   0.795    2308
#> # ℹ 2 more variables: n_ref <int>, type <chr>
```
