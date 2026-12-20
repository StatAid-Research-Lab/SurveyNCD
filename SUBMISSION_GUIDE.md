# SurveyNCD: Submission Guide (v0.4.0 & The R Journal)

Updated **2026-12-20** for **SurveyNCD v0.4.0** (live on CRAN) and **The
R Journal** (`rjtools` workflow).

------------------------------------------------------------------------

## 0. Current Verification Status

| Item | Status |
|----|----|
| **SurveyNCD 0.4.0** (`R/`, `data/`, `vignettes/`, `man/`) | **CRAN Published (`0.4.0`).** `274` `testthat` assertions pass (`FAIL 0 \| WARN 0 \| SKIP 0`); local & win-builder R-devel (`0 errors \| 0 warnings \| 1 NOTE`) checks passed; accepted and live on CRAN (`2026-12-20`) |
| Bundled public-domain U.S. CDC NHANES 2017–2018 extract (`nhanes_ncd`) + synthetic ground-truth data (`ncd_survey`, `child_anthro`) | **Verified.** Generated cleanly via `data-raw/` |
| Full analysis, cross-package validation (`convey 1.0.1`, `rineq 0.3.0`), tie-invariance tests, official BDHS/MICS7 benchmarks (`analysis/05_official_surveys_benchmark.R`), and 500–1,000-replicate bootstrap & Monte Carlo simulation (`analysis/run_all.R`) | **Verified.** Runs end-to-end in ~1.4 min (skips restricted BDHS/MICS step automatically unless `SURVEYNCD_BDHS_PATH`/`SURVEYNCD_MICS_PATH` are set); tables and figures synced to `rjournal/` |
| **The R Journal** manuscript (`rjournal/mia.Rmd`, `rjtools` format) | **Ready for Submission.** Renders cleanly (`mia.pdf` = 19 pages, self-contained `mia.html`); clean ZIP (`1.83 MB`, 46 files) verified via isolated temp extraction & rebuild |
| **Action required by author for journal submission** | **(1)** Review disclosures/affiliation in `mia.Rmd` & `motivation-letter.md` and update `date:` in `mia.Rmd` to your submission day (rebuilding `mia.Rmd` if dated after `2026-12-14`); **(2)** Upload `release_artifacts/v0.4.0/journal/surveyncd_rjournal_submission.zip` and `motivation-letter.pdf` to *The R Journal* |

------------------------------------------------------------------------

## 1. Required Submission Order

**Step A: Release `SurveyNCD 0.4.0` to CRAN and GitHub first.**  
*The R Journal* requires the exact package version described in the
manuscript to be published on CRAN (and the repository publicly
accessible) at submission time. Because `mia.Rmd` describes `v0.4.0`
capabilities
([`survey_adjusted_prevalence()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_adjusted_prevalence.md),
[`survey_concentration_diff()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_concentration_diff.md),
log-scale `O/E` inference in
[`mm_patterns()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/mm_patterns.md),
[`survey_diagnostics()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/survey_diagnostics.md),
[`who_anthro_ciaf()`](https://github.com/StatAid-Research-Lab/SurveyNCD/reference/who_anthro_ciaf.md),
`haven_labelled` unclassing, plus `v0.3.0` Deville IF variance and
`nhanes_ncd`), upload `v0.4.0` to CRAN before submitting the article.

**Step B: Submit the `rjournal/` package article to *The R Journal*.**  
Do not submit the same software article simultaneously to another
journal (such as JOSS) while under review at *The R Journal*.

------------------------------------------------------------------------

## 2. Releasing SurveyNCD v0.4.0 (CRAN & GitHub)

1.  Run final CRAN pre-flight checks and win-builder on Windows/R 4.6+:

    ``` r

    devtools::check(args = "--as-cran")
    devtools::check_win_devel()
    ```

2.  Review `cran-comments.md` (already populated for v0.4.0) and submit
    to CRAN:

    ``` r

    devtools::submit_cran()
    ```

3.  Confirm CRAN’s confirmation e-mail and wait for acceptance.

4.  Commit, push to `https://github.com/StatAid-Research-Lab/SurveyNCD`,
    and create GitHub release tag `v0.4.0` using the `NEWS.md` v0.4.0
    notes (keeping restricted BDHS/MICS microdata excluded from
    git/tarball).

------------------------------------------------------------------------

## 3. Author Review Checklist Before Uploading `rjournal/`

Before creating the submission zip, review and confirm accuracy of:

1.  **AI Disclosure (`rjournal/mia.Rmd`, Acknowledgements and
    disclosures):** Confirm the exact disclosure matches how you
    personally directed, reviewed, ran, and verified every file and
    mathematical result.
2.  **Funding & Affiliation:** Confirm `"No external grant funding"`,
    affiliation
    (`"StatAid Research Lab & Department of Statistics, Jagannath University"`),
    and consent to thank Prof. Md. Atiqul Islam.
3.  **Cover Letter (`rjournal/motivation-letter/motivation-letter.md` /
    `.pdf`):** Read through once and confirm contact details
    (`sujonsgc@gmail.com`, ORCID `0009-0001-1032-2818`).
4.  **Submission Date:** Notice `date: "2026-12-14"` in
    `rjournal/mia.Rmd` YAML must match your submission date if
    `rjtools::check_date()` is re-run on a later calendar day.

------------------------------------------------------------------------

## 4. Rebuilding the Validation Pipeline & `rjournal/` Files

From the repository root:

``` r

# 1. Re-run full analysis, convey/rineq validation, bootstraps, official benchmarks & 1,000-rep simulation
source("analysis/run_all.R")

# 2. Rebuild both PDF and self-contained HTML from rjournal/mia.Rmd (internet needed for Views.rds in HTML)
unlink(c("rjournal/mia.R", "rjournal/mia.log", "rjournal/RJwrapper.log", "rjournal/RJwrapper.aux"))
rmarkdown::render("rjournal/mia.Rmd", output_format = "all")

# 3. Rebuild cover letter PDF if edited
rmarkdown::render("rjournal/motivation-letter/motivation-letter.md")
```

To verify `rjtools` checks locally **from the repository root** (passing
`"rjournal"` because `rjtools` resolves `here::here()` relative to the
project root; remove `.log`/`.aux`/`.out` files before zipping):

``` r

rjtools::check_filenames("rjournal")
rjtools::check_structure("rjournal")
rjtools::check_folder_structure("rjournal")
rjtools::check_unnecessary_files("rjournal")
rjtools::check_cover_letter("rjournal")
rjtools::check_title("rjournal")
rjtools::check_section("rjournal")
rjtools::check_abstract("rjournal")
rjtools::check_pkg_label("rjournal")
rjtools::check_packages_available("rjournal")
rjtools::check_bib_doi("rjournal")
rjtools::check_csl("rjournal")
withr::with_dir("rjournal", rjtools::check_date(".", "mia.Rmd"))
```

*(Note: `rjtools::check_spelling()` in `rjtools 1.0.18.1` expects
`\section*{References}` while Pandoc `--natbib` emits
`\bibliography{mia.bib}`; check body prose spelling directly via
`hunspell` if desired.)*

------------------------------------------------------------------------

## 5. Submitting to *The R Journal*

Package the clean `rjournal/` folder (ensuring no leftover `.log`,
`.aux`, `.out`, or temporary `mia.knit.md` files) containing:

- `mia.Rmd`, `mia.bib`, `mia.R`, `mia.tex`, `mia.pdf`, `mia.html`
- `RJournal.sty`, `RJwrapper.tex`
- `figures/`, `tables/`, `motivation-letter/`

Upload via <https://journal.r-project.org/submissions.html> as a
**Contributed research article**, link the GitHub repository URL
(`https://github.com/StatAid-Research-Lab/SurveyNCD`), and reference the
live CRAN release of `SurveyNCD 0.4.0`.
