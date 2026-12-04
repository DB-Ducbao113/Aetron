# Final Unified Application Benchmark Closure (`43f769a`)

**Published:** 2026-12-03 · **Frozen final application runtime:** `43f769adfbd86ef481e9883610e62d0deb652744` (`43f769a`, clean detached checkout, zero experimental overlays: `application_defaults = true`, `observation_only_probes = true`, `debug_location = false`, `debug_mock_playback = false`).

**Machine-readable receipt:** [final_application_benchmark_20261203.json](final_application_benchmark_20261203.json)
**Registry & manifest:** [final_integrated_system_input_manifest.json](final_integrated_system_input_manifest.json) (`input_sha256: a54e3668b2ccc08591a2025292ab676b2cabbe685be832b333b126352aa33aac`, `reference_sha256: 1ba807774baa64d649e76da5e0c2bfeba4eed38b24aa3e57427bb307f5f111ff`).

---

## 1. End-to-End Parity Verification (`1,752 / 1,752` Sessions, `0` Regressions)

- **Factorial Parity (`architecture_factorial_application.py`):** Verified **`203/203`** Walking workouts vs `ex-w-15552`, **`88/88`** Running workouts vs `ex-r-00108`, and **`28/28`** Cycling workouts vs `ex-c-00162` with **`different_fields = {}`** and **`paired_against_control = 0.0`** (95% bootstrap `[0.0, 0.0]`) against archived `b2f2a972561ffb97a9bed2b18cd6db1f09c5a34a`.
- **Full Mixed-Cohort Parity (`final_score.py`):** All **`1,752`** mixed-activity sessions executed with **`0` differences** (`differences() == {}`, extra fields `{}`) relative to archived `b2f2a97` across all 21 mode/cohort entries (`prior_difference_counts == {}`).
- **Integrated Post-Phase-2 Fixes:** Synchronized GPS-stationary Oak custody (`2A`) and PostgreSQL `float8` round-trip precision (`2B`) introduced zero client distance/step/time perturbation across all primary and secondary cohorts (`0` Caramaschi fixes had `speed == 0 && speedAccuracy > 0`).

---

## 2. Primary Cohort Results (`43f769a` Unified App vs Factorial Selection vs `b2f2a97` Control vs Published Benchmarks)

| Mode & Stratum | Support (`n`) | Endpoint | Archived Control (`b2f2a97`) | Selected Factorial Profile | Final App (`43f769a`) | Compatible Published Comparator (Diff. Scope/Protocol Preserved) |
|---|---:|---|---|---|---|---|
| **Walking** (`Caramaschi:integrated`) | `146` (`110` avail, `36` partial) | Distance MAE / RMSE / MAPE | `44.717 m` / `70.069 m` / `12.694%` (bias `-16.285 m`) | `ex-w-15552` exact match | **`44.717 m` / `70.069 m` / `12.694%`** (`145/146` worker agree) | Caramaschi Timed Walk same-track (`n=131`): `36.942 m` MAE vs Aetron `47.199 m` |
| **Walking** (`Caramaschi:partial`) | `57` (`40` avail, `17` partial) | Distance MAE / RMSE / MAPE | `93.758 m` / `135.565 m` / `18.615%` (bias `-92.026 m`) | `ex-w-15552` exact match | **`93.758 m` / `135.565 m` / `18.615%`** (`52/57` worker agree) | Timed Walk same-track (`n=52`): `60.665 m` vs Aetron `99.872 m` |
| **Running** (`SHL`) | `88` (`80,994` / `2,195` / `80,941` epochs) | `still` / `indoor` / `moving` F1 | `17.20%` / `0.00%` / `99.38%` | `ex-r-00108` exact match | **`17.20%` / `0.00%` / `99.38%`** (`88/88` worker agree) | No equivalent published binary IOD/still/Auto-Pause benchmark on SHL (`distance`/`position` unsupported) |
| **Cycling** (`TuWienBike:phase_native`) | `4` (`793` pos / `789` spd epochs) | Dist MAE / MAPE, Pos RMSE, Spd MAE | `2.465 m` / `5.529%`, `4.942 m`, `0.130 m/s` | `ex-c-00162` exact match | **`2.465 m` / `5.529%`, `4.942 m`, `0.130 m/s`** | Matched TU Wien phase reference (`4/4` worker agree) |
| **Cycling** (`TuWienBike:phase_masked`) | `4` (`8` gaps / `781` spd epochs) | Dist MAE, Pos RMSE, Spd MAE, Recon RMSE | `2.465 m`, `4.950 m`, `0.131 m/s`, `3.561 m` | `ex-c-00162` exact match | **`2.465 m`, `4.950 m`, `0.131 m/s`, `3.561 m`** | Matched 2-fix masked display evaluation (`monotonePchip`) |
| **Cycling** (`TuWienBike:phase_code_native`) | `10` (`2,113` pos / `2,103` spd epochs) | Dist MAE / MAPE, Pos RMSE, Spd MAE | `24.485 m` / `14.459%`, `6.292 m`, `0.478 m/s` | `ex-c-00162` exact match | **`24.485 m` / `14.459%`, `6.292 m`, `0.478 m/s`** | Matched TU Wien phase+code RTK reference |
| **Cycling** (`TuWienBike:phase_code_masked`) | `10` (`20` gaps / `2,083` spd epochs) | Dist MAE, Pos RMSE, Spd MAE, Recon RMSE | `26.957 m`, `5.776 m`, `0.505 m/s`, `5.572 m` | `ex-c-00162` exact match | **`26.957 m`, `5.776 m`, `0.505 m/s`, `5.572 m`** | Matched 2-fix masked display evaluation (`monotonePchip`) |

The primary Cycling rows use horizontal chords divided by the elapsed time between consecutive original RTK fixes on the frozen factorial support. The legacy mixed-cohort scorer uses nominal one-second chords on consecutive matched phone epochs. In table order, its Cycling MAE values are `0.122`, `0.124`, `0.501` and `0.526 m/s` on `675`, `663`, `1,823` and `1,793` epochs. Both series remain available in the machine-readable receipt. [Frozen speed definition](EXHAUSTIVE_CONFIGURATION_SEARCH_PROTOCOL.md#scoring-and-ordering) · [Archived mixed-cohort report](FINAL_INTEGRATED_SYSTEM_BENCHMARK.md)

---

## 3. Secondary Regression Datasets (`43f769a`)

| Mode | Dataset | Sessions | Measured Outcomes & Status | Limitations / Retained Negative Findings |
|---|---|---:|---|---|
| **Walking** | `TuWienWalk` | `10` | `10/10 ok`; Dist MAE `2.059 m` (MAPE `1.347%`), Pos RMSE `2.997 m` (`1,535` epochs), Spd MAE `0.174 m/s` | `0` step truth; `not_used: 10` |
| **Walking** | `PedROAM` | `4` | `4/4 ok`; Dist MAE `54.233 m` (MAPE `7.477%`), Pos RMSE `16.720 m` (`2,753` epochs), Spd MAE `0.198 m/s` | `fritschCarlsonS2: 2, not_used: 2`; `0` step truth |
| **Walking** | `Hervanta` | `3` | `3/3 ok`; Dist MAE `0.0 m`, RMSE `0.0 m` (stationary tripod zero-drift preserved) | `0` step/epoch truth |
| **Walking** | `ULISS` | `6` | `6/6 ok`; Dist MAE `0.793 m`, RMSE `0.984 m`, bias `+0.348 m` | `MAPE 1450.94%` driven by near-zero reference lengths |
| **Walking** | `OxfordWPD` | `12` | `12/12 ok`; Step MAE `24.0`, Cadence MAE `19.585 spm` (`2,335/2,335`, `100%` cov.) | Distance `partial_estimate`; `client_reported_segmented_distance_unverified` |
| **Walking** | `Cambridge` | `117` | `114/117 ok`, `3` `worker_distance_mismatch`; Step MAE `18.453` | Distance `partial_estimate`; `3` `mixed_or_step_claim_not_corroborated_archive_preserved` |
| **Walking** | `PedEval` | `90` | `90/90 ok`; Step MAE `77.4` | Distance `partial_estimate`; `client_reported_segmented_distance_unverified` |
| **Walking** | `ShakeUnlock:sitting` | `290` | `235 ok`, `55` `worker_distance_mismatch`; stationary false steps: **`3.4`** (`77/290` trials, `986` steps), Dist MAE `2.200 m` | Negative finding retained (`missing-GNSS`, `G08` open) |
| **Walking** | `ShakeUnlock:standing` | `290` | `237 ok`, `53` `worker_distance_mismatch`; stationary false steps: **`3.362`** (`78/290` trials, `975` steps), Dist MAE `2.111 m` | Negative finding retained (`missing-GNSS`, `G08` open) |
| **Walking** | `HAPT` | `19` | `19/19 ok`; `moving` F1 `0.9538` (`tp=1,880`, `43.79%` cov.); `18` `partial_estimate` / `1` `unavailable` | `2,231` labelled static epochs unknown |
| **Running** | `OxIOD` | `7` | `7/7 ok` (`unsupported_client_contract`); `steps=0`, `xu_observations=9,286` (observational only) | `distance` unavailable; `motion_unknown_fraction=1.0` |
| **Running** | `ShakeUnlock:sitting` | `290` | `290/290 ok`; Dist MAE `0.0 m`, `steps=0`, `xu_observations=5,434` | `motion_unknown_fraction=1.0` |
| **Running** | `ShakeUnlock:standing` | `290` | `290/290 ok`; Dist MAE `0.0 m`, `steps=0`, `xu_observations=5,551` | `motion_unknown_fraction=1.0` |
| **Running** | `XuFlatRunning` | `5` | `5/5 ok`; `steps=0`, `worker_steps=0`, `xu_observations=1,279` vs author `240/343/230/183/284` (`11`–`15`) | Observational Xu telemetry only; native Running step truth absent |

---

## 4. Preserved Negative Findings & Unsupported Metrics

1. **Host Isar-to-Deno custody (`post-results.jsonl`):** In the direct Isar→Deno benchmark adapter path (without Postgres upserts), the six historical duplicate-0 ms Caramaschi tracks (`0_9, 2_0, 2_2, 2_7, 2_8, 17_4`) retain `inconsistent_recording_distance` / `worker_distance_mismatch`. Separately, Phase 2 verified that through the actual Postgres `float8` + PostgREST + Deno HTTP path (`extra_float_digits = 0`), all 6 now achieve `client_recording_distance_preserved`.
2. **SHL Running (`88` windows):** Preserves `still` F1 = `0.1720` (`1,562` FP) and `indoor` F1 = `0.0000` (`0` TP, `169` FN). Distance, position, speed, reconstruction, native steps, and cadence remain unsupported on SHL.
3. **Walking missing-GNSS nuisance (`ShakeUnlock`):** `77/290` sitting (`986` steps) and `78/290` standing (`975` steps) trials still admit nuisance Oak steps when synchronized GPS is absent (`G08` open).
4. **Integrated replay PostgreSQL arm:** `postgresql_round_trip` is marked `NOT_RUN` inside the isolated `architecture_factorial_application.py` replay and covered separately by the disposable Postgres 17.11 + PostgREST + Deno HTTP suite.
