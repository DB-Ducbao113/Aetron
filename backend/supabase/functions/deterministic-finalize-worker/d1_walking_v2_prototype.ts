/**
 * WP-16 D1 Option B — Isolated Walking v2 Step-Only Reconciliation Prototype.
 *
 * STRICT ISOLATION NOTICE (Supervisor Verdict §5.17):
 * This module is an isolated prototype ONLY and is NOT wired into shipping
 * `deterministic-finalize-worker/index.ts`. Promotion requires explicit
 * supervisor review of the executable contract, before/after per-case outputs,
 * and `docs/research/wp16_d1_walking_v2_prototype_20261201.patch`.
 *
 * Key invariants:
 * - Preserves historical v1 payloads (no `coverage` block) and legacy absent
 *   payloads (`client_research_result_json == null`) untouched.
 * - Modern malformed or missing-coverage v2 payloads ALWAYS fail closed and
 *   NEVER fall through to the legacy indoor echo path.
 * - Walking ONLY: Running step-only remains explicitly restricted
 *   (`running_step_baseline_restricted`), and Cycling ALWAYS yields zero
 *   pedestrian steps/distance (`cycling_no_step_distance`).
 * - Retains `maxExpectedSpeedMs("walking") = 3.0 m/s` unchanged and uses exact
 *   millisecond durations (`ms / 1000.0`) with zero subsecond truncation.
 * - Anti-fabrication: NEVER divides total distance by partial moving time and
 *   NEVER manufactures a per-step supported distance split from aggregate counts.
 * - Status ceiling: NEVER upgrades any v2 step-only workout to `verified`
 *   (strictly `workout_validity_status: "unverified"`).
 */

import { compendiumDistanceMet } from "../_shared/compendium_met.ts";
import {
  type CoverageCompleteness,
  type DistanceTimeAlignment,
  exactSecondsFromMs,
  extractMeasurementCoverage,
  type MeasurementCoverage,
  type MeasurementCoverageResolution,
  type MovingAvailability,
} from "../_shared/measurement_coverage_contract.ts";
import type { computeCanonicalMetrics } from "./index.ts";

export const WALKING_V2_MAX_EXPECTED_SPEED_MS = 3.0 as const;
export const WALKING_V2_DISTANCE_TOLERANCE_KM = 0.001 as const;

export type D1WalkingV2PolicyMode =
  | "strict_aligned_only"
  | "elapsed_bounded_partial_unverified";

export type WorkerMetricsInput = Parameters<typeof computeCanonicalMetrics>[0];
export type WorkerCanonicalMetrics = ReturnType<typeof computeCanonicalMetrics>;

export interface D1IndoorClaimGate {
  readonly kind:
    | "legacy_absent"
    | "legacy_v1_passthrough"
    | "modern_v2_candidate"
    | "modern_v2_fail_closed";
  readonly reason: string;
  readonly coverageResolution: MeasurementCoverageResolution;
}

export interface D1ReconciliationRecord {
  readonly version: 2;
  readonly prototype_only: true;
  readonly policy_mode: D1WalkingV2PolicyMode;
  readonly selected: boolean;
  readonly reason: string;
  readonly server_raw_distance_km: number;
  readonly server_raw_validity_status: unknown;
  readonly client_distance_km: number | null;
  readonly client_step_distance_m: number | null;
  readonly client_distance_policy: unknown;
  readonly exact_replay: false;
  readonly step_distance_verified: false;
  readonly source_interval_overlap_verified: false;
  readonly can_upgrade_to_verified: false;
  readonly reconstruction_archived_only: true;
  readonly coverage_completeness: CoverageCompleteness | "malformed";
  readonly moving_availability: MovingAvailability | "malformed";
  readonly distance_time_alignment: DistanceTimeAlignment | "unknown";
  readonly elapsed_active_ms: number | null;
  readonly supported_moving_ms: number | null;
  readonly elapsed_speed_ms: number | null;
  readonly supported_speed_ms: number | null;
  readonly validation_errors: readonly string[];
}

export interface D1PrototypeEvaluationResult {
  /**
   * True when the D1 prototype takes ownership of this payload (valid v2
   * step-only/mixed/restricted decision or fail-closed malformed/missing v2).
   * False for `legacy_absent`, historical v1 without `coverage`, and GPS-only
   * policies (`recorded_gps_distance`, `aekf_filtered_then_preprocessed_clean`).
   */
  readonly handled: boolean;
  readonly gate: D1IndoorClaimGate;
  readonly canonicalMetrics: WorkerCanonicalMetrics | null;
  readonly reconciliation: D1ReconciliationRecord | null;
}

/**
 * Classifies `client_research_result_json` at the indoor-shortcut boundary so
 * modern malformed or missing-coverage v2 payloads NEVER fall through to the
 * legacy `client_reported_indoor_unreplayed` echo path.
 */
export function classifyIndoorStepClaimGate(claim: unknown): D1IndoorClaimGate {
  const coverageResolution = extractMeasurementCoverage(claim);
  if (claim === null || claim === undefined) {
    return {
      kind: "legacy_absent",
      reason: "client_reported_indoor_unreplayed",
      coverageResolution,
    };
  }
  if (coverageResolution.status === "malformed") {
    return {
      kind: "modern_v2_fail_closed",
      reason: "v2_coverage_malformed_archive_preserved",
      coverageResolution,
    };
  }
  if (coverageResolution.status === "valid") {
    return {
      kind: "modern_v2_candidate",
      reason: "v2_coverage_valid",
      coverageResolution,
    };
  }
  // coverageResolution.status === "legacy_absent" with a non-null plain object.
  const record = objectRecord(claim);
  if (record?.version === 1) {
    return {
      kind: "legacy_v1_passthrough",
      reason: "historical_v1_without_coverage",
      coverageResolution,
    };
  }
  if (record?.version === 2) {
    return {
      kind: "modern_v2_fail_closed",
      reason: "v2_coverage_missing_archive_preserved",
      coverageResolution,
    };
  }
  return {
    kind: "modern_v2_fail_closed",
    reason: "v2_unsupported_claim_version_archive_preserved",
    coverageResolution,
  };
}

/**
 * Returns true if the indoor shortcut (`client_reported_indoor_unreplayed`)
 * MUST be blocked so a claim cannot bypass validation.
 */
export function shouldBypassLegacyIndoorEcho(claim: unknown): boolean {
  const gate = classifyIndoorStepClaimGate(claim);
  if (
    gate.kind === "modern_v2_candidate" ||
    gate.kind === "modern_v2_fail_closed"
  ) {
    return true;
  }
  if (gate.kind === "legacy_v1_passthrough") {
    const audit = objectRecord(objectRecord(claim)?.audit);
    return audit?.distance_selection_policy === "live_step_distance_only";
  }
  return false;
}

/**
 * Evaluates a workout claim under the isolated WP-16 D1 Option B Walking v2
 * prototype contract.
 *
 * Two explicit sub-modes are supported for scientific supervisor comparison:
 * - `"strict_aligned_only"` (default): selects canonical unverified distance
 *   ONLY when `distance_time_alignment === "aligned_supported_step_intervals"`
 *   with `supported_moving_ms > 0` and both elapsed and supported speeds
 *   `<= 3.0 m/s`. Aggregate-only (`supported=0`) and unaligned partial cases
 *   remain canonical `0` with archived estimate preserved.
 * - `"elapsed_bounded_partial_unverified"`: additionally allows aggregate-only
 *   (`moving_availability === "unavailable"`) and unaligned partial Walking
 *   claims that pass every custody check and `step_distance_m / elapsed_active_s
 *   <= 3.0 m/s` to select canonical unverified distance, while keeping
 *   `supported_speed_ms: null` and `caloriesKcal: 0` (no fabricated support).
 */
export function evaluateWalkingV2StepOnlyPrototype(params: {
  readonly input: WorkerMetricsInput;
  readonly raw: WorkerCanonicalMetrics;
  readonly policyMode?: D1WalkingV2PolicyMode;
}): D1PrototypeEvaluationResult {
  const policyMode: D1WalkingV2PolicyMode = params.policyMode ??
    "strict_aligned_only";
  const { input, raw } = params;
  const claim = input.workout.client_research_result_json;
  const gate = classifyIndoorStepClaimGate(claim);

  // Preserve historical v1 (no coverage) and legacy absent (null) untouched.
  if (
    gate.kind === "legacy_absent" ||
    gate.kind === "legacy_v1_passthrough"
  ) {
    return {
      handled: false,
      gate,
      canonicalMetrics: null,
      reconciliation: null,
    };
  }

  const record = objectRecord(claim);
  const audit = objectRecord(record?.audit);
  const activity = input.workout.activity_type.toLowerCase();

  // Fail closed on any malformed or missing-coverage modern v2 payload.
  if (gate.kind === "modern_v2_fail_closed") {
    const validationErrors = gate.coverageResolution.status === "malformed"
      ? gate.coverageResolution.errors.map((e) => e.code)
      : [gate.reason];
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage: null,
      policyMode,
      reason: gate.reason,
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors,
      forceZeroSteps: activity === "cycling",
    });
  }

  // Valid coverage_version: 1 block confirmed.
  const coverage = gate.coverageResolution.coverage!;

  // Contract envelope & identity checks.
  if (
    !record ||
    !audit ||
    (record.version !== 1 && record.version !== 2) ||
    record.session_id !== input.workout.id ||
    record.activity_type !== activity ||
    record.mode !== input.workout.mode ||
    audit.scientific_result_version !== 1
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "v2_contract_identity_mismatch_archive_preserved",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: ["contract_identity_mismatch"],
      forceZeroSteps: activity === "cycling",
    });
  }

  const policy = audit.distance_selection_policy;
  // Do not hijack pure GPS policies; D1 prototype owns step-only & mixed checks.
  if (
    policy === "recorded_gps_distance" ||
    policy === "aekf_filtered_then_preprocessed_clean"
  ) {
    return {
      handled: false,
      gate,
      canonicalMetrics: null,
      reconciliation: null,
    };
  }

  // Activity restriction: Cycling NEVER receives pedestrian steps or distance.
  if (activity === "cycling") {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "cycling_no_step_distance",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: true,
    });
  }

  // Activity restriction: Running step-only/mixed stays explicitly restricted.
  if (activity === "running") {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "running_step_baseline_restricted",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  if (activity !== "walking") {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "unsupported_activity_for_walking_v2_step_only",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Strict separation: mixed sources are rejected by the step-only branch.
  if (policy === "segmented_gps_plus_step_distance") {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "mixed_source_rejected_by_step_only_branch",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  if (policy !== "live_step_distance_only") {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "unsupported_policy_for_walking_v2_step_only",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Raw GPS fix count custody and pure step-only isolation.
  if (audit.raw_gps_fix_count !== input.rawGpsPoints.length) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "raw_gps_count_mismatch",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  const declaredGpsMeters = typeof audit.gps_live_distance_m === "number"
    ? audit.gps_live_distance_m
    : 0;
  if (
    input.rawGpsPoints.length > 0 ||
    raw.distanceKm > 0 ||
    !Number.isFinite(declaredGpsMeters) ||
    declaredGpsMeters > 0 ||
    coverage.moving_support_sources.includes("gps_accepted_edge_ticks")
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "mixed_source_rejected_by_step_only_branch",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // No fabricated geographic route on pure step-only sessions.
  if (
    hasAnyRoutePoints(record.filtered_route) ||
    hasAnyRoutePoints(record.reconstructed_route)
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "fabricated_route_on_step_only",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Source generation / clock epoch consistency.
  if (
    coverage.clock_basis.elapsed_clock !== "monotonic_stopwatch" ||
    (record.source_generation != null &&
      coverage.source_generation != null &&
      record.source_generation !== coverage.source_generation)
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "source_epoch_mismatch",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Exact raw step interval custody.
  const stepCustody = validateRawStepIntervals(input.rawStepIntervals);
  if (
    !stepCustody.valid ||
    !Number.isSafeInteger(record.steps) ||
    typeof record.steps !== "number" ||
    record.steps <= 0 ||
    record.steps !== stepCustody.totalSteps ||
    stepCustody.totalSteps !== raw.steps
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "raw_step_custody_mismatch",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Elapsed active duration consistency (no subsecond inflation).
  if (
    coverage.elapsed_active_ms <= 0 ||
    typeof record.duration_sec !== "number" ||
    !Number.isSafeInteger(record.duration_sec) ||
    record.duration_sec !== raw.durationSec ||
    !isDerivedSecondCompatible(coverage.elapsed_active_ms, raw.durationSec)
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "duration_coverage_mismatch",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Finite positive consistent distance components.
  const stepDistanceM = audit.step_distance_m;
  const distanceKm = record.distance_km;
  if (
    !isFinitePositive(stepDistanceM) ||
    !isFinitePositive(distanceKm) ||
    Math.abs(distanceKm - stepDistanceM / 1000) >
      WALKING_V2_DISTANCE_TOLERANCE_KM ||
    (input.workout.distance_km != null &&
      (!Number.isFinite(input.workout.distance_km) ||
        Math.abs(distanceKm - input.workout.distance_km) >
          WALKING_V2_DISTANCE_TOLERANCE_KM))
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "inconsistent_step_distance_components",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Positive step distance contradicts confirmed-zero stationarity.
  if (
    coverage.coverage_completeness === "confirmed_zero" ||
    coverage.moving_availability === "confirmed_zero"
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "walking_v2_contradicts_confirmed_zero_stationarity",
      elapsedSpeedMs: null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Necessary elapsed-active plausibility bound (exact ms / 1000.0, cap 3.0 m/s).
  const elapsedActiveSec = exactSecondsFromMs(coverage.elapsed_active_ms);
  const elapsedSpeedMs = stepDistanceM / elapsedActiveSec;
  if (
    !Number.isFinite(elapsedSpeedMs) ||
    elapsedSpeedMs > WALKING_V2_MAX_EXPECTED_SPEED_MS
  ) {
    return buildRejectedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      reason: "elapsed_speed_exceeds_walking_ceiling",
      elapsedSpeedMs: Number.isFinite(elapsedSpeedMs) ? elapsedSpeedMs : null,
      supportedSpeedMs: null,
      validationErrors: [],
      forceZeroSteps: false,
    });
  }

  // Case 1: Explicitly aligned supported step intervals (NO subsecond floor!).
  if (
    coverage.distance_time_alignment === "aligned_supported_step_intervals" &&
    coverage.supported_moving_ms > 0
  ) {
    const supportedMovingSec = exactSecondsFromMs(coverage.supported_moving_ms);
    const supportedSpeedMs = stepDistanceM / supportedMovingSec;
    if (
      !Number.isFinite(supportedSpeedMs) ||
      supportedSpeedMs > WALKING_V2_MAX_EXPECTED_SPEED_MS
    ) {
      return buildRejectedResult({
        gate,
        raw,
        record,
        audit,
        coverage,
        policyMode,
        reason: "supported_speed_exceeds_walking_ceiling",
        elapsedSpeedMs,
        supportedSpeedMs: Number.isFinite(supportedSpeedMs)
          ? supportedSpeedMs
          : null,
        validationErrors: [],
        forceZeroSteps: false,
      });
    }

    const caloriesKcal = resolveAlignedWalkingCalories({
      coverage,
      distanceKm,
      supportedMovingSec,
      profileWeightKg: input.userProfile?.weight_kg ?? null,
    });

    return buildAcceptedUnverifiedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      distanceKm,
      caloriesKcal,
      elapsedActiveSec,
      elapsedSpeedMs,
      supportedSpeedMs,
      reason: "walking_v2_step_aligned_supported_unverified",
      distanceProvenance: "client_reported_walking_v2_step_aligned_unverified",
      caloriesAvailability: caloriesKcal > 0
        ? coverage.metric_availability.calories
        : "unavailable",
    });
  }

  // Case 2: Unaligned partial support (e.g. W14-wall-reversal-walking).
  // NEVER divide total distance by partial supported_moving_ms and NEVER
  // manufacture a per-step supported distance split from aggregate counts.
  if (
    coverage.supported_moving_ms > 0 &&
    coverage.distance_time_alignment === "unaligned_partial_or_aggregate"
  ) {
    if (policyMode === "strict_aligned_only") {
      return buildRejectedResult({
        gate,
        raw,
        record,
        audit,
        coverage,
        policyMode,
        reason: "walking_v2_unaligned_partial_support_archive_preserved",
        elapsedSpeedMs,
        supportedSpeedMs: null,
        validationErrors: [],
        forceZeroSteps: false,
      });
    }
    return buildAcceptedUnverifiedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      distanceKm,
      caloriesKcal: 0,
      elapsedActiveSec,
      elapsedSpeedMs,
      supportedSpeedMs: null,
      reason: "walking_v2_elapsed_bounded_partial_unverified",
      distanceProvenance:
        "client_reported_walking_v2_partial_unaligned_unverified",
      caloriesAvailability: "unavailable",
    });
  }

  // Case 3: Aggregate-only step claim with supported_moving_ms === 0
  // (e.g. W14-counter-order-walking where moving_availability === "unavailable").
  if (
    coverage.supported_moving_ms === 0 &&
    coverage.moving_availability === "unavailable"
  ) {
    if (policyMode === "strict_aligned_only") {
      return buildRejectedResult({
        gate,
        raw,
        record,
        audit,
        coverage,
        policyMode,
        reason: "walking_v2_unsupported_aggregate_only_archive_preserved",
        elapsedSpeedMs,
        supportedSpeedMs: null,
        validationErrors: [],
        forceZeroSteps: false,
      });
    }
    return buildAcceptedUnverifiedResult({
      gate,
      raw,
      record,
      audit,
      coverage,
      policyMode,
      distanceKm,
      caloriesKcal: 0,
      elapsedActiveSec,
      elapsedSpeedMs,
      supportedSpeedMs: null,
      reason: "walking_v2_elapsed_bounded_aggregate_unverified",
      distanceProvenance: "client_reported_walking_v2_aggregate_unverified",
      caloriesAvailability: "unavailable",
    });
  }

  // Case 4: Any other alignment state (e.g. not_applicable with positive claim).
  return buildRejectedResult({
    gate,
    raw,
    record,
    audit,
    coverage,
    policyMode,
    reason: "walking_v2_alignment_not_applicable_archive_preserved",
    elapsedSpeedMs,
    supportedSpeedMs: null,
    validationErrors: [],
    forceZeroSteps: false,
  });
}

function buildRejectedResult(params: {
  readonly gate: D1IndoorClaimGate;
  readonly raw: WorkerCanonicalMetrics;
  readonly record: Record<string, unknown> | null;
  readonly audit: Record<string, unknown> | null;
  readonly coverage: MeasurementCoverage | null;
  readonly policyMode: D1WalkingV2PolicyMode;
  readonly reason: string;
  readonly elapsedSpeedMs: number | null;
  readonly supportedSpeedMs: number | null;
  readonly validationErrors: readonly string[];
  readonly forceZeroSteps: boolean;
}): D1PrototypeEvaluationResult {
  const { raw, record, audit, coverage } = params;
  const reconciliation: D1ReconciliationRecord = {
    version: 2,
    prototype_only: true,
    policy_mode: params.policyMode,
    selected: false,
    reason: params.reason,
    server_raw_distance_km: raw.distanceKm,
    server_raw_validity_status:
      raw.routeMatchMetricsJson.workout_validity_status,
    client_distance_km:
      typeof record?.distance_km === "number" &&
        Number.isFinite(record.distance_km)
        ? record.distance_km
        : null,
    client_step_distance_m:
      typeof audit?.step_distance_m === "number" &&
        Number.isFinite(audit.step_distance_m)
        ? audit.step_distance_m
        : null,
    client_distance_policy: audit?.distance_selection_policy ?? null,
    exact_replay: false,
    step_distance_verified: false,
    source_interval_overlap_verified: false,
    can_upgrade_to_verified: false,
    reconstruction_archived_only: true,
    coverage_completeness: coverage?.coverage_completeness ?? "malformed",
    moving_availability: coverage?.moving_availability ?? "malformed",
    distance_time_alignment: coverage?.distance_time_alignment ?? "unknown",
    elapsed_active_ms: coverage?.elapsed_active_ms ?? null,
    supported_moving_ms: coverage?.supported_moving_ms ?? null,
    elapsed_speed_ms: params.elapsedSpeedMs != null
      ? round4(params.elapsedSpeedMs)
      : null,
    supported_speed_ms: params.supportedSpeedMs != null
      ? round4(params.supportedSpeedMs)
      : null,
    validation_errors: params.validationErrors,
  };

  const canonicalDistanceKm = raw.distanceKm;
  const canonicalSteps = params.forceZeroSteps ? 0 : raw.steps;
  const canonicalCalories = canonicalDistanceKm === 0 ? 0 : raw.caloriesKcal;
  const canonicalAvgSpeedKmh = raw.durationSec > 0 && canonicalDistanceKm > 0
    ? round2(canonicalDistanceKm / (raw.durationSec / 3600))
    : 0;

  const canonicalMetrics: WorkerCanonicalMetrics = {
    ...raw,
    distanceKm: canonicalDistanceKm,
    avgSpeedKmh: canonicalAvgSpeedKmh,
    caloriesKcal: canonicalCalories,
    steps: canonicalSteps,
    reconstructedRouteJson: [],
    routeMatchStatus: "not_requested",
    routeMatchMetricsJson: {
      ...raw.routeMatchMetricsJson,
      distance_provenance: "v2_step_claim_rejected_archive_preserved",
      workout_validity_status: "unverified",
      coverage_completeness: reconciliation.coverage_completeness,
      moving_availability: reconciliation.moving_availability,
      client_scientific_reconciliation: reconciliation,
    },
    logSummary: {
      ...raw.logSummary,
      distanceKm: canonicalDistanceKm,
      avgSpeedKmh: canonicalAvgSpeedKmh,
      caloriesKcal: canonicalCalories,
      steps: canonicalSteps,
      workoutValidityStatus: "unverified",
      client_scientific_reconciliation: reconciliation,
    },
  };

  return {
    handled: true,
    gate: params.gate,
    canonicalMetrics,
    reconciliation,
  };
}

function buildAcceptedUnverifiedResult(params: {
  readonly gate: D1IndoorClaimGate;
  readonly raw: WorkerCanonicalMetrics;
  readonly record: Record<string, unknown>;
  readonly audit: Record<string, unknown>;
  readonly coverage: MeasurementCoverage;
  readonly policyMode: D1WalkingV2PolicyMode;
  readonly distanceKm: number;
  readonly caloriesKcal: number;
  readonly elapsedActiveSec: number;
  readonly elapsedSpeedMs: number;
  readonly supportedSpeedMs: number | null;
  readonly reason: string;
  readonly distanceProvenance: string;
  readonly caloriesAvailability: string;
}): D1PrototypeEvaluationResult {
  const { raw, record, audit, coverage } = params;
  const reconciliation: D1ReconciliationRecord = {
    version: 2,
    prototype_only: true,
    policy_mode: params.policyMode,
    selected: true,
    reason: params.reason,
    server_raw_distance_km: raw.distanceKm,
    server_raw_validity_status:
      raw.routeMatchMetricsJson.workout_validity_status,
    client_distance_km: params.distanceKm,
    client_step_distance_m:
      typeof audit.step_distance_m === "number" ? audit.step_distance_m : null,
    client_distance_policy: audit.distance_selection_policy ?? null,
    exact_replay: false,
    step_distance_verified: false,
    source_interval_overlap_verified: false,
    can_upgrade_to_verified: false,
    reconstruction_archived_only: true,
    coverage_completeness: coverage.coverage_completeness,
    moving_availability: coverage.moving_availability,
    distance_time_alignment: coverage.distance_time_alignment,
    elapsed_active_ms: coverage.elapsed_active_ms,
    supported_moving_ms: coverage.supported_moving_ms,
    elapsed_speed_ms: round4(params.elapsedSpeedMs),
    supported_speed_ms: params.supportedSpeedMs != null
      ? round4(params.supportedSpeedMs)
      : null,
    validation_errors: [],
  };

  const avgSpeedKmh = params.elapsedActiveSec > 0
    ? round2(params.distanceKm / (params.elapsedActiveSec / 3600))
    : 0;

  const canonicalMetrics: WorkerCanonicalMetrics = {
    ...raw,
    distanceKm: params.distanceKm,
    avgSpeedKmh,
    caloriesKcal: params.caloriesKcal,
    lapSplits: validClientLaps(
      record.lap_splits,
      params.distanceKm,
      raw.durationSec,
    ),
    filteredRouteJson: [],
    reconstructedRouteJson: [],
    routeMatchStatus: "not_requested",
    routeMatchMetricsJson: {
      ...raw.routeMatchMetricsJson,
      distance_provenance: params.distanceProvenance,
      workout_validity_status: "unverified",
      coverage_completeness: coverage.coverage_completeness,
      moving_availability: coverage.moving_availability,
      distance_time_alignment: coverage.distance_time_alignment,
      calories_availability: params.caloriesAvailability,
      step_distance_verified: false,
      source_interval_overlap_verified: false,
      lap_split_policy: "bounded_client_live_laps_not_replayed",
      client_scientific_reconciliation: reconciliation,
    },
    logSummary: {
      ...raw.logSummary,
      distanceKm: params.distanceKm,
      avgSpeedKmh,
      caloriesKcal: params.caloriesKcal,
      workoutValidityStatus: "unverified",
      client_scientific_reconciliation: reconciliation,
    },
  };

  return {
    handled: true,
    gate: params.gate,
    canonicalMetrics,
    reconciliation,
  };
}

function resolveAlignedWalkingCalories(params: {
  readonly coverage: MeasurementCoverage;
  readonly distanceKm: number;
  readonly supportedMovingSec: number;
  readonly profileWeightKg: number | null;
}): number {
  const { coverage, distanceKm, supportedMovingSec, profileWeightKg } = params;
  if (
    coverage.energy_basis !== "gross_compendium_2024_1kcal_per_kg_h" ||
    coverage.metric_availability.calories === "unavailable" ||
    coverage.metric_availability.calories === "not_applicable"
  ) {
    return 0;
  }
  const weightKg = coverage.weight_kg_used ?? profileWeightKg;
  if (
    weightKg == null || !Number.isFinite(weightKg) || weightKg <= 0 ||
    distanceKm <= 0 || supportedMovingSec <= 0
  ) {
    return 0;
  }
  const speedKmh = distanceKm / (supportedMovingSec / 3600);
  const entry = compendiumDistanceMet("walking", speedKmh);
  if (!entry) return 0;
  return Math.round((entry.met * weightKg * supportedMovingSec) / 3600);
}

function validateRawStepIntervals(
  intervals: WorkerMetricsInput["rawStepIntervals"],
): { valid: boolean; totalSteps: number } {
  if (!Array.isArray(intervals) || intervals.length === 0) {
    return { valid: false, totalSteps: 0 };
  }
  let totalSteps = 0;
  for (const interval of intervals) {
    const startMs = Date.parse(interval.interval_start);
    const endMs = Date.parse(interval.interval_end);
    if (
      !Number.isFinite(startMs) ||
      !Number.isFinite(endMs) ||
      endMs < startMs ||
      typeof interval.steps_count !== "number" ||
      !Number.isSafeInteger(interval.steps_count) ||
      interval.steps_count < 0
    ) {
      return { valid: false, totalSteps: 0 };
    }
    totalSteps += interval.steps_count;
  }
  return { valid: totalSteps > 0, totalSteps };
}

function isDerivedSecondCompatible(ms: number, durationSec: number): boolean {
  const floored = Math.floor(ms / 1000);
  const rounded = Math.floor(ms / 1000) + (ms % 1000 >= 500 ? 1 : 0);
  return durationSec === floored || durationSec === rounded;
}

function hasAnyRoutePoints(value: unknown): boolean {
  if (value === null || value === undefined) return false;
  if (!Array.isArray(value)) return true; // Malformed non-array route field fails closed.
  if (value.length === 0) return false;
  for (const segment of value) {
    if (!Array.isArray(segment) || segment.length > 0) return true;
  }
  return false;
}

function validClientLaps(
  value: unknown,
  distanceKm: number,
  durationSec: number,
): WorkerCanonicalMetrics["lapSplits"] {
  if (!Array.isArray(value)) return [];
  const result: WorkerCanonicalMetrics["lapSplits"] = [];
  let elapsed = 0;
  let totalDistance = 0;
  for (const item of value) {
    const lap = objectRecord(item);
    if (
      !lap ||
      lap.index !== result.length + 1 ||
      typeof lap.distanceKm !== "number" ||
      !Number.isFinite(lap.distanceKm) ||
      lap.distanceKm <= 0 ||
      lap.distanceKm > 1 ||
      typeof lap.durationSeconds !== "number" ||
      !Number.isInteger(lap.durationSeconds) ||
      lap.durationSeconds <= 0
    ) {
      break;
    }
    if (
      totalDistance + lap.distanceKm > distanceKm + 1e-9 ||
      elapsed + lap.durationSeconds > durationSec
    ) {
      break;
    }
    elapsed += lap.durationSeconds;
    totalDistance += lap.distanceKm;
    result.push({
      index: result.length + 1,
      distanceKm: lap.distanceKm,
      durationSeconds: lap.durationSeconds,
      paceMinPerKm: lap.durationSeconds / 60 / lap.distanceKm,
    });
  }
  return result;
}

function isFinitePositive(value: unknown): value is number {
  return typeof value === "number" && Number.isFinite(value) && value > 0;
}

function objectRecord(value: unknown): Record<string, unknown> | null {
  return typeof value === "object" && value !== null && !Array.isArray(value)
    ? value as Record<string, unknown>
    : null;
}

function round2(value: number): number {
  return Math.round(value * 100) / 100;
}

function round4(value: number): number {
  return Math.round(value * 10000) / 10000;
}
