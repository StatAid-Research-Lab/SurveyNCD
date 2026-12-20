# Real data: multimorbidity and health inequality in NHANES 2017-2018

This vignette applies **SurveyNCD** to real U.S. complex survey
microdata: `nhanes_ncd`, a public-domain extract of 5,569 adults aged
20+ from the National Health and Nutrition Examination Survey (NHANES)
2017-2018 cycle. It contains masked primary sampling units (`sdmvpsu`),
15 strata (`sdmvstra`, giving 15 design degrees of freedom), 2-year
interview weights (`wtint2yr`), the family poverty-income ratio (`pir`,
top-coded at 5.00 with 838 exact ties), and eight self-reported
doctor-diagnosed chronic conditions preserving raw questionnaire coding
(`1` = Yes, `2` = No, `3` = Borderline diabetes in `dm_raw`, `9` = Don’t
know).

``` r

library(SurveyNCD)
library(survey)
#> Loading required package: grid
#> Loading required package: Matrix
#> Loading required package: survival
#> 
#> Attaching package: 'survey'
#> The following object is masked from 'package:graphics':
#> 
#>     dotchart

d <- nhanes_ncd
d$htn    <- suppressWarnings(recode_binary(d$htn_raw,    yes = 1, no = 2))
d$dm     <- suppressWarnings(recode_binary(d$dm_raw,     yes = 1, no = c(2, 3)))
d$arth   <- suppressWarnings(recode_binary(d$arth_raw,   yes = 1, no = 2))
d$asthma <- suppressWarnings(recode_binary(d$asthma_raw, yes = 1, no = 2))
d$chd    <- suppressWarnings(recode_binary(d$chd_raw,    yes = 1, no = 2))
d$angina <- suppressWarnings(recode_binary(d$angina_raw, yes = 1, no = 2))
d$stroke <- suppressWarnings(recode_binary(d$stroke_raw, yes = 1, no = 2))
d$copd   <- suppressWarnings(recode_binary(d$copd_raw,   yes = 1, no = 2))

conds <- c("htn", "dm", "arth", "asthma", "chd", "angina", "stroke", "copd")
labels <- c(
  htn = "Hypertension", dm = "Diabetes", arth = "Arthritis",
  asthma = "Asthma", chd = "Coronary heart disease",
  angina = "Angina", stroke = "Stroke", copd = "COPD"
)

d <- multimorbidity_index(d, conditions = conds, na_action = "na")
d$age_group <- cut(d$age, c(20, 40, 60, 85), right = FALSE,
                   labels = c("20-39", "40-59", "60+"))

des <- steps_design(d, psu = "sdmvpsu", strata = "sdmvstra", weight = "wtint2yr")
```

## Design-based prevalence, patterns, and age standardisation

``` r

ncd_table(des, c("htn", "dm", "arth", "asthma"), by = "sex", labels = labels)
#> Design-based % (95% CI)
#>  Indicator    Overall          Female           Male            
#>  Unweighted n 5,569            2,867            2,702           
#>  Hypertension 32.4 (29.5-35.4) 30.7 (28.0-33.5) 34.2 (30.5-38.0)
#>  Diabetes     11.5 (10.3-12.7) 10.4 (8.4-12.8)  12.6 (10.9-14.5)
#>  Arthritis    27.9 (24.9-31.2) 30.9 (27.7-34.4) 24.7 (21.2-28.6)
#>  Asthma       15.0 (13.3-16.8) 17.0 (14.4-19.8) 12.8 (11.0-14.9)
mm_prevalence(des)
#> 91 of 5569 rows have a missing multimorbidity score and are excluded from the survey-weighted estimate.
#>      n prevalence prevalence_se prevalence_lower prevalence_upper
#> 1 5478  0.2708323    0.01218918        0.2456473        0.2975808
#>   mean_conditions mean_conditions_se
#> 1        1.007052         0.03926772
mm_bounds(des, conds)
#>                      scenario    n  estimate         se     lower     upper
#> 1               complete case 5478 0.2708323 0.01218918 0.2456473 0.2975808
#> 2  lower bound (missing = no) 5569 0.2727018 0.01270142 0.2464835 0.3005964
#> 3 upper bound (missing = yes) 5569 0.2752342 0.01251030 0.2493843 0.3026831
```

Common co-occurring condition pairs and their observed-to-expected
ratios:

``` r

pairs <- mm_patterns(des, conds, top = 6)
pairs
#>     combination    n prevalence          se      lower      upper   expected
#> 1    htn + arth 5542 0.15299187 0.009203457 0.13438795 0.17365455 0.09043915
#> 2      htn + dm 5555 0.08116761 0.004114586 0.07281841 0.09038080 0.03705433
#> 3 arth + asthma 5549 0.05821509 0.007283686 0.04449782 0.07582540 0.04183443
#> 4  htn + asthma 5554 0.05804296 0.005153494 0.04798539 0.07005344 0.04844378
#> 5     dm + arth 5548 0.05708820 0.004316625 0.04855435 0.06701631 0.03199888
#> 6     htn + chd 5543 0.03234205 0.005161857 0.02297593 0.04534904 0.01368327
#>   oe_ratio      oe_se oe_lower oe_upper         oe_p
#> 1 1.691655 0.05739783 1.573634 1.818528 1.227707e-10
#> 2 2.190503 0.10752766 1.972896 2.432112 7.961891e-11
#> 3 1.391559 0.09171544 1.209183 1.601443 1.543130e-04
#> 4 1.198151 0.05658807 1.083409 1.325045 1.647345e-03
#> 5 1.784069 0.10263199 1.578193 2.016800 4.600011e-08
#> 6 2.363620 0.10849170 2.143327 2.606555 8.080672e-12
ggplot2::autoplot(pairs)
```

![Top co-occurring chronic condition pairs in NHANES
2017-2018.](real-data-nhanes_files/figure-html/unnamed-chunk-3-1.png)

Direct age standardisation to the WHO World Standard Population
(2000-2025) across racial/ethnic groups:

``` r

std <- who_standard_population(breaks = c(20, 40, 60, 85),
                               labels = c("20-39", "40-59", "60+"))
mm_standardize(des, c("htn", "dm"), age_group = "age_group",
               standard = std, by = "race_eth")
#>    indicator             race_eth    n      crude standardized          se
#> 1        htn     Mexican American  735 0.19651533   0.20896338 0.016018012
#> 2        htn       Other Hispanic  513 0.27215011   0.26734705 0.027045271
#> 3        htn   Non-Hispanic White 1929 0.33607349   0.27270644 0.018532692
#> 4        htn   Non-Hispanic Black 1298 0.40069473   0.36183523 0.017202288
#> 5        htn   Non-Hispanic Asian  811 0.26753288   0.24167212 0.014907318
#> 6        htn Other / Multi-racial  273 0.35680019   0.31565378 0.035883230
#> 7         dm     Mexican American  733 0.11480921   0.12356307 0.010481981
#> 8         dm       Other Hispanic  516 0.08685721   0.08270372 0.008616308
#> 9         dm   Non-Hispanic White 1934 0.11530799   0.08407976 0.008775522
#> 10        dm   Non-Hispanic Black 1298 0.11310412   0.09685939 0.009679152
#> 11        dm   Non-Hispanic Asian  811 0.11741529   0.10209458 0.008803573
#> 12        dm Other / Multi-racial  273 0.14469091   0.11929167 0.016330413
#>         lower     upper
#> 1  0.17370797 0.2442188
#> 2  0.20970142 0.3249927
#> 3  0.23320494 0.3122079
#> 4  0.32516942 0.3985010
#> 5  0.20969910 0.2736451
#> 6  0.23917049 0.3921371
#> 7  0.10049239 0.1466338
#> 8  0.06433849 0.1010689
#> 9  0.06537518 0.1027843
#> 10 0.07622877 0.1174900
#> 11 0.08321279 0.1209764
#> 12 0.08448422 0.1540991
```

## Income-related inequality and factor decomposition

Because `pir` is top-coded at 5.00 for high-income households, 838
respondents share the exact maximum rank. SurveyNCD assigns every tied
member the common mid-point of their group’s cumulative weight interval,
so estimates never depend on row ordering.

``` r

survey_concentration_index(des, outcome = dm, wealth = pir, type = "erreygers")
#> # A tibble: 1 × 8
#>   Concentration_Index Standard_Error Lower_CI Upper_CI p_value Outcome_Mean
#>                 <dbl>          <dbl>    <dbl>    <dbl>   <dbl>        <dbl>
#> 1            -0.00989         0.0157  -0.0434   0.0236   0.539        0.114
#> # ℹ 2 more variables: n <int>, Type <chr>
survey_slope_index(des, outcome = dm, wealth = pir)
#>      n         SII   SII_lower  SII_upper       RII RII_lower RII_upper
#> 1 4777 -0.01511812 -0.06601675 0.03578051 0.8755625 0.5597508  1.369555
```

Decomposing income-related diabetes inequality (Erreygers index) into
contributions from age, sex, race/ethnicity and income itself, with
joint design-based linearized standard errors:

``` r

dec <- survey_concentration_decomposition(
  des, dm ~ age + sex + race_eth + pir, wealth = pir, type = "erreygers"
)
dec
#> Concentration index decomposition (erreygers): overall = -0.0099 (SE = 0.0157, n = 4777)
#> # A tibble: 9 × 10
#>   term           beta    mean factor_ci elasticity contribution      se    lower
#>   <chr>         <dbl>   <dbl>     <dbl>      <dbl>        <dbl>   <dbl>    <dbl>
#> 1 age         0.00538 48.3       0.0266    1.04        0.0276   5.37e-3  1.61e-2
#> 2 sexMale     0.0328   0.482     0.0309    0.0634      0.00196  1.15e-3 -4.89e-4
#> 3 race_ethO… -0.0335   0.0624   -0.179    -0.00836     0.00149  8.59e-4 -3.37e-4
#> 4 race_ethN… -0.0394   0.641     0.0989   -0.101      -0.00998  4.99e-3 -2.06e-2
#> 5 race_ethN… -0.0228   0.110    -0.230    -0.0101      0.00231  1.74e-3 -1.40e-3
#> 6 race_ethN… -0.0177   0.0553    0.0713   -0.00391    -0.000279 3.72e-4 -1.07e-3
#> 7 race_ethO… -0.0199   0.0477   -0.163    -0.00379     0.000617 7.73e-4 -1.03e-3
#> 8 pir        -0.00926  3.07      0.304    -0.114      -0.0345   1.25e-2 -6.12e-2
#> 9 Residual   NA       NA        NA        NA           0.000910 1.16e-3 -1.57e-3
#> # ℹ 2 more variables: upper <dbl>, pct_contribution <dbl>
ggplot2::autoplot(dec)
```

![Factor contributions to income-related diabetes inequality in NHANES
2017-2018.](real-data-nhanes_files/figure-html/unnamed-chunk-6-1.png)

## Adjusted prevalence, correlated contrasts, and design audit

Covariate-adjusted diabetes prevalence across race/ethnicity
([`survey_adjusted_prevalence()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_adjusted_prevalence.md)),
correlated Erreygers index comparisons
([`survey_concentration_diff()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_concentration_diff.md)),
and NCHS-inspired cell reliability and Kish weight diagnostics
([`survey_diagnostics()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_diagnostics.md)):

``` r

mg <- survey_adjusted_prevalence(des, dm ~ race_eth + age + sex + pir, group = "race_eth")
mg
#> SurveyNCD Predictive Margins (group: race_eth, ref: Mexican American, n = 4777)
#>                 group    n estimate     se               ci     aPD   aPR
#>      Mexican American  594   0.1601 0.0187 [0.1203, 0.1999]  0.0000 1.000
#>        Other Hispanic  416   0.1151 0.0145 [0.0842, 0.1461] -0.0449 0.719
#>    Non-Hispanic White 1759   0.1049 0.0083 [0.0872, 0.1225] -0.0552 0.655
#>    Non-Hispanic Black 1082   0.1260 0.0111 [0.1023, 0.1496] -0.0341 0.787
#>    Non-Hispanic Asian  681   0.1306 0.0143 [0.1002, 0.1610] -0.0295 0.816
#>  Other / Multi-racial  245   0.1332 0.0190 [0.0926, 0.1738] -0.0269 0.832
#>   aPR_p
#>       -
#>  0.0505
#>  0.0258
#>  0.1168
#>  0.1481
#>  0.3257
ggplot2::autoplot(mg)
```

![Graubard-Korn adjusted diabetes prevalence across racial and ethnic
groups in NHANES
2017-2018.](real-data-nhanes_files/figure-html/unnamed-chunk-7-1.png)

``` r


survey_concentration_diff(des, dm, pir, by = "sex", type = "erreygers")
#> # A tibble: 1 × 11
#>   contrast      estimate reference    diff     se   lower  upper p_value n_group
#>   <chr>            <dbl>     <dbl>   <dbl>  <dbl>   <dbl>  <dbl>   <dbl>   <int>
#> 1 Male - Female -0.00620   -0.0161 0.00992 0.0393 -0.0739 0.0937   0.804    2323
#> # ℹ 2 more variables: n_ref <int>, type <chr>
survey_diagnostics(des, vars = c("htn", "dm"), by = "race_eth")
#> SurveyNCD Design Audit
#>   n = 5569 (wt > 0: 5569) | strata = 15 | PSUs = 30 | df = 15 | lonely strata = 0
#>   weights: max/min = 99.3 | CV = 1.155 | Kish UWE = 2.34
#>   cells audited = 12 | NCHS flagged (<> Reliable) = 0
#>  indicator             race_eth    n estimate      se  lower upper  deff n_eff
#>        htn     Mexican American  735   0.1965 0.01422 0.1671 0.230 0.940   735
#>        htn       Other Hispanic  513   0.2722 0.02959 0.2138 0.340 2.263   227
#>        htn   Non-Hispanic White 1929   0.3361 0.01743 0.3000 0.374 2.625   735
#>        htn   Non-Hispanic Black 1298   0.4007 0.01997 0.3590 0.444 2.154   603
#>        htn   Non-Hispanic Asian  811   0.2675 0.01781 0.2311 0.307 1.311   618
#>        htn Other / Multi-racial  273   0.3568 0.04761 0.2628 0.463 2.687   102
#>         dm     Mexican American  733   0.1148 0.00733 0.0996 0.132 0.387   733
#>         dm       Other Hispanic  516   0.0869 0.01106 0.0660 0.114 0.794   516
#>         dm   Non-Hispanic White 1934   0.1153 0.00844 0.0985 0.135 1.350  1433
#>         dm   Non-Hispanic Black 1298   0.1131 0.01145 0.0909 0.140 1.694   766
#>         dm   Non-Hispanic Asian  811   0.1174 0.00945 0.0986 0.139 0.697   811
#>         dm Other / Multi-racial  273   0.1447 0.02026 0.1066 0.193 0.902   273
#>  ci_width rel_ci_width_pct rse_pct nchs_flag
#>    0.0626             31.9    7.24  Reliable
#>    0.1257             46.2   10.87  Reliable
#>    0.0742             22.1    5.19  Reliable
#>    0.0849             21.2    4.98  Reliable
#>    0.0763             28.5    6.66  Reliable
#>    0.2005             56.2   13.34  Reliable
#>    0.0323             28.2    6.39  Reliable
#>    0.0475             54.7   12.73  Reliable
#>    0.0361             31.3    7.32  Reliable
#>    0.0490             43.3   10.12  Reliable
#>    0.0406             34.6    8.04  Reliable
#>    0.0868             60.0   14.00  Reliable
```
