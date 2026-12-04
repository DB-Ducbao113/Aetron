# Architecture-Aware Factorial Final Summary (`ARCHITECTURE-FACTORIAL-v1`)

**Published:** 2026-12-03 · **Campaign status:** `COMPLETE` (`2,358 / 2,358` registered configurations, `195,624 / 195,624` workout replays, `361 / 361` interaction contrasts, `0` execution failures, `0` expansion triggers).

**Frozen runtime & provenance:**
- Protocol: `ARCHITECTURE-FACTORIAL-v1` ([frozen protocol](ARCHITECTURE_AWARE_FACTORIAL_PROTOCOL.md))
- Registry: [architecture_factorial_registry_20261203.json](architecture_factorial_registry_20261203.json) (`sha256: d54cc925c6696a9230c241e38b29478c1c21958332dd8adf017746736b3b151e`)
- Experimental runtime SHA: `661f85e33d2cb1dfb6f2cb720879072d46142a67`
- Frozen adapter SHA-256 (`exhaustive_run.source_hash()`): `61e7295f2b7e808b9d9a0642798b73c3df88fdf505bf9cff0f7649f90b410374`
- Application control baseline: [architecture_factorial_application_control_20261203.json](architecture_factorial_application_control_20261203.json) (`b2f2a972561ffb97a9bed2b18cd6db1f09c5a34a`, `application_result_sha256: 3977e80f0186b8c2aa8bde6321bcc0c02c28154df7a2577283e7a963a088ba82`)
- Full evidence manifest & audited receipts: [architecture_factorial_final_evidence_20261203.json](architecture_factorial_final_evidence_20261203.json)
- Full 361 four-arm interactions: [architecture_factorial_interactions_20261203.json](architecture_factorial_interactions_20261203.json)
- Verified checkpoint ledger: [architecture_factorial_checkpoint_20261203.json](architecture_factorial_checkpoint_20261203.json)

---

## 1. Per-Mode Matrix Coverage, Guard Failures, Pareto Frontiers & Tie-Breaking

| Mode | Cohort (workouts) | Registered | Physical / Reused | Guard-Eligible | Excluded & Reasons | Pareto Front | Zero-Loss Ties | Selected Profile (Tie-Break) | Matches Control? |
|---|---|---:|---:|---:|---|---:|---:|---|---|
| **Walking** | Caramaschi (`203`: `146` integrated, `57` partial) | `648` | `648` / `0` (`131,544` replays) | `270` | `378` (`243` `distance_available_coverage`; `135` `custody_failure:worker_distance_mismatch`) | `162` | `75` | **`ex-w-15552`** (`sub=0`) | Yes (`ex-w-15552`) |
| **Running** | SHL User 1 Hips v2 (`88`) | `270` | `270` / `0` (`23,760` replays) | `240` | `30` (`moving_coverage`) | `180` | `18` | **`ex-r-00108`** (`sub=0`) | Yes (`ex-r-00108`) |
| **Cycling** | TU Wien Bike (`28`: `14` native + `14` masked) | `1,440` | `1,440` / `0` (`40,320` replays) | `1,080` | `360` (`masked_reconstruction_coverage`) | `66` | `6` | **`ex-c-00162`** (`sub=0`) | Yes (`ex-c-00162`) |
| **Total** | `319` primary workouts | **`2,358`** | **`2,358` / `0`** (`195,624` replays) | **`1,590`** | **`768`** | **`408`** | **`99`** | Three current controls | **3 / 3 match** |

Full per-configuration rankings (including ineligible statuses, Pareto membership, `worst_normalized_loss`, and `mean_normalized_loss`):
- Walking: [architecture_factorial_walking_ranking_20261203.csv](architecture_factorial_walking_ranking_20261203.csv)
- Running: [architecture_factorial_running_ranking_20261203.csv](architecture_factorial_running_ranking_20261203.csv)
- Cycling: [architecture_factorial_cycling_ranking_20261203.csv](architecture_factorial_cycling_ranking_20261203.csv)

### Selection & Tie-Breaking Decision Rule

Every mode applied the frozen selection order (`worst_normalized_loss -> mean_normalized_tiers -> secondary(agreement_95_width, |bias|) -> fewer_substitutions_from_control -> configuration_id`). In all three modes:
- Multiple guard-eligible configurations tied at `worst_normalized_loss = 0.0` and `mean_normalized_tiers = 0.0` (`75` Walking, `18` Running, `6` Cycling) — specifically because inactive-on-cohort or equivalent substitutions (e.g., IOD classifier variants in Walking/Cycling where IOD did not alter GNSS distance, `fixed_alpha` vs `raw` on Walking, `heading_simplified` / `p02_adaptations_off` / `ios_hmm` vs `ex-r-00108` on Running, `cartesian_igg3` vs `cartesian_cv` on Cycling) produced identical cohort outputs relative to the control.
- Applying the pre-specified parsimony rule (`fewer_substitutions_from_control = 0`) selected **`ex-w-15552`** (Walking), **`ex-r-00108`** (Running), and **`ex-c-00162`** (Cycling). No configuration strictly outperformed the control at zero substitutions on eligible primary metrics.
- **No global optimality claim:** Selection is strictly scoped to the `2,358` registered configurations on the exposed `319`-workout primary cohorts; global optimality over untested algorithm combinations or unseen independent field cohorts is NOT claimed.

---

## 2. Selected Algorithm Profiles & Primary Metrics

- **Walking (`ex-w-15552`):** `preprocess=p01`, `quality=stock`, `correction=none`, `estimator=raw`, `reconstruction=fritsch_carlson_s2`, `detector=oak`, `cadence=source`, `length=renaudin`, `motion=gps_stationary`, `iod=live_hmm`, `lane=gnss`.
  - Status: `PARTIALLY_IDENTIFIABLE` (`production_eligible = false`). Limitation: Caramaschi lacks independent step, cadence, stride labels and measured profile height.
  - `Caramaschi:integrated` (`n = 146`): `distance_mae_m = 44.717 m`, `distance_rmse_m = 70.069 m`, `distance_mape_pct = 12.694%`, `bias_m = -16.285 m`, 95% LoA `[-150.320, 117.749] m`, `worker_agreement = 145/146 (99.32%)`, `distance_available_coverage = 75.34%` (`110` available, `36` partial_estimate). Timed-Walk subset (`n = 131`): `archive_mae_m = 36.942 m` vs `client_mae_m = 47.199 m`.
  - `Caramaschi:partial` (`n = 57`): `distance_mae_m = 93.758 m`, `distance_rmse_m = 135.565 m`, `distance_mape_pct = 18.615%`, `bias_m = -92.026 m`, 95% LoA `[-288.866, 104.813] m`, `worker_agreement = 52/57 (91.23%)`, `distance_available_coverage = 70.18%` (`40` available, `17` partial_estimate). Timed-Walk subset (`n = 52`): `archive_mae_m = 60.665 m` vs `client_mae_m = 99.872 m`.
  - Retained negative findings: `6 / 203` client-vs-worker discrepancies (`> 1 mm`: `0_9`, `2_0`, `2_2`, `2_7`, `2_8`, `17_4`) preserved without hiding or post-hoc editing of frozen receipts.

- **Running (`ex-r-00108`):** `preprocess=p01`, `quality=stock`, `correction=adaptive_p02`, `estimator=heading_joseph`, `reconstruction=fritsch_carlson_s2`, `detector=xu_observational`, `cadence=source`, `length=renaudin`, `motion=gps_stationary`, `iod=live_hmm`, `lane=gnss`.
  - Status: `PARTIALLY_IDENTIFIABLE` (`production_eligible = false`). Limitation: native steps, cadence, and independent trajectory are absent from SHL.
  - `SHL` (`n = 88`): `worker_agreement = 88/88 (100.0%)`, `distance_available_coverage = 100.0%`. Stationary (`still`, `80,994` eligible epochs, `99.10%` coverage): `precision = 0.0950` (`164 TP / 1,562 FP / 17 FN / 78,521 TN`), `recall = 0.9061`, `f1 = 0.1720` (retained negative finding). Indoor (`iod_indoor`, `2,195` eligible epochs, `100.0%` coverage): `0 TP / 169 FN / 2,026 TN`, `f1 = 0.0000` (retained negative finding). Terminal moving (`moving`, `80,941` eligible epochs, `98.71%` coverage): `precision = 0.9992`, `recall = 0.9885`, `f1 = 0.9938`. Distance/position/speed/reconstruction metrics are unsupported (`null`) on SHL.

- **Cycling (`ex-c-00162`):** `preprocess=p01`, `quality=stock`, `correction=cartesian_native`, `estimator=cartesian_cv`, `reconstruction=monotone_pchip`, `motion=gps_stationary`, `iod=live_hmm`, `lane=gnss_only`.
  - Status: `COMPLETE` (`production_eligible = false` pending independent/physical release gates).
  - `TuWienBike:phase_native` (`n = 4`): `distance_mae_m = 2.465 m`, `distance_mape_pct = 5.529%`, `position_rmse_m = 4.942 m`, `speed_mae_mps = 0.130 m/s`.
  - `TuWienBike:phase_masked` (`n = 4`): `distance_mae_m = 2.465 m`, `position_rmse_m = 4.950 m`, `speed_mae_mps = 0.131 m/s`, `reconstructed_rmse_m = 3.561 m`.
  - `TuWienBike:phase_code_native` (`n = 10`): `distance_mae_m = 24.485 m`, `distance_mape_pct = 14.459%`, `position_rmse_m = 6.292 m`, `speed_mae_mps = 0.478 m/s`.
  - `TuWienBike:phase_code_masked` (`n = 10`): `distance_mae_m = 26.957 m`, `distance_mape_pct = 16.991%`, `position_rmse_m = 5.776 m`, `speed_mae_mps = 0.505 m/s`, `reconstructed_rmse_m = 5.572 m`.

---

## 3. Interaction Contrasts & Audit Verification

- **All `361 / 361` four-arm interaction contrasts** (`165` Walking, `67` Running, `129` Cycling) evaluated with `pending_cells = []`, **`dependency_signals = {}`**, and **`expansion_signals = []`**. No expansion trigger fired.
- **Independent receipt & stream audit:** Verified `0` duplicates across all `783` batch receipts (`2,457` total physical configurations / `213,996` physical replays including `99` historical non-factorial cells retained outside the factorial ledger), `0` unresolved failures in `failures/{walking,running,cycling}/`, `0` leftover leases, `292` verified Secondary promotions, consistent `instrumented_sources` SHA-256 per mode, and `100%` `isar_readback` / roster / checksum compliance.
- **Existing application control parity:** All three selected profiles (`ex-w-15552`, `ex-r-00108`, `ex-c-00162`) match [architecture_factorial_application_control_20261203.json](architecture_factorial_application_control_20261203.json) with `different_fields = {}` on `203/203` Walking, `88/88` Running, and `28/28` Cycling workouts.

Algorithm-selection searches are closed (`PID 73111` drained and stopped). All subsequent work focuses strictly on closing implementation defects (Phase 2), final unified application benchmarking (Phase 3), full automated testing & iOS signing (Phase 4), and owner field handoff (Phase 5).
