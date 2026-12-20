# Most common combinations of conditions (multimorbidity patterns)

Design-based prevalence of every pair (or triad, ...) of conditions,
with the ratio of observed to expected prevalence. The expected
prevalence is the product of the single-condition prevalences, i.e. what
would be seen if the conditions occurred independently under marginal
independence. Ratios above 1 indicate excess co-occurrence relative to
marginal independence (which reflects shared demographic, socioeconomic,
or clinical determinants rather than proving biological or causal
interaction).

## Usage

``` r
mm_patterns(design, conditions, order = 2, top = NULL, level = 0.95)
```

## Arguments

- design:

  A survey design containing the 0/1 condition columns.

- conditions:

  Character vector of 0/1 condition columns.

- order:

  Size of the combinations: 2 for pairs (default), 3 for triads.

- top:

  Keep only the `top` most prevalent combinations (`NULL` keeps all).

- level:

  Confidence level.

## Value

A data frame of class `surveyncd_patterns` with columns `combination`,
`n`, `prevalence`, `se`, `lower`, `upper`, `expected`, `oe_ratio`,
`oe_se`, `oe_lower`, `oe_upper`, and `oe_p` (log-scale delta-method
standard error, confidence interval, and two-sided test of \\H_0: O/E =
1\\ via Deville/Taylor influence functions), sorted by prevalence.

## Details

A respondent counts towards a combination only if all of its conditions
are answered; combinations are estimated by domain estimation on those
respondents. Single-condition prevalences for the expected value are
each estimated on respondents who answered that condition. Individual
unadjusted two-sided p-values (`oe_p`) test \\H_0: O/E = 1\\; apply
[`stats::p.adjust()`](https://rdrr.io/r/stats/p.adjust.html) when
evaluating many combinations simultaneously.

## Examples

``` r
d <- ncd_survey
for (v in c("htn", "dm", "arth", "angina"))
  d[[v]] <- suppressWarnings(recode_binary(d[[paste0(v, "_raw")]], yes = 1, no = 2))
des <- survey::svydesign(ids = ~psu, strata = ~stratum, weights = ~wt,
                         data = d, nest = TRUE)
mm_patterns(des, c("htn", "dm", "arth", "angina"))
#>     combination    n  prevalence          se       lower      upper    expected
#> 1      htn + dm 2242 0.029291564 0.005559247 0.020069601 0.04256694 0.012152568
#> 2    htn + arth 2271 0.028031444 0.004912569 0.019774392 0.03959706 0.017691381
#> 3  htn + angina 2258 0.008862005 0.002119272 0.005511790 0.01421945 0.005246667
#> 4     dm + arth 2294 0.007982728 0.002086038 0.004751141 0.01338279 0.007431767
#> 5   dm + angina 2280 0.006324086 0.001882994 0.003501720 0.01139525 0.002204011
#> 6 arth + angina 2311 0.005988741 0.001944472 0.003143304 0.01138057 0.003208540
#>   oe_ratio     oe_se  oe_lower oe_upper         oe_p
#> 1 2.410319 0.2859501 1.9052293 3.049311 2.888565e-11
#> 2 1.584469 0.2148454 1.2110373 2.073051 9.631445e-04
#> 3 1.689073 0.2911462 1.2002287 2.377021 2.959360e-03
#> 4 1.074136 0.2440673 0.6846298 1.685243 7.535643e-01
#> 5 2.869352 0.8284868 1.6189220 5.085596 4.048552e-04
#> 6 1.866500 0.5038578 1.0930605 3.187219 2.268604e-02
```
