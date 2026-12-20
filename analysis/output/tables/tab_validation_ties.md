Table: Sensitivity of concentration index estimates to 50 random row permutations on tied socioeconomic data (synthetic quintiles in ncd\_survey and real U.S. NHANES 2017-2018 poverty-income ratio pir).

|Dataset                            |Method                        | Min est.| Max est.| Spread|
|:----------------------------------|:-----------------------------|--------:|--------:|------:|
|ncd_survey (wealth_quintile)       |SurveyNCD 0.1.0 (row-order)   |    0.011|    0.029|  0.018|
|ncd_survey (wealth_quintile)       |rineq 0.3.0 (default rank_wt) |    0.011|    0.029|  0.018|
|ncd_survey (wealth_quintile)       |SurveyNCD 0.3.0 (mid-rank)    |    0.020|    0.020|      0|
|nhanes_ncd (pir, 838 ties at 5.00) |rineq 0.3.0 (default rank_wt) |   -0.015|   -0.005| 0.0096|
|nhanes_ncd (pir, 838 ties at 5.00) |SurveyNCD 0.3.0 (mid-rank)    |   -0.010|   -0.010|      0|
