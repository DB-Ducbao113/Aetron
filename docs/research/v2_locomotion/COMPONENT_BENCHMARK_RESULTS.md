# Component Benchmark Results — AETRON Research V2

- **Empirical Scoring Status:** **`PENDING_SUPERVISOR_AUTHORIZATION`**
- **Governance Rule:** Per Section 19, new empirical scoring on exposed or newly provisioned human-motion datasets (CiTIUS, ShakeUnlock, HAPT, Oxford WPD, Cambridge, PedEval, Xu 2022, MotionSense, KU-HAR) is **NOT EXECUTED** in this first review packet and awaits written scientific supervisor approval of `PREREGISTERED_BENCHMARK_PROTOCOL.md`.
- **No fabricated numbers:** All V2 empirical candidate cells below are explicitly marked `PENDING`.

---

## 1. Frozen V1 Historical Baseline (B0 & B1 — Audited Reuse)

Source: `docs/research/WP07_RESULTS_20261201.md`, `WP08_RESULTS_20261201.md`, `WP09_RESULTS_20261201.md`, `WP09_SHAKE_TARGETED_20261201.md`, and `origin/research/codex-independent-verification:docs/research/WP08_WP09_NOISE_CONTRAST_RESULTS_20261201.md`.

| Cohort / Control | Scope | B0 (Frozen V1) | B1 (V1 + `StepMotionGate`) | C1 (P17) | C2 (P18) | C3 (P19) | C5_PROTO |
|---|---|---:|---:|---:|---:|---:|---:|
| **ShakeUnlock Standing (`n=290`) — Oak** | False motion (Walk) | `97/290` positive (`4.17` MAE) | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `PENDING` |
| **ShakeUnlock Sitting (`n=290`) — Xu** | False motion (Run) | `290/290` (`61.46 st/min`) | `288/290` (`60.91 st/min`) | `N/A (Walk-only)` | `N/A (Walk-only)` | `N/A (Walk-only)` | `PENDING` |
| **ShakeUnlock Standing (`n=290`) — Xu** | False motion (Run) | `289/290` (`71.42 st/min`) | `289/290` (`70.68 st/min`) | `N/A (Walk-only)` | `N/A (Walk-only)` | `N/A (Walk-only)` | `PENDING` |
| **Synthetic Stationary (seed-42, 3,000 samp) — Xu** | False motion (Run) | `107` false steps | `PENDING` | `N/A` | `N/A` | `0` (smoke S01) | `0` (smoke S01) |
| **Oxford WPD (`n=12`) — Oak** | Genuine Walking | MAE `24.00` (bias `-23.67`) | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `PENDING` |
| **Cambridge (`n=117`) — Oak** | Genuine Walking | MAE `18.45` (bias `-18.28`) | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `PENDING` |
| **PedEval Regular / Irreg / SemiReg (`n=30/30/30`) — Oak** | Genuine Walking | MAE `7.53` / `38.27` / `186.40` | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `PENDING` |
| **Xu Constrained Running (`IDs 11–15`, `n=5`) — Xu** | Genuine Running | MAE `3.00` (`98.69%`) | `PENDING` | `N/A` | `N/A` | `N/A` | `PENDING` |
| **Xu Constrained Stroll (`IDs 01–05`, `n=5`) — Xu** | Slow Walking | MAE `6.00` (`96.61%`) | `PENDING` | `PENDING` | `PENDING` | `PENDING` | `PENDING` |
| **CiTIUS Protected Z3 (`n=20` users)** | Independent Walking | `BLOCKED` | `BLOCKED` | `BLOCKED` | `BLOCKED` | `BLOCKED` | `BLOCKED` |
| **KU-HAR / MotionSense Protected Z3** | Independent Run Activity | `BLOCKED` | `BLOCKED` | `N/A` | `N/A` | `N/A` | `BLOCKED` |

---

## 2. Historical V1 Noise-Contrast Comparator Note (Exposed)
- V1 deferred `L3` noise-contrast cutoff (`0.08174 m/s²`) eliminated Xu seed-42 synthetic stationary false steps (`107 → 0`) and improved free-hand MAE (`29.44 → 22.72`), **but** did NOT solve active handheld shaking on ShakeUnlock (`579/580` trials remained positive: `57.62/min` sitting, `68.59/min` standing). This directly motivates V2's locomotion-recognition + measurement-authorization architecture.
