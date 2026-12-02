# P17 Stage A adapted reproduction on restricted Development and Validation

- **Document Status:** **`ADAPTED_REPRODUCTION ON RESTRICTED DEV/VAL · Z3 BLOCKED`**
- **Exact Source XMLs Verified:** `PMC7071017` (P17 Casado 2020), `PMC6165578` (P18 Rodríguez 2018), `PMC5796454` (P19 Kang 2018).
- **Machine-Readable Output:** `docs/research/v2_locomotion/empirical_dev_val_results_20261202.json`

---

## 1. P17 — Casado et al. (2020) Method Adaptation (`P17_ORIG_REPRO_DEVVAL`)

- **Reference:** Casado, F. E., Rodríguez, G., Iglesias, R., Regueiro, C. V., Barro, S., & Canedo-Rodríguez, A. (2020). *Walking Recognition in Mobile Devices*, *Sensors* 20(4):1189 (`10.3390/s20041189`).
- **Adapted Pipeline Implemented (`tooling/v2_locomotion/p17_faithful_reproduction.py`):**
  - **Sec 3.1–3.2 (Eqs. 1–10):** `100 Hz` 6D IMU → Earth-frame projected acceleration `a_{E,t}` (using CiTIUS `@main_ACCQ.csv` Madgwick output, with causal Madgwick IMU fallback implemented).
  - **Sec 3.3 (Eqs. 11–12):** 9D time series `s_t = [a_t, a_{E,t}, w_t]` → **10th-order causal Butterworth low-pass filter at `3 Hz`** (`scipy.signal.butter(10, 3.0, fs=100.0, output='sos')`) → **causal moving-average DC-bias removal (`N = 250`, Eq. 12)**.
  - **Sec 4.1.1 (Eqs. 13–18):** Implementation of **21 features informed by the published RFE+CFS set** (15 time-domain + 6 frequency-domain, SciPy bias-corrected skewness and Fisher kurtosis) on `N = 250` (`2.5 s`) windows, `50%` overlap (`hop = 125` / `1.25 s`).
  - **Sec 5.2.1 (Table 3 Protocol Adaptation for Z3 Custody):** Exact `>= 75%` window purity filter + `70%` negative balanced training set, **restricted strictly to the 57 authorized Dev+Val participants (`81` loaded recordings, `5,345` pure-75% windows → `1,686` balanced train / `3,659` test)** so the **20 Protected Z3 participants are NEVER exposed**.

### Published Table 3 (`Y`, 77 users) and adapted `P17_ORIG_REPRO_DEVVAL` (`Y′`, 57 authorized users)

| Classifier | Source | Test Windows | TP | FP | TN | FN | Sensitivity | Specificity | FPR | Accuracy | F1 |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Random Forest (400 trees, min_leaf=1)** | Published Table 3 (`Y`, 77 users) | 5,464 | 4,708 | 19 | 500 | 237 | `0.9521` | `0.9634` | `0.0366` | `0.9531` | `0.9735` |
| **Random Forest (400 trees, min_leaf=1)** | **`P17_ORIG_REPRO_DEVVAL` (`Y′`, 57 users)** | 3,659 | 3,078 | 21 | 340 | 220 | **`0.9333`** | **`0.9418`** | **`0.0582`** | **`0.9341`** | **`0.9623`** |
| **RBF SVM** | Published Table 3 (`Y`, 77 users) | 5,464 | 4,703 | 19 | 500 | 242 | `0.9511` | `0.9634` | `0.0366` | `0.9522` | `0.9730` |
| **RBF SVM** | **`P17_ORIG_REPRO_DEVVAL` (`Y′`, 57 users)** | 3,659 | 3,090 | 18 | 343 | 208 | **`0.9369`** | **`0.9501`** | **`0.0499`** | **`0.9382`** | **`0.9647`** |

- **Observed comparison:** Accuracy in the adapted 57-user Dev+Val run was `1.40–1.90 pp` below published Table 3. The paper reports 140 records and uses R caret with 10-fold training hyperparameter selection. The submitted run uses fixed scikit-learn settings, seeded sample selection and archive ACCQ or local IMU projection. The accuracy difference combines these changes. Overlapping windows from the same person can appear in both Stage A partitions. See [recording coverage and method corrections](WALKING_EVIDENCE_CORRECTION_REGISTER.md).

---

## 2. P18, P19, and DePedo Fidelity Status

- **P18 — Rodríguez et al. (2018, `10.3390/s18093157`, `PMC6165578`):** Recursive Bayesian state filter $p(x_t \mid y_{1:t}) = \alpha\,p(y_t \mid x_t)\,p(x_t \mid y_{1:t-1})$ implemented in `p18_rodriguez_step_gate.py`. Original SVM ensemble weights and Kalman covariance parameters are NOT publicly released (`L2_ADAPTATION_REQUIRES_DEV_FIT`); deferred in this Walking round.
- **P19 — Kang, Huang & Qi (2018, `10.3390/s18010297`, `PMC5796454`):** Exact closed-form §4 Eqs. (1)–(5) (`20 Hz`, `N = 64`, `hop = 24`, L1 dominant axis, `(gait > low) & (gait > 10.0)`) reproduced in `p19_kang_gyro_walking.py` (parity-aligned with `tooling/benchmark/kang_gyro_replay.py`). Empirically tested on CiTIUS Val (`46.35%` recall on unconstrained placements → REJECTED by H5b) and MotionSense Val (`97.69%` pocket walk recall, `100%` sit/std specificity, `95.97%` jogging misclassified as walking).
- **DePedo (2018, `10.1109/ICC.2018.8422308`):** Original CNN weights, code, and dataset remain unavailable (`UNREPRODUCIBLE — ARTIFACTS UNAVAILABLE`).
