Table: Empirical demonstration of new v0.4.0 SurveyNCD estimators across BDHS 2022, MICS7 2025, and U.S. CDC NHANES 2017-2018.

|Dataset                                |Analysis                                                  |Result                                               |
|:--------------------------------------|:---------------------------------------------------------|:----------------------------------------------------|
|BDHS 2022 (n = 13,848 BP / 13,550 FBG) |survey_concentration_diff(): HTN Urban - Rural (EI)       |diff = +0.032 (-0.014, 0.078), p = 0.176             |
|BDHS 2022                              |mm_patterns(): Comorbid HTN + DM clustering (O/E)         |O/E = 1.64 (1.55, 1.75), p = <1e-04                  |
|BDHS 2022                              |survey_adjusted_prevalence(): DM Highest vs Lowest aPR    |aPR = 2.20 (1.87, 2.60), aPD = +12.8 pp              |
|BDHS 2022                              |survey_diagnostics(): Kish UWE & NCHS division audit      |UWE = 1.25, df = 658; 16/16 reliable cells           |
|MICS7 2025 (n = 22,188 complete CIAF)  |who_anthro_ciaf(): Overall CIAF & MAF (>= 2)              |CIAF = 35.8% (35.1-36.6%), MAF = 19.7%               |
|MICS7 2025                             |survey_concentration_diff(): Stunting Urban - Rural (EI)  |diff = -0.033 (-0.066, 0.000), p = 0.0505            |
|MICS7 2025                             |survey_adjusted_prevalence(): CIAF Richest vs Poorest aPR |aPR = 0.58 (0.54, 0.63), aPD = -18.7 pp              |
|NHANES 2017-18 (n = 5,569)             |mm_patterns() & survey_diagnostics(): HTN + DM O/E & UWE  |O/E = 2.19 (1.97, 2.43); UWE = 2.34 (12/12 reliable) |
