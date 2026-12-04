# Component Benchmark Results — Empirical Dev/Val Execution (Stages B & C)

- **Execution Date:** `2026-12-02`
- **Machine-Readable Evidence:** `docs/research/v2_locomotion/empirical_dev_val_results_20261202.json`
- **Protected Z3 Custody:** **Z3 blocked and unscored.** The preflight receipt records protected tree metadata only.
- **Denominators & CI Method (V2-07):** Both `all_windows` (`n=1,131`) and `pure75_windows` (`n=1,037`, matching Casado 2020 `>= 75%` purity) are reported; 95% CIs are computed via **1,000-resample participant-level cluster bootstrap** across the 12 unseen Validation participants.

---

## 1. Stage B — CiTIUS Strict Participant-Disjoint Validation (45 Dev → 12 Unseen Val Users, Walking Scope)

Training set: `45` Dev users (`73` offered manifest entries, `68` loaded and eligible, `5` excluded parent entries, `2,038` balanced pure-75% training windows). Validation set: `12` unseen Val users (`13` recordings, `2` users per building across all 6 building groups).

| Candidate Identity | Denominator | Total / Unknown | TP | FP | TN | FN | Sensitivity [95% CI] | Specificity [95% CI] | FPR | Accuracy [95% CI] | F1 | Median User Acc | Worst User (Acc) | Recognition finding |
|---|---|---:|---:|---:|---:|---:|---|---|---:|---|---:|---:|---|---|
| **`P17_TRANSFER_DISJOINT_SVM`** | All (`n=1,131`) | 1,131 / 0 (`0%`) | 838 | 20 | 202 | 71 | `0.9219` `[0.875, 0.950]` | `0.9099` `[0.796, 0.989]` | `0.0901` | `0.9195` `[0.883, 0.945]` | `0.9485` | `0.9161` | `user23` (`0.8105`) | **9.01% FPR** |
| **`P17_TRANSFER_DISJOINT_SVM`** | Pure-75% (`n=1,037`) | 1,037 / 0 (`0%`) | 804 | 5 | 180 | 48 | **`0.9437`** `[0.912, 0.965]` | **`0.9730`** `[0.924, 1.000]` | **`0.0270`** | **`0.9489`** `[0.930, 0.964]` | **`0.9681`** | — | — | **2.70% FPR · pure-75%** |
| **`C1_AETRON_ADAPT` (RF-40, depth 10)** | All (`n=1,131`) | 1,131 / 0 (`0%`) | 828 | 20 | 202 | 81 | `0.9109` `[0.854, 0.943]` | `0.9099` `[0.798, 0.982]` | `0.0901` | `0.9107` `[0.866, 0.942]` | `0.9425` | `0.9178` | `user53` (`0.7538`) | **9.01% FPR** |
| **`C1_AETRON_ADAPT` (RF-40, depth 10)** | Pure-75% (`n=1,037`) | 1,037 / 0 (`0%`) | 793 | 4 | 181 | 59 | **`0.9308`** `[0.880, 0.958]` | **`0.9784`** `[0.944, 1.000]` | **`0.0216`** | **`0.9392`** `[0.905, 0.961]` | **`0.9618`** | — | — | **2.16% FPR · pure-75%** |
| **`P17_TRANSFER_DISJOINT_RF` (400 trees)** | All (`n=1,131`) | 1,131 / 0 (`0%`) | 827 | 19 | 203 | 82 | `0.9098` `[0.839, 0.950]` | `0.9144` `[0.804, 0.982]` | `0.0856` | `0.9107` `[0.858, 0.948]` | `0.9425` | `0.9151` | `user53` (`0.6769`) | Historical RF reference |
| **`P17_TRANSFER_DISJOINT_RF` (400 trees)** | Pure-75% (`n=1,037`) | 1,037 / 0 (`0%`) | 793 | 4 | 181 | 59 | `0.9308` `[0.867, 0.965]` | `0.9784` `[0.944, 1.000]` | `0.0216` | `0.9392` `[0.893, 0.967]` | `0.9618` | — | — | Historical RF reference |
| **`C3_KANG_P19` (Closed-Form Gyro FFT)** | All (`n=1,131`) | 1,131 / 13 (`1.15%`) | 409 | 6 | 206 | 497 | **`0.4514`** `[0.311, 0.569]` | `0.9717` `[0.950, 0.992]` | `0.0283` | `0.5501` `[0.424, 0.671]` | `0.6192` | `0.5042` | `user49` (`0.0145`) | **REJECTED (H5b Recall Fail)** |
| **`C3_KANG_P19` (Closed-Form Gyro FFT)** | Pure-75% (`n=1,037`) | 1,037 / 10 (`0.96%`) | 394 | 3 | 174 | 456 | **`0.4635`** `[0.329, 0.580]` | `0.9831` `[0.953, 1.000]` | `0.0169` | `0.5531` `[0.421, 0.681]` | `0.6319` | — | — | **REJECTED (H5b Recall Fail)** |

- **Key Finding:** On unconstrained mobile placements (hand/bag/pocket/ear), `C3_KANG_P19` achieves low FPR (`1.69%`) **by suppressing >53% of genuine walking** (`user49` drops to `1.45%` accuracy) and is **REJECTED** under the preregistered H5b guard. In contrast, `P17_TRANSFER_DISJOINT_SVM` (`70.9 KB`) and `C1_AETRON_ADAPT` (`135.8 KB`) both exceed `93.9%` pure-75% accuracy with `<= 2.70%` FPR (`>= 97.3%` specificity) and `0%` abstention among eligible offline windows on unseen participants. Both shortlisted models recorded **9.01% all-window FPR (20/222)**. Actual shake suppression and step retention are measured separately in the [Forest Oak replay](INTEGRATED_FALSE_MOTION_RESULTS.md).

---

## 2. Stage B — MotionSense Unseen iPhone Validation (5 Val Users, Activity Recognition Only — NOT Step-Count GT)

Unseen Validation participants: `[2, 3, 12, 15, 22]` (iPhone 6s front pocket, 50 Hz). Protected Z3 (`5` users) locked.

| Candidate | Ground Truth Class | Pred `WALKING` | Pred `RUNNING` | Pred `NON_LOCOMOTION` | Class Recall / Specificity | Running Scope Verdict |
|---|---|---:|---:|---:|---|---|
| **`C3_KANG_P19`** (Walk-only) | `NON_LOCOMOTION` (sit/std) | 0 | 0 | **2,097** | `100.00%` spec (`0` FP) | Walking-only; cannot separate Run from Walk |
| **`C3_KANG_P19`** (Walk-only) | `WALKING` | **1,224** | 0 | 29 | `97.69%` walk recall | Pocket gyro strong; unconstrained CiTIUS failed |
| **`C3_KANG_P19`** (Walk-only) | `RUNNING` (jogging) | **452** | 0 | 19 | `95.97%` misclassified as `WALKING` | **DO NOT USE FOR RUNNING** |
| **`C5_PROTO`** (Unfitted heuristic) | `NON_LOCOMOTION` (sit/std) | 8 | 0 | **2,517** | `99.68%` spec | — |
| **`C5_PROTO`** (Unfitted heuristic) | `WALKING` | **23** | 0 | 1,491 | **`1.52%` recall** | **REJECTED (H5b Catastrophic Recall Fail)** |
| **`C5_PROTO`** (Unfitted heuristic) | `RUNNING` (jogging) | 0 | **85** | 486 | **`14.89%` recall** | **REJECTED (H5b Catastrophic Recall Fail)** |

- **Running Verdict:** **NO candidate passes Running recognition or Running step-count retention.** Running remains **UNVALIDATED / NOT PROMOTED**. (Zero post-result threshold tuning performed on `C5_PROTO`.)

---

## 3. Stage C — Exposed Diagnostic & Regression Benchmarks (Audit Honesty)

- **Local Exposed Dataset (`Oxford WPD`, `n=12` files in `tooling/data/oxford_wpd_validation_20261118/validation/`):** Header verified as `Time,x,y,z` (**accelerometer-only, no gyroscope**). Under V2-05 missing-channel rules, gyroscope-dependent classifiers (`C1`, `C3`) cleanly abstain as `UNKNOWN` rather than fabricating classifications.
- **Original submission archive availability:** ShakeUnlock was provisioned in the subsequent Walking diagnostic. Cambridge, UCI HAPT and Xu lacked local inputs for this round. The frozen V1 historical `B0`/`B1` baselines (`Oak` standing-shake `97/290`, `Xu` sitting `61.46/min` / standing `71.42/min`, `Xu` synthetic stationary `107`, `Xu` constrained running MAE `3.00`, `Oxford` MAE `24.00`, `Cambridge` MAE `18.45`) are retained verbatim from WP-07/08/09 without fabrication.

---

## 4. Frozen Candidate Configuration & Model Hashes (V2-07)

| Frozen Artifact | Size (bytes) | SHA-256 |
|---|---:|---|
| `tooling/data/v2_models/p17_transfer_disjoint_svm.joblib` (`P17_TRANSFER_DISJOINT_SVM`) | `70,996` | `8576fa1e15d02c8cd5d62e51e9c2d4a6bd5f9777eba1e2a21c2d094c1794b044` |
| `tooling/data/v2_models/c1_aetron_adapt_rf40.joblib` (`C1_AETRON_ADAPT`) | `135,772` | `585d26e80c40094fab7ab28801fef5cc5496746d3e31b5d4d9322926de938526` |
| `tooling/data/v2_models/p17_transfer_disjoint_rf.joblib` (`P17_TRANSFER_DISJOINT_RF`) | `1,731,914` | `933a5c53989d4224bd10289f487d21cd0e46fed32ce2dd98f1d5b350bbae739f` |
