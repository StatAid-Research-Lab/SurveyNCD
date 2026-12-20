# Composite Index of Anthropometric Failure (CIAF)

Classifies children aged under 5 years according to the mutually
exclusive Svedberg (2000) and Nandy et al. (2005) Composite Index of
Anthropometric Failure (CIAF) from stunting, wasting, and underweight
indicators, alongside binary indicators of single-or-multiple failure
(`ciaf`) and multiple anthropometric failure (`maf`, \>= 2 deficits).

## Usage

``` r
who_anthro_ciaf(stunting, wasting, underweight)
```

## Arguments

- stunting, wasting, underweight:

  Either factors returned by
  [`who_anthro_score()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/who_anthro_score.md)
  (where `"Severe ..."` and `"Moderate ..."` denote undernutrition) or
  binary numeric/logical indicators (`1`/`TRUE` = deficit, `0`/`FALSE` =
  normal). Any child with `NA` on any of the three inputs receives `NA`
  across all CIAF outputs so survey denominators match complete
  three-index assessments.

## Value

A `data.frame` with columns:

- ciaf:

  Numeric `0`/`1` indicator of experiencing at least one failure (groups
  B–Y).

- maf:

  Numeric `0`/`1` indicator of multiple anthropometric failure (\>= 2
  concurrent deficits).

- ciaf_group:

  Factor with Svedberg/Nandy subgroups: `"A: No failure"`,
  `"B: Wasting only"`, `"C: Wasting & underweight"`,
  `"D: Wasting, stunting & underweight"`, `"E: Stunting & underweight"`,
  `"F: Stunting only"`, `"Y: Underweight only"` (and
  `"G: Stunting & wasting"` if biologically rare isolated combination
  occurs).

## References

Svedberg, P. (2000). *Poverty and Undernutrition: Theory, Measurement,
and Policy*. Oxford University Press.

Nandy, S., Irving, M., Gordon, D., Subramanian, S. V., & Smith, G. D.
(2005). Poverty, child undernutrition and morbidity: new evidence from
India. *Bulletin of the World Health Organization*, 83(3), 210–216.

## Examples

``` r
s <- who_anthro_score(child_anthro$hw70, "stunting")
u <- who_anthro_score(child_anthro$hw71, "underweight")
w <- who_anthro_score(child_anthro$hw72, "wasting")
cf <- who_anthro_ciaf(s, w, u)
mean(cf$ciaf, na.rm = TRUE)
#> [1] 0.3426501
```
