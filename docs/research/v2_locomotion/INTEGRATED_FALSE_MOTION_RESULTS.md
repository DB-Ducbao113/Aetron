# Integrated False-Motion Verification Results (S01–S14)

- **Evidence Class:** **`SYNTHETIC_ENGINEERING_CHECK`** (Deterministic replay through audited V1 causal paths; **NOT** empirical human-motion evidence).
- **Empirical Integrated Replay Status:** **`PENDING_SUPERVISOR_AUTHORIZATION`**
- **Machine-Readable Output:** `docs/research/v2_locomotion/deterministic_smoke_results_20261202.json`
- **Exact Command Executed:** `python -m unittest tooling/v2_locomotion/test_v2_locomotion.py -v` → **`15/15 PASS` (1.364 s)**
- **Dart Production-Seam Suite:** `test/research/v2_locomotion/v2_locomotion_authorization_test.dart` → **`NOT RUN ON WINDOWS HOST`** (Flutter SDK absent on this host; ready for macOS/CI).

---

## 1. Before / After Deterministic Replay Table (Measured Outputs)

All values below are actual measured outputs from `tooling/v2_locomotion/s01_s14_smoke_harness.py` (no hardcoded zeros assigned to adapters).

| Scenario | Cand | Raw Steps | Auth Steps | False Steps | Step m | GNSS m | Moving ms | Unknown ms | Cadence Avail | MET Avail | Est. kcal | Aligned GPS | Fallback | Saved km |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|---|---:|---|---|---:|
| **S01** Stationary quiet (Run) | `B0` | 29 | 29 | 29 | 23.1 | 0.0 | 0 | 0 | available | unavailable | 0.000 | False | True | 0.0231 |
| **S01** Stationary quiet (Run) | `C3` / `C5` | 29 | **0** | **0** | **0.0** | 0.0 | **0** | 1500 / 1000 | unavailable | unavailable | 0.000 | False | **False** | **0.0000** |
| **S02** Standing shake (Walk) | `B0` | 33 | 33 | 33 | 18.7 | 0.0 | 14300 | 0 | available | unavailable | 0.000 | False | True | 0.0187 |
| **S02** Standing shake (Walk) | `C3` / `C5` | 33 | **0** | **0** | **0.0** | 0.0 | **0** | 1650 / 1100 | unavailable | unavailable | 0.000 | False | **False** | **0.0000** |
| **S03** Sitting shake (Run) | `B0` | 22 | 22 | 22 | 15.8 | 0.0 | 0 | 0 | available | unavailable | 0.000 | False | True | 0.0158 |
| **S03** Sitting shake (Run) | `C3` / `C5` | 22 | **0** | **0** | **0.0** | 0.0 | **0** | 1000 / 500 | unavailable | unavailable | 0.000 | False | **False** | **0.0000** |
| **S04** Stationary GPS drift | `B0` / `C3` / `C5` | 0 | 0 | 0 | **0.0** | 9.0 | 20000 | 0 | unavailable | available | 1.089 | True | False | 0.0090 |
| **S05** Slow Walking (66 spm, indoor) | `B0` | 20 | 20 | 0 | 14.4 | 0.0 | 18180 | 0 | available | unavailable | 0.000 | False | False | 0.0144 |
| **S05** Slow Walking (66 spm, indoor) | `C3` / `C5` | 20 | 18 / 19 | 0 | 13.0 / 13.7 | 0.0 | 16362 / 17271 | 1818 / 909 | available | unavailable | 0.000 | False | False | 0.0130 / 0.0137 |
| **S06** Normal Walking (outdoor GPS) | `B0` / `C3` / `C5` | 34 | 34 / 30 / 31 | 0 | 0.0 | 27.0 | 20000 | 0 / 2220 / 1665 | available | available | **1.361** | **True** | False | 0.0270 |
| **S07** Genuine Running (2.8 Hz, GPS) | `B0` | 53 | 53 | 0 | 0.0 | 60.0 | 20000 | 0 | available | available | 3.811 | True | False | 0.0600 |
| **S07** Genuine Running (2.8 Hz, GPS) | `C3` (Walk-only) | 53 | **0** | 0 | 0.0 | 60.0 | 20000 | 3500 | unavailable | available | 3.811 | True | False | 0.0600 |
| **S07** Genuine Running (2.8 Hz, GPS) | `C5_PROTO` | 53 | **48** | 0 | 0.0 | 60.0 | 20000 | 2500 | available | available | 3.811 | True | False | 0.0600 |
| **S08** Shake → Walk (indoor) | `B0` | 40 | 40 | 15 | 28.8 | 0.0 | 22125 | 0 | available | unavailable | 0.000 | False | False | 0.0288 |
| **S08** Shake → Walk (indoor) | `C3` / `C5` | 40 | 24 / 22 | **0** | 17.3 / 15.8 | 0.0 | 13320 / 12210 | 1650 / 1100 | available | unavailable | 0.000 | False | False | 0.0173 / 0.0158 |
| **S09** Walk → Shake (indoor) | `B0` | 40 | 40 | 21 | 28.8 | 0.0 | 22095 | 0 | available | unavailable | 0.000 | False | False | 0.0288 |
| **S09** Walk → Shake (indoor) | `C3` / `C5` | 40 | 19 / 17 | **0** | 13.7 / 12.2 | 0.0 | 10525 / 9430 | 2220 / 1665 | available | unavailable | 0.000 | False | False | 0.0137 / 0.0122 |
| **S10** Indoor Walking (no GNSS) | `B0` / `C3` / `C5` | 32 | 32 / 28 / 29 | 0 | 23.0 / 20.2 / 20.9 | 0.0 | 18816 / 16464 / 17052 | 0 / 2352 / 1764 | available | unavailable | 0.000 | False | False | 0.0230 / 0.0202 / 0.0209 |
| **S11** GNSS Outage (shake) + Recovery | `B0` | 56 | 56 | 26 | **5.0** | 25.6 | 22850 | 0 | available | **unavailable** | **0.000** | **False** | **True** | 0.0307 |
| **S11** GNSS Outage (shake) + Recovery | `C3` / `C5` | 56 | 28 / 24 | **0** | **0.0** | 25.6 | 19000 | 2220 / 1665 | available | **available** | **1.293** | **True** | **False** | **0.0256** |
| **S12** Cycling + vibration | `B0` / `C3` / `C5` | 0 | 0 | 0 | **0.0** | 120.0 | 20000 | 0 | unavailable | available | **2.644** | True | False | 0.1200 |
| **S13** Manual Pause & Resume | `B0` / `C3` / `C5` | 27 | 27 / 23 / 24 | 0 | 0.0 | 20.2 | 15000 | 0 / 2220 / 1665 | available | available | **1.021** | True | False | 0.0202 |
| **S14** Missing Gyroscope | `B0` | 34 | 34 | 34 | 24.5 | 0.0 | 18870 | 0 | available | unavailable | 0.000 | False | False | 0.0245 |
| **S14** Missing Gyroscope | `C3` / `C5` | 34 | **0** | **0** | **0.0** | 0.0 | **0** | **18870** | unavailable | unavailable | 0.000 | False | False | **0.0000** |

---

## 2. Key Architectural Findings Demonstrated

1. **Direct Detector vs. Downstream Protection:** In `S01–S03`, raw diagnostic step counts (`29`, `33`, `22`) remain fully preserved for auditing while Measurement Authorization eliminates `100%` of false authoritative steps, false step-derived distance (`23.1 / 18.7 / 15.8 m → 0.0 m`), and false moving time (`14,300 ms → 0 ms`).
2. **S11 Destructive `alignedGpsEdges` Side Effect Confirmed & Mitigated:** Under `B0`, shaking during a 16 s GNSS outage triggers `gpsFallbackActive`, adds `5.0 m` false step distance, breaks `aligned_gps_edges`, and **collapses valid outdoor GPS calories from `1.293 kcal` to `0.000 kcal`**. Under `C3` and `C5_PROTO`, rejecting outage shaking preserves `aligned_gps_edges = True` and keeps the valid `1.293 kcal` intact.
3. **S04 GNSS Drift Separation:** GPS drift (`9.0 m`) is cleanly attributed to `gnss_derived_meters` with `0.0 m` step-derived distance — never misattributed to the step detector.
4. **S07 Walking-Only Classifier Boundary:** `C3` (Kang 2018, `0.6–2.0 Hz`) rejects 2.8 Hz Running (`0` authoritative steps), confirming why Walking-trained classifiers must never be applied to Running without dedicated Running validation.
5. **S14 Safe Abstention:** Missing gyroscope preserves `UNKNOWN` (`unknown_active_ms = 18,870 ms`), never fabricates stationary or distance.
6. **Independent Reviewer Caveat (Per-Interval Transition Attribution):** The net `false_step_count = max(0, auth_steps - ground_truth_steps)` column masks causal window transition-out spillover in `S09` (`C3`: 4 false steps in shake, `C5_PROTO`: 1 false step in shake) and `S11` (`C3`: 3 false steps at `10–12 s` before fallback threshold; `C5_PROTO`: 0). Empirical Stage 2/4 evaluation MUST use per-event interval attribution (see `INDEPENDENT_VERIFICATION_REPORT.md` §2.1). `B1` (`StepMotionGate`) rows are recorded in full in `deterministic_smoke_results_20261202.json`.
