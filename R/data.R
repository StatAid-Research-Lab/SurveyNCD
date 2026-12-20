#' Simulated adult NCD survey (STEPS-style)
#'
#' A simulated nationally representative-style survey of adults aged 18-69,
#' drawn from a known synthetic population by stratified two-stage cluster
#' sampling. It mimics the structure of WHO STEPS and DHS microdata (strata,
#' primary sampling units, unequal sampling weights, raw response codes with
#' "don't know" answers) so that every function in the package can be
#' demonstrated. \strong{The data are entirely synthetic}; regions are
#' fictitious and no estimate describes any real country.
#'
#' The population has 6 regions of unequal size, each divided into urban and
#' rural enumeration areas (12 strata). Ten enumeration areas were selected by
#' simple random sampling in every stratum and 20 households in each, so small
#' regions and urban areas are over-sampled and the weights vary about 15-fold.
#' The code that generates the population and the sample is in
#' \code{data-raw/} in the package source repository.
#'
#' @format A data frame with 2,400 rows (one adult per household) and 18
#'   variables:
#' \describe{
#'   \item{hh_id}{Household identifier (links to \code{child_anthro}).}
#'   \item{region}{Region (6 fictitious regions, "Region A" to "Region F").}
#'   \item{residence}{"Urban" or "Rural".}
#'   \item{stratum}{Sampling stratum (region x residence, 12 strata).}
#'   \item{psu}{Primary sampling unit (enumeration area), 120 in total.}
#'   \item{wt}{Sampling weight, normalised to mean 1 (as in DHS).}
#'   \item{sex}{"Female" or "Male".}
#'   \item{age}{Age in completed years (18-69).}
#'   \item{wealth_score}{Continuous household wealth index (higher = richer).}
#'   \item{wealth_quintile}{Weighted wealth quintile, 1 (poorest) to 5 (richest).}
#'   \item{bmi}{Body mass index (kg/m^2).}
#'   \item{htn_raw, dm_raw, arth_raw, asthma_raw, angina_raw, stroke_raw}{Raw
#'     answers to "Has a doctor or health worker ever told you that you have
#'     hypertension / diabetes / arthritis / asthma / angina or heart disease /
#'     stroke?", coded 1 = yes, 2 = no, 9 = don't know.}
#'   \item{dep_raw}{Raw answer for depression, coded as text: "Yes", "No",
#'     "Don't know".}
#' }
#' @source Simulated; see \code{data-raw/simulate_survey.R} in
#'   \url{https://github.com/StatAid-Research-Lab/SurveyNCD}.
#' @seealso \code{\link{child_anthro}}
#' @examples
#' head(ncd_survey)
#' ncd_survey$htn <- recode_binary(ncd_survey$htn_raw, yes = 1, no = 2)
"ncd_survey"

#' Simulated child anthropometry (DHS-style)
#'
#' Children under five living in the households of \code{\link{ncd_survey}},
#' with height-for-age, weight-for-age and weight-for-height z-scores stored in
#' the DHS recode convention: multiplied by 100, with flag codes 9996 (height
#' out of plausible range) and 9998 (missing), and a few biologically
#' implausible values. \strong{The data are entirely synthetic.}
#'
#' @format A data frame with 1,034 rows and 14 variables:
#' \describe{
#'   \item{child_id}{Child identifier.}
#'   \item{hh_id}{Household identifier (links to \code{ncd_survey}).}
#'   \item{region, residence, stratum, psu, wt}{Design variables, inherited
#'     from the household.}
#'   \item{sex}{"Female" or "Male".}
#'   \item{age_months}{Age in months (0-59).}
#'   \item{wealth_score, wealth_quintile}{Household wealth, as in
#'     \code{ncd_survey}.}
#'   \item{hw70}{Height-for-age z-score x 100 (DHS variable name).}
#'   \item{hw71}{Weight-for-age z-score x 100.}
#'   \item{hw72}{Weight-for-height z-score x 100.}
#' }
#' @source Simulated; see \code{data-raw/simulate_survey.R} in
#'   \url{https://github.com/StatAid-Research-Lab/SurveyNCD}.
#' @examples
#' table(who_anthro_score(child_anthro$hw70, indicator = "stunting"),
#'       useNA = "ifany")
"child_anthro"

#' U.S. NHANES 2017-2018 adult chronic condition survey extract
#'
#' A public-domain extract of adults aged 20 years and older from the
#' 2017-2018 cycle of the U.S. National Health and Nutrition Examination Survey
#' (NHANES; Centers for Disease Control and Prevention, National Center for
#' Health Statistics). Includes the complex survey design variables (`sdmvpsu`,
#' `sdmvstra`, `wtint2yr`, `wtmec2yr`), family poverty-income ratio (`pir`,
#' top-coded at 5.00), measured body mass index (`bmi`), and eight self-reported
#' doctor-diagnosed chronic condition questions retaining the original raw CDC
#' coding (`1` = Yes, `2` = No, `3` = Borderline in `dm_raw`, `9` = Don't know).
#'
#' @format A data frame with 5,569 rows and 18 variables:
#' \describe{
#'   \item{seqn}{NHANES respondent sequence number.}
#'   \item{sdmvpsu}{Masked variance pseudo-PSU (`1` or `2`).}
#'   \item{sdmvstra}{Masked variance pseudo-stratum (`134` to `148`).}
#'   \item{wtint2yr}{Full-sample 2-year interview weight (for self-reported
#'     questionnaire analyses).}
#'   \item{wtmec2yr}{Full-sample 2-year Mobile Examination Center weight (`0` for
#'     participants not examined).}
#'   \item{age}{Age in years at screening (20 to 80, top-coded at 80).}
#'   \item{sex}{`"Female"` or `"Male"`.}
#'   \item{race_eth}{Race/ethnicity category (`RIDRETH3`).}
#'   \item{pir}{Ratio of family income to poverty (`INDFMPIR`), range `0.00` to
#'     `5.00` (top-coded at `5.00`; 791 missing values).}
#'   \item{bmi}{Measured body mass index in kg/m\eqn{^2} (394 missing).}
#'   \item{htn_raw}{Ever told had high blood pressure (`BPQ020`: `1` = Yes,
#'     `2` = No, `9` = Don't know).}
#'   \item{dm_raw}{Doctor told you have diabetes (`DIQ010`: `1` = Yes, `2` = No,
#'     `3` = Borderline, `9` = Don't know).}
#'   \item{arth_raw}{Doctor ever said you had arthritis (`MCQ160A`).}
#'   \item{asthma_raw}{Ever been told you have asthma (`MCQ010`).}
#'   \item{chd_raw}{Ever told you had coronary heart disease (`MCQ160C`).}
#'   \item{angina_raw}{Ever told you had angina/angina pectoris (`MCQ160D`).}
#'   \item{stroke_raw}{Ever told you had a stroke (`MCQ160F`).}
#'   \item{copd_raw}{Ever told you had COPD (`MCQ160O`).}
#' }
#' @source U.S. Centers for Disease Control and Prevention (CDC), National Center
#'   for Health Statistics (NCHS), National Health and Nutrition Examination Survey
#'   Data 2017-2018 (`DEMO_J`, `BPQ_J`, `DIQ_J`, `MCQ_J`, `BMX_J`),
#'   \url{https://wwwn.cdc.gov/nchs/nhanes/continuousnhanes/default.aspx?BeginYear=2017}.
#'   Released into the public domain.
#' @examples
#' head(nhanes_ncd[, c("seqn", "sdmvpsu", "sdmvstra", "age", "pir", "htn_raw", "dm_raw")])
#' table(nhanes_ncd$dm_raw, useNA = "ifany")
"nhanes_ncd"
