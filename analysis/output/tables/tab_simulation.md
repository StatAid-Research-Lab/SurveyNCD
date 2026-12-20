Table: Monte Carlo evaluation over 1000 independent samples from the synthetic population (142,133 adults; 64,169 children) using SurveyNCD v0.3.0 (exact linearized SEs and design t degrees of freedom). Monte Carlo SE of coverage is ~0.7 points.

|Estimand                  |Method                  | True value| Mean estimate| Rel. bias %| Empirical SE| Mean model SE| SE ratio| Coverage %|
|:-------------------------|:-----------------------|----------:|-------------:|-----------:|------------:|-------------:|--------:|----------:|
|Multimorbidity prevalence |Full design (SurveyNCD) |     0.0949|        0.0953|         0.4|       0.0093|        0.0094|     1.01|       95.5|
|                          |Weights only            |           |        0.0953|         0.4|       0.0093|        0.0078|     0.84|       90.7|
|                          |Unweighted, iid         |           |        0.0959|         1.1|       0.0075|        0.0065|     0.87|       90.5|
|CI: number of conditions  |Full design (SurveyNCD) |     0.0275|        0.0284|         2.9|       0.0261|        0.0261|     1.00|       94.6|
|                          |Weights only            |           |        0.0284|         2.9|       0.0261|        0.0236|     0.90|       92.6|
|                          |Unweighted, iid         |           |        0.0331|        20.0|       0.0223|        0.0199|     0.89|       91.5|
|Erreygers CI: diabetes    |Full design (SurveyNCD) |     0.0793|        0.0798|         0.6|       0.0158|        0.0158|     1.00|       94.8|
|                          |Weights only            |           |        0.0798|         0.6|       0.0158|        0.0150|     0.95|       93.9|
|                          |Unweighted, iid         |           |        0.0819|         3.2|       0.0136|        0.0131|     0.97|       94.3|
|Stunting prevalence       |Full design (SurveyNCD) |     0.2684|        0.2676|        -0.3|       0.0206|        0.0199|     0.97|       93.4|
|                          |Weights only            |           |        0.2676|        -0.3|       0.0206|        0.0165|     0.80|       88.7|
|                          |Unweighted, iid         |           |        0.2642|        -1.6|       0.0159|        0.0135|     0.85|       88.9|
|CI: stunting              |Full design (SurveyNCD) |    -0.2589|       -0.2591|        -0.1|       0.0349|        0.0341|     0.98|       94.5|
|                          |Weights only            |           |       -0.2591|        -0.1|       0.0349|        0.0321|     0.92|       92.9|
|                          |Unweighted, iid         |           |       -0.2657|        -2.6|       0.0288|        0.0273|     0.95|       93.6|
