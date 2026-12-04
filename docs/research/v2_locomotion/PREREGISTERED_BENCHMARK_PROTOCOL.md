# Preregistered Empirical Benchmark Protocol — AETRON Research V2

- **Protocol ID:** `AETRON-V2-LOCOMOTION-PROTO-20261202`
- **Status:** `FROZEN_PENDING_SUPERVISOR_APPROVAL` (No new empirical scoring or protected dataset access permitted before written scientific supervisor sign-off)
- **Frozen Runtime Baseline:** `6579d87ca5a98b16307905926d09b44c44c75d19` (governance head `ca18f524b72b4911fe390758a5cc2c425835e168`)

---

## 1. Hypotheses Evaluated Independently (No Aggregate Score)

- **H5a:** Locomotion recognition reduces false pedestrian detections under stationary and nuisance-motion conditions.
- **H5b:** Locomotion recognition preserves genuine Walking and Running step-count performance, including slow movement.
- **H5c:** Measurement authorization prevents unsupported steps from contributing to distance, moving time, and workout calories, while preserving eligible GNSS distance, indoor locomotion, and Cycling independence.
- **H5d:** The proposed method is suitable for causal smartphone execution without unacceptable latency or computational overhead.

---

## 2. Exact Source Papers & Candidate Configurations

| Candidate | Source / Provenance | Sensor Input | Window / Hop | Frozen Configuration | Scope |
|---|---|---|---|---|---|
| **B0** | Frozen AETRON V1 (`6579d87`) | Accel only (`ForestOak` 10 Hz / `Xu` 50 Hz) | Oak 10 s / Xu 15-samp | Shipping defaults | Walk + Run baseline |
| **B1** | Existing `StepMotionGate` (`step_motion_gate.dart`) | Raw step stream | 5-step bout, 2.2 s gap, 3.5 s timeout | Historical defaults | Walk + Run comparator |
| **C1** | **P17** Casado et al. (2020), `10.3390/s20041189` | Accel + Gyro (100 Hz) | `N = 250` (`2.5 s`), `hop = 125` (`1.25 s`) | RF / Logistic trained strictly on CiTIUS Dev split (`45` users) | **Walking only** |
| **C2** | **P18** Rodríguez et al. (2018), `10.3390/s18093157` | Accel (`lacc_z`/mag) | Overlapping window + Bayes filter | `L2_ADAPTATION` fitted strictly on Dev split (original SVM weights unavailable) | **Walking only** |
| **C3** | **P19** Kang, Huang & Qi (2018), `10.3390/s18010297` | 3-axis Gyro (20 Hz) | `N = 64` (`3.2 s`), `hop = 24` (`1.2 s`) | Closed-form §4 Eqs. (1)–(5): `(gait > low) & (gait > 10.0)` | **Walking only** |
| **C4** | Apple Core Motion `CMMotionActivityManager` | iOS coprocessor | OS buffered (3–10+ s) | Observational only (not ground truth) | Device-only (`F`) |
| **C5** | Preregistered Accel+Gyro spectral prototype (`C5_PROTO`) | Accel + Gyro (50 Hz) | `2.5 s`, `hop = 1.0 s` | Frozen bands: Walk `0.65–2.25 Hz`, Run `2.2–3.8 Hz`, entropy `< 0.72`, high-band `<= 0.45` | Walk + Run experimental |

---

## 3. Datasets, Membership & Protected Holdout Governance

1. **Exposed Development / Diagnostic Datasets (Never Independent Evidence):**
   - `ShakeUnlock` (29 participants, 580 files: 290 sitting + 290 standing)
   - `UCI_HAPT` (9 official test subjects, 19 experiments)
   - `Oxford_WPD` (12 files, local `tooling/data/oxford_wpd_validation_20261118/validation/`)
   - `Cambridge` (117 trials), `PedEval` (90 trials, subject to custody), `Xu_2022` (25 constrained + 25 unconstrained), `ULISS`
2. **Primary New Dataset — CiTIUS Walking Recognition Dataset (`CC BY 4.0`, 77 users, 100 Hz):**
   - Upon supervisor authorization, download from `https://gitlab.citius.gal/fernando.estevez/walking-recognition-dataset`, compute per-file SHA-256 manifest, and partition strictly by **participant ID** (`user_id`):
     - **Dev (45 users):** Model/feature training for `C1`/`C2`.
     - **Val (12 users):** Single-pass model selection prior to configuration freeze.
     - **Protected Z3 (20 users):** **Locked and inaccessible** during model selection, feature selection, and threshold tuning. Scored ONCE by an independent reviewer after model/configuration hash freeze.
3. **New Running Activity Datasets (Activity Recognition Only — NOT Step-Count Ground Truth):**
   - `KU-HAR` (CC BY 4.0, 90 participants, 100 Hz) and `MotionSense` (MIT, 24 iPhone participants, 50 Hz): participant-disjoint `60% Dev / 20% Val / 20% Protected Z3` for `RUNNING` vs. `WALKING` vs. `NON_LOCOMOTION` classification only. Running step-count retention continues to be guarded on `Xu` constrained flat-running (`IDs 11–15`) until an independently step-annotated public Running dataset is provisioned.

---

## 4. Primary Metrics, Noninferiority & Improvement Criteria

> **Note:** Historical paper reproduction tolerances are NOT used as candidate-adoption thresholds. Every metric below is reported at **participant-level** (median, IQR, worst-case participant, bootstrap 95% CI) alongside **abstention (`UNKNOWN`) coverage**.

### 4.1 False-Motion Improvement Criteria (H5a & H5c)
| Metric | Frozen V1 Baseline | Preregistered Acceptance Objective |
|---|---:|---|
| Oak standing-shake positive trials (`ShakeUnlock`, `n=290`) | `97/290` (`33.4%`) | `>= 75%` relative reduction (`<= 24/290` positive trials) |
| Xu synthetic stationary false steps (seed-42, 3,000 samples) | `107` | **`0`** (exact zero) |
| Xu sitting false steps/min (`ShakeUnlock`, `n=290`) | `61.46 / min` | `>= 80%` relative reduction (`<= 12.3 / min`) |
| Xu standing false steps/min (`ShakeUnlock`, `n=290`) | `71.42 / min` | `>= 80%` relative reduction (`<= 14.3 / min`) |
| CiTIUS Protected Z3 non-walking false positive rate | Unscored | `<= 5.0%` of non-walking windows |
| Integrated deterministic stationary false step-derived distance (`S01–S03`) | `15.8–23.1 m` (`B0`) | **`0.0 m`** (exact zero) |
| Integrated unsupported moving time (`S01–S03`) | `0–14,300 ms` (`B0`) | **`0 ms`** (no unsupported motion authority) |
| Integrated false workout calories (`S01–S03`) | `0.0 kcal` (versioned) | **`0.0 kcal`** AND **`aligned_gps_edges` preserved in `S11`** |

### 4.2 Genuine-Motion Retention Guards (H5b — Noninferiority)
**Hard Rejection Rule:** Any candidate achieving low false positives by suppressing genuine motion is **AUTOMATICALLY REJECTED**.

| Metric | Frozen V1 Baseline | Preregistered Noninferiority Guard |
|---|---:|---|
| Walking step-count MAE (`Oxford WPD`, `Cambridge`, `PedEval Regular`) | `24.00`, `18.45`, `7.53` steps | Degradation `<= +2.0` steps MAE (and `<= +5%` relative) |
| Slow Walking retention (`Xu Stroll IDs 01–05`, `S05` 66 spm, CiTIUS slow) | Xu Stroll MAE `6.00` steps | Recall `>= 90%` of genuine steps; MAE degradation `<= +2.0` steps |
| Xu constrained Running MAE (`IDs 11–15`, `n=5`) | `3.00` steps (`98.69%`) | Degradation `<= +1.5` steps MAE (only for Running-scoped candidates) |
| Walking / Running onset latency | Establish baseline | `<= 3.5 s` median onset latency |
| Shake-to-walk recovery (`S08`) | Establish baseline | `<= 4.0 s` recovery latency; zero prolonged lockout |
| Continuous locomotion interruption rate | Establish baseline | `<= 2.0%` spurious `NON_LOCOMOTION` drops during steady gait |
| `UNKNOWN` abstention coverage (healthy sensors) | N/A | `<= 5.0%` after initial causal startup window (`<= 3.5 s`) |

---

## 5. Missing-Data, Latency & Statistical Aggregation Rules

- **Missing/Delayed Channels:** Missing gyroscope or timestamp gap `>= 0.5 s` (C5) / `>= 3.2 s` (C3) MUST emit `UNKNOWN` — never fabricate `NON_LOCOMOTION`, distance, or calories.
- **No Post-Result Tuning:** Model selection is performed ONCE on Dev/Val splits before freezing configuration SHA-256 hashes. Any post-result threshold change invalidates protected status and requires a new preregistration.
- **Scope Restriction Rule:** If Walking criteria pass while Running lacks sufficient step-annotated or empirical evidence, any recommendation MUST be restricted strictly to **Walking**.
