# U.S. NHANES 2017-2018 adult chronic condition survey extract

A public-domain extract of adults aged 20 years and older from the
2017-2018 cycle of the U.S. National Health and Nutrition Examination
Survey (NHANES; Centers for Disease Control and Prevention, National
Center for Health Statistics). Includes the complex survey design
variables (`sdmvpsu`, `sdmvstra`, `wtint2yr`, `wtmec2yr`), family
poverty-income ratio (`pir`, top-coded at 5.00), measured body mass
index (`bmi`), and eight self-reported doctor-diagnosed chronic
condition questions retaining the original raw CDC coding (`1` = Yes,
`2` = No, `3` = Borderline in `dm_raw`, `9` = Don't know).

## Usage

``` r
nhanes_ncd
```

## Format

A data frame with 5,569 rows and 18 variables:

- seqn:

  NHANES respondent sequence number.

- sdmvpsu:

  Masked variance pseudo-PSU (`1` or `2`).

- sdmvstra:

  Masked variance pseudo-stratum (`134` to `148`).

- wtint2yr:

  Full-sample 2-year interview weight (for self-reported questionnaire
  analyses).

- wtmec2yr:

  Full-sample 2-year Mobile Examination Center weight (`0` for
  participants not examined).

- age:

  Age in years at screening (20 to 80, top-coded at 80).

- sex:

  `"Female"` or `"Male"`.

- race_eth:

  Race/ethnicity category (`RIDRETH3`).

- pir:

  Ratio of family income to poverty (`INDFMPIR`), range `0.00` to `5.00`
  (top-coded at `5.00`; 791 missing values).

- bmi:

  Measured body mass index in kg/m\\^2\\ (394 missing).

- htn_raw:

  Ever told had high blood pressure (`BPQ020`: `1` = Yes, `2` = No, `9`
  = Don't know).

- dm_raw:

  Doctor told you have diabetes (`DIQ010`: `1` = Yes, `2` = No, `3` =
  Borderline, `9` = Don't know).

- arth_raw:

  Doctor ever said you had arthritis (`MCQ160A`).

- asthma_raw:

  Ever been told you have asthma (`MCQ010`).

- chd_raw:

  Ever told you had coronary heart disease (`MCQ160C`).

- angina_raw:

  Ever told you had angina/angina pectoris (`MCQ160D`).

- stroke_raw:

  Ever told you had a stroke (`MCQ160F`).

- copd_raw:

  Ever told you had COPD (`MCQ160O`).

## Source

U.S. Centers for Disease Control and Prevention (CDC), National Center
for Health Statistics (NCHS), National Health and Nutrition Examination
Survey Data 2017-2018 (`DEMO_J`, `BPQ_J`, `DIQ_J`, `MCQ_J`, `BMX_J`),
<https://wwwn.cdc.gov/nchs/nhanes/continuousnhanes/default.aspx?BeginYear=2017>.
Released into the public domain.

## Examples

``` r
head(nhanes_ncd[, c("seqn", "sdmvpsu", "sdmvstra", "age", "pir", "htn_raw", "dm_raw")])
#>    seqn sdmvpsu sdmvstra age  pir htn_raw dm_raw
#> 1 93705       2      145  66 0.82       1      2
#> 2 93708       2      138  66 1.63       1      3
#> 3 93709       1      136  75 0.41       1      2
#> 4 93711       2      134  56 5.00       2      2
#> 5 93713       1      140  67 2.65       2      2
#> 6 93714       1      147  54 1.86       2      1
table(nhanes_ncd$dm_raw, useNA = "ifany")
#> 
#>    1    2    3    9 
#>  876 4517  172    4 
```
