/**
 * Canonical schema version for the nested `coverage` block inside
 * `route_match_metrics_json.coverage` and `client_research_result_json.coverage`.
 *
 * Explicitly distinct from outer `scientific_result_version: 1` and
 * `client_research_result_json.version`.
 */
export const MEASUREMENT_COVERAGE_VERSION = 1 as const;

/** JSON key under which the versioned coverage contract is nested. */
export const MEASUREMENT_COVERAGE_KEY = "coverage" as const;

/** Maximum safe integer shared identically across Dart VM and JS/TS (2^53 - 1). */
export const MEASUREMENT_MAX_SAFE_INTEGER = 9007199254740991 as const;

/** Upper bound on valid body weight in kilograms for finite-number validation. */
export const MEASUREMENT_MAX_WEIGHT_KG = 500.0 as const;

/** Default fallback body mass (kg) used by client when profile weight is absent. */
export const MEASUREMENT_DEFAULT_FALLBACK_WEIGHT_KG = 60.0 as const;

/** Upper bound on valid 2024 Compendium MET values for finite-number validation. */
export const MEASUREMENT_MAX_MET_VALUE = 30.0 as const;

export const COVERAGE_COMPLETENESS_VALUES = [
  "complete_positive",
  "confirmed_zero",
  "partial",
  "unavailable",
  "empty",
  "legacy_unspecified",
] as const;
export type CoverageCompleteness = (typeof COVERAGE_COMPLETENESS_VALUES)[number];

export type V1CoverageCompleteness = Exclude<
  CoverageCompleteness,
  "legacy_unspecified"
>;

export const MOVING_AVAILABILITY_VALUES = [
  "complete",
  "partial",
  "confirmed_zero",
  "unavailable",
  "empty",
  "legacy_unspecified",
] as const;
export type MovingAvailability = (typeof MOVING_AVAILABILITY_VALUES)[number];

export type V1MovingAvailability = Exclude<
  MovingAvailability,
  "legacy_unspecified"
>;

export const MOVING_SUPPORT_SOURCE_VALUES = [
  "oak_estimated_positive_intervals",
  "gps_accepted_edge_ticks",
  "legacy_step_ticker_heuristic",
  "none",
] as const;
export type MovingSupportSource =
  | (typeof MOVING_SUPPORT_SOURCE_VALUES)[number]
  | "native_pedometer_gait";

export const STATIONARY_EVIDENCE_BASIS_VALUES = [
  "gps_stationary_sensor_policy",
  "none",
] as const;
export type StationaryEvidenceBasis =
  (typeof STATIONARY_EVIDENCE_BASIS_VALUES)[number];

export const ELAPSED_CLOCK_BASIS_VALUES = ["monotonic_stopwatch"] as const;
export type ElapsedClockBasis = (typeof ELAPSED_CLOCK_BASIS_VALUES)[number];

export const CAPTURE_CLOCK_MAPPING_VALUES = [
  "compatible_utc_wall",
  "wall_reversal_observed",
  "unavailable",
] as const;
export type CaptureClockMapping = (typeof CAPTURE_CLOCK_MAPPING_VALUES)[number];

export const DISTANCE_TIME_ALIGNMENT_VALUES = [
  "aligned_gps_edges",
  "aligned_supported_step_intervals",
  "unaligned_partial_or_aggregate",
  "not_applicable",
] as const;
export type DistanceTimeAlignment =
  (typeof DISTANCE_TIME_ALIGNMENT_VALUES)[number];

export const METRIC_AVAILABILITY_STATUS_VALUES = [
  "available",
  "partial_estimate",
  "unavailable",
  "not_applicable",
  "legacy_unspecified",
] as const;
export type MetricAvailabilityStatus =
  (typeof METRIC_AVAILABILITY_STATUS_VALUES)[number];

export const WEIGHT_PROVENANCE_VALUES = [
  "user_profile",
  "default_fallback_60kg",
  "unavailable",
] as const;
export type WeightProvenance = (typeof WEIGHT_PROVENANCE_VALUES)[number];

export const ENERGY_BASIS_VALUES = [
  "gross_compendium_2024_1kcal_per_kg_h",
  "unavailable",
  "legacy_unspecified",
] as const;
export type EnergyBasis = (typeof ENERGY_BASIS_VALUES)[number];

export type DerivedSecondsRoundingRule = "floor" | "round";
export type CoverageResolutionStatus = "valid" | "legacy_absent" | "malformed";

export const COVERAGE_ERROR_CODES = {
  containerNotObject: "container_not_object",
  coverageNotObject: "coverage_not_object",
  unsupportedCoverageVersion: "unsupported_coverage_version",
  forbiddenConfidenceField: "forbidden_confidence_field",
  unknownField: "unknown_field",
  missingRequiredField: "missing_required_field",
  invalidMsField: "invalid_ms_field",
  nonzeroComponentsWhenEmpty: "nonzero_components_when_empty",
  partitionSumMismatch: "partition_sum_mismatch",
  invalidV1LegacyState: "invalid_v1_legacy_state",
  invalidEnumValue: "invalid_enum_value",
  inconsistentCoverageCompleteness: "inconsistent_coverage_completeness",
  inconsistentMovingAvailability: "inconsistent_moving_availability",
  invalidMovingSupportSources: "invalid_moving_support_sources",
  inconsistentMovingSupportSources: "inconsistent_moving_support_sources",
  inconsistentStationaryEvidenceBasis: "inconsistent_stationary_evidence_basis",
  invalidClockBasis: "invalid_clock_basis",
  inconsistentClockBasis: "inconsistent_clock_basis",
  invalidSourceGeneration: "invalid_source_generation",
  invalidMetricAvailability: "invalid_metric_availability",
  inconsistentDistanceTimeAlignment: "inconsistent_distance_time_alignment",
  overclaimedMetricAvailability: "overclaimed_metric_availability",
  invalidWeightKgUsed: "invalid_weight_kg_used",
  inconsistentWeightProvenance: "inconsistent_weight_provenance",
  invalidMetCodeUsed: "invalid_met_code_used",
  invalidMetValueUsed: "invalid_met_value_used",
  inconsistentMetProvenance: "inconsistent_met_provenance",
} as const;

export type CoverageErrorCode =
  (typeof COVERAGE_ERROR_CODES)[keyof typeof COVERAGE_ERROR_CODES];

export interface CoverageValidationError {
  readonly code: CoverageErrorCode;
  readonly field: string;
  readonly message: string;
}

export interface CoverageClockBasis {
  readonly elapsed_clock: ElapsedClockBasis;
  readonly capture_clock_mapping: CaptureClockMapping;
  readonly wall_clock_reversal_observed: boolean;
}

export interface CoverageMetricAvailability {
  readonly distance: MetricAvailabilityStatus;
  readonly avg_speed: MetricAvailabilityStatus;
  readonly avg_pace: MetricAvailabilityStatus;
  readonly moving_speed: MetricAvailabilityStatus;
  readonly moving_pace: MetricAvailabilityStatus;
  readonly cadence: MetricAvailabilityStatus;
  readonly calories: MetricAvailabilityStatus;
  readonly max_speed: MetricAvailabilityStatus;
}

export interface MeasurementCoverage {
  readonly coverage_version: typeof MEASUREMENT_COVERAGE_VERSION;
  readonly elapsed_active_ms: number;
  readonly manual_paused_ms: number;
  readonly supported_moving_ms: number;
  readonly confirmed_stationary_ms: number;
  readonly unknown_active_ms: number;
  readonly coverage_completeness: V1CoverageCompleteness;
  readonly moving_availability: V1MovingAvailability;
  readonly moving_support_sources: readonly MovingSupportSource[];
  readonly stationary_evidence_basis: StationaryEvidenceBasis;
  readonly clock_basis: CoverageClockBasis;
  readonly distance_time_alignment: DistanceTimeAlignment;
  readonly metric_availability: CoverageMetricAvailability;
  readonly weight_kg_used: number | null;
  readonly weight_provenance: WeightProvenance;
  readonly energy_basis: EnergyBasis;
  readonly met_code_used: string | null;
  readonly met_value_used: number | null;
  readonly source_generation?: string | number | null;
}

export interface DerivedSecondsProjection {
  readonly rounding_rule: DerivedSecondsRoundingRule;
  readonly elapsed_active_sec: number;
  readonly manual_paused_sec: number;
  readonly supported_moving_sec: number;
  readonly confirmed_stationary_sec: number;
  readonly unknown_active_sec: number;
}

export interface LegacyCoverageView {
  readonly stored_duration_sec: number | null;
  readonly stored_moving_time_sec: number | null;
  readonly coverage_completeness: "legacy_unspecified";
  readonly moving_availability: "legacy_unspecified";
  readonly metric_availability: CoverageMetricAvailability;
  readonly energy_basis: "legacy_unspecified";
  readonly weight_provenance: "unavailable";
  readonly can_upgrade_to_verified: false;
}

export type MeasurementCoverageResolution =
  | {
    readonly status: "valid";
    readonly coverage: MeasurementCoverage;
    readonly legacyView: null;
    readonly errors: readonly [];
    readonly isClaimValidationAllowed: true;
    readonly canUpgradeToVerified: false;
  }
  | {
    readonly status: "legacy_absent";
    readonly coverage: null;
    readonly legacyView: LegacyCoverageView;
    readonly errors: readonly [];
    readonly isClaimValidationAllowed: false;
    readonly canUpgradeToVerified: false;
  }
  | {
    readonly status: "malformed";
    readonly coverage: null;
    readonly legacyView: null;
    readonly errors: readonly CoverageValidationError[];
    readonly isClaimValidationAllowed: false;
    readonly canUpgradeToVerified: false;
  };

export interface MicrosecondInterval {
  readonly startUs: number;
  readonly endUs: number;
}

export interface QuantizedCoveragePartition {
  readonly elapsed_active_ms: number;
  readonly manual_paused_ms: number;
  readonly supported_moving_ms: number;
  readonly confirmed_stationary_ms: number;
  readonly unknown_active_ms: number;
  readonly coverage_completeness: V1CoverageCompleteness;
  readonly moving_availability: V1MovingAvailability;
  readonly conflicting_overlap_us: number;
}

const COVERAGE_ALLOWED_KEYS = new Set<string>([
  "coverage_version",
  "elapsed_active_ms",
  "manual_paused_ms",
  "supported_moving_ms",
  "confirmed_stationary_ms",
  "unknown_active_ms",
  "coverage_completeness",
  "moving_availability",
  "moving_support_sources",
  "stationary_evidence_basis",
  "clock_basis",
  "distance_time_alignment",
  "metric_availability",
  "weight_kg_used",
  "weight_provenance",
  "energy_basis",
  "met_code_used",
  "met_value_used",
  "source_generation",
]);

const CLOCK_BASIS_ALLOWED_KEYS = new Set<string>([
  "elapsed_clock",
  "capture_clock_mapping",
  "wall_clock_reversal_observed",
]);

const METRIC_AVAILABILITY_ALLOWED_KEYS = new Set<string>([
  "distance",
  "avg_speed",
  "avg_pace",
  "moving_speed",
  "moving_pace",
  "cadence",
  "calories",
  "max_speed",
]);

const COVERAGE_COMPLETENESS_SET = new Set<string>(COVERAGE_COMPLETENESS_VALUES);
const MOVING_AVAILABILITY_SET = new Set<string>(MOVING_AVAILABILITY_VALUES);
const MOVING_SUPPORT_SOURCE_SET = new Set<string>(MOVING_SUPPORT_SOURCE_VALUES);
const STATIONARY_EVIDENCE_BASIS_SET = new Set<string>(
  STATIONARY_EVIDENCE_BASIS_VALUES,
);
const ELAPSED_CLOCK_BASIS_SET = new Set<string>(ELAPSED_CLOCK_BASIS_VALUES);
const CAPTURE_CLOCK_MAPPING_SET = new Set<string>(CAPTURE_CLOCK_MAPPING_VALUES);
const DISTANCE_TIME_ALIGNMENT_SET = new Set<string>(
  DISTANCE_TIME_ALIGNMENT_VALUES,
);
const METRIC_AVAILABILITY_STATUS_SET = new Set<string>(
  METRIC_AVAILABILITY_STATUS_VALUES,
);
const WEIGHT_PROVENANCE_SET = new Set<string>(WEIGHT_PROVENANCE_VALUES);
const ENERGY_BASIS_SET = new Set<string>(ENERGY_BASIS_VALUES);
const COMPENDIUM_CODE_PATTERN = /^[0-9]{5}$/;

export function deriveCoverageCompleteness(params: {
  elapsed_active_ms: number;
  supported_moving_ms: number;
  confirmed_stationary_ms: number;
  unknown_active_ms: number;
}): V1CoverageCompleteness {
  if (params.elapsed_active_ms === 0) {
    return "empty";
  }
  if (params.unknown_active_ms === 0) {
    if (params.supported_moving_ms > 0) {
      return "complete_positive";
    }
    return "confirmed_zero";
  }
  if (params.supported_moving_ms > 0 || params.confirmed_stationary_ms > 0) {
    return "partial";
  }
  return "unavailable";
}

export function deriveMovingAvailability(params: {
  elapsed_active_ms: number;
  supported_moving_ms: number;
  unknown_active_ms: number;
}): V1MovingAvailability {
  if (params.elapsed_active_ms === 0) {
    return "empty";
  }
  if (params.unknown_active_ms === 0) {
    if (params.supported_moving_ms > 0) {
      return "complete";
    }
    return "confirmed_zero";
  }
  if (params.supported_moving_ms > 0) {
    return "partial";
  }
  return "unavailable";
}

/** Exact floating-point seconds (`ms / 1000.0`) for speed/plausibility math. */
export function exactSecondsFromMs(ms: number): number {
  return ms / 1000.0;
}

/**
 * Derive integer-second compatibility projections under an explicit rule.
 *
 * Separately floored or rounded components are NOT required to add to
 * `elapsed_active_sec`. Speed and plausibility checks must NEVER use these
 * compatibility projections; use `exactSecondsFromMs`.
 */
export function deriveSecondsProjection(
  coverage: Pick<
    MeasurementCoverage,
    | "elapsed_active_ms"
    | "manual_paused_ms"
    | "supported_moving_ms"
    | "confirmed_stationary_ms"
    | "unknown_active_ms"
  >,
  rule: DerivedSecondsRoundingRule = "floor",
): DerivedSecondsProjection {
  const convert = (ms: number): number =>
    rule === "floor"
      ? Math.floor(ms / 1000)
      : Math.floor(ms / 1000) + (ms % 1000 >= 500 ? 1 : 0);
  return {
    rounding_rule: rule,
    elapsed_active_sec: convert(coverage.elapsed_active_ms),
    manual_paused_sec: convert(coverage.manual_paused_ms),
    supported_moving_sec: convert(coverage.supported_moving_ms),
    confirmed_stationary_sec: convert(coverage.confirmed_stationary_ms),
    unknown_active_sec: convert(coverage.unknown_active_ms),
  };
}

export function buildLegacyCoverageView(options?: {
  storedDurationSec?: number | null;
  storedMovingTimeSec?: number | null;
  activityType?: string | null;
}): LegacyCoverageView {
  const normalizedActivity = options?.activityType?.trim().toLowerCase() ?? "";
  return {
    stored_duration_sec: options?.storedDurationSec ?? null,
    stored_moving_time_sec: options?.storedMovingTimeSec ?? null,
    coverage_completeness: "legacy_unspecified",
    moving_availability: "legacy_unspecified",
    metric_availability: {
      distance: "legacy_unspecified",
      avg_speed: "legacy_unspecified",
      avg_pace: "legacy_unspecified",
      moving_speed: "legacy_unspecified",
      moving_pace: "legacy_unspecified",
      cadence: normalizedActivity === "cycling"
        ? "not_applicable"
        : "legacy_unspecified",
      calories: "legacy_unspecified",
      max_speed: "legacy_unspecified",
    },
    energy_basis: "legacy_unspecified",
    weight_provenance: "unavailable",
    can_upgrade_to_verified: false,
  };
}

/**
 * Extracts and validates `container.coverage`, distinguishing cleanly between
 * `valid`, `legacy_absent`, and `malformed`.
 */
export function extractMeasurementCoverage(
  container: unknown,
  options?: {
    allowNativePedometerGait?: boolean;
    storedDurationSec?: number | null;
    storedMovingTimeSec?: number | null;
    activityType?: string | null;
  },
): MeasurementCoverageResolution {
  if (container === null || container === undefined) {
    return {
      status: "legacy_absent",
      coverage: null,
      legacyView: buildLegacyCoverageView(options),
      errors: [],
      isClaimValidationAllowed: false,
      canUpgradeToVerified: false,
    };
  }
  if (!isPlainObject(container)) {
    return {
      status: "malformed",
      coverage: null,
      legacyView: null,
      errors: [
        {
          code: COVERAGE_ERROR_CODES.containerNotObject,
          field: "",
          message: "Metadata container must be a JSON object or null.",
        },
      ],
      isClaimValidationAllowed: false,
      canUpgradeToVerified: false,
    };
  }
  if (
    !Object.prototype.hasOwnProperty.call(
      container,
      MEASUREMENT_COVERAGE_KEY,
    ) ||
    container[MEASUREMENT_COVERAGE_KEY] === undefined
  ) {
    return {
      status: "legacy_absent",
      coverage: null,
      legacyView: buildLegacyCoverageView(options),
      errors: [],
      isClaimValidationAllowed: false,
      canUpgradeToVerified: false,
    };
  }
  return parseMeasurementCoverage(
    container[MEASUREMENT_COVERAGE_KEY],
    options?.allowNativePedometerGait,
  );
}

/**
 * Strictly validates a raw `coverage` block payload (fail-closed).
 *
 * Emits deterministic ordered `CoverageValidationError` entries identical to
 * `lib/features/workout/domain/models/measurement_coverage_contract.dart`.
 */
export function parseMeasurementCoverage(
  raw: unknown,
  allowNativePedometerGait = false,
): MeasurementCoverageResolution {
  if (!isPlainObject(raw)) {
    return malformed([
      {
        code: COVERAGE_ERROR_CODES.coverageNotObject,
        field: "",
        message: "Coverage payload must be a JSON object.",
      },
    ]);
  }

  const errors: CoverageValidationError[] = [];

  // 1. Version check.
  const version = raw["coverage_version"];
  if (
    !isNonNegativeSafeInt(version) || version !== MEASUREMENT_COVERAGE_VERSION
  ) {
    errors.push({
      code: COVERAGE_ERROR_CODES.unsupportedCoverageVersion,
      field: "coverage_version",
      message: "coverage_version must be integer 1.",
    });
  }

  // 2. Reject unknown / forbidden confidence keys in deterministic order.
  checkUnknownKeys(raw, COVERAGE_ALLOWED_KEYS, "", errors);

  // 3. Millisecond backing fields.
  const elapsedActiveMs = parseMsField(raw, "elapsed_active_ms", errors);
  const manualPausedMs = parseMsField(raw, "manual_paused_ms", errors);
  const supportedMovingMs = parseMsField(raw, "supported_moving_ms", errors);
  const confirmedStationaryMs = parseMsField(
    raw,
    "confirmed_stationary_ms",
    errors,
  );
  const unknownActiveMs = parseMsField(raw, "unknown_active_ms", errors);

  const hasValidMs = elapsedActiveMs !== null &&
    manualPausedMs !== null &&
    supportedMovingMs !== null &&
    confirmedStationaryMs !== null &&
    unknownActiveMs !== null;

  let partitionValid = false;
  if (hasValidMs) {
    if (
      elapsedActiveMs === 0 &&
      (supportedMovingMs > 0 ||
        confirmedStationaryMs > 0 ||
        unknownActiveMs > 0)
    ) {
      errors.push({
        code: COVERAGE_ERROR_CODES.nonzeroComponentsWhenEmpty,
        field: "elapsed_active_ms",
        message:
          "When elapsed_active_ms is 0, supported_moving_ms, confirmed_stationary_ms, and unknown_active_ms must all be 0.",
      });
    } else {
      const sumFits = supportedMovingMs <= elapsedActiveMs &&
        confirmedStationaryMs <= elapsedActiveMs - supportedMovingMs &&
        unknownActiveMs ===
          elapsedActiveMs - supportedMovingMs - confirmedStationaryMs;
      if (!sumFits) {
        errors.push({
          code: COVERAGE_ERROR_CODES.partitionSumMismatch,
          field: "elapsed_active_ms",
          message:
            "supported_moving_ms + confirmed_stationary_ms + unknown_active_ms must equal elapsed_active_ms exactly.",
        });
      } else {
        partitionValid = true;
      }
    }
  }

  // 4. coverage_completeness.
  let completeness: V1CoverageCompleteness | null = null;
  if (!hasOwn(raw, "coverage_completeness")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "coverage_completeness",
      message: "coverage_completeness is required.",
    });
  } else {
    const value = raw["coverage_completeness"];
    if (typeof value !== "string" || !COVERAGE_COMPLETENESS_SET.has(value)) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: "coverage_completeness",
        message: "Invalid coverage_completeness enum value.",
      });
    } else if (value === "legacy_unspecified") {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidV1LegacyState,
        field: "coverage_completeness",
        message:
          "legacy_unspecified is invalid inside a serialized coverage_version: 1 block.",
      });
    } else {
      completeness = value as V1CoverageCompleteness;
      if (partitionValid) {
        const expected = deriveCoverageCompleteness({
          elapsed_active_ms: elapsedActiveMs!,
          supported_moving_ms: supportedMovingMs!,
          confirmed_stationary_ms: confirmedStationaryMs!,
          unknown_active_ms: unknownActiveMs!,
        });
        if (completeness !== expected) {
          errors.push({
            code: COVERAGE_ERROR_CODES.inconsistentCoverageCompleteness,
            field: "coverage_completeness",
            message:
              `coverage_completeness "${completeness}" does not match derived "${expected}".`,
          });
        }
      }
    }
  }

  // 5. moving_availability.
  let movingAvailability: V1MovingAvailability | null = null;
  if (!hasOwn(raw, "moving_availability")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "moving_availability",
      message: "moving_availability is required.",
    });
  } else {
    const value = raw["moving_availability"];
    if (typeof value !== "string" || !MOVING_AVAILABILITY_SET.has(value)) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: "moving_availability",
        message: "Invalid moving_availability enum value.",
      });
    } else if (value === "legacy_unspecified") {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidV1LegacyState,
        field: "moving_availability",
        message:
          "legacy_unspecified is invalid inside a serialized coverage_version: 1 block.",
      });
    } else {
      movingAvailability = value as V1MovingAvailability;
      if (partitionValid) {
        const expected = deriveMovingAvailability({
          elapsed_active_ms: elapsedActiveMs!,
          supported_moving_ms: supportedMovingMs!,
          unknown_active_ms: unknownActiveMs!,
        });
        if (movingAvailability !== expected) {
          errors.push({
            code: COVERAGE_ERROR_CODES.inconsistentMovingAvailability,
            field: "moving_availability",
            message:
              `moving_availability "${movingAvailability}" does not match derived "${expected}".`,
          });
        }
      }
    }
  }

  // 6. moving_support_sources.
  let movingSources: MovingSupportSource[] | null = null;
  if (!hasOwn(raw, "moving_support_sources")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "moving_support_sources",
      message: "moving_support_sources is required.",
    });
  } else {
    const rawSources = raw["moving_support_sources"];
    if (!Array.isArray(rawSources) || rawSources.length === 0) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidMovingSupportSources,
        field: "moving_support_sources",
        message: "moving_support_sources must be a non-empty array.",
      });
    } else {
      const parsedList: MovingSupportSource[] = [];
      const seen = new Set<MovingSupportSource>();
      let sourceListValid = true;
      for (let i = 0; i < rawSources.length; i++) {
        const item = rawSources[i];
        if (
          typeof item !== "string" ||
          (!MOVING_SUPPORT_SOURCE_SET.has(item) &&
            !(allowNativePedometerGait && item === "native_pedometer_gait"))
        ) {
          errors.push({
            code: COVERAGE_ERROR_CODES.invalidEnumValue,
            field: `moving_support_sources[${i}]`,
            message: "Invalid moving_support_sources entry.",
          });
          sourceListValid = false;
        } else {
          const typed = item as MovingSupportSource;
          if (seen.has(typed)) {
            errors.push({
              code: COVERAGE_ERROR_CODES.invalidMovingSupportSources,
              field: "moving_support_sources",
              message: "moving_support_sources must not contain duplicates.",
            });
            sourceListValid = false;
          } else {
            seen.add(typed);
            parsedList.push(typed);
          }
        }
      }
      if (sourceListValid) {
        if (seen.has("none") && parsedList.length > 1) {
          errors.push({
            code: COVERAGE_ERROR_CODES.invalidMovingSupportSources,
            field: "moving_support_sources",
            message:
              '"none" cannot be combined with positive moving_support_sources.',
          });
        } else {
          movingSources = parsedList;
          if (supportedMovingMs !== null) {
            const isNone = parsedList.length === 1 && parsedList[0] === "none";
            if (
              (supportedMovingMs > 0 && isNone) ||
              (supportedMovingMs === 0 && !isNone)
            ) {
              errors.push({
                code: COVERAGE_ERROR_CODES.inconsistentMovingSupportSources,
                field: "moving_support_sources",
                message:
                  'moving_support_sources must be ["none"] iff supported_moving_ms == 0.',
              });
            }
          }
        }
      }
    }
  }

  // 7. stationary_evidence_basis.
  let stationaryBasis: StationaryEvidenceBasis | null = null;
  if (!hasOwn(raw, "stationary_evidence_basis")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "stationary_evidence_basis",
      message: "stationary_evidence_basis is required.",
    });
  } else {
    const value = raw["stationary_evidence_basis"];
    if (
      typeof value !== "string" || !STATIONARY_EVIDENCE_BASIS_SET.has(value)
    ) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: "stationary_evidence_basis",
        message: "Invalid stationary_evidence_basis enum value.",
      });
    } else {
      stationaryBasis = value as StationaryEvidenceBasis;
      if (confirmedStationaryMs !== null) {
        if (
          (confirmedStationaryMs > 0 && stationaryBasis === "none") ||
          (confirmedStationaryMs === 0 && stationaryBasis !== "none")
        ) {
          errors.push({
            code: COVERAGE_ERROR_CODES.inconsistentStationaryEvidenceBasis,
            field: "stationary_evidence_basis",
            message:
              'stationary_evidence_basis must be "none" iff confirmed_stationary_ms == 0.',
          });
        }
      }
    }
  }

  // 8. clock_basis.
  let clockBasis: CoverageClockBasis | null = null;
  if (!hasOwn(raw, "clock_basis")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "clock_basis",
      message: "clock_basis is required.",
    });
  } else {
    clockBasis = parseClockBasis(raw["clock_basis"], errors);
  }

  // 9. distance_time_alignment.
  let alignment: DistanceTimeAlignment | null = null;
  if (!hasOwn(raw, "distance_time_alignment")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "distance_time_alignment",
      message: "distance_time_alignment is required.",
    });
  } else {
    const value = raw["distance_time_alignment"];
    if (
      typeof value !== "string" || !DISTANCE_TIME_ALIGNMENT_SET.has(value)
    ) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: "distance_time_alignment",
        message: "Invalid distance_time_alignment enum value.",
      });
    } else {
      alignment = value as DistanceTimeAlignment;
      if (movingSources !== null && supportedMovingMs !== null) {
        const hasGpsTicks = movingSources.includes("gps_accepted_edge_ticks");
        const hasStepSupport =
          movingSources.includes("oak_estimated_positive_intervals") ||
          movingSources.includes("native_pedometer_gait") ||
          movingSources.includes("legacy_step_ticker_heuristic");
        if (
          alignment === "aligned_gps_edges" &&
          (!hasGpsTicks || supportedMovingMs === 0)
        ) {
          errors.push({
            code: COVERAGE_ERROR_CODES.inconsistentDistanceTimeAlignment,
            field: "distance_time_alignment",
            message:
              "aligned_gps_edges requires gps_accepted_edge_ticks and supported_moving_ms > 0.",
          });
        } else if (
          alignment === "aligned_supported_step_intervals" &&
          (!hasStepSupport || supportedMovingMs === 0)
        ) {
          errors.push({
            code: COVERAGE_ERROR_CODES.inconsistentDistanceTimeAlignment,
            field: "distance_time_alignment",
            message:
              "aligned_supported_step_intervals requires step moving support and supported_moving_ms > 0.",
          });
        }
      }
    }
  }

  // 10. metric_availability.
  let metricAvailability: CoverageMetricAvailability | null = null;
  if (!hasOwn(raw, "metric_availability")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "metric_availability",
      message: "metric_availability is required.",
    });
  } else {
    metricAvailability = parseMetricAvailability(
      raw["metric_availability"],
      errors,
    );
  }

  // 11. Energy / weight provenance.
  let weightKgUsed: number | null = null;
  let weightFieldValid = false;
  if (!hasOwn(raw, "weight_kg_used")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "weight_kg_used",
      message: "weight_kg_used is required (nullable).",
    });
  } else {
    const rawWeight = raw["weight_kg_used"];
    if (rawWeight === null) {
      weightKgUsed = null;
      weightFieldValid = true;
    } else if (
      typeof rawWeight === "number" &&
      Number.isFinite(rawWeight) &&
      rawWeight > 0 &&
      rawWeight <= MEASUREMENT_MAX_WEIGHT_KG
    ) {
      weightKgUsed = rawWeight;
      weightFieldValid = true;
    } else {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidWeightKgUsed,
        field: "weight_kg_used",
        message:
          "weight_kg_used must be null or a positive finite number <= 500.0.",
      });
    }
  }

  let weightProvenance: WeightProvenance | null = null;
  if (!hasOwn(raw, "weight_provenance")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "weight_provenance",
      message: "weight_provenance is required.",
    });
  } else {
    const value = raw["weight_provenance"];
    if (typeof value !== "string" || !WEIGHT_PROVENANCE_SET.has(value)) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: "weight_provenance",
        message: "Invalid weight_provenance enum value.",
      });
    } else {
      weightProvenance = value as WeightProvenance;
      if (weightFieldValid) {
        const consistent = weightProvenance === "unavailable"
          ? weightKgUsed === null
          : weightProvenance === "user_profile"
          ? weightKgUsed !== null
          : weightKgUsed === MEASUREMENT_DEFAULT_FALLBACK_WEIGHT_KG;
        if (!consistent) {
          errors.push({
            code: COVERAGE_ERROR_CODES.inconsistentWeightProvenance,
            field: "weight_provenance",
            message: "weight_provenance does not match weight_kg_used value.",
          });
        }
      }
    }
  }

  let energyBasis: EnergyBasis | null = null;
  if (!hasOwn(raw, "energy_basis")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "energy_basis",
      message: "energy_basis is required.",
    });
  } else {
    const value = raw["energy_basis"];
    if (typeof value !== "string" || !ENERGY_BASIS_SET.has(value)) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: "energy_basis",
        message: "Invalid energy_basis enum value.",
      });
    } else {
      energyBasis = value as EnergyBasis;
    }
  }

  let metCodeUsed: string | null = null;
  let metCodeValid = false;
  if (!hasOwn(raw, "met_code_used")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "met_code_used",
      message: "met_code_used is required (nullable).",
    });
  } else {
    const rawCode = raw["met_code_used"];
    if (rawCode === null) {
      metCodeUsed = null;
      metCodeValid = true;
    } else if (
      typeof rawCode === "string" && COMPENDIUM_CODE_PATTERN.test(rawCode)
    ) {
      metCodeUsed = rawCode;
      metCodeValid = true;
    } else {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidMetCodeUsed,
        field: "met_code_used",
        message:
          "met_code_used must be null or a 5-digit Compendium code string.",
      });
    }
  }

  let metValueUsed: number | null = null;
  let metValueValid = false;
  if (!hasOwn(raw, "met_value_used")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "met_value_used",
      message: "met_value_used is required (nullable).",
    });
  } else {
    const rawMet = raw["met_value_used"];
    if (rawMet === null) {
      metValueUsed = null;
      metValueValid = true;
    } else if (
      typeof rawMet === "number" &&
      Number.isFinite(rawMet) &&
      rawMet > 0 &&
      rawMet <= MEASUREMENT_MAX_MET_VALUE
    ) {
      metValueUsed = rawMet;
      metValueValid = true;
    } else {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidMetValueUsed,
        field: "met_value_used",
        message:
          "met_value_used must be null or a positive finite number <= 30.0.",
      });
    }
  }

  if (metCodeValid && metValueValid) {
    if ((metCodeUsed === null) !== (metValueUsed === null)) {
      errors.push({
        code: COVERAGE_ERROR_CODES.inconsistentMetProvenance,
        field: "met_code_used",
        message:
          "met_code_used and met_value_used must either both be null or both be present.",
      });
    } else if (energyBasis === "unavailable" && metCodeUsed !== null) {
      errors.push({
        code: COVERAGE_ERROR_CODES.inconsistentMetProvenance,
        field: "energy_basis",
        message:
          "met_code_used and met_value_used must be null when energy_basis is unavailable.",
      });
    }
  }

  // 12. Optional source_generation.
  let sourceGeneration: string | number | null | undefined = undefined;
  if (
    hasOwn(raw, "source_generation") &&
    raw["source_generation"] !== null &&
    raw["source_generation"] !== undefined
  ) {
    const rawGen = raw["source_generation"];
    if (typeof rawGen === "string" && rawGen.trim().length > 0) {
      sourceGeneration = rawGen;
    } else if (isNonNegativeSafeInt(rawGen)) {
      sourceGeneration = rawGen;
    } else {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidSourceGeneration,
        field: "source_generation",
        message:
          "source_generation must be null, a non-empty string, or a nonnegative safe integer.",
      });
    }
  } else if (hasOwn(raw, "source_generation")) {
    sourceGeneration = null;
  }

  // 13. Anti-overclaiming cross-checks across alignment, availability, and energy.
  if (metricAvailability !== null) {
    const unaligned = alignment === "unaligned_partial_or_aggregate" ||
      alignment === "not_applicable";
    const noPositiveMoving = movingAvailability === "unavailable" ||
      movingAvailability === "confirmed_zero" ||
      movingAvailability === "empty";

    if (
      (unaligned || noPositiveMoving) &&
      isClaimedAvailableOrPartial(metricAvailability.moving_speed)
    ) {
      errors.push({
        code: COVERAGE_ERROR_CODES.overclaimedMetricAvailability,
        field: "metric_availability.moving_speed",
        message:
          "moving_speed cannot be available or partial_estimate without aligned positive moving support.",
      });
    }
    if (
      (unaligned || noPositiveMoving) &&
      isClaimedAvailableOrPartial(metricAvailability.moving_pace)
    ) {
      errors.push({
        code: COVERAGE_ERROR_CODES.overclaimedMetricAvailability,
        field: "metric_availability.moving_pace",
        message:
          "moving_pace cannot be available or partial_estimate without aligned positive moving support.",
      });
    }

    const caloriesUnavailableByMoving = movingAvailability === "unavailable" &&
      isClaimedAvailableOrPartial(metricAvailability.calories);
    const caloriesFullOverclaim =
      metricAvailability.calories === "available" &&
      (movingAvailability === "partial" ||
        movingAvailability === "empty" ||
        alignment === "unaligned_partial_or_aggregate");
    if (caloriesUnavailableByMoving || caloriesFullOverclaim) {
      errors.push({
        code: COVERAGE_ERROR_CODES.overclaimedMetricAvailability,
        field: "metric_availability.calories",
        message:
          "calories availability overclaims unsupported, partial, empty, or unaligned motion coverage.",
      });
    }

    if (
      energyBasis === "unavailable" &&
      isClaimedAvailableOrPartial(metricAvailability.calories)
    ) {
      errors.push({
        code: COVERAGE_ERROR_CODES.inconsistentMetProvenance,
        field: "metric_availability.calories",
        message:
          "calories cannot be available or partial_estimate when energy_basis is unavailable.",
      });
    } else if (
      energyBasis === "gross_compendium_2024_1kcal_per_kg_h" &&
      weightFieldValid &&
      weightKgUsed === null &&
      isClaimedAvailableOrPartial(metricAvailability.calories)
    ) {
      errors.push({
        code: COVERAGE_ERROR_CODES.inconsistentMetProvenance,
        field: "weight_kg_used",
        message:
          "Compendium calories availability requires a non-null positive weight_kg_used.",
      });
    }
  }

  if (errors.length > 0) {
    return malformed(errors);
  }

  const parsed: MeasurementCoverage = {
    coverage_version: MEASUREMENT_COVERAGE_VERSION,
    elapsed_active_ms: elapsedActiveMs!,
    manual_paused_ms: manualPausedMs!,
    supported_moving_ms: supportedMovingMs!,
    confirmed_stationary_ms: confirmedStationaryMs!,
    unknown_active_ms: unknownActiveMs!,
    coverage_completeness: completeness!,
    moving_availability: movingAvailability!,
    moving_support_sources: [...movingSources!],
    stationary_evidence_basis: stationaryBasis!,
    clock_basis: clockBasis!,
    distance_time_alignment: alignment!,
    metric_availability: metricAvailability!,
    weight_kg_used: weightKgUsed,
    weight_provenance: weightProvenance!,
    energy_basis: energyBasis!,
    met_code_used: metCodeUsed,
    met_value_used: metValueUsed,
    ...(sourceGeneration !== undefined && sourceGeneration !== null
      ? { source_generation: sourceGeneration }
      : {}),
  };

  return {
    status: "valid",
    coverage: parsed,
    legacyView: null,
    errors: [],
    isClaimValidationAllowed: true,
    canUpgradeToVerified: false,
  };
}

/**
 * Exact parity microsecond-to-millisecond partition builder matching
 * `MeasurementCoveragePartitionBuilder.buildFromMicrosecondIntervals` in Dart.
 */
export function buildQuantizedCoveragePartition(params: {
  activeIntervalsUs: readonly MicrosecondInterval[];
  movingIntervalsUs?: readonly MicrosecondInterval[];
  stationaryIntervalsUs?: readonly MicrosecondInterval[];
  manualPausedIntervalsUs?: readonly MicrosecondInterval[];
}): QuantizedCoveragePartition {
  const active = unionIntervals(params.activeIntervalsUs);
  const rawMoving = intersectSets(
    unionIntervals(params.movingIntervalsUs ?? []),
    active,
  );
  const rawStationary = intersectSets(
    unionIntervals(params.stationaryIntervalsUs ?? []),
    active,
  );
  const paused = unionIntervals(params.manualPausedIntervalsUs ?? []);

  const overlap = intersectSets(rawMoving, rawStationary);
  const overlapUs = totalLengthUs(overlap);
  const moving = overlap.length === 0
    ? rawMoving
    : subtractSet(rawMoving, overlap);
  const stationary = overlap.length === 0
    ? rawStationary
    : subtractSet(rawStationary, overlap);

  const elapsedUs = totalLengthUs(active);
  const movingUs = totalLengthUs(moving);
  const stationaryUs = totalLengthUs(stationary);
  const unknownUs = elapsedUs - movingUs - stationaryUs;
  const pausedUs = totalLengthUs(paused);

  const elapsedMs = Math.floor(elapsedUs / 1000);
  const pausedMs = Math.floor(pausedUs / 1000);

  if (elapsedMs === 0) {
    return {
      elapsed_active_ms: 0,
      manual_paused_ms: pausedMs,
      supported_moving_ms: 0,
      confirmed_stationary_ms: 0,
      unknown_active_ms: 0,
      coverage_completeness: "empty",
      moving_availability: "empty",
      conflicting_overlap_us: overlapUs,
    };
  }

  let movingMs = Math.floor(movingUs / 1000);
  let stationaryMs = Math.floor(stationaryUs / 1000);
  let unknownMs = Math.floor(unknownUs / 1000);

  const remM = movingUs % 1000;
  const remS = stationaryUs % 1000;
  const remU = unknownUs % 1000;

  let remaining = elapsedMs - (movingMs + stationaryMs + unknownMs);
  if (remaining > 0) {
    const candidates: Array<{ priority: number; rem: number; slot: number }> =
      [];
    if (remU > 0) candidates.push({ priority: 0, rem: remU, slot: 0 });
    if (remS > 0) candidates.push({ priority: 1, rem: remS, slot: 1 });
    if (remM > 0) candidates.push({ priority: 2, rem: remM, slot: 2 });
    candidates.sort((a, b) =>
      b.rem !== a.rem ? b.rem - a.rem : a.priority - b.priority
    );
    for (const candidate of candidates) {
      if (remaining === 0) break;
      if (candidate.slot === 0) {
        unknownMs += 1;
      } else if (candidate.slot === 1) {
        stationaryMs += 1;
      } else {
        movingMs += 1;
      }
      remaining -= 1;
    }
  }

  if (unknownUs > 0 && unknownMs === 0) {
    if (movingMs >= stationaryMs && movingMs > 0) {
      movingMs -= 1;
      unknownMs += 1;
    } else if (stationaryMs > 0) {
      stationaryMs -= 1;
      unknownMs += 1;
    }
  }

  if (movingUs > 0 && movingMs === 0 && stationaryMs === elapsedMs) {
    stationaryMs -= 1;
    unknownMs += 1;
  }

  return {
    elapsed_active_ms: elapsedMs,
    manual_paused_ms: pausedMs,
    supported_moving_ms: movingMs,
    confirmed_stationary_ms: stationaryMs,
    unknown_active_ms: unknownMs,
    coverage_completeness: deriveCoverageCompleteness({
      elapsed_active_ms: elapsedMs,
      supported_moving_ms: movingMs,
      confirmed_stationary_ms: stationaryMs,
      unknown_active_ms: unknownMs,
    }),
    moving_availability: deriveMovingAvailability({
      elapsed_active_ms: elapsedMs,
      supported_moving_ms: movingMs,
      unknown_active_ms: unknownMs,
    }),
    conflicting_overlap_us: overlapUs,
  };
}

function malformed(
  errors: CoverageValidationError[],
): MeasurementCoverageResolution {
  return {
    status: "malformed",
    coverage: null,
    legacyView: null,
    errors,
    isClaimValidationAllowed: false,
    canUpgradeToVerified: false,
  };
}

function isPlainObject(value: unknown): value is Record<string, unknown> {
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    return false;
  }
  const proto = Object.getPrototypeOf(value);
  return proto === Object.prototype || proto === null;
}

function hasOwn(obj: Record<string, unknown>, key: string): boolean {
  return Object.prototype.hasOwnProperty.call(obj, key) &&
    obj[key] !== undefined;
}

function isNonNegativeSafeInt(value: unknown): value is number {
  return typeof value === "number" &&
    Number.isSafeInteger(value) &&
    value >= 0 &&
    value <= MEASUREMENT_MAX_SAFE_INTEGER;
}

function isClaimedAvailableOrPartial(
  status: MetricAvailabilityStatus,
): boolean {
  return status === "available" || status === "partial_estimate";
}

function parseMsField(
  obj: Record<string, unknown>,
  field: string,
  errors: CoverageValidationError[],
): number | null {
  if (!hasOwn(obj, field)) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field,
      message: `${field} is required.`,
    });
    return null;
  }
  const value = obj[field];
  if (!isNonNegativeSafeInt(value)) {
    errors.push({
      code: COVERAGE_ERROR_CODES.invalidMsField,
      field,
      message: `${field} must be a nonnegative safe integer.`,
    });
    return null;
  }
  return value;
}

function checkUnknownKeys(
  obj: Record<string, unknown>,
  allowed: Set<string>,
  prefix: string,
  errors: CoverageValidationError[],
): void {
  const unknown = Object.keys(obj)
    .filter((k) => !allowed.has(k))
    .sort();
  for (const key of unknown) {
    const path = prefix.length === 0 ? key : `${prefix}.${key}`;
    if (key.toLowerCase().includes("confidence")) {
      errors.push({
        code: COVERAGE_ERROR_CODES.forbiddenConfidenceField,
        field: path,
        message:
          "Invented confidence probability fields are forbidden in coverage_version: 1.",
      });
    } else {
      errors.push({
        code: COVERAGE_ERROR_CODES.unknownField,
        field: path,
        message: `Unknown field "${path}" in coverage_version: 1.`,
      });
    }
  }
}

function parseClockBasis(
  raw: unknown,
  errors: CoverageValidationError[],
): CoverageClockBasis | null {
  if (!isPlainObject(raw)) {
    errors.push({
      code: COVERAGE_ERROR_CODES.invalidClockBasis,
      field: "clock_basis",
      message: "clock_basis must be a JSON object.",
    });
    return null;
  }

  checkUnknownKeys(raw, CLOCK_BASIS_ALLOWED_KEYS, "clock_basis", errors);

  let elapsedClock: ElapsedClockBasis | null = null;
  if (!hasOwn(raw, "elapsed_clock")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "clock_basis.elapsed_clock",
      message: "clock_basis.elapsed_clock is required.",
    });
  } else {
    const value = raw["elapsed_clock"];
    if (typeof value !== "string" || !ELAPSED_CLOCK_BASIS_SET.has(value)) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: "clock_basis.elapsed_clock",
        message: "Invalid clock_basis.elapsed_clock enum value.",
      });
    } else {
      elapsedClock = value as ElapsedClockBasis;
    }
  }

  let captureMapping: CaptureClockMapping | null = null;
  if (!hasOwn(raw, "capture_clock_mapping")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "clock_basis.capture_clock_mapping",
      message: "clock_basis.capture_clock_mapping is required.",
    });
  } else {
    const value = raw["capture_clock_mapping"];
    if (typeof value !== "string" || !CAPTURE_CLOCK_MAPPING_SET.has(value)) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: "clock_basis.capture_clock_mapping",
        message: "Invalid clock_basis.capture_clock_mapping enum value.",
      });
    } else {
      captureMapping = value as CaptureClockMapping;
    }
  }

  let reversal: boolean | null = null;
  if (!hasOwn(raw, "wall_clock_reversal_observed")) {
    errors.push({
      code: COVERAGE_ERROR_CODES.missingRequiredField,
      field: "clock_basis.wall_clock_reversal_observed",
      message: "clock_basis.wall_clock_reversal_observed is required.",
    });
  } else if (typeof raw["wall_clock_reversal_observed"] !== "boolean") {
    errors.push({
      code: COVERAGE_ERROR_CODES.invalidClockBasis,
      field: "clock_basis.wall_clock_reversal_observed",
      message: "clock_basis.wall_clock_reversal_observed must be a boolean.",
    });
  } else {
    reversal = raw["wall_clock_reversal_observed"];
  }

  if (captureMapping !== null && reversal !== null) {
    const mappingSaysReversal = captureMapping === "wall_reversal_observed";
    if (reversal !== mappingSaysReversal) {
      errors.push({
        code: COVERAGE_ERROR_CODES.inconsistentClockBasis,
        field: "clock_basis",
        message:
          'wall_clock_reversal_observed must be true iff capture_clock_mapping is "wall_reversal_observed".',
      });
    }
  }

  if (elapsedClock === null || captureMapping === null || reversal === null) {
    return null;
  }

  return {
    elapsed_clock: elapsedClock,
    capture_clock_mapping: captureMapping,
    wall_clock_reversal_observed: reversal,
  };
}

function parseMetricAvailability(
  raw: unknown,
  errors: CoverageValidationError[],
): CoverageMetricAvailability | null {
  if (!isPlainObject(raw)) {
    errors.push({
      code: COVERAGE_ERROR_CODES.invalidMetricAvailability,
      field: "metric_availability",
      message: "metric_availability must be a JSON object.",
    });
    return null;
  }

  checkUnknownKeys(
    raw,
    METRIC_AVAILABILITY_ALLOWED_KEYS,
    "metric_availability",
    errors,
  );

  const parseMetric = (key: string): MetricAvailabilityStatus | null => {
    const path = `metric_availability.${key}`;
    if (!hasOwn(raw, key)) {
      errors.push({
        code: COVERAGE_ERROR_CODES.missingRequiredField,
        field: path,
        message: `${path} is required.`,
      });
      return null;
    }
    const value = raw[key];
    if (
      typeof value !== "string" || !METRIC_AVAILABILITY_STATUS_SET.has(value)
    ) {
      errors.push({
        code: COVERAGE_ERROR_CODES.invalidEnumValue,
        field: path,
        message: `Invalid ${path} enum value.`,
      });
      return null;
    }
    return value as MetricAvailabilityStatus;
  };

  const distance = parseMetric("distance");
  const avgSpeed = parseMetric("avg_speed");
  const avgPace = parseMetric("avg_pace");
  const movingSpeed = parseMetric("moving_speed");
  const movingPace = parseMetric("moving_pace");
  const cadence = parseMetric("cadence");
  const calories = parseMetric("calories");
  const maxSpeed = parseMetric("max_speed");

  if (
    distance === null ||
    avgSpeed === null ||
    avgPace === null ||
    movingSpeed === null ||
    movingPace === null ||
    cadence === null ||
    calories === null ||
    maxSpeed === null
  ) {
    return null;
  }

  return {
    distance,
    avg_speed: avgSpeed,
    avg_pace: avgPace,
    moving_speed: movingSpeed,
    moving_pace: movingPace,
    cadence,
    calories,
    max_speed: maxSpeed,
  };
}

function unionIntervals(
  intervals: readonly MicrosecondInterval[],
): MicrosecondInterval[] {
  const valid = intervals.filter(
    (i) =>
      Number.isSafeInteger(i.startUs) &&
      Number.isSafeInteger(i.endUs) &&
      i.startUs >= 0 &&
      i.endUs > i.startUs,
  );
  if (valid.length === 0) return [];
  valid.sort((a, b) =>
    a.startUs !== b.startUs ? a.startUs - b.startUs : a.endUs - b.endUs
  );
  const merged: MicrosecondInterval[] = [valid[0]];
  for (let i = 1; i < valid.length; i++) {
    const current = valid[i];
    const last = merged[merged.length - 1];
    if (current.startUs <= last.endUs) {
      if (current.endUs > last.endUs) {
        merged[merged.length - 1] = {
          startUs: last.startUs,
          endUs: current.endUs,
        };
      }
    } else {
      merged.push(current);
    }
  }
  return merged;
}

function intersectSets(
  a: readonly MicrosecondInterval[],
  b: readonly MicrosecondInterval[],
): MicrosecondInterval[] {
  if (a.length === 0 || b.length === 0) return [];
  const result: MicrosecondInterval[] = [];
  let i = 0;
  let j = 0;
  while (i < a.length && j < b.length) {
    const start = Math.max(a[i].startUs, b[j].startUs);
    const end = Math.min(a[i].endUs, b[j].endUs);
    if (end > start) {
      result.push({ startUs: start, endUs: end });
    }
    if (a[i].endUs < b[j].endUs) {
      i++;
    } else {
      j++;
    }
  }
  return result;
}

function subtractSet(
  source: readonly MicrosecondInterval[],
  cut: readonly MicrosecondInterval[],
): MicrosecondInterval[] {
  if (source.length === 0 || cut.length === 0) return [...source];
  const result: MicrosecondInterval[] = [];
  let j = 0;
  for (const interval of source) {
    let cursor = interval.startUs;
    while (j < cut.length && cut[j].endUs <= cursor) {
      j++;
    }
    let k = j;
    while (k < cut.length && cut[k].startUs < interval.endUs) {
      if (cut[k].startUs > cursor) {
        result.push({ startUs: cursor, endUs: cut[k].startUs });
      }
      if (cut[k].endUs > cursor) {
        cursor = cut[k].endUs;
      }
      if (cursor >= interval.endUs) break;
      k++;
    }
    if (cursor < interval.endUs) {
      result.push({ startUs: cursor, endUs: interval.endUs });
    }
  }
  return result;
}

function totalLengthUs(intervals: readonly MicrosecondInterval[]): number {
  let total = 0;
  for (const interval of intervals) {
    total += interval.endUs - interval.startUs;
  }
  return total;
}
