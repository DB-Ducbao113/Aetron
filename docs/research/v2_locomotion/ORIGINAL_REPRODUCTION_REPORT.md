# Original Research Reproduction Report (Stage 1: Y → Y′)

- **Document Status:** `IMPLEMENTATION_READY — EMPIRICAL REPLAY PENDING SUPERVISOR AUTHORIZATION`
- **Codebase Location:** `tooling/v2_locomotion/`
- **Verification Basis:** Deterministic unit parity tests executed (`15/15 PASS`, `python -m unittest tooling/v2_locomotion/test_v2_locomotion.py -v`). No new empirical dataset scoring has been executed prior to supervisor approval.

---

## 1. Candidate-by-Candidate Reproduction Audit

### 1.1 Candidate C1 — Casado et al. (2020) [P17]
- **Paper:** *Walking Recognition in Mobile Devices*, *Sensors* 20(4):1189 (`10.3390/s20041189`).
- **Published Setup (`Y`):** `100 Hz` smartphone IMU (Bq Aquaris M5), causal sliding window `N = 250` samples (`2.5 s`), `50%` overlap (`hop = 125` samples / `1.25 s`), 77 unconstrained participants (72 independent), leg-mounted Bq Aquaris E5 ground truth (`@GTBinary.csv`, `@GT.csv`, `@NOTES.txt`).
- **Implementation (`Y′` Scaffold):** `tooling/v2_locomotion/p17_casado_walking.py`
  - Implements exact `N = 250` / `hop = 125` / `100 Hz` feature extraction (mean, std, IQR, range, SMA, ZCR, 256-pt radix-2 FFT dominant frequency, walking/running/high-frequency band energy ratios, spectral entropy) over accelerometer magnitude and dominant signed gyroscope axis.
  - Implements `load_citius_recording()` matching the verified CiTIUS GitLab directory layout (`@main_ACC.csv`, `@main_GYRO.csv`, `@GTBinary.csv`).
- **Unavailable Original Artifacts:** Author-trained Random Forest / SVM / MLP serialized weights are not published in the GitLab repository.
- **Classification:** **`FAITHFUL_PROTOCOL_SCAFFOLD_REQUIRES_DEV_FIT`** — empirical Y′ reproduction awaits supervisor authorization to provision CiTIUS and fit on participant-disjoint splits.

### 1.2 Candidate C2 — Rodríguez et al. (2018) [P18]
- **Paper:** *Robust Step Counting for Inertial Navigation with Mobile Phones*, *Sensors* 18(9):3157 (`10.3390/s18093157`).
- **Published Setup (`Y`):** Quaternion + Kalman Earth-frame projection (`lacc_z`) → overlapping sliding windows → recursive Bayesian state filter $p(x_t \mid y_{1:t}) = \alpha\,p(y_t \mid x_t)\,p(x_t \mid y_{1:t-1})$ combining an SVM ensemble + standard-deviation logistic classifier → peak-valley detector (140 records, 75 participants).
- **Implementation (`L2` Adaptation Scaffold):** `tooling/v2_locomotion/p18_rodriguez_step_gate.py`
  - Implements `P18BayesianWalkingFilter` with exact recursive Bayes update, standard-deviation logistic likelihood, and pluggable `svm_prob_fn` hook.
- **Unavailable Original Artifacts:** Original SVM ensemble weights, feature scaling parameters, and Kalman filter covariance matrices are NOT publicly released.
- **Classification:** **`L2_ADAPTATION_REQUIRES_DEV_FIT`** — cannot be claimed as faithful weight-level reproduction.

### 1.3 Candidate C3 — Kang, Huang & Qi (2018) [P19]
- **Paper:** *A Novel Walking Detection and Step Counting Algorithm Using Unconstrained Smartphones*, *Sensors* 18(1):297 (`10.3390/s18010297`, PMC5796454).
- **Published Setup (`Y`):** §4 Eqs. (1)–(5) and Table 3: `20 Hz` 3-axis gyroscope (`rad/s`), `N = 64` (`3.2 s`), `hop = 24` (`1.2 s`), dominant L1 axis, one-sided DFT, `low = mean(f < 0.6 Hz)`, `gait = mean(0.6 <= f <= 2.0 Hz)`, walking iff `(gait > low) & (gait > 10.0)`. Published precision `93.76%`, recall `93.65%`, step accuracy `95.74%`.
- **Implementation (`Y′` Faithful Reproduction):** `tooling/v2_locomotion/p19_kang_gyro_walking.py`
  - Cross-checked against existing `tooling/benchmark/kang_gyro_replay.py` (exact identical sampling grid, gap guard `>= 3.2 s`, L1 dominant axis, radix-2 FFT one-sided magnitudes, and threshold rule).
  - Deterministic unit check (`test_radix2_rfft_matches_exact_sine_peak`) verified exact `N/2 = 32.0` peak magnitude to `< 1e-9` error on a 1.25 Hz pure sine wave, plus stationary rejection and `>= 3.2 s` gap-bridging prevention.
- **Classification:** **`FAITHFUL_CLOSED_FORM_REPRODUCTION_READY`** (Walking only; `0.6–2.0 Hz` band intentionally rejects 2.8 Hz Running).

### 1.4 Existing Reference — DePedo (2018)
- **Paper:** Shao et al., *IEEE ICC 2018* (`10.1109/ICC.2018.8422308`).
- **Artifact Audit:** No public GitHub repository, trained CNN weights, or benchmark dataset were released by the authors.
- **Verdict:** **`UNREPRODUCIBLE — ARTIFACTS UNAVAILABLE`**. No reproduction claimed.
