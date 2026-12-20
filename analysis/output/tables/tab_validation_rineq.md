Table: Concentration index validation (n = 2,054): SurveyNCD v0.3.0 exact linearized SE vs v0.2.0 fixed-rank convenient-regression SE, a 1,000-replicate design bootstrap recomputing ranks and means in every replicate, and rineq 0.3.0 (rank\_gwt, linreg\_delta with HC3 robust SE ignoring strata and clusters).

|Outcome              | SurveyNCD CI| rineq (rank_gwt) diff| SE: v0.3.0 linearized| SE: v0.2.0 fixed| SE: 1000-rep bootstrap| SE: rineq HC3 (iid)|
|:--------------------|------------:|---------------------:|---------------------:|----------------:|----------------------:|-------------------:|
|Hypertension         |        0.103|               7.4e-05|                 0.035|            0.032|                  0.036|               0.032|
|Diabetes             |        0.320|               2.3e-04|                 0.056|            0.060|                  0.056|               0.051|
|Depression           |       -0.194|               1.4e-04|                 0.057|            0.063|                  0.056|               0.057|
|Number of conditions |        0.025|               1.8e-05|                 0.028|            0.027|                  0.027|               0.023|
|Multimorbidity       |        0.036|               2.6e-05|                 0.054|            0.054|                  0.055|               0.048|
