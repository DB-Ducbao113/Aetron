# P6 Shared Measurement & Millisecond Coverage Contract (`coverage_version: 1`)

**Date:** 2026-12-01  
**Author Role:** Agent A — Shared Measurement & Millisecond Coverage Contract Engineer  
**Repository & Branch:** `DB-Ducbao113/Aetron`, branch `ekf`  
**Base HEAD:** `7185a35b2db60b82feeb4494b21a4fd1f07218cf` (integrated runtime code pin `965f9c10da79d72a75ccc040bd2b8f1cb9772a81`)  
**Governing Authority:** [RESEARCH_EXECUTION_STATUS.md](RESEARCH_EXECUTION_STATUS.md) §5.17 (*Joint measurement contract — APPROVED WITH REQUIRED CORRECTIONS*, lines 486–491), harmonizing [WP15_PREPARATORY_RESEARCH.md](WP15_PREPARATORY_RESEARCH.md) §4.3 and [WP16_PREPARATORY_RESEARCH.md](WP16_PREPARATORY_RESEARCH.md) §§4.1–4.2.

---

## 1. Purpose, Scope & Architectural Placement

This specification defines the single canonical, cross-language measurement coverage contract shared between the Flutter/Dart client and the Supabase/Deno backend worker for Phase 6 (WP-15 Metrics/Energy & WP-16 Persistence/Validation).

### 1.1 Canonical Artifacts & Code Parity

| Artifact | Path | Role |
|---|---|---|
| **Specification (this doc)** | `docs/research/P6_SHARED_MEASUREMENT_CONTRACT.md` | Normative versioned contract, invariants, error codes, and Wave 2 integration guide. |
| **Dart Contract Model & Validator** | `lib/features/workout/domain/models/measurement_coverage_contract.dart` | Immutable v1 model, microsecond-to-millisecond exact partition builder, strict fail-closed parser/validator, `legacy_unspecified` mapper, derived-seconds projection helper. |
| **TypeScript Parity Contract** | `backend/supabase/functions/_shared/measurement_coverage_contract.ts` | Byte-for-byte semantic parity types, strict fail-closed validator/parser, `legacy_unspecified` mapper, derived-seconds projection helper, and microsecond partition builder. |
| **Shared Cross-Language Fixture** | `test/helpers/benchmark/p6_measurement_coverage_fixtures.json` | Pinned JSON test corpus covering valid states, fail-closed rejections, tagged non-finite floats, container resolution, and interval quantization. **SHA-256:** `5149a78af6d3e23f217a58ac8da83afdf25853a6238180164db26c9eb3a2317e`. |
| **Dart Verification Suite** | `test/p6_measurement_coverage_contract_test.dart` | 63 deterministic unit & fixture parity tests. |
| **Deno Verification Suite** | `backend/supabase/functions/_shared/measurement_coverage_contract_test.ts` | 60 deterministic unit & fixture parity tests. |

### 1.2 Versioning & Placement

1. **Nested `coverage` Block:** The contract MUST be stored as a distinct nested JSON object under key `"coverage"` inside:
   - `route_match_metrics_json.coverage` (local Isar and remote metadata cache)
   - `client_research_result_json.coverage` (immutable client research claim archive)
2. **Version Isolation:** The block carries `"coverage_version": 1`. This version number is **explicitly distinct** from outer `"scientific_result_version": 1` (in `route_match_metrics_json`) and `"version": 1` (in `client_research_result_json`). A container having `"scientific_result_version": 1` with no `"coverage"` key is a **legacy pre-contract row** (`legacy_absent`), NOT a malformed `coverage_version: 1` row.
3. **Closed v1 Schema:** Unknown keys inside `coverage`, `clock_basis`, or `metric_availability` are rejected fail-closed. Any additive schema extension requires incrementing `coverage_version` to `2` under a new review.

---

## 2. Millisecond Backing Fields, Microsecond Union & One-Time Quantization

### 2.1 Integer Millisecond Backing Fields

All five timing fields MUST be nonnegative safe integers in `[0, 9007199254740991]` (`Number.MAX_SAFE_INTEGER = 2^53 - 1`, enforced identically in both Dart VM and JS/TypeScript):

| Field | Semantics |
|---|---|
| `elapsed_active_ms` | Monotonic elapsed active duration excluding manual pauses (`Stopwatch.elapsedMicroseconds ~/ 1000`). |
| `manual_paused_ms` | Cumulative manual pause duration, **strictly outside** `elapsed_active_ms`. |
| `supported_moving_ms` | Unioned active duration backed by declared positive motion support (`moving_support_sources`). |
| `confirmed_stationary_ms` | Unioned active duration backed **solely** by corroborated stationary sensor policy (`stationary_evidence_basis`). |
| `unknown_active_ms` | Remaining active duration lacking positive moving support and lacking corroborated stationary evidence (GPS blackout, unsupported aggregate step counts, wall-clock discontinuity voids, or conflicting moving/stationary overlap). |

### 2.2 Exact Millisecond Partition Invariant

$$\text{supported\_moving\_ms} + \text{confirmed\_stationary\_ms} + \text{unknown\_active\_ms} = \text{elapsed\_active\_ms}$$

with exact integer equality and all terms $\ge 0$. When `elapsed_active_ms == 0`, all three active partition components MUST equal `0` (while `manual_paused_ms >= 0` remains independent).

### 2.3 Disjoint Microsecond Union & Single-Pass Quantization Algorithm

Implemented identically by `MeasurementCoveragePartitionBuilder.buildFromMicrosecondIntervals` (Dart) and `buildQuantizedCoveragePartition` (TypeScript):

1. **Native Microsecond Disjoint Union:**
   - Union all valid half-open intervals `[startUs, endUs)` (`startUs >= 0`, `endUs > startUs`) separately for `active` ($A$), `moving` ($M_0$), `stationary` ($S_0$), and `manual_paused` ($P$).
   - Clip $M_0$ and $S_0$ to $A$: $M_1 = M_0 \cap A$, $S_1 = S_0 \cap A$.
2. **Conservative Conflict Resolution:**
   - Compute overlap $C = M_1 \cap S_1$.
   - Remove $C$ from **both** classes: $M = M_1 \setminus C$, $S = S_1 \setminus C$. Conflicting microseconds revert to `unknown` (`conflicting_overlap_us = |C|`) rather than overclaiming either moving or stationary truth.
   - Compute exact microsecond totals: `elapsedUs = |A|`, `movingUs = |M|`, `stationaryUs = |S|`, `unknownUs = elapsedUs - movingUs - stationaryUs`, `pausedUs = |P|`.
3. **Single-Pass Millisecond Quantization (Hamilton Largest-Remainder with Zero/Nonzero Guards):**
   - Set `elapsedMs = elapsedUs ~/ 1000`, `pausedMs = pausedUs ~/ 1000`. If `elapsedMs == 0`, return `(0, pausedMs, 0, 0, 0)`.
   - Compute floors `m0 = movingUs ~/ 1000`, `s0 = stationaryUs ~/ 1000`, `u0 = unknownUs ~/ 1000` and remainders `rm, rs, ru ∈ [0, 999]`.
   - Distribute `remaining = elapsedMs - (m0 + s0 + u0) ∈ {0, 1, 2}` one millisecond at a time to classes with `rem > 0` in descending remainder order, breaking ties strictly conservatively: **`unknown > stationary > moving`**.
   - **Anti-false-complete guard:** If `unknownUs > 0 && unknownMs == 0`, transfer `1 ms` from the larger positive class (ties broken from `movingMs` first) into `unknownMs`.
   - **Anti-false-confirmed-zero guard:** If `movingUs > 0 && movingMs == 0 && stationaryMs == elapsedMs`, transfer `1 ms` from `stationaryMs` to `unknownMs`.

**Guaranteed Mathematical Invariants:**
1. Exact partition equality: `movingMs + stationaryMs + unknownMs == elapsedMs`.
2. Zero preservation for evidence classes: `movingUs == 0 => movingMs == 0`; `stationaryUs == 0 => stationaryMs == 0`; `unknownUs == 0 && !(movingUs > 0 && movingMs == 0) => unknownMs == 0`.
3. Nonzero unknown preservation: `unknownUs > 0 && elapsedMs > 0 => unknownMs >= 1` (genuinely incomplete microsecond coverage is never promoted to `complete_positive` or `confirmed_zero`).
4. No false `confirmed_zero`: `movingUs > 0 => coverage_completeness != confirmed_zero`.
5. Exact identity on millisecond-aligned inputs (`rm = rs = ru = 0`).

### 2.4 Derived Seconds (`*_sec`) Compatibility Projections

Derived integer seconds are **compatibility projections ONLY** (for legacy scalar columns `duration_sec`, `moving_time_sec`, and UI display):

- **`floor` rule:** `ms ~/ 1000` (`Math.floor(ms / 1000)`). Matches legacy `Stopwatch.elapsed.inSeconds` and `WorkoutMotionAccounting.movingSeconds`.
- **`round` rule:** `(ms ~/ 1000) + ((ms % 1000) >= 500 ? 1 : 0)` (safe-integer overflow-free half-up rounding).
- **Explicit non-additivity:** Separately floored or rounded components MUST **never** be required to sum to `elapsed_active_sec`. Example (`V07`): `elapsed=10900 ms`, `moving=3600 ms`, `stationary=2700 ms`, `unknown=4600 ms` gives exact ms sum `3600 + 2700 + 4600 = 10900`, while floored seconds sum `3 + 2 + 4 = 9 != 10` and rounded seconds sum `4 + 3 + 5 = 12 != 11`.
- **Speed & plausibility precision rule:** Speed, pace, energy, and worker plausibility checks MUST **never** use floored integer seconds; they MUST use exact `ms / 1000.0` (e.g., `1900 ms -> 1.9 s`, preventing the 47.4% sub-second truncation distortion observed in `W14-wall-reversal-walking`).

---

## 3. Mutually Exclusive Status Enums

### 3.1 `coverage_completeness` (6 Mutually Exclusive States)

| Wire Value | Exact Condition (valid ms partition) | Allowed in serialized v1? |
|---|---|---|
| `complete_positive` | `elapsed_active_ms > 0 && unknown_active_ms == 0 && supported_moving_ms > 0` | Yes |
| `confirmed_zero` | `elapsed_active_ms > 0 && unknown_active_ms == 0 && supported_moving_ms == 0 && confirmed_stationary_ms == elapsed_active_ms` | Yes |
| `partial` | `elapsed_active_ms > 0 && unknown_active_ms > 0 && (supported_moving_ms > 0 \|\| confirmed_stationary_ms > 0)` | Yes |
| `unavailable` | `elapsed_active_ms > 0 && unknown_active_ms == elapsed_active_ms && supported_moving_ms == 0 && confirmed_stationary_ms == 0` | Yes |
| `empty` | `elapsed_active_ms == 0` (with `supported = stationary = unknown = 0`) | Yes |
| `legacy_unspecified` | No `coverage` block present on historical/pre-contract row (`legacy_absent` DTO view only). | **No** (rejected with `invalid_v1_legacy_state`) |

### 3.2 `moving_availability` (6 Mutually Exclusive States — Explicitly Separate)

| Wire Value | Exact Condition (valid ms partition) | Allowed in serialized v1? |
|---|---|---|
| `complete` | `elapsed_active_ms > 0 && unknown_active_ms == 0 && supported_moving_ms > 0` | Yes |
| `partial` | `elapsed_active_ms > 0 && supported_moving_ms > 0 && unknown_active_ms > 0` | Yes |
| `confirmed_zero` | `elapsed_active_ms > 0 && unknown_active_ms == 0 && supported_moving_ms == 0` | Yes |
| `unavailable` | `elapsed_active_ms > 0 && supported_moving_ms == 0 && unknown_active_ms > 0` | Yes |
| `empty` | `elapsed_active_ms == 0` | Yes |
| `legacy_unspecified` | Historical/pre-contract row without `coverage` block (`legacy_absent` DTO view only). | **No** (rejected with `invalid_v1_legacy_state`) |

### 3.3 Joint Truth Table Highlighting the Critical Separation

| `elapsed` | `moving` | `stationary` | `unknown` | `coverage_completeness` | `moving_availability` |
|---|---|---|---|---|---|
| `0` | `0` | `0` | `0` | `empty` | `empty` |
| `> 0` | `> 0` | `>= 0` | `0` | `complete_positive` | `complete` |
| `> 0` | `0` | `== elapsed` | `0` | `confirmed_zero` | `confirmed_zero` |
| `> 0` | `> 0` | `>= 0` | `> 0` | `partial` | `partial` |
| **`> 0`** | **`0`** | **`> 0`** | **`> 0`** | **`partial`** | **`unavailable`** *(NOT `confirmed_zero`!)* |
| `> 0` | `0` | `0` | `== elapsed` | `unavailable` | `unavailable` |

---

## 4. Complete v1 Schema, Provenance & Anti-Overclaiming Guards

### 4.1 Field Definitions

| Field | Type | Required | Allowed Values & Consistency Constraints |
|---|---|---|---|
| `coverage_version` | `int` | Yes | Must be integer `1`. |
| `elapsed_active_ms` | `int` | Yes | Safe int in `[0, 9007199254740991]`. |
| `manual_paused_ms` | `int` | Yes | Safe int in `[0, 9007199254740991]`, outside active duration. |
| `supported_moving_ms` | `int` | Yes | Safe int in `[0, 9007199254740991]`. |
| `confirmed_stationary_ms` | `int` | Yes | Safe int in `[0, 9007199254740991]`. |
| `unknown_active_ms` | `int` | Yes | Safe int in `[0, 9007199254740991]`; sums with moving & stationary to `elapsed_active_ms`. |
| `coverage_completeness` | `string` | Yes | One of the 5 v1 states; MUST match derived value. |
| `moving_availability` | `string` | Yes | One of the 5 v1 states; MUST match derived value. |
| `moving_support_sources` | `string[]` | Yes | Non-empty array of unique values from `oak_estimated_positive_intervals`, `gps_accepted_edge_ticks`, `legacy_step_ticker_heuristic`, `none`. Must be `["none"]` **iff** `supported_moving_ms == 0`. Estimated/heuristic labels are explicitly distinct from physical ground truth. |
| `stationary_evidence_basis` | `string` | Yes | `gps_stationary_sensor_policy` or `none`. Must be `"none"` **iff** `confirmed_stationary_ms == 0`. Bounded sensor-policy evidence only (NOT physical ground truth). Zero-delta heartbeats, step absence, GNSS receipt, missing speed mapped to zero, and legacy speed holds are **never** valid stationary evidence. |
| `clock_basis` | `object` | Yes | `{ elapsed_clock: "monotonic_stopwatch", capture_clock_mapping: "compatible_utc_wall" \| "wall_reversal_observed" \| "unavailable", wall_clock_reversal_observed: boolean }`. `wall_clock_reversal_observed === true` **iff** `capture_clock_mapping === "wall_reversal_observed"`. |
| `distance_time_alignment` | `string` | Yes | `aligned_gps_edges` \| `aligned_supported_step_intervals` \| `unaligned_partial_or_aggregate` \| `not_applicable`. `aligned_gps_edges` requires `gps_accepted_edge_ticks` and `supported_moving_ms > 0`; `aligned_supported_step_intervals` requires `oak_estimated_positive_intervals` or `legacy_step_ticker_heuristic` and `supported_moving_ms > 0`. Do **not** assert `source_overlap_verified` or per-step supported distance unless established by source/epoch/edge ownership. |
| `metric_availability` | `object` | Yes | Exact 8 keys: `distance`, `avg_speed`, `avg_pace`, `moving_speed`, `moving_pace`, `cadence`, `calories`, `max_speed`. Each value in `available` \| `partial_estimate` \| `unavailable` \| `not_applicable` \| `legacy_unspecified`. |
| `weight_kg_used` | `number \| null` | Yes | `null` or positive finite double in `(0, 500.0]`. |
| `weight_provenance` | `string` | Yes | `user_profile` (requires non-null `weight_kg_used`), `default_fallback_60kg` (requires `weight_kg_used === 60.0`), `unavailable` (requires `weight_kg_used === null`). |
| `energy_basis` | `string` | Yes | `gross_compendium_2024_1kcal_per_kg_h` \| `unavailable` \| `legacy_unspecified`. |
| `met_code_used` | `string \| null` | Yes | `null` or 5-digit Compendium code `^[0-9]{5}$`. Must be null iff `met_value_used` is null; must be null when `energy_basis == "unavailable"`. |
| `met_value_used` | `number \| null` | Yes | `null` or positive finite double in `(0, 30.0]`. |
| `source_generation` | `string \| int \| null` | No | Optional epoch/source metadata: omitted, `null`, non-empty trimmed string, or nonnegative safe integer. |

### 4.2 Anti-Overclaiming Guards Enforced by Validator

1. **No Invented Confidence Probability:** Any key containing `confidence` (case-insensitive) at any level is immediately rejected with `forbidden_confidence_field`.
2. **No Unestablished Overlap Claims:** Unknown fields such as `source_overlap_verified` are rejected fail-closed with `unknown_field`.
3. **No Unaligned Moving Speed/Pace:** When `distance_time_alignment` is `unaligned_partial_or_aggregate` or `not_applicable`, OR when `moving_availability` is `unavailable`, `confirmed_zero`, or `empty`, `metric_availability.moving_speed` and `metric_availability.moving_pace` MUST NOT be `available` or `partial_estimate` (rejected with `overclaimed_metric_availability`).
4. **No Overclaimed Calories:**
   - When `moving_availability == "unavailable"`, `calories` MUST NOT be `available` or `partial_estimate`.
   - When `moving_availability` is `partial` or `empty`, OR `distance_time_alignment == "unaligned_partial_or_aggregate"`, `calories` MUST NOT be `available` (may be `partial_estimate`, `unavailable`, or `not_applicable`).
   - When `energy_basis == "unavailable"`, `calories` MUST NOT be `available` or `partial_estimate`.
   - When `energy_basis == "gross_compendium_2024_1kcal_per_kg_h"` and `calories` is `available` or `partial_estimate`, `weight_kg_used` MUST be non-null.
5. **No Upgrade to `Verified`:** Neither valid coverage metadata alone, nor `legacy_absent`, nor `malformed` records permit upgrading a workout to `Verified` (`canUpgradeToVerified == false`).

---

## 5. Fail-Closed Validation & `valid` vs `legacy_absent` vs `malformed`

### 5.1 Container Resolution Semantics (`extractMeasurementCoverage`)

| Container State | Resolution `status` | Claimed Validation | Archive & Legacy Behavior |
|---|---|---|---|
| `container == null` (or `undefined`) | `legacy_absent` | Not a v1 coverage claim | Returns `LegacyCoverageView` preserving stored `durationSec`/`movingTimeSec` verbatim with `legacy_unspecified` provenance; never fabricates a partition, never replaces stored `0` with elapsed, never upgrades to `Verified`. |
| `container` is an object without `"coverage"` key | `legacy_absent` | Not a v1 coverage claim | Same as above (covers historical `scientific_result_version: 1` rows). |
| `container` is non-null, non-object | `malformed` | **Fail closed** (`isClaimValidationAllowed: false`) | Returns `container_not_object`; preserve raw archive untouched; never upgrade to `Verified`. |
| `container` contains `"coverage"` key (including explicit `null`) and fails validation | `malformed` | **Fail closed** (`isClaimValidationAllowed: false`) | Returns deterministic ordered `errors`; preserve raw archive untouched; never upgrade to `Verified` or fall through to legacy indoor echo. |
| `container` contains valid `coverage_version: 1` object | `valid` | Allowed to proceed (`isClaimValidationAllowed: true`) | Returns immutable `MeasurementCoverage`. |

### 5.2 Deterministic Error Code Registry (Dart ↔ TypeScript Parity)

All 27 error codes are identical in both runtimes:

`container_not_object`, `coverage_not_object`, `unsupported_coverage_version`, `forbidden_confidence_field`, `unknown_field`, `missing_required_field`, `invalid_ms_field`, `nonzero_components_when_empty`, `partition_sum_mismatch`, `invalid_v1_legacy_state`, `invalid_enum_value`, `inconsistent_coverage_completeness`, `inconsistent_moving_availability`, `invalid_moving_support_sources`, `inconsistent_moving_support_sources`, `inconsistent_stationary_evidence_basis`, `invalid_clock_basis`, `inconsistent_clock_basis`, `invalid_source_generation`, `invalid_metric_availability`, `inconsistent_distance_time_alignment`, `overclaimed_metric_availability`, `invalid_weight_kg_used`, `inconsistent_weight_provenance`, `invalid_met_code_used`, `invalid_met_value_used`, `inconsistent_met_provenance`.

---

## 6. Canonical JSON Examples

### 6.1 `complete_positive` (Outdoor GPS Walking with Manual Pause)

```json
{
  "coverage_version": 1,
  "elapsed_active_ms": 60000,
  "manual_paused_ms": 15000,
  "supported_moving_ms": 52400,
  "confirmed_stationary_ms": 7600,
  "unknown_active_ms": 0,
  "coverage_completeness": "complete_positive",
  "moving_availability": "complete",
  "moving_support_sources": ["gps_accepted_edge_ticks"],
  "stationary_evidence_basis": "gps_stationary_sensor_policy",
  "clock_basis": {
    "elapsed_clock": "monotonic_stopwatch",
    "capture_clock_mapping": "compatible_utc_wall",
    "wall_clock_reversal_observed": false
  },
  "distance_time_alignment": "aligned_gps_edges",
  "metric_availability": {
    "distance": "available",
    "avg_speed": "available",
    "avg_pace": "available",
    "moving_speed": "available",
    "moving_pace": "available",
    "cadence": "available",
    "calories": "available",
    "max_speed": "unavailable"
  },
  "weight_kg_used": 70.5,
  "weight_provenance": "user_profile",
  "energy_basis": "gross_compendium_2024_1kcal_per_kg_h",
  "met_code_used": "17190",
  "met_value_used": 3.8,
  "source_generation": "gps_ekf_v1"
}
```

### 6.2 `partial` Overall / `unavailable` Moving (Stationary + Unknown, Zero Moving)

```json
{
  "coverage_version": 1,
  "elapsed_active_ms": 10000,
  "manual_paused_ms": 0,
  "supported_moving_ms": 0,
  "confirmed_stationary_ms": 4000,
  "unknown_active_ms": 6000,
  "coverage_completeness": "partial",
  "moving_availability": "unavailable",
  "moving_support_sources": ["none"],
  "stationary_evidence_basis": "gps_stationary_sensor_policy",
  "clock_basis": {
    "elapsed_clock": "monotonic_stopwatch",
    "capture_clock_mapping": "compatible_utc_wall",
    "wall_clock_reversal_observed": false
  },
  "distance_time_alignment": "not_applicable",
  "metric_availability": {
    "distance": "unavailable",
    "avg_speed": "unavailable",
    "avg_pace": "unavailable",
    "moving_speed": "unavailable",
    "moving_pace": "unavailable",
    "cadence": "unavailable",
    "calories": "unavailable",
    "max_speed": "unavailable"
  },
  "weight_kg_used": null,
  "weight_provenance": "unavailable",
  "energy_basis": "unavailable",
  "met_code_used": null,
  "met_value_used": null
}
```

### 6.3 `partial` Wall-Clock Reversal Walking (`1900 ms` Support Preserved Without Floor Distortion)

See `V03_partial_oak_wall_reversal_walking` in `test/helpers/benchmark/p6_measurement_coverage_fixtures.json`: `elapsed_active_ms: 5000`, `supported_moving_ms: 1900`, `unknown_active_ms: 3100`, `moving_speed: "unavailable"`, `moving_pace: "unavailable"`, `distance_time_alignment: "unaligned_partial_or_aggregate"`, exact moving seconds `1.9` (never truncated to `1` for plausibility calculations).

---

## 7. Wave 2 Integration Guide

1. **Record (`record_providers.dart` / `workout_motion_accounting.dart`):** Track active monotonic intervals, manual pauses, positive moving intervals (separating `oak_estimated_positive_intervals`, `gps_accepted_edge_ticks`, and `legacy_step_ticker_heuristic`), and corroborated GPS stationary lock intervals (`gps_stationary_sensor_policy`) at microsecond precision. Call `MeasurementCoveragePartitionBuilder.buildFromMicrosecondIntervals(...)` once at checkpoint/finalization.
2. **Finalizer (`workout_session_finalizer.dart`):** Emit `coverage.toJson()` under `routeMatchMetricsJson['coverage']` and `client_research_result_json['coverage']` alongside outer `scientific_result_version: 1`. Record exact `weight_kg_used`, `weight_provenance`, `energy_basis`, `met_code_used`, and `met_value_used` snapshotted at finalization. Derive legacy scalar `durationSec` and `movingTimeSec` via `coverage.toDerivedSeconds(rule: DerivedSecondsRoundingRule.floor)`.
3. **Worker (`deterministic-finalize-worker/index.ts`):** Call `extractMeasurementCoverage(clientClaim)` to distinguish `valid`, `legacy_absent`, and `malformed`. Fail closed on `malformed` (never fall through to legacy indoor pass-through; preserve raw archive). Use `exactSecondsFromMs(coverage.supported_moving_ms)` and `exactSecondsFromMs(coverage.elapsed_active_ms)` for speed/plausibility math rather than floored seconds.
4. **UI (`Summary` / `Details` / `History`):** Call `extractMeasurementCoverage(routeMatchMetricsMap, storedDurationSec: ..., storedMovingTimeSec: ..., activityType: ...)`. Never display `unknown_active_ms` as "Rest Time", never replace stored `0` moving time with elapsed duration on `legacy_absent`, and gate moving speed/pace/calories/cadence displays on `metric_availability`.

---

## 8. Pinned Cross-Language Verification Summary

- **Shared fixture:** `test/helpers/benchmark/p6_measurement_coverage_fixtures.json`
- **Pinned SHA-256:** `5149a78af6d3e23f217a58ac8da83afdf25853a6238180164db26c9eb3a2317e` (verified in both Dart and Deno test suites; non-finite numeric cases use tagged tokens `"__NAN__"`, `"__POS_INF__"`, `"__NEG_INF__"` decoded into native `NaN` / `±Infinity` in both runtimes).
- **Fixture coverage:** 8 valid cases (`V01`–`V08`), 37 fail-closed invalid cases (`I01`–`I37`), 6 container resolution cases (`C01`–`C06`), and 7 microsecond-to-millisecond partition builder cases (`P01`–`P07`).
- **Verification results:**
  - `flutter analyze`: **0 issues**
  - `flutter test --no-pub test/p6_measurement_coverage_contract_test.dart`: **63 passed, 0 failed**
  - `cd backend && deno test supabase/functions/_shared/measurement_coverage_contract_test.ts`: **60 passed, 0 failed**
  - `cd backend && deno lint supabase/functions/_shared/measurement_coverage_contract.ts supabase/functions/_shared/measurement_coverage_contract_test.ts`: **0 issues**
