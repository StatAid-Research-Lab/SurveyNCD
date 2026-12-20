# Complex-survey design quality and NCHS proportion reliability audit

Audits the structural health of a complex survey design and flags
unstable proportion estimates against U.S. National Center for Health
Statistics (NCHS) Data Presentation Standards for Proportions (Parker et
al., 2017). Evaluates Kish's Unequal Weighting Effect (\\\mathrm{UWE} =
1 + \mathrm{CV}(w)^2\\), weight extremes, lonely-PSU strata, design
degrees of freedom, Kish effective sample size (\\n\_{\mathrm{eff}} = n
/ \mathrm{DEFF}\\), Korn–Graubard relative confidence-interval width,
and relative standard error.

## Usage

``` r
survey_diagnostics(
  design,
  vars = NULL,
  by = NULL,
  level = 0.95,
  ci_method = c("logit", "beta")
)

# S3 method for class 'surveyncd_diag'
print(x, ...)
```

## Arguments

- design:

  A survey design object (`survey.design` or `svyrep.design`).

- vars:

  Optional character vector of binary 0/1 indicator columns to audit for
  cell reliability.

- by:

  Optional character vector of grouping columns (e.g., `"region"` or
  `c("sex", "wealth_quintile")`).

- level:

  Confidence level for proportion interval auditing (default `0.95`).

- ci_method:

  Confidence-interval method passed to
  [`survey_prevalence()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_prevalence.md):
  `"logit"` (default, matching other SurveyNCD tables) or `"beta"`
  (exact Korn–Graubard Clopper–Pearson interval adapted to complex
  surveys as in Parker et al., 2017).

- x:

  A `surveyncd_diag` object.

- ...:

  Ignored.

## Value

A list of class `surveyncd_diag` containing:

- design_summary:

  One-row data frame with `n_obs`, `n_positive_wt`, `n_strata`, `n_psu`,
  `degf`, `lonely_strata`, `wt_min`, `wt_median`, `wt_p99`, `wt_max`,
  `wt_ratio_max_min`, `wt_cv`, and `uwe`.

- reliability:

  Data frame of per-cell prevalence, `n`, `deff`, `n_eff`, `ci_width`,
  `rel_ci_width_pct`, `rse_pct`, and `nchs_flag` (`NULL` if
  `vars = NULL`).

## Details

Kish's Unequal Weighting Effect is reported as \\\mathrm{UWE} = 1 + (s_w
/ \bar{w})^2\\ over strictly positive sampling weights. Notice that UWE
summarizes weight dispersion across the whole design, whereas
outcome-specific cell effective sample size \\n\_{\mathrm{eff}} = n /
\max(1, \widehat{\mathrm{DEFF}})\\ uses the clustering- and
weighting-aware SRS-with-replacement design effect estimated per
indicator and domain by
[`survey_prevalence()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_prevalence.md).

The NCHS-inspired `nchs_flag` adapts the multi-step data presentation
thresholds of Parker et al. (2017), flagging an estimate as unreliable
if \\n \< 30\\, \\n\_{\mathrm{eff}} \< 30\\, estimated prevalence is `0`
or `1`, absolute confidence-interval width is \\\ge 0.30\\, or (when
absolute width exceeds `0.05`) relative width `ci_width / min(p, 1 - p)`
exceeds `130%` (conservatively combining both \\\hat{p}\\ and
complementary \\1 - \hat{p}\\ precision thresholds into one flag).
Estimates satisfying sample-size and width thresholds when
\\\mathrm{degf} \< 8\\ receive `"Caution: df < 8"`.

## References

Kish, L. (1965). *Survey Sampling*. John Wiley & Sons.

Parker, J. D., Talih, M., Malec, D. J., et al. (2017). National Center
for Health Statistics data presentation standards for proportions.
*Vital and Health Statistics*, Series 2, No. 175.

## Examples

``` r
d <- ncd_survey
d$htn <- suppressWarnings(recode_binary(d$htn_raw, yes = 1, no = 2))
d$stroke <- suppressWarnings(recode_binary(d$stroke_raw, yes = 1, no = 2))
des <- steps_design(d, weight = "wt")
survey_diagnostics(des, vars = c("htn", "stroke"), by = "region")
#> SurveyNCD Design Audit
#>   n = 2400 (wt > 0: 2400) | strata = 12 | PSUs = 120 | df = 108 | lonely strata = 0
#>   weights: max/min = 14.7 | CV = 0.689 | Kish UWE = 1.48
#>   cells audited = 12 | NCHS flagged (<> Reliable) = 0
#>  indicator   region   n estimate      se    lower  upper  deff n_eff ci_width
#>        htn Region A 384  0.17140 0.02239 0.129322 0.2237 1.352   284   0.0943
#>        htn Region B 377  0.18543 0.03487 0.122929 0.2699 3.027   125   0.1470
#>        htn Region C 386  0.19625 0.02295 0.152447 0.2489 1.285   300   0.0965
#>        htn Region D 384  0.14179 0.02363 0.098982 0.1990 1.758   218   0.1000
#>        htn Region E 384  0.13045 0.02131 0.091813 0.1821 1.534   250   0.0903
#>        htn Region F 393  0.15532 0.02113 0.115902 0.2050 1.334   295   0.0891
#>     stroke Region A 393  0.00349 0.00349 0.000425 0.0280 1.373   286   0.0276
#>     stroke Region B 397  0.00547 0.00421 0.001080 0.0272 1.290   308   0.0261
#>     stroke Region C 391  0.01243 0.00420 0.006096 0.0252 0.561   391   0.0191
#>     stroke Region D 394  0.00822 0.00486 0.002367 0.0282 1.136   347   0.0258
#>     stroke Region E 394  0.01731 0.00762 0.006827 0.0432 1.341   294   0.0364
#>     stroke Region F 397  0.01525 0.00592 0.006721 0.0342 0.923   397   0.0275
#>  rel_ci_width_pct rse_pct nchs_flag
#>              55.0    13.1  Reliable
#>              79.3    18.8  Reliable
#>              49.2    11.7  Reliable
#>              70.5    16.7  Reliable
#>              69.2    16.3  Reliable
#>              57.4    13.6  Reliable
#>             790.8   100.0  Reliable
#>             477.5    77.0  Reliable
#>             153.5    33.8  Reliable
#>             313.6    59.1  Reliable
#>             210.0    44.0  Reliable
#>             180.3    38.8  Reliable
```
