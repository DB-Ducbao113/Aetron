# AETRON — Independent Scientific Verification Report (Post-AV-01–AV-07 Remediation)

**Date:** 2026-12-02  
**Branch:** `research/application-level-validation`  
**Frozen scientific runtime:** `6579d87ca5a98b16307905926d09b44c44c75d19` (verified **0 files changed** in `lib/`, `ios/`, `android/`, `backend/`, `assets/`, `pubspec.*`)  
**Slides invariance:** `docs/scientific_presentation/slides/` (verified **0 files changed**)  
**Final Verdict:** **PASS across AV-01 through AV-07** (with preserved governance states: `P8 NOT TESTED`, `P9 GATED`, Global `G08 FAIL`, `Z3/G06 BLOCKED`, `APP-EMP-20261202-02` awaiting supervisor approval).

---

## 1. Independent Verification of AV-01 through AV-07

| Item | Verified Scope | Independent Verdict | Key Evidence |
|---|---|---|---|
| **AV-01** | Matched step-count intervals (sub-bout 100 vs 102 w/ 1200 full workout → 2% APE; unmatched sub-bout → `INCOMPATIBLE_INTERVAL`, no APE) | **PASS** | `app_validation_eval.py:572-722`, `test_app_validation_eval.py:23-75` (`8/8 PASS`), `p8_reference_template.json` |
| **AV-02** | Affirmative compatibility, elapsed vs moving speed/pace separation, live UI support guard, exact-ms coverage preference, unavailable/partial states preserved, derived full-route mean step length separated from estimator, 15-metric evaluator capability audit | **PASS** | `app_validation_eval.py:124-128, 428-460, 883-1130`, `test_app_validation_eval.py:79-146`, `APPLICATION_BENCHMARK_AND_GAP_MATRIX_20261202.md` §2b |
| **AV-03** | Stratified grouping (`mode`, `reference_method`, `protocol_identity`, `measurement_support`), no cross-mode masking (Walk 2%, Run 10%, Cycle 1% → pooled 4.333% `DESCRIPTIVE_POOLED_ONLY`, `global_application_pass: false`), duplicate `trial_id` rejected, controlled Walking step target scoped strictly to `controlled_walking`, full denominators | **PASS** | `app_validation_eval.py:1200-1387`, `test_app_validation_eval.py:150-230` |
| **AV-04** | Partial integrity (`PARTIAL_OBSERVED`) never returns `PASS`, bare `approved_worker=True` rejected without verified `build.json`/`evidence.json`/session provenance, canonical reconciliation policy delta separated from custody, active `EC-P6-03 FAIL` preserved | **PASS** | `app_validation_eval.py:155-378`, `test_app_validation_eval.py:233-328` |
| **AV-05** | HTML displays all imported trials without overwriting same-mode trials, badges `MANUAL INPUT` vs `IMPORTED EVIDENCE` vs `INDEPENDENTLY VERIFIED` vs `INTEGRITY FAIL`, validates `aetron.app_validation.v2` schema, displays evaluator outputs verbatim without silent recomputation, preserves restrictions/denominators/`NOT TESTED`, slides untouched | **PASS** | `report.js`, `build_report.py`, `index.html`, `node tooling/verification/app_validation/test_html_av05.cjs` (**ALL PASS**) |
| **AV-06** | INTERLIVE Steps `≤ 5%` clinical/criterion vs `10–15%` general-population context; reference display resolution distinguished from uncalibrated uncertainty (removed `±10 m` / `±0.5 m`); non-equivalence to Gilgen-Ammann watch/trundle-wheel explicit | **PASS** | `APPLICATION_VALIDATION_PROTOCOL_20261202.md`, `P8_MINIMAL_PHYSICAL_FIELD_GUIDE_20261202.md`, `application-validation-registry.json` |
| **AV-07** | Revised executable protocol `APP-EMP-20261202-02` covers all 14 required fields per cohort; PedEval excluded (unresolved rights/custody); CC BY 4.0 datasets (TU Wien Walk, TU Wien Cycle, Oxford WPD) provisioned & MD5/SHA-256 verified in gitignored `tooling/data/` with 10/10 route membership verified; test-only replay adapters synthetic smoke-tested (`3/3 PASS`); zero new empirical scoring executed | **PASS** | `APP_EMP_20261202_02_REVISED_PROTOCOL.md`, `dataset_provisioning_receipts_20261202.json`, `offline_replay_adapter.py`, `test_offline_replay_adapter.py` (`3/3 PASS`) |

---

## 2. Final Re-Run Test Receipts (Post Cross-Document Polish)

| Suite | Command | Result |
|---|---|---|
| Evaluator v2 + AV-07 Synthetic Adapters | `python -m unittest discover -s tooling/verification/app_validation -v` | **11/11 PASS** (8 evaluator + 3 adapter smoke tests) |
| AV-05 HTML / JS Regression | `node tooling/verification/app_validation/test_html_av05.cjs` | **ALL PASS** |
| Authorized P8 Evidence Tool | `python -m unittest discover -s tooling/verification/p8 -v` | **3/3 PASS** |
| Benchmark Registry Oracle | `python docs/scientific_presentation/evidence/verify_benchmark_registry.py` | **PASS** (257 entries, 29 charts, 130 oracles, 10 digests) |
| Immutable Source & Link Audit | `python docs/scientific_presentation/qa/check_sources.py` | **PASS** (16 WPs, 37 citations, 25 code slices, 100 immutable links) |
