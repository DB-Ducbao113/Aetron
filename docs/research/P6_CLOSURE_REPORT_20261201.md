# AETRON — Phase 6 (P6) Bounded Implementation, G04 Execution & Closure Report

**Date:** 2026-12-01  
**Repository / Branch:** `DB-Ducbao113/Aetron` · `ekf`  
**Supervisor Authorization Commit:** [`7185a35b2db60b82feeb4494b21a4fd1f07218cf`](https://github.com/DB-Ducbao113/Aetron/commit/7185a35b2db60b82feeb4494b21a4fd1f07218cf) (`RESEARCH_EXECUTION_STATUS.md` §5.17)  
**Consolidated Runtime HEAD:** [`4b523f0ecfc1387ca7fe60d7d574590d32917eb3`](https://github.com/DB-Ducbao113/Aetron/commit/4b523f0ecfc1387ca7fe60d7d574590d32917eb3)  
**Consolidated Runtime + Patch HEAD:** [`285143701cd29782e0cbc54ab0112b00d58ec0ee`](https://github.com/DB-Ducbao113/Aetron/commit/285143701cd29782e0cbc54ab0112b00d58ec0ee)  
**Machine-Readable Evidence:** [p6_closure_evidence_20261201.json](p6_closure_evidence_20261201.json)

> **Executive Summary:** Under supervisor authorization `7185a35` (§5.17), all authorized Phase 6 deliverables were executed in isolated Git worktrees with strict RED→GREEN proof, integrated onto `ekf`, and verified end-to-end: (A) unified millisecond-backed `coverage_version: 1` contract (`63/63` Dart + `60/60` Deno), (B) WP-15 G04 & P6-M1/M2/M3/M4/D3 core metrics, display telemetry, lap conservation, and weight-snapshot fixes, (C) WP-16 S2 exact-ID raw sync ack (`1/5 → 5/5`), D2 Option 2B `_future_at_receipt` raw-audit exclusion (`0/14 → 14/14`; `worker_raw_recovery_breaks: 3 → 2`), WP-16 G04 Arms 1–5 (`20/23` & `6/6` strict replay, `28/28` saved-client custody with `0` falsely `verified`, Polyline precision-6 `0.065266 m` / `0.073821 m`, S1–S6 fault-injection, `147/147` Deno pass), plus an **isolated** D1 Walking v2 prototype & refreshed review patch (`index.ts` untouched pending final D1 decision), (D) verified bibliography DOI/metadata and provenance remediation (`101` unique keys, `0` broken `\cite{}` across 7 TeX files; `TH-01`–`TH-10` preserved for P9), and (E) bounded WP-08/09 Xu remediation proposal (shipping `xu_running_step_detector.dart` untouched). **Global G08 remains FAIL, Z3 remains BLOCKED, SQL Arm 5b is BLOCKED (local full Supabase stack unavailable), `Verified` FAR/FRR calibration G06 is BLOCKED, and P7 remains gated.**

---

## 1. Integrated P6 Commit Inventory (`ekf`, `7185a35..HEAD`)

| Order | Workstream / Slice | Commit SHA | Commit Subject & Scope |
|---|---|---|---|
| 1 | **Workstream A** — Shared Measurement Contract | [`9274029e50ced60aca37d41df9c36030b86532a1`](https://github.com/DB-Ducbao113/Aetron/commit/9274029e50ced60aca37d41df9c36030b86532a1) | Normative spec ([P6_SHARED_MEASUREMENT_CONTRACT.md](P6_SHARED_MEASUREMENT_CONTRACT.md)), Dart & TS `coverage_version: 1` models/validators, microsecond disjoint union + single-pass Hamilton quantization, pinned JSON corpus (`63/63` Dart, `60/60` Deno). |
| 2 | **Workstream E** — Xu Remediation Proposal | [`7aea793bb648d72fa30c2d817738e01d6b2e81bc`](https://github.com/DB-Ducbao113/Aetron/commit/7aea793bb648d72fa30c2d817738e01d6b2e81bc) | Bounded WP-08/09 Xu remediation & restricted-path proposal ([WP08_XU_REMEDIATION_PROPOSAL_20261201.md](WP08_XU_REMEDIATION_PROPOSAL_20261201.md)); shipping detector untouched. |
| 3 | **Workstream D** — Bibliography & Docs Remediation | [`1b593d110e201b59e4eea986170d8888ee3a4b09`](https://github.com/DB-Ducbao113/Aetron/commit/1b593d110e201b59e4eea986170d8888ee3a4b09) | Fixed 2 HTTP 404 DOIs, 7 metadata errors, 4 missing DOIs, staged 24 missing keys in `references.bib` (`101` keys, `0` broken `\cite{}`); fixed provenance & Compendium docs; created `THESIS_RECONCILIATION_REGISTER_P9.md` (`chapters/*.tex` untouched). |
| 4 | **Workstream C1 (S2)** — Exact-ID Raw Sync Ack | [`24f4e7b046bfd9e452d1d537f608b698080efeda`](https://github.com/DB-Ducbao113/Aetron/commit/24f4e7b046bfd9e452d1d537f608b698080efeda) | Replaced `upToTimestamp` high-water flush sweep with exact persisted-ID acknowledgement (`LocalDB.markGpsPointsAsSyncedByIds`); RED `1/5` → GREEN `5/5`. |
| 5 | **Workstream C1 (D2 Option 2B)** — Worker Audit Exclusion | [`a657f294a293b1ca971eb78d60f9aab508f8deda`](https://github.com/DB-Ducbao113/Aetron/commit/a657f294a293b1ca971eb78d60f9aab508f8deda) | Excluded `_future_at_receipt` raw GPS points from worker audit legs/anchors while preserving raw archive; RED `0/14` → GREEN `14/14`. |
| 6 | **Workstream C2** — D1 Walking v2 Prototype & G04 Arms 1–5 | [`72d55204b62630cd1c96fadd684c1e25a5480805`](https://github.com/DB-Ducbao113/Aetron/commit/72d55204b62630cd1c96fadd684c1e25a5480805) | Added isolated `d1_walking_v2_prototype.ts` (`12/12` pass), review patch (`index.ts` untouched), and `test/wp16_g04_persistence_sync_test.dart` (`11/11` pass) + Arms 1–5 verification. |
| 7 | **Workstream B2** — Display Metrics, Units & Validity (`P6-M2 / D3`) | [`d3418eeb7bb5cfec9d3757823a79d78255e8fe58`](https://github.com/DB-Ducbao113/Aetron/commit/d3418eeb7bb5cfec9d3757823a79d78255e8fe58) | Unified exact mile `1.609344`, canonical elapsed speed/pace reciprocity, removed `dist*62` & `avgSpeed*1.35` fabrications, fixed labels/availability & `unverified` default validity (`0/19 → 24/24`). |
| 8 | **Workstream B1** — Core Metrics, Energy, Coverage & Laps (`P6-M1/M3/M4` + WP-15 G04) | [`4b523f0ecfc1387ca7fe60d7d574590d32917eb3`](https://github.com/DB-Ducbao113/Aetron/commit/4b523f0ecfc1387ca7fe60d7d574590d32917eb3) | Fixed terminal `recorded_gps_distance` kcal & worker weight snapshot (`P6-M1`), wired `coverage_version: 1` across motion accounting/finalizer/remote/worker (`P6-M3`), enforced 1 km lap conservation + indoor lap preservation (`P6-M4`), and executed `T15-MET-TABLE`/`ENERGY-FORMULA` (`0/13` Dart + `6/8` Deno → `13/13` + `8/8` + `8/8`). |
| 9 | **D1 Patch Rebase** — Isolated D1 Review Patch Refresh | [`285143701cd29782e0cbc54ab0112b00d58ec0ee`](https://github.com/DB-Ducbao113/Aetron/commit/285143701cd29782e0cbc54ab0112b00d58ec0ee) | Refreshed `docs/research/wp16_d1_walking_v2_prototype_20261201.patch` against integrated B1 `index.ts` so `git apply --check` exits `0` while keeping active `index.ts` free of D1 promotion. |

*(Plus the P6 Closure Packet commit adding this report, [p6_closure_evidence_20261201.json](p6_closure_evidence_20261201.json), and updated [SCIENTIFIC_CITATION_APPLICATION_MATRIX.md](SCIENTIFIC_CITATION_APPLICATION_MATRIX.md) & [RESEARCH_EXECUTION_STATUS.md](RESEARCH_EXECUTION_STATUS.md).)*

---

## 2. Workstream A — Shared Measurement & Millisecond Coverage Contract (`coverage_version: 1`)

- **Normative Specification:** [P6_SHARED_MEASUREMENT_CONTRACT.md](P6_SHARED_MEASUREMENT_CONTRACT.md)
- **Cross-Runtime Implementations:**
  - Dart: [`measurement_coverage_contract.dart`](../../lib/features/workout/domain/models/measurement_coverage_contract.dart) (2,209 lines; `extractMeasurementCoverage` at line 1157)
  - TypeScript: [`measurement_coverage_contract.ts`](../../backend/supabase/functions/_shared/measurement_coverage_contract.ts) (1,609 lines; `extractMeasurementCoverage` at line 424)
- **Pinned Fixture & Parity:**
  - Shared fixture corpus [`p6_measurement_coverage_fixtures.json`](../../test/helpers/benchmark/p6_measurement_coverage_fixtures.json) (`SHA-256: 5149a78af6d3e23f217a58ac8da83afdf25853a6238180164db26c9eb3a2317e`).
  - Verification: **`63/63` Dart tests pass** (`test/p6_measurement_coverage_contract_test.dart`) and **`60/60` Deno tests pass** (`backend/supabase/functions/_shared/measurement_coverage_contract_test.ts`); `deno lint` `0` issues.
- **Contract Guarantees Enforced:**
  1. Distinct nested `"coverage"` block with `"coverage_version": 1` (never confused with outer `"version": 1` or `"scientific_result_version": 1`; closed-schema fail-closed rejection on unknown keys/versions, `"confidence*"` keys, non-finite/`NaN`/`Infinity`/unsafe-int values, or mismatched partition sums).
  2. Exact integer partition at ms resolution: `supported_moving_ms + confirmed_stationary_ms + unknown_active_ms == elapsed_active_ms` with `manual_paused_ms >= 0` strictly outside active elapsed time.
  3. Disjoint microsecond interval union (`[startUs, endUs)`) clipped to active epochs with conservative conflict resolution (overlapping moving + stationary microseconds revert to `unknown`), single-pass Hamilton largest-remainder millisecond quantization (tie order `unknown > stationary > moving`) with anti-false-complete and anti-false-confirmed-zero guards, and exact `ms / 1000.0` speed/energy arithmetic (eliminating sub-second truncation).
  4. Mutually exclusive completeness states (`complete_positive`, `confirmed_zero`, `partial`, `unavailable`, `empty`, `legacy_unspecified`) decoupled from per-metric `metric_availability`, explicit `clock_basis` provenance, and `weight_kg_used` / `weight_provenance` / `energy_basis` fields.

---

## 3. Workstream B — WP-15 G04 Suites & P6-M1 / M2 / M3 / M4 / D3 Corrections

### 3.1 Pinned Fixtures & Digests
- **WP-15 G04 MET & Energy Fixture:** [`wp15_g04_met_energy_fixtures.json`](../../test/helpers/benchmark/wp15_g04_met_energy_fixtures.json) (`SHA-256: 07380519948cfea200a76726bb136a4f4ad64434ea663c3742f05da8001ebf8a`)
- **9,000-Point Monotonicity Table (`0.01..30.00 mph` × 3 modes):** Identical canonical **SHA-256 `ea3a5fb6d1342a1c7f2a67c7c568884d77d80013822edabf39caaf372d6ec8e0`** verified across Dart (`test/wp15_g04_metrics_and_energy_test.dart`) and Deno (`backend/supabase/functions/_shared/wp15_g04_met_energy_test.ts`).
- Covers all **38 published rows / 35 unique 2024 Adult Compendium codes** (`herrmann2024compendium`, `10.1016/j.jshs.2023.10.010`), 87 midpoint boundary tests (including Cycling closed bound `<= 20.0 mph`), 17 clamping cases, 11 case/unsupported checks, 15 tagged invalid speed inputs (`__NAN__`, `__POS_INF__`, `__NEG_INF__`, `0`, `-1`), and 23 energy formula checks (`<= 1e-9 kcal` unrounded parity, exact integer rounding parity, zero gender sensitivity).

### 3.2 Before / After RED → GREEN Proof & Intentional Behavior Changes

| Slice / Correction | RED Baseline (Before Fix) | GREEN Verification (After Fix) | Intentional Behavior Changes & Files |
|---|---|---|---|
| **P6-M1** — Terminal kcal & weight provenance snapshot | **Flutter:** `2/2` P6-M1 tests failed (`Expected: <79>, Actual: <64>`; `Expected: <0>, Actual: <12>` due to stale `state.caloriesBurned`). **Deno:** `1/1` weight-snapshot test failed (recomputed `190 kcal` at later `100 kg` instead of snapshotted `70 kg`). | **PASS (`2/2` Flutter P6-M1 + `1/1` Deno weight snapshot + `8/8` `wp15_g04_metrics_and_energy_test.dart`).** | `WorkoutSessionFinalizer.finalize` recomputes fresh terminal kcal on `kRecordedGpsDistancePolicy` using final `distanceKm`, `movingTimeSec`, and `userProfile` (`0 kcal` when `distance <= 0`, `movingTimeSec <= 0`, or `movingAvailability == unavailable`). `record_providers.dart` tracks `_weightProvenance` (`user_profile` vs `default_fallback_60kg`). `workout_remote_datasource.dart` & `index.ts` snapshot and preserve historical weight/coverage across later profile edits. |
| **P6-M3** — Millisecond `coverage_version: 1` wiring | **Flutter:** `7/7` P6-M3 coverage tests failed (`extractMeasurementCoverage` returned `legacy_absent`). | **PASS (`7/7` P6-M3 coverage tests + all WP-14 strict replays).** | `workout_motion_accounting.dart`, `record_providers.dart`, and `workout_session_finalizer.dart` track active/paused stopwatches, moving support by source (`oak_estimated_positive_intervals`, `gps_accepted_edge_ticks`, `legacy_step_ticker_heuristic`), corroborated stationary policy (`gps_stationary_sensor_policy` only via `hasStationaryDistanceEvidence`, `<= 5 s` bounded), and wall-reversal flags, emitting validated `coverage_version: 1` in `routeMatchMetricsJson['coverage']` (`1900 ms` Oak support preserved without floor loss). |
| **P6-M4** — 1 km lap conservation & indoor lap preservation | **Flutter:** `4/4` P6-M4 lap tests failed (`11` vs `<=10` laps on multi-km jump; trailing `0.35 km` remainder dropped `2` vs `3`; missing `unallocated_lap_*`; fabricated `1 s` lap at `durationSec == 0`). **Deno:** `1/1` indoor-lap test failed (`index.ts` wiped client indoor laps to `[]`). | **PASS (`4/4` Flutter P6-M4 + `1/1` Deno indoor lap conservation).** | Eliminated `math.max(1, ...)` fabrication; closes positive trailing `< 1 km` remainder at `stopWorkout()`; emits exact `unallocated_lap_distance_km` & `unallocated_lap_duration_sec` conserving `sum(laps) + unallocated == total` within `1e-9 km` and exact `durationSec`. Worker preserves valid client indoor laps (`validClientLaps`) with explicit `lap_split_policy`. |
| **P6-M2 / D3 / `T15-UNIT-FORMAT`** — Display metrics, units, availability & validity | **Flutter (`a657f29`):** **`0 passed, 19 failed`** on `test/wp15_g04_unit_format_and_display_test.dart` (0.621371 mi drift, `NaN`/`Infinity` crash, `dist*62`, `avgSpeed*1.35`, `'Active burn'`, HUD `mph-km/h` bug, unscaled Recent pace, `'Mi 1'` imperial splits, silent raw/pace overrides, elapsed substituted for `0` moving / `"Rest Time"`, unclamped `3000 spm`, `'Active time'` bento label, `verified` default). | **PASS (`24/24` `test/wp15_g04_unit_format_and_display_test.dart`; `446/446` across 29 UI/consistency suites at `d3418ee`; `0` analyzer issues).** | Standardized exact `1.609344 km/mi`; guarded non-finite formatters (`'--'`); removed `dist*62` & `avgSpeed*1.35`; replaced `'Active burn'`/`'Rest Time'`/`'Active time'` with `'Est. calories (gross)'`/`'Stationary'`/`'Elapsed time'` (sourced solely from `confirmed_stationary_ms`); honored canonical `distanceKm` & elapsed-active pace (`speed * pace == 60`); preserved `0.62 mi` for 1 km splits; standardized `[0, 270]` cadence; changed `WorkoutGpsAnalysis` & `KineticSummaryHeroDistance` default `validityFlag` to `unverified` and surfaced badge in hero row without layout redesign. |

**Explicitly Disclosed Updates to Pre-Existing Retired-Bug Assertions (2 assertions only):**
- `test/kinetic_workout_details_test.dart:323`: updated `'62 kcal'` → `'--'` (retired forbidden `displayDistanceKm * 62` fallback `DISC-WP15-04`).
- `test/kinetic_workout_details_test.dart:371`: updated `'Thời gian nghỉ'` → `'Thời gian đứng yên'` + asserted `'Thời gian nghỉ'` absent (retired false `"Rest Time"` mask for unknown time `DISC-WP15-05`).

**Explicitly Unchanged Invariants:** Live `3 s / 8 s` Auto-Pause thresholds, pressure TTL, physical speed ceilings, non-distance legacy METs × `0.95` quarantine, Cycling `steps == 0` & `cadence: not_applicable`, and UI layouts/design tokens remain unchanged.

---

## 4. Workstream C — Persistence, Sync, Worker Audit (`S2`, `D2`) & WP-16 G04 Arms 1–5

### 4.1 S2 & D2 Option 2B RED → GREEN Evidence

- **WP-16 S2 — Exact-ID Raw GPS Acknowledgement ([`24f4e7b`](https://github.com/DB-Ducbao113/Aetron/commit/24f4e7b046bfd9e452d1d537f608b698080efeda)):**
  - *Pinned Fixture:* `docs/research/wp16_s2_fixture_20261201.json` (`SHA-256: 54b8dff07795d8e56e8799469bdd9c071deb5cc4b3854c89cc8a1e22c4d359c4`).
  - *RED on `1b593d1`:* `test/wp16_s2_raw_ack_regression_test.dart` → **1 passed, 4 failed** (out-of-order delayed point `t2 < t3` falsely acknowledged by `upToTimestamp`; chunked batch & duplicate coordinate/timestamp failure cases failed).
  - *Fix & GREEN:* Replaced `markGpsPointsAsSyncedUpTo(maxTimestamp)` in `WorkoutRecordingCoordinator` & `LocalDB` with exact persisted Isar ID tracking (`markGpsPointsAsSyncedByIds`); **5/5 passed**.
- **WP-16 D2 Option 2B — `_future_at_receipt` Raw Audit Exclusion ([`a657f29`](https://github.com/DB-Ducbao113/Aetron/commit/a657f294a293b1ca971eb78d60f9aab508f8deda)):**
  - *RED on `1b593d1`:* `backend/supabase/functions/deterministic-finalize-worker/future_at_receipt_audit_test.ts` → **0 passed, 14 failed**.
  - *Fix & GREEN:* Updated `backend/supabase/functions/deterministic-finalize-worker/index.ts` to filter `_future_at_receipt` captures out of admitted raw audit legs/anchors while retaining `raw_gps_point_count` and tracking `future_at_receipt_gps_count` / `future_at_receipt_break_count` separately without cross-gap bridging; **14/14 passed** (full Deno suite **147/147** on final `2851437`).

### 4.2 WP-16 G04 Arms 1–5 Consolidated Verification (Re-verified on Final Integrated `2851437`)

| Arm | Protocol & Scope | Consolidated Verification Result |
|---|---|---|
| **Arm 1 — Strict Record→Worker Contract** | `wp12_record_causal_replay_test.dart` + `wp14_record_worker_replay.ts` across `23` strict contract cases, `6` EC-14A future/paused cases, and `3` step-service cases (`flows` identical on `2851437`). | **`20/23` exact distance**, **`23/23` exact moving time & steps** (`3` historical v1 step-only rejections `W14-counter-order-walking` `5.278465 m → 0 m`, `W14-counter-order-running` `8.494139 m → 0 m`, `W14-wall-reversal-walking` `4.524398 m → 0 m` preserved verbatim). EC-14A Future/Paused: **`6/6` exact**. Step-Service: **`3/3` pass**. **D2 delta:** `worker_raw_recovery_breaks: 3 → 2` on `W14-admission-*` & `W14-future-recovery-*` with `0` canonical drift. |
| **Arm 2 — Pinned 28-Route Saved-Client Custody** | `gps_saved_distance_replay_test.dart` + `gps_saved_distance_worker.ts` across TU Wien Walking (`10`), TU Wien Cycling phase+code (`10`), phase-only (`4`), PedROAM (`4`) re-run on `2851437`. | **`28/28` exact `local_saved_distance_m == worker_final` custody** (`10/10`, `10/10`, `4/4`, `4/4`), `Cycling max(steps) == 0`, PedROAM `canonical_m / raw_audit_m` identical (`1045.697/1016`, `729.036/664`, `1023.402/961`, `730.123/599`), and `24 unverified / 4 partial / 0 verified` (**0 falsely `verified`**). Custody check only — not independent ground-truth validation. |
| **Arm 3 — Google Polyline Spec & Isolation** | `test/wp16_g04_persistence_sync_test.dart` + `polyline_local_cache_public_benchmark_test.dart` (`POLYLINE_TU_WIEN_WALKING` + `POLYLINE_PEDROAM`). | Official precision-5 vector `_p~iF~ps|U_ulLnnqC_mqNvxq'@` exact; precision-6 signed half-step ties verified (`±0.0000005` etc.); max 2D Haversine error `< 0.079 m` (`0.065266 m` on 721-pt TU Wien Walking with 93.64% compression; `0.073821 m` on 1,507-pt PedROAM with 94.38% compression); zero mutation of metric columns, `routeMatchMetricsJson` archive, metadata segments, or pending-processing routes. |
| **Arm 4 — Isolated Real Isar Fault-Injection (S1–S6) & Exploratory Host Latency** | `test/wp16_g04_persistence_sync_test.dart` (`11/11` pass on `2851437`, real temporary macOS Isar with `relaxedDurability: false`, mocked Supabase transport). | **S1:** `LocalWorkout.isSynced` stays `false` (`0` enqueues), immediate `saveCalls === 3` (no persisted backoff/dead-letter counter). **S2:** exact-ID ack retains delayed older row `id(t2)`. **Partial chunks:** `250 + 50` failure on chunk 2 resumes cleanly without premature enqueue (`1` enqueue total). **S3:** late raw fix syncs without re-triggering finalized job (`0` enqueues). **S4/S5:** `LocalDB.saveSession` throws `StateError` on checkpoint downgrade/mismatched `isSynced=true`; `23505` conflict completes idempotently. **S6:** default `authoritativeSnapshot: false` retains remote-deleted synced row; `true` evicts. **Exploratory macOS host latency (`2` warmup + `15` measured reps on `2851437`):** `100 / 1000 / 3000` pts p95: `finalize` `3.063 / 6.333 / 13.334 ms`, `saveSession` `1.727 / 1.813 / 1.753 ms`, `cacheConfirmedFilteredRoute` `0.512 / 2.054 / 1.610 ms` *(desktop host only — NOT an iPhone hardware budget)*. |
| **Arm 5 — Local Deno Suite & PostgreSQL SQL Check** | (a) Full Deno suite (`cd backend && deno test ...`); (b) Ephemeral `public.ecr.aws/supabase/postgres:17.11.0.004` probe of `backend/supabase/migrations/*.sql` + `backend/supabase/tests/*.sql`. | **Arm 5a PASS:** **`147 passed, 0 failed`** (zero lint issues on audited worker/contract files). **Arm 5b `BLOCKED`:** Ephemeral standalone Postgres passed migration #1 (`202603100000_initial_schema.sql`) and failed at migration #2 (`202603110001_add_avatar_url.sql`): `ERROR: relation "storage.buckets" does not exist` (no `storage-api`/`vault` stack provisioned; `ourmam-local-qa` host stack untouched; ephemeral container torn down; zero hosted DB touches). All 6 `.sql` suites honestly remain `BLOCKED`. |

---

## 5. Isolated D1 Option B Walking v2 Prototype & Supervisor Decision Request

- **Isolation Status:** Implemented purely in [`d1_walking_v2_prototype.ts`](../../backend/supabase/functions/deterministic-finalize-worker/d1_walking_v2_prototype.ts) + [`d1_walking_v2_prototype_test.ts`](../../backend/supabase/functions/deterministic-finalize-worker/d1_walking_v2_prototype_test.ts) (**12/12 pass**) and review patch [`wp16_d1_walking_v2_prototype_20261201.patch`](wp16_d1_walking_v2_prototype_20261201.patch) (`SHA-256: c0f056df7c713da387cb7c5f938470b0119903c7f042cf8318907fa8d8ec2f42`, `git apply --check` exits **`0`** on [`2851437`](https://github.com/DB-Ducbao113/Aetron/commit/285143701cd29782e0cbc54ab0112b00d58ec0ee)). **Active `index.ts` does NOT import or execute D1.**

### 5.1 Before / After Behavior Comparison (`strict_aligned_only` vs `elapsed_bounded_partial_unverified`)

| Case / Scenario | Shipping Worker v1 (`index.ts`) | D1 Sub-Mode A: `strict_aligned_only` | D1 Sub-Mode B: `elapsed_bounded_partial_unverified` | Key Invariant / Diagnostic |
|---|---|---|---|---|
| **3 historical WP-14 v1 rejections** (`W14-counter-order-walking/running`, `W14-wall-reversal-walking`) | **0 m** (`selected=false`) | **0 m** (`handled=false`, v1 preserved) | **0 m** (`handled=false`, v1 preserved) | Permanent v1 regressions intact (`unverified`). |
| **2 historical v1 controls** (`W14-pause-terminal-walking`, `W14-oak-terminal-walking`) | **8.295 m / 6.033 m** (`selected=true`) | **8.295 m / 6.033 m** (v1 preserved) | **8.295 m / 6.033 m** (v1 preserved) | Zero regression. |
| **Legacy absent (`claim == null`)** (`15.0 m` indoor walk) | **15.0 m** (`client_reported_indoor_unreplayed`) | **15.0 m** (legacy path) | **15.0 m** (legacy path) | Explicitly separate legacy path. |
| **Modern malformed / missing v2** (8 variants: `coverage: null`, `coverage_version: 2`, `confidence*`, partition mismatch, missing `coverage` on v2, overclaimed metric availability, etc.) | Falls through to **10.0 m** echo if `policy != live_step_distance_only` | **0 m** (`selected=false`, fail closed) | **0 m** (`selected=false`, fail closed) | Closes legacy indoor echo paradox via `shouldBypassLegacyIndoorEcho = true`. |
| **Subsecond aligned Walking v2 (`1900 ms`, `3.016266 m`)** | **0 m** (`3.016 / 1 s = 3.016 > 3.0 m/s`) | **3.016266 m** (`1.5875 m/s <= 3.0`, `selected=true`) | **3.016266 m** (`1.5875 m/s <= 3.0`, `selected=true`) | Resolves 1 s floor distortion without raising `3.0 m/s` cap. |
| **Valid aligned Oak Walking v2 (`3000 ms`, `6.032531 m`)** | **6.032531 m** (`selected=true`) | **6.032531 m** (`2.0108 m/s`, `selected=true`) | **6.032531 m** (`2.0108 m/s`, `selected=true`) | Exact `3.0 s` Compendium energy, `unverified`. |
| **`W14-counter-order-walking` v2 (`supported=0 ms`, `5.278465 m`, `elapsed=4000 ms`)** | **0 m** (`selected=false`) | **0 m** (`selected=false`, `walking_v2_unsupported_aggregate_only_archive_preserved`) | **5.278465 m** (`selected=true`, `calories=0`, `supported_speed=null`) | Sub-Mode B bounds by `elapsed_active_s` (`1.3196 m/s <= 3.0`), `0 kcal`, never fabricates per-step timing. |
| **`W14-wall-reversal-walking` v2 (unaligned partial `supported=1900 ms`, `elapsed=5000 ms`, `4.524398 m`)** | **0 m** (`selected=false`) | **0 m** (`selected=false`, `walking_v2_unaligned_partial_support_archive_preserved`) | **4.524398 m** (`selected=true`, `calories=0`, `supported_speed=null`) | Never divides `4.524 m` by `1.9 s` or `1 s`; `unverified`. |
| **Confirmed-zero contradiction / `> 3.0 m/s` / custody faults / Running v2 / Cycling v2** | Mixed (some v1 gaps) | **0 m** (`selected=false`, `Cycling steps=0`) | **0 m** (`selected=false`, `Cycling steps=0`) | Running step-only restricted; Cycling zero steps; status ceiling `unverified`. |

### 5.2 Supervisor Decision Request — D1 Promotion Choice
1. **Option 1 — Promote `strict_aligned_only` (Recommended conservative scientific baseline):** Eliminates the sub-second floor bug and closes the malformed/missing-v2 legacy indoor echo paradox while requiring aligned interval support (`supported_moving_ms > 0`) for canonical server distance and keeping aggregate-only / unaligned sessions safely archived at canonical `0 m`.
2. **Option 2 — Promote `elapsed_bounded_partial_unverified` (Product-continuity alternative):** Accepts aggregate-only and unaligned partial Walking v2 claims into `distanceKm` as `unverified` when `rawStepIntervals` custody holds and `step_distance_m / elapsed_active_s <= 3.0 m/s`, forcing `caloriesKcal = 0` and `supported_speed_ms = null`.
3. **Option 3 — Keep D1 Deferred:** Keep `index.ts` unchanged and retain [`d1_walking_v2_prototype.ts`](../../backend/supabase/functions/deterministic-finalize-worker/d1_walking_v2_prototype.ts) + patch as test-only prototype.

---

## 6. Workstream D — Bibliography & Research Documentation Remediation (`1b593d1`)

- Edited solely the 5 documentation/BibTeX files (`docs/thesis_overleaf/references.bib`, `docs/plans/ALGORITHM_PROVENANCE_TABLE.md`, `docs/plans/PAPERS.md`, `docs/research/COMPENDIUM_CALORIE_MODEL_20261117.md`, and new [`THESIS_RECONCILIATION_REGISTER_P9.md`](THESIS_RECONCILIATION_REGISTER_P9.md)); **`docs/thesis_overleaf/chapters/*.tex` remain untouched**.
- Fixed both HTTP 404 DOIs (`bakirtzis2022ciod` → `10.1109/JIOT.2022.3190555`, `mattfeld2021pedeval` → `10.3390/s21134260`), fixed all 7 registry/PubMed-verified metadata errors (`li2025trajectory`, `harpmd2025dataset` → Woo et al. 2026, `germini2022wearables`, `xu2022step`, `salvi2018oxford`, `scott2016validity`, `herrmann2024compendium`), added 4 missing DOIs, and staged all 24 missing keys (incl. `straczkiewicz2023walking`, `straczkiewicz2023step`, `piche2016online`, `barshalom2001estimation`, `tuwien2025cycling`, `grenier2023hervanta`, `google2024polyline`).
- Automated AST + `\cite{}` verification on `.bib` + 7 `.tex` files: **`101` unique keys (`77` + `24`), `74` unique cited keys, `0` undefined `\cite{}`, `0` duplicate keys, `0` BibTeX syntax errors** (full `pdflatex`+`bibtex` build deferred to P9/Overleaf as TeX binaries are absent from macOS host).
- Preserved `TH-01`–`TH-10` and `CON-01`–`CON-05` in [`THESIS_RECONCILIATION_REGISTER_P9.md`](THESIS_RECONCILIATION_REGISTER_P9.md) (`rehman2020gnsspdr` `0.67` vs `0.68 m` logged `UNRESOLVED — FULL ENGLISH/RUSSIAN TABLE 2 INACCESSIBLE`).

---

## 7. Workstream E — Bounded WP-08/09 Xu Remediation Proposal (`7aea793`)

- Published [`WP08_XU_REMEDIATION_PROPOSAL_20261201.md`](WP08_XU_REMEDIATION_PROPOSAL_20261201.md) without touching shipping `lib/core/services/sensor/xu_running_step_detector.dart` or tuning on any failed/exposed trials.
- **Recommendation for Owner / Scientific Supervisor Decision:** **Combined Option R2 + R3** — deprecate raw-IMU `XuRunningStepDetector` from production Running dispatch, use native iOS `CMPedometer` for observational Running step count/cadence (in a separate PR fixing WP-01 Swift/Dart bridge gaps), enforce **GPS-only authoritative Running distance & Compendium calories**, and retain `test/xu_running_step_detector_test.dart` unchanged until formally signed off at supervisor review. Includes a fallback zero-tuning G04 specification (**Option R1-Min**) if an algorithmic fix is ever attempted against a future unseen Running Z3 cohort.

---

## 8. Consolidated Final Verification Results (HEAD `2851437`)

| Verification Check | Command Scope | Exact Observed Outcome |
|---|---|---|
| **Flutter Static Analysis** | `flutter analyze --no-pub` | **No issues found! (0 issues)** |
| **Deno Lint** | `deno lint` on `index.ts`, `d1_walking_v2_prototype.ts`, `measurement_coverage_contract.ts`, `wp15_g04_met_energy_test.ts` | **0 issues** (`Checked 4 files`) |
| **Full Deno Backend Suite** | `cd backend && deno test --allow-env --allow-net --allow-read supabase/functions/` | **`147 passed, 0 failed`** |
| **Targeted P6 Flutter Suites (with public Polyline data)** | `polyline_local_cache_public_benchmark_test.dart`, `polyline_compression_service_test.dart`, `wp16_s2_raw_ack_regression_test.dart`, `p6_m1_m3_m4_metrics_contract_test.dart`, `wp15_g04_metrics_and_energy_test.dart`, `wp15_g04_unit_format_and_display_test.dart`, `p6_measurement_coverage_contract_test.dart`, `wp16_g04_persistence_sync_test.dart` | **`130 passed, 1 skipped (synthetic Polyline fixture env not passed), 0 failed`** (note: the 6 core P6 suites alone ran **`124 passed, 0 skipped, 0 failed`**) |
| **WP-14 Strict Replays & Estimator Contract** | `AETRON_WP14_{CONTRACT,FUTURE,STEP_SERVICE}=true` + `wp14_record_worker_replay.ts` + `wp14_estimator_state_contract_test.dart` | **`20/23`** strict dist (`23/23` mov/steps, 3 v1 rejections preserved, `breaks: 2`), **`6/6`** future/paused, **`3/3`** step-service, **`1/1`** estimator witness pass |
| **WP-16 Arm 2 Custody (28 Routes)** | `gps_saved_distance_replay_test.dart` + `gps_saved_distance_worker.ts` (walk 10, cycle 10, phase-only 4, PedROAM 4) | **`28/28` exact saved-client custody**, **`0` cycling steps**, **`0` falsely `verified`** |
| **Full Sequential Flutter Test Suite** | `flutter test --no-pub --concurrency=1 --timeout=60s --reporter json` | **`1,000 passed, 23 skipped, 12 failed`** — all 12 failures are the exact pre-existing clean-checkout baseline failures (`9` tests across `p01_input_quality_benchmark_test`, `gnss_correction_dataset_benchmark_test`, `p02_aekf_four_pipeline_benchmark_test`, `trajectory_preprocessing_dataset_benchmark_test`, `trajectory_reconstruction_benchmark_test` requiring unbundled `5af6f6a` historical CSVs; `2` missing iPhone Isar snapshots `isar_device_verification_test`, `inspect_live_iphone_test`; `1` shipping Xu stationary tremor test `xu_running_step_detector_test`). **Zero regressions across all 1,000 passing tests.** |
| **Boundary Safety Check** | `git diff 7185a35 -- .github/workflows/ lib/core/services/sensor/xu_running_step_detector.dart docs/thesis_overleaf/chapters/ backend/supabase/migrations/` | **Empty diff (0 bytes changed)**; `git apply --check docs/research/wp16_d1_walking_v2_prototype_20261201.patch` exits `0`. |

---

## 9. Remaining Scientific & Engineering Blockers & Gate Dispositions

1. **Global G08:** **FAIL** — shipping `XuRunningStepDetector` stationary noise defect (`test/xu_running_step_detector_test.dart`) and unavailable iPhone Isar snapshot tests (`isar_device_verification_test.dart`, `inspect_live_iphone_test.dart`) remain open and unweakened (plus `9` clean-checkout historical-CSV benchmark failures when unbundled `5af6f6a` CSVs are not restored).
2. **Z3 Independent Protected Cohort:** **BLOCKED** (`0` eligible protected cohorts; affects Xu Running, IOD, GNSS/PDR, and `Verified` calibration).
3. **`Verified` FAR/FRR Empirical Calibration (G06):** **BLOCKED** — zero labeled accept/reject field dataset; server validity must never be claimed as calibrated tamper-detection (`0` routes promoted to `verified` across all 28 Arm 2 replays).
4. **PostgreSQL SQL Verification (WP-16 Arm 5b):** **BLOCKED** — all 6 files in `backend/supabase/tests/*.sql` require a full local Supabase stack (`storage.buckets` + `vault.decrypted_secrets` absent in standalone `supabase/postgres:17.11`).
5. **Documented S1 / S3–S6 Baseline Behaviors:** `LocalDB` / `WorkoutRepositoryImpl` has no persisted S1 retry backoff/dead-letter counter and does not re-enqueue finalized workouts on late straggler raw rows (S3) or evict locally on non-authoritative remote snapshots (S6); intentionally preserved pending any separately reviewed sync-policy change.
6. **Physical iPhone Field Campaign (P8 R01–R03, F01–F14):** **NOT STARTED** — physical device latency, background durability, reconnect behavior (F13), and UI spot checks await P7 clearance & real iPhone testing.
7. **P7 Final Scientific Regression & P9 Thesis Closure:** **GATED** on scientific supervisor review of this P6 Closure Packet, D1 promotion decision, Xu R2+R3 disposition, Overleaf/TeX compilation, and `TH-01`–`TH-10` reconciliation in [`THESIS_RECONCILIATION_REGISTER_P9.md`](THESIS_RECONCILIATION_REGISTER_P9.md).
