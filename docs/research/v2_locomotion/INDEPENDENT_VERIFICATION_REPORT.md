# Walking verification and independent-review status

## Supervisor follow-up

The **independent protected review remains BLOCKED**. This follow-up supplies reproducible check outputs for an independent custodian. It records no independently signed protected payload receipt, access log or score. The independent review below concerns the historical Development and Validation submission.

| Verification | Follow-up result |
|---|---|
| Recompute coverage from pinned source tree and scoped files | 103 canonical Development recording directories, 73 offered entries, 68 loaded and eligible, five excluded parent entries. Validation 13/13 eligible. All 696 cached CiTIUS files checked against pinned Git blob IDs matched. The scoped cache omits 929 other source files. Protected membership metadata matched 20 participants, 26 recording paths and 364 file entries. Zero protected payloads read. |
| Check source provenance and immutable artifacts | MotionSense's three archive hashes, the Oxford acceleration-only tree, ShakeUnlock acceleration and metadata against the V1 receipt, and both Walking model files and the historical RF reference passed byte-level checks. New gyro archive and metadata hashes are recorded from the author's site. The two historical scoring source hashes match the submitted manifest. |
| Check historical recognition denominators | Both frozen candidates have all-window FPR 20/222 (9.01%). The preserved pure-75% figures are 5/185 and 4/185. Published and Stage A adapted comparisons have separate cohorts. |
| Replay recorded inputs through frozen seams | ShakeUnlock reproduced 97/290 standing Oak positives. Both candidate adapters had residual false steps. Matched CiTIUS bouts showed worse retention and MAE for both gates. The replay examined 11,450 Python/Dart inference vectors and 15 feature-parity windows. |
| Check application seam controls | Python unit suite 7 passed. Targeted Flutter GNSS, finalization and save suites 56 passed and one iPhone snapshot skipped. Worker regressions 48 passed. Windows Isar and the actual worker were also exercised on selected results from the matched replay. See the [integration record](INTEGRATED_FALSE_MOTION_RESULTS.md) and [worker receipt](walking_worker_receipt_20261202.json). |
| Account for verification limits | A broader Flutter run recorded 59 passes, nine skips and one MET fixture SHA failure. The Windows checkout used CRLF and hashed to `36e2ba24abe82cb9d58ebdd90988be7399a2769be78eaa3c3724b0968dbf7ea2`. The committed bytes match the expected `07380519948cfea200a76726bb136a4f4ad64434ea663c3742f05da8001ebf8a`. The skips include macOS-specific Isar fault injection and the unavailable iPhone snapshot. No physical-device or deployed-worker pass is claimed. |

[Dataset and freeze receipt](walking_coverage_receipt_20261202.json) · [Replay totals](walking_oak_results_20261202.json) · [Protected preflight](PROPOSED_PROTECTED_Z3_EVALUATION_PACKET.md)

## Historical independent review of submission 177723d4

- **Reviewer Role:** Independent Empirical Verification Reviewer (Read-Only Subagent Audit)
- **Audit Date:** `2026-12-02`
- **Audited Branch / Base:** `research/v2-locomotion-recognition` vs. `ekf` (`ca18f524b72b4911fe390758a5cc2c425835e168`)
- **Overall Verdict:** **`PASS_WITH_MINOR_NOTES` (All Minor Notes Resolved Prior to Commit)**

---

## 1. Mandatory Verification Checklist

| # | Audit Criterion | Status | Exact Evidence |
|---|---|---|---|
| 1 | Zero production files modified (`lib/`, `ios/`, `backend/`, `pubspec.lock`) | **PASS** | `git diff --name-status ca18f524... -- lib/ ios/ backend/ pubspec.lock` verified empty (`0` files); `pubspec.lock` restored after Flutter verification. |
| 2 | Protected Z3 Custody (CiTIUS & MotionSense) | **PASS** | CiTIUS manifest `45 Dev / 12 Val / 20 Protected Z3` (`0` overlap); on-disk `tooling/data/v2_datasets/citius_dev_val/DATA/` verified to contain exactly `57` user dirs (`45 Dev + 12 Val`) and **`0` Protected Z3 dirs**. MotionSense manifest `14 Dev / 5 Val / 5 Protected Z3`; `empirical_dev_val_results_20261202.json` confirms `protected_z3_accessed: false` and `validation_participants: [2, 3, 12, 15, 22]`. |
| 3 | Numerical Parity (`empirical_dev_val_results_20261202.json` vs MD/HTML) | **PASS (Typo Fixed)** | `ORIGINAL_REPRODUCTION_REPORT.md`, `PROPOSED_PROTECTED_Z3_EVALUATION_PACKET.md`, `AETRON_V2_LOCOMOTION_REPORT.html`, and all Stage B metric/CI tables match JSON `100%`. Prose count typo `1,274` in `COMPONENT_BENCHMARK_RESULTS.md:12` corrected to `2,038` (`dev_balanced_train_windows`). |
| 4 | V2-01 Per-Event False-Step Attribution & Python Unit Tests | **PASS** | `deterministic_smoke_results_20261202.json` (`PER_EVENT_MATCHED_INTERVAL_NO_NET_CANCELLATION`) matches `INTEGRATED_FALSE_MOTION_RESULTS.md`. S09 (`C3` spillover `4`, `C5` `1`) and S11 (`C3` spillover `3`, `C5` `0`, `aligned_gps_edges=True`) preserved. Live `python -m unittest tooling/v2_locomotion/test_v2_locomotion.py -v` → **`7/7 PASS` (`1.018 s`)**. |
| 5 | V2-03 Real Flutter Production-Seam Execution | **PASS** | Live `flutter.bat test test/research/v2_locomotion/v2_locomotion_authorization_test.dart --reporter expanded` compiled cleanly and passed **`3/3`** (`13/13` with V1 regression suites, exit code `0`). |
| 6 | Frozen Model SHA-256 Hashes (`tooling/data/v2_models/`) | **PASS** | `100%` exact SHA-256 match across disk, JSON, and markdown: SVM (`8576fa1e...1794b044`, `70,996 B`), RF-40 (`585d26e8...938526`, `135,772 B`), RF-400 (`933a5c53...bbae739f`, `1,731,914 B`). |
| 7 | V2-08 Deliverables Completeness & Governance Integrity | **PASS** | All 12 deliverables + manifests + HTML + JSONs present and refreshed. Running NOT promoted; KU-HAR (`PENDING_DIRECT_ARCHIVE_MIRROR`) & unprovisioned V1 archives disclosed; Production Adoption `DEFERRED`; `P8 NOT TESTED`, `P9 GATED`, `G08 FAIL`, `Z3/G06 BLOCKED` preserved. |

---

## 2. Independent Summary Verdict

The V2 Empirical Development/Validation packet satisfies all Scientific Supervisor pre-execution corrections (`V2-01` through `V2-07`) and deliverables (`V2-08`) with zero Protected Z3 leakage and zero production runtime changes. Recommended for Scientific Supervisor review to authorize independent single-pass Protected Z3 evaluation of the two frozen Walking candidates (`P17_TRANSFER_DISJOINT_SVM` and `C1_AETRON_ADAPT`).
