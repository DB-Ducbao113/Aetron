# AETRON — Independent Scientific Verification Report (Deliverable 10)

**Date:** 2026-12-02  
**Branch:** `research/application-level-validation`  
**Frozen scientific runtime:** `6579d87ca5a98b16307905926d09b44c44c75d19` (verified untouched)  
**Review Process:** Independent read-only audit across all 10 mandatory verification criteria → remediation of 6 required findings + 4 hardening recommendations → full re-run of deterministic & registry suites.  
**Final Verdict:** **PASS (with preserved governance restrictions: `P8 NOT TESTED`, `P9 GATED`, Global `G08 FAIL`, `Z3/G06 BLOCKED`, `APP-EMP-20261202-01` awaiting supervisor approval).**

---

## 1. Verification Matrix (All 10 Mandatory Criteria)

| # | Criterion | Initial Audit | Remediation Applied | Final Status | Verified Evidence |
|---|---|---|---|---|---|
| 1 | **Original paper citations** | FAIL (5 discrepancies: Gilgen-Ammann PMCID `PMC7332295`, Spang initial `P.` & missing ISPRS DOIs, IOD `C15–C18`, ADVIO concept vs v3 DOI, `APP-C0x` ID collision) | Fixed PMCID → `PMC7381051`; `Spang, R. P.` + ISPRS DOIs `10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022` & `-443-2022`; IOD → `C17–C19`; ADVIO → `10.5281/zenodo.1476931`; aligned `APP-C08`/`APP-C09` across protocol & JSON registry. | **PASS** | `APPLICATION_VALIDATION_PROTOCOL_20261202.md`, `application-validation-registry.json`, `citation-registry.json` |
| 2 | **Correct reference methods** | PASS | Retained exact trundle-wheel, video/manual step count, indirect calorimetry vs Compendium separation, and Google Maps mapped-reference disclaimer. | **PASS** | Protocol §2–3, Field Guide §3, `app_validation_eval.py` |
| 3 | **Actual runtime integration & invariance** | FAIL (1 broken path `local_workout.dart`, 2 abbreviated paths, `.gitignore` hiding `tooling/verification/app_validation/`) | Fixed to `lib/features/workout/data/local/schema/local_workout.dart`, expanded full paths, force-tracked `tooling/verification/app_validation/` (`git add -f`). Verified zero diff vs `6579d87` on `lib/`, `ios/`, `android/`, `backend/`, `assets/`, `pubspec.*` and zero diff on `docs/scientific_presentation/slides/`. | **PASS** | `git diff --stat 6579d87`, `git diff --stat origin/research/scientific-presentation -- docs/scientific_presentation/slides/` |
| 4 | **Dataset suitability** | PASS | All 15 public datasets audited across 8 criteria; local `tooling/data/` absence verified (`False`); all 15 `EXPOSED` (`Z3/G06 BLOCKED`); new protocol `APP-EMP-20261202-01` marked `AWAITING SUPERVISOR APPROVAL — NOT EXECUTED`. | **PASS** | `APPLICATION_BENCHMARK_AND_GAP_MATRIX_20261202.md` §3, `p0_holdout_membership_20261201.json` |
| 5 | **Metric arithmetic & deterministic fixtures** | PASS | Hand-checked Trial 1 & Trial 2 oracles (`MAE=50.0`, `RMSE=58.309519`, `bias=-30.0`, `MAPE=3.0%`, `speed=6.0 km/h`, `pace=600.0 s/km`, `cadence=125.0 spm`, `step_len=80.0 cm`). Re-ran `test_app_validation_eval.py`: **7/7 PASS**. | **PASS** | `tooling/verification/app_validation/test_app_validation_eval.py` |
| 6 | **Matched support** | PASS (1 hardening note) | Hardened `p8_private_dir` to default `cadence_interval_matches_reference=False` unless explicitly verified; elapsed time never substituted for moving time; incompatible intervals & clock domains blocked. | **PASS** | `app_validation_eval.py` L169, L425–530, L357–366 |
| 7 | **Absence of reference leakage** | PASS | Ground truth strictly evaluation-only; no fabricated channels; no stitched GNSS+IMU; `p8_reference_template.json` has zero fabricated physical values. | **PASS** | `app_validation_eval.py`, `p8_reference_template.json` |
| 8 | **Appropriate acceptance criteria** | PASS (2 minor notes) | Scoped `< 5%` step target strictly to `steps_walking_controlled` (separating `steps_all_modes_descriptive`); guarded single-trial verdict to `SINGLE_TRIAL_APE_ONLY` (`mape_pct: None`, `single_trial_ape_pct` separate); `composite_application_score: None`. | **PASS** | `app_validation_eval.py` L649–705, `test_app_validation_eval.py` |
| 9 | **Correct missing-data behavior** | PASS | `reference == 0` omits APE (`ape_omitted_reason: "reference_zero"`); unavailable stays `None`/`NOT_TESTED`; all unobserved physical P8 measurements remain `NOT TESTED`. | **PASS** | `test_app_validation_eval.py`, `report.js`, `index.html` |
| 10 | **Negative results & HTML report QA** | PASS (1 minor UX note) | All 12 negative results & governance states preserved; updated `report.js` to clear stale inputs on `null` JSON import; rebuilt `index.html`; verified `details.wp == 16`, `figure.chart == 29`, `figure.app-chart == 2`, zero external network resources, `verify_benchmark_registry.py` PASS, `check_sources.py` PASS. | **PASS** | `docs/scientific_presentation/report/index.html`, `check_sources.py`, `verify_benchmark_registry.py` |

---

## 2. Deterministic Test Receipts (Post-Remediation)

| Suite | Command | Result |
|---|---|---|
| Workstream D Evaluation Tool | `python -m unittest discover -s tooling/verification/app_validation -v` | **7/7 PASS** |
| Authorized P8 Evidence Tool | `python -m unittest discover -s tooling/verification/p8 -v` | **3/3 PASS** |
| Benchmark Registry Oracle | `python docs/scientific_presentation/evidence/verify_benchmark_registry.py` | **PASS** (257 entries, 29 charts, 130 oracles, 10 digests) |
| Immutable Source Link Check | `python docs/scientific_presentation/qa/check_sources.py` | **PASS** (16 WPs, 37 citations, 25 code slices, 100 immutable links) |
| HTML Builder & Offline Check | `python docs/scientific_presentation/report/build_report.py` + structural assertions | **PASS** (`#application-validation` A–E present, 0 external fetches, 0 slide edits, 0 runtime diffs) |

---

## 3. Preserved Governance & Scope Limitations

- **Physical iPhone validation (P8):** Remains **`NOT TESTED`** (`R01–R03`, all 14 scenarios). No physical evidence was fabricated.
- **Formal thesis closure (P9):** Remains **GATED**.
- **Global G08:** Remains **`FAIL`** (shipping Xu stationary `107` false steps, 2 unavailable live iPhone Isar DB fixtures, active `EC-P6-03` provenance `6/7 FAIL`).
- **Protected empirical evaluation (`Z3/G06`):** Remains **`BLOCKED`** (`0` unseen protected members; all 15 candidate datasets are `EXPOSED` and absent from local `tooling/data/`).
- **New offline empirical scoring:** Protocol `APP-EMP-20261202-01` is prepared and **NOT EXECUTED** pending supervisor approval.
