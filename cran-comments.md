## Resubmission / Update: SurveyNCD 0.4.0 (prior CRAN release: 0.2.0)

### Changes since CRAN 0.2.0
Version 0.3.0 was an internal development milestone; 0.4.0 is the first CRAN
release after 0.2.0. Full details are in `NEWS.md`. In summary:

* **Exact tie-invariant Deville influence-function variance (0.3.0)**:
  `survey_concentration_index()` now defaults to `se_method = "linearized"`,
  evaluating Deville (1999) / Kakwani et al. (1997) Gateaux influence
  functions via `survey::svymean()` to propagate uncertainty from estimated
  outcome means and cumulative-weight mid-ranks alongside strata and PSUs, and
  supports calibrated and replicate-weight (`svyrep.design`) designs cleanly.
* **Design-based factor decomposition (0.3.0)**:
  New `survey_concentration_decomposition()` and `autoplot()` method
  implementing Wagstaff-van Doorslaer-Watanabe (2003) decomposition with joint
  influence-function SEs and Student's *t* (`survey::degf()`) intervals.
* **Correlated concentration contrasts & predictive margins (0.4.0)**:
  New `survey_concentration_diff()` compares concentration indices across
  subpopulations (`by`) or paired outcomes (`outcome2`) via stacked Deville
  influence functions in `survey::svytotal()` / `survey::svycontrast()`;
  new `survey_adjusted_prevalence()` and `autoplot()` method implement Graubard
  & Korn (1999) / Bieler et al. (2010) complex-survey predictive margins, `aPD`,
  and `aPR`.
* **O/E clustering inference, design diagnostics & CIAF anthropometry (0.4.0)**:
  `mm_patterns()` adds log-scale delta-method `oe_se`, `oe_lower`, `oe_upper`,
  and `oe_p`; new `survey_diagnostics()` reports Kish Unequal Weighting Effect
  (`uwe`), lonely-PSU strata, `n_eff`, and NCHS-inspired reliability flags;
  new `who_anthro_ciaf()` adds the Svedberg (2000) / Nandy et al. (2005)
  7-group Composite Index of Anthropometric Failure; `who_anthro_score()`,
  `recode_binary()`, and design helpers strip `haven_labelled` attributes
  without adding `haven` to Imports.
* **New bundled public-domain dataset (0.3.0)**: `nhanes_ncd` (5,569 adults
  aged 20+ from U.S. CDC NHANES 2017-2018, replacing the old 2009-2010 vignette
  extract with a documented, packaged dataset).

### Test environments
* win-builder: R Under development (unstable) (2026-12-12 r91071 ucrt),
  Windows Server 2022 x64 (build 20348) (`d:/RCompile/CRANguest/R-devel/`).
* Local: Windows 11 x64 (build 26300), R 4.6.0 (2026-04-24 ucrt), checked
  directly against the built tarball `SurveyNCD_0.4.0.tar.gz` with
  `R CMD check --as-cran`.

### R CMD check results
* win-builder (R-devel): `0 errors | 0 warnings | 1 NOTE`.
  - All DOIs, ORCID, URLs, top-level files (`README.md`, `NEWS.md`),
    examples, `testthat.R` (13s), vignettes (20s), PDF manual (13s), and
    HTML manual passed cleanly.
  - 1 NOTE regarding `Possibly misspelled words in DESCRIPTION`:
    - `Deville`, `Graubard`, `Korn`, `Nandy`, `Svedberg`, `Watanabe`:
      author surnames cited in peer-reviewed statistical literature.
    - `NCHS`, `NHANES`: official U.S. CDC National Center for Health
      Statistics / National Health and Nutrition Examination Survey acronyms.
    - `Anthropometric`: standard epidemiological term capitalized inside
      `"Svedberg-Nandy Composite Index of Anthropometric Failure"`.
* Local (`R 4.6.0 --as-cran`): `0 errors | 0 warnings | 2 NOTEs` (local network
  `libcurl` resets to `doi.org` and absent `pandoc` in check subshell PATH;
  DOIs, `README.md`, and `NEWS.md` all verified OK on win-builder above).

### Notes for CRAN reviewers
* `convey`, `xgboost`, `sf` and `srvyr` remain in Suggests and are guarded with
  `requireNamespace()` / `skip_if_not_installed()` in code, examples,
  vignettes, and tests.
* Author names and domain terms are registered in `inst/WORDLIST`.
* The gradient boosting module (`survey_xgboost()`, `survey_shap()`,
  `plot_shap_summary()`) remains explicitly documented as exploratory.
