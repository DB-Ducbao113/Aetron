import 'dart:collection';

/// Canonical schema version for the nested `coverage` block inside
/// `route_match_metrics_json.coverage` and `client_research_result_json.coverage`.
///
/// Explicitly distinct from outer `scientific_result_version: 1` and
/// `client_research_result_json.version`.
const int kMeasurementCoverageVersion = 1;

/// JSON key under which the versioned coverage contract is nested.
const String kMeasurementCoverageKey = 'coverage';

/// Maximum safe integer shared identically across Dart VM and JS/TypeScript
/// (`Number.MAX_SAFE_INTEGER = 2^53 - 1`).
const int kMeasurementMaxSafeInteger = 9007199254740991;

/// Upper bound on valid body weight in kilograms for finite-number validation.
const double kMeasurementMaxWeightKg = 500.0;

/// Default fallback body mass (kg) used by client when profile weight is absent.
const double kMeasurementDefaultFallbackWeightKg = 60.0;

/// Upper bound on valid 2024 Compendium MET values for finite-number validation.
const double kMeasurementMaxMetValue = 30.0;

/// Mutually exclusive overall active-time coverage completeness states.
enum CoverageCompleteness {
  completePositive('complete_positive'),
  confirmedZero('confirmed_zero'),
  partial('partial'),
  unavailable('unavailable'),
  empty('empty'),
  legacyUnspecified('legacy_unspecified');

  const CoverageCompleteness(this.wireValue);
  final String wireValue;

  static CoverageCompleteness? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Mutually exclusive moving-time availability states, intentionally separate
/// from [CoverageCompleteness].
///
/// Crucially, when `confirmed_stationary_ms > 0`, `unknown_active_ms > 0`, and
/// `supported_moving_ms == 0`, overall coverage is [CoverageCompleteness.partial]
/// whereas moving availability is [MovingAvailability.unavailable] (NOT
/// [MovingAvailability.confirmedZero]).
enum MovingAvailability {
  complete('complete'),
  partial('partial'),
  confirmedZero('confirmed_zero'),
  unavailable('unavailable'),
  empty('empty'),
  legacyUnspecified('legacy_unspecified');

  const MovingAvailability(this.wireValue);
  final String wireValue;

  static MovingAvailability? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Evidence basis for credited `supported_moving_ms`.
///
/// Estimated/heuristic sources are labeled separately from physical ground truth.
enum MovingSupportSource {
  nativePedometerGait('native_pedometer_gait'),
  oakEstimatedPositiveIntervals('oak_estimated_positive_intervals'),
  gpsAcceptedEdgeTicks('gps_accepted_edge_ticks'),
  legacyStepTickerHeuristic('legacy_step_ticker_heuristic'),
  none('none');

  const MovingSupportSource(this.wireValue);
  final String wireValue;

  static MovingSupportSource? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Evidence basis for credited `confirmed_stationary_ms`.
///
/// Zero-delta step heartbeats, step absence, GNSS receipt, missing speed mapped
/// to zero, and legacy speed holds NEVER prove stationarity.
enum StationaryEvidenceBasis {
  gpsStationarySensorPolicy('gps_stationary_sensor_policy'),
  none('none');

  const StationaryEvidenceBasis(this.wireValue);
  final String wireValue;

  static StationaryEvidenceBasis? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Clock source for elapsed active duration.
enum ElapsedClockBasis {
  monotonicStopwatch('monotonic_stopwatch');

  const ElapsedClockBasis(this.wireValue);
  final String wireValue;

  static ElapsedClockBasis? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Compatibility state of UTC capture-clock mapping against monotonic elapsed time.
enum CaptureClockMapping {
  compatibleUtcWall('compatible_utc_wall'),
  wallReversalObserved('wall_reversal_observed'),
  unavailable('unavailable');

  const CaptureClockMapping(this.wireValue);
  final String wireValue;

  static CaptureClockMapping? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Alignment between distance accumulation and supported moving intervals.
enum DistanceTimeAlignment {
  alignedGpsEdges('aligned_gps_edges'),
  alignedSupportedStepIntervals('aligned_supported_step_intervals'),
  unalignedPartialOrAggregate('unaligned_partial_or_aggregate'),
  notApplicable('not_applicable');

  const DistanceTimeAlignment(this.wireValue);
  final String wireValue;

  static DistanceTimeAlignment? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Per-metric truthfulness / availability classification.
enum MetricAvailabilityStatus {
  available('available'),
  partialEstimate('partial_estimate'),
  unavailable('unavailable'),
  notApplicable('not_applicable'),
  legacyUnspecified('legacy_unspecified');

  const MetricAvailabilityStatus(this.wireValue);
  final String wireValue;

  static MetricAvailabilityStatus? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Provenance of the body weight used in gross Compendium energy estimation.
enum WeightProvenance {
  userProfile('user_profile'),
  defaultFallback60kg('default_fallback_60kg'),
  unavailable('unavailable');

  const WeightProvenance(this.wireValue);
  final String wireValue;

  static WeightProvenance? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Declared energy estimation basis.
enum EnergyBasis {
  grossCompendium2024_1kcalPerKgH('gross_compendium_2024_1kcal_per_kg_h'),
  unavailable('unavailable'),
  legacyUnspecified('legacy_unspecified');

  const EnergyBasis(this.wireValue);
  final String wireValue;

  static EnergyBasis? fromWireValue(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Deterministic rounding rule for derived integer-second compatibility projections.
enum DerivedSecondsRoundingRule {
  floor('floor'),
  round('round');

  const DerivedSecondsRoundingRule(this.wireValue);
  final String wireValue;
}

/// Resolution status when inspecting a metadata/claim container for `coverage`.
enum CoverageResolutionStatus {
  valid('valid'),
  legacyAbsent('legacy_absent'),
  malformed('malformed');

  const CoverageResolutionStatus(this.wireValue);
  final String wireValue;
}

/// Deterministic validation error codes shared identically between Dart and TS.
abstract final class CoverageErrorCode {
  static const String containerNotObject = 'container_not_object';
  static const String coverageNotObject = 'coverage_not_object';
  static const String unsupportedCoverageVersion =
      'unsupported_coverage_version';
  static const String forbiddenConfidenceField = 'forbidden_confidence_field';
  static const String unknownField = 'unknown_field';
  static const String missingRequiredField = 'missing_required_field';
  static const String invalidMsField = 'invalid_ms_field';
  static const String nonzeroComponentsWhenEmpty =
      'nonzero_components_when_empty';
  static const String partitionSumMismatch = 'partition_sum_mismatch';
  static const String invalidV1LegacyState = 'invalid_v1_legacy_state';
  static const String invalidEnumValue = 'invalid_enum_value';
  static const String inconsistentCoverageCompleteness =
      'inconsistent_coverage_completeness';
  static const String inconsistentMovingAvailability =
      'inconsistent_moving_availability';
  static const String invalidMovingSupportSources =
      'invalid_moving_support_sources';
  static const String inconsistentMovingSupportSources =
      'inconsistent_moving_support_sources';
  static const String inconsistentStationaryEvidenceBasis =
      'inconsistent_stationary_evidence_basis';
  static const String invalidClockBasis = 'invalid_clock_basis';
  static const String inconsistentClockBasis = 'inconsistent_clock_basis';
  static const String invalidSourceGeneration = 'invalid_source_generation';
  static const String invalidMetricAvailability = 'invalid_metric_availability';
  static const String inconsistentDistanceTimeAlignment =
      'inconsistent_distance_time_alignment';
  static const String overclaimedMetricAvailability =
      'overclaimed_metric_availability';
  static const String invalidWeightKgUsed = 'invalid_weight_kg_used';
  static const String inconsistentWeightProvenance =
      'inconsistent_weight_provenance';
  static const String invalidMetCodeUsed = 'invalid_met_code_used';
  static const String invalidMetValueUsed = 'invalid_met_value_used';
  static const String inconsistentMetProvenance = 'inconsistent_met_provenance';
}

/// Structured fail-closed validation error.
class CoverageValidationError {
  const CoverageValidationError({
    required this.code,
    required this.field,
    required this.message,
  });

  final String code;
  final String field;
  final String message;

  Map<String, dynamic> toJson() => {
    'code': code,
    'field': field,
    'message': message,
  };

  @override
  bool operator ==(Object other) =>
      other is CoverageValidationError &&
      other.code == code &&
      other.field == field &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, field, message);

  @override
  String toString() => 'CoverageValidationError($code, $field: $message)';
}

/// Clock provenance sub-object inside `coverage`.
class CoverageClockBasis {
  const CoverageClockBasis({
    this.elapsedClock = ElapsedClockBasis.monotonicStopwatch,
    required this.captureClockMapping,
    required this.wallClockReversalObserved,
  });

  final ElapsedClockBasis elapsedClock;
  final CaptureClockMapping captureClockMapping;
  final bool wallClockReversalObserved;

  Map<String, dynamic> toJson() => {
    'elapsed_clock': elapsedClock.wireValue,
    'capture_clock_mapping': captureClockMapping.wireValue,
    'wall_clock_reversal_observed': wallClockReversalObserved,
  };

  @override
  bool operator ==(Object other) =>
      other is CoverageClockBasis &&
      other.elapsedClock == elapsedClock &&
      other.captureClockMapping == captureClockMapping &&
      other.wallClockReversalObserved == wallClockReversalObserved;

  @override
  int get hashCode => Object.hash(
    elapsedClock,
    captureClockMapping,
    wallClockReversalObserved,
  );
}

/// Per-metric availability map inside `coverage`.
class CoverageMetricAvailability {
  const CoverageMetricAvailability({
    required this.distance,
    required this.avgSpeed,
    required this.avgPace,
    required this.movingSpeed,
    required this.movingPace,
    required this.cadence,
    required this.calories,
    required this.maxSpeed,
  });

  factory CoverageMetricAvailability.legacyUnspecified({
    bool isCycling = false,
  }) {
    return CoverageMetricAvailability(
      distance: MetricAvailabilityStatus.legacyUnspecified,
      avgSpeed: MetricAvailabilityStatus.legacyUnspecified,
      avgPace: MetricAvailabilityStatus.legacyUnspecified,
      movingSpeed: MetricAvailabilityStatus.legacyUnspecified,
      movingPace: MetricAvailabilityStatus.legacyUnspecified,
      cadence: isCycling
          ? MetricAvailabilityStatus.notApplicable
          : MetricAvailabilityStatus.legacyUnspecified,
      calories: MetricAvailabilityStatus.legacyUnspecified,
      maxSpeed: MetricAvailabilityStatus.legacyUnspecified,
    );
  }

  final MetricAvailabilityStatus distance;
  final MetricAvailabilityStatus avgSpeed;
  final MetricAvailabilityStatus avgPace;
  final MetricAvailabilityStatus movingSpeed;
  final MetricAvailabilityStatus movingPace;
  final MetricAvailabilityStatus cadence;
  final MetricAvailabilityStatus calories;
  final MetricAvailabilityStatus maxSpeed;

  Map<String, dynamic> toJson() => {
    'distance': distance.wireValue,
    'avg_speed': avgSpeed.wireValue,
    'avg_pace': avgPace.wireValue,
    'moving_speed': movingSpeed.wireValue,
    'moving_pace': movingPace.wireValue,
    'cadence': cadence.wireValue,
    'calories': calories.wireValue,
    'max_speed': maxSpeed.wireValue,
  };

  @override
  bool operator ==(Object other) =>
      other is CoverageMetricAvailability &&
      other.distance == distance &&
      other.avgSpeed == avgSpeed &&
      other.avgPace == avgPace &&
      other.movingSpeed == movingSpeed &&
      other.movingPace == movingPace &&
      other.cadence == cadence &&
      other.calories == calories &&
      other.maxSpeed == maxSpeed;

  @override
  int get hashCode => Object.hash(
    distance,
    avgSpeed,
    avgPace,
    movingSpeed,
    movingPace,
    cadence,
    calories,
    maxSpeed,
  );
}

/// Derived integer-second compatibility projections.
///
/// Compatibility projections ONLY. Separately floored or rounded components are
/// NOT guaranteed to sum to [elapsedActiveSec]. Speed/plausibility decisions
/// must NEVER use these integer-second projections; use exact `ms / 1000.0`.
class DerivedSecondsProjection {
  const DerivedSecondsProjection({
    required this.roundingRule,
    required this.elapsedActiveSec,
    required this.manualPausedSec,
    required this.supportedMovingSec,
    required this.confirmedStationarySec,
    required this.unknownActiveSec,
  });

  final DerivedSecondsRoundingRule roundingRule;
  final int elapsedActiveSec;
  final int manualPausedSec;
  final int supportedMovingSec;
  final int confirmedStationarySec;
  final int unknownActiveSec;

  @override
  bool operator ==(Object other) =>
      other is DerivedSecondsProjection &&
      other.roundingRule == roundingRule &&
      other.elapsedActiveSec == elapsedActiveSec &&
      other.manualPausedSec == manualPausedSec &&
      other.supportedMovingSec == supportedMovingSec &&
      other.confirmedStationarySec == confirmedStationarySec &&
      other.unknownActiveSec == unknownActiveSec;

  @override
  int get hashCode => Object.hash(
    roundingRule,
    elapsedActiveSec,
    manualPausedSec,
    supportedMovingSec,
    confirmedStationarySec,
    unknownActiveSec,
  );
}

/// Immutable, validated `coverage_version: 1` contract model.
class MeasurementCoverage {
  MeasurementCoverage({
    this.coverageVersion = kMeasurementCoverageVersion,
    required this.elapsedActiveMs,
    required this.manualPausedMs,
    required this.supportedMovingMs,
    required this.confirmedStationaryMs,
    required this.unknownActiveMs,
    required this.coverageCompleteness,
    required this.movingAvailability,
    required List<MovingSupportSource> movingSupportSources,
    required this.stationaryEvidenceBasis,
    required this.clockBasis,
    required this.distanceTimeAlignment,
    required this.metricAvailability,
    required this.weightKgUsed,
    required this.weightProvenance,
    required this.energyBasis,
    required this.metCodeUsed,
    required this.metValueUsed,
    this.sourceGeneration,
  }) : movingSupportSources = UnmodifiableListView<MovingSupportSource>(
         List<MovingSupportSource>.from(movingSupportSources),
       );

  final int coverageVersion;
  final int elapsedActiveMs;
  final int manualPausedMs;
  final int supportedMovingMs;
  final int confirmedStationaryMs;
  final int unknownActiveMs;
  final CoverageCompleteness coverageCompleteness;
  final MovingAvailability movingAvailability;
  final List<MovingSupportSource> movingSupportSources;
  final StationaryEvidenceBasis stationaryEvidenceBasis;
  final CoverageClockBasis clockBasis;
  final DistanceTimeAlignment distanceTimeAlignment;
  final CoverageMetricAvailability metricAvailability;
  final double? weightKgUsed;
  final WeightProvenance weightProvenance;
  final EnergyBasis energyBasis;
  final String? metCodeUsed;
  final double? metValueUsed;

  /// Optional string or nonnegative safe integer epoch metadata.
  final Object? sourceGeneration;

  /// Exact elapsed active duration in floating-point seconds (`ms / 1000.0`).
  double get elapsedActiveExactSec => elapsedActiveMs / 1000.0;

  /// Exact manual pause duration in floating-point seconds (`ms / 1000.0`).
  double get manualPausedExactSec => manualPausedMs / 1000.0;

  /// Exact supported moving duration in floating-point seconds (`ms / 1000.0`).
  /// Use this (never floored seconds) for speed/plausibility calculations.
  double get supportedMovingExactSec => supportedMovingMs / 1000.0;

  /// Exact confirmed stationary duration in floating-point seconds.
  double get confirmedStationaryExactSec => confirmedStationaryMs / 1000.0;

  /// Exact unknown active duration in floating-point seconds.
  double get unknownActiveExactSec => unknownActiveMs / 1000.0;

  /// Derive compatibility integer-second projections under an explicit rule.
  DerivedSecondsProjection toDerivedSeconds({
    DerivedSecondsRoundingRule rule = DerivedSecondsRoundingRule.floor,
  }) {
    int convert(int ms) => switch (rule) {
      DerivedSecondsRoundingRule.floor => ms ~/ 1000,
      DerivedSecondsRoundingRule.round =>
        (ms ~/ 1000) + ((ms % 1000) >= 500 ? 1 : 0),
    };
    return DerivedSecondsProjection(
      roundingRule: rule,
      elapsedActiveSec: convert(elapsedActiveMs),
      manualPausedSec: convert(manualPausedMs),
      supportedMovingSec: convert(supportedMovingMs),
      confirmedStationarySec: convert(confirmedStationaryMs),
      unknownActiveSec: convert(unknownActiveMs),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'coverage_version': coverageVersion,
      'elapsed_active_ms': elapsedActiveMs,
      'manual_paused_ms': manualPausedMs,
      'supported_moving_ms': supportedMovingMs,
      'confirmed_stationary_ms': confirmedStationaryMs,
      'unknown_active_ms': unknownActiveMs,
      'coverage_completeness': coverageCompleteness.wireValue,
      'moving_availability': movingAvailability.wireValue,
      'moving_support_sources': [
        for (final source in movingSupportSources) source.wireValue,
      ],
      'stationary_evidence_basis': stationaryEvidenceBasis.wireValue,
      'clock_basis': clockBasis.toJson(),
      'distance_time_alignment': distanceTimeAlignment.wireValue,
      'metric_availability': metricAvailability.toJson(),
      'weight_kg_used': weightKgUsed,
      'weight_provenance': weightProvenance.wireValue,
      'energy_basis': energyBasis.wireValue,
      'met_code_used': metCodeUsed,
      'met_value_used': metValueUsed,
    };
    if (sourceGeneration != null) {
      map['source_generation'] = sourceGeneration;
    }
    return map;
  }

  @override
  bool operator ==(Object other) {
    if (other is! MeasurementCoverage) return false;
    if (movingSupportSources.length != other.movingSupportSources.length) {
      return false;
    }
    for (var i = 0; i < movingSupportSources.length; i++) {
      if (movingSupportSources[i] != other.movingSupportSources[i]) {
        return false;
      }
    }
    return other.coverageVersion == coverageVersion &&
        other.elapsedActiveMs == elapsedActiveMs &&
        other.manualPausedMs == manualPausedMs &&
        other.supportedMovingMs == supportedMovingMs &&
        other.confirmedStationaryMs == confirmedStationaryMs &&
        other.unknownActiveMs == unknownActiveMs &&
        other.coverageCompleteness == coverageCompleteness &&
        other.movingAvailability == movingAvailability &&
        other.stationaryEvidenceBasis == stationaryEvidenceBasis &&
        other.clockBasis == clockBasis &&
        other.distanceTimeAlignment == distanceTimeAlignment &&
        other.metricAvailability == metricAvailability &&
        other.weightKgUsed == weightKgUsed &&
        other.weightProvenance == weightProvenance &&
        other.energyBasis == energyBasis &&
        other.metCodeUsed == metCodeUsed &&
        other.metValueUsed == metValueUsed &&
        other.sourceGeneration == sourceGeneration;
  }

  @override
  int get hashCode => Object.hash(
    coverageVersion,
    elapsedActiveMs,
    manualPausedMs,
    supportedMovingMs,
    confirmedStationaryMs,
    unknownActiveMs,
    coverageCompleteness,
    movingAvailability,
    Object.hashAll(movingSupportSources),
    stationaryEvidenceBasis,
    clockBasis,
    distanceTimeAlignment,
    metricAvailability,
    weightKgUsed,
    weightProvenance,
    energyBasis,
    metCodeUsed,
    metValueUsed,
    sourceGeneration,
  );
}

/// Backward-compatible view for historical/pre-contract rows lacking a
/// `coverage` block.
///
/// Retains stored scalar fields verbatim without fabricating a millisecond
/// partition, without replacing stored `0` moving seconds with elapsed time,
/// and without ever permitting an upgrade to `Verified`.
class LegacyCoverageView {
  const LegacyCoverageView({
    required this.storedDurationSec,
    required this.storedMovingTimeSec,
    required this.metricAvailability,
    this.coverageCompleteness = CoverageCompleteness.legacyUnspecified,
    this.movingAvailability = MovingAvailability.legacyUnspecified,
    this.energyBasis = EnergyBasis.legacyUnspecified,
    this.weightProvenance = WeightProvenance.unavailable,
  });

  factory LegacyCoverageView.fromLegacyScalars({
    int? storedDurationSec,
    int? storedMovingTimeSec,
    String? activityType,
  }) {
    final normalizedActivity = activityType?.trim().toLowerCase();
    return LegacyCoverageView(
      storedDurationSec: storedDurationSec,
      storedMovingTimeSec: storedMovingTimeSec,
      metricAvailability: CoverageMetricAvailability.legacyUnspecified(
        isCycling: normalizedActivity == 'cycling',
      ),
    );
  }

  final int? storedDurationSec;
  final int? storedMovingTimeSec;
  final CoverageCompleteness coverageCompleteness;
  final MovingAvailability movingAvailability;
  final CoverageMetricAvailability metricAvailability;
  final EnergyBasis energyBasis;
  final WeightProvenance weightProvenance;

  /// Legacy rows must never be upgraded to Verified.
  bool get canUpgradeToVerified => false;
}

/// Result of parsing or extracting a `coverage` block from a payload/container.
class MeasurementCoverageResolution {
  MeasurementCoverageResolution._({
    required this.status,
    this.coverage,
    this.legacyView,
    List<CoverageValidationError> errors = const [],
  }) : errors = UnmodifiableListView<CoverageValidationError>(errors);

  factory MeasurementCoverageResolution.valid(MeasurementCoverage coverage) {
    return MeasurementCoverageResolution._(
      status: CoverageResolutionStatus.valid,
      coverage: coverage,
    );
  }

  factory MeasurementCoverageResolution.legacyAbsent(
    LegacyCoverageView legacyView,
  ) {
    return MeasurementCoverageResolution._(
      status: CoverageResolutionStatus.legacyAbsent,
      legacyView: legacyView,
    );
  }

  factory MeasurementCoverageResolution.malformed(
    List<CoverageValidationError> errors,
  ) {
    return MeasurementCoverageResolution._(
      status: CoverageResolutionStatus.malformed,
      errors: errors,
    );
  }

  final CoverageResolutionStatus status;
  final MeasurementCoverage? coverage;
  final LegacyCoverageView? legacyView;
  final List<CoverageValidationError> errors;

  bool get isValid => status == CoverageResolutionStatus.valid;
  bool get isLegacyAbsent => status == CoverageResolutionStatus.legacyAbsent;
  bool get isMalformed => status == CoverageResolutionStatus.malformed;

  /// Claimed validation must fail closed whenever coverage is malformed.
  bool get isClaimValidationAllowed => isValid;

  /// Neither legacy nor malformed records may be upgraded to Verified.
  bool get canUpgradeToVerified => false;
}

/// Half-open microsecond interval `[startUs, endUs)` on the active timeline.
class MicrosecondInterval {
  const MicrosecondInterval({required this.startUs, required this.endUs});

  final int startUs;
  final int endUs;

  bool get isValid => startUs >= 0 && endUs > startUs;
  int get lengthUs => endUs - startUs;
}

/// Exact millisecond partition quantized once from native microsecond intervals.
class QuantizedCoveragePartition {
  const QuantizedCoveragePartition({
    required this.elapsedActiveMs,
    required this.manualPausedMs,
    required this.supportedMovingMs,
    required this.confirmedStationaryMs,
    required this.unknownActiveMs,
    required this.coverageCompleteness,
    required this.movingAvailability,
    required this.conflictingOverlapUs,
  });

  final int elapsedActiveMs;
  final int manualPausedMs;
  final int supportedMovingMs;
  final int confirmedStationaryMs;
  final int unknownActiveMs;
  final CoverageCompleteness coverageCompleteness;
  final MovingAvailability movingAvailability;

  /// Native microseconds where moving and stationary claims overlapped and were
  /// conservatively dropped into unknown active time.
  final int conflictingOverlapUs;
}

/// Derives mutually exclusive [CoverageCompleteness] from a valid ms partition.
CoverageCompleteness deriveCoverageCompleteness({
  required int elapsedActiveMs,
  required int supportedMovingMs,
  required int confirmedStationaryMs,
  required int unknownActiveMs,
}) {
  if (elapsedActiveMs == 0) {
    return CoverageCompleteness.empty;
  }
  if (unknownActiveMs == 0) {
    if (supportedMovingMs > 0) {
      return CoverageCompleteness.completePositive;
    }
    return CoverageCompleteness.confirmedZero;
  }
  if (supportedMovingMs > 0 || confirmedStationaryMs > 0) {
    return CoverageCompleteness.partial;
  }
  return CoverageCompleteness.unavailable;
}

/// Derives separate [MovingAvailability] from a valid ms partition.
MovingAvailability deriveMovingAvailability({
  required int elapsedActiveMs,
  required int supportedMovingMs,
  required int unknownActiveMs,
}) {
  if (elapsedActiveMs == 0) {
    return MovingAvailability.empty;
  }
  if (unknownActiveMs == 0) {
    if (supportedMovingMs > 0) {
      return MovingAvailability.complete;
    }
    return MovingAvailability.confirmedZero;
  }
  if (supportedMovingMs > 0) {
    return MovingAvailability.partial;
  }
  return MovingAvailability.unavailable;
}

/// Exact partition builder that unions disjoint microsecond/millisecond
/// intervals at native microsecond precision and quantizes consistently ONCE
/// to milliseconds without violating `moving + stationary + unknown == elapsed`.
class MeasurementCoveragePartitionBuilder {
  const MeasurementCoveragePartitionBuilder._();

  /// Build an exact millisecond partition from microsecond active, moving,
  /// stationary, and manual-pause intervals.
  ///
  /// - Intervals are unioned into sorted disjoint sets at native microsecond
  ///   precision before any quantization.
  /// - Both moving and stationary intervals are clipped to the union of
  ///   [activeIntervalsUs].
  /// - Any overlap between moving and stationary intervals is conservatively
  ///   removed from both classes and accounted as unknown active time (never
  ///   overclaiming either motion or stationarity).
  /// - Quantization to milliseconds runs once using Hamilton largest-remainder
  ///   allocation over `elapsedMs = elapsedUs ~/ 1000` with conservative
  ///   tie-breaking (`unknown > stationary > moving`) and strict zero/nonzero
  ///   preservation so incomplete microsecond coverage is never promoted to
  ///   `complete_positive` or `confirmed_zero`.
  static QuantizedCoveragePartition buildFromMicrosecondIntervals({
    required List<MicrosecondInterval> activeIntervalsUs,
    List<MicrosecondInterval> movingIntervalsUs = const [],
    List<MicrosecondInterval> stationaryIntervalsUs = const [],
    List<MicrosecondInterval> manualPausedIntervalsUs = const [],
  }) {
    final active = _unionIntervals(activeIntervalsUs);
    final rawMoving = _intersectSets(_unionIntervals(movingIntervalsUs), active);
    final rawStationary = _intersectSets(
      _unionIntervals(stationaryIntervalsUs),
      active,
    );
    final paused = _unionIntervals(manualPausedIntervalsUs);

    final overlap = _intersectSets(rawMoving, rawStationary);
    final overlapUs = _totalLengthUs(overlap);
    final moving = overlap.isEmpty
        ? rawMoving
        : _subtractSet(rawMoving, overlap);
    final stationary = overlap.isEmpty
        ? rawStationary
        : _subtractSet(rawStationary, overlap);

    final elapsedUs = _totalLengthUs(active);
    final movingUs = _totalLengthUs(moving);
    final stationaryUs = _totalLengthUs(stationary);
    final unknownUs = elapsedUs - movingUs - stationaryUs;
    final pausedUs = _totalLengthUs(paused);

    return _quantizeOnce(
      elapsedUs: elapsedUs,
      movingUs: movingUs,
      stationaryUs: stationaryUs,
      unknownUs: unknownUs,
      manualPausedUs: pausedUs,
      conflictingOverlapUs: overlapUs,
    );
  }

  /// Convenience builder when the active window is a single monotonic span
  /// `[0, elapsedActiveUs)` and manual pause duration is already summed.
  static QuantizedCoveragePartition buildFromElapsedMicros({
    required int elapsedActiveUs,
    int manualPausedUs = 0,
    List<MicrosecondInterval> movingIntervalsUs = const [],
    List<MicrosecondInterval> stationaryIntervalsUs = const [],
  }) {
    if (elapsedActiveUs < 0 || manualPausedUs < 0) {
      throw ArgumentError('Durations in microseconds must be nonnegative.');
    }
    return buildFromMicrosecondIntervals(
      activeIntervalsUs: elapsedActiveUs == 0
          ? const []
          : [MicrosecondInterval(startUs: 0, endUs: elapsedActiveUs)],
      movingIntervalsUs: movingIntervalsUs,
      stationaryIntervalsUs: stationaryIntervalsUs,
      manualPausedIntervalsUs: manualPausedUs == 0
          ? const []
          : [MicrosecondInterval(startUs: 0, endUs: manualPausedUs)],
    );
  }

  /// Convenience builder for native millisecond half-open intervals `[startMs, endMs)`.
  static QuantizedCoveragePartition buildFromMillisecondIntervals({
    required List<({int startMs, int endMs})> activeIntervalsMs,
    List<({int startMs, int endMs})> movingIntervalsMs = const [],
    List<({int startMs, int endMs})> stationaryIntervalsMs = const [],
    List<({int startMs, int endMs})> manualPausedIntervalsMs = const [],
  }) {
    List<MicrosecondInterval> toMicros(List<({int startMs, int endMs})> list) =>
        [
          for (final i in list)
            MicrosecondInterval(
              startUs: i.startMs * 1000,
              endUs: i.endMs * 1000,
            ),
        ];
    return buildFromMicrosecondIntervals(
      activeIntervalsUs: toMicros(activeIntervalsMs),
      movingIntervalsUs: toMicros(movingIntervalsMs),
      stationaryIntervalsUs: toMicros(stationaryIntervalsMs),
      manualPausedIntervalsUs: toMicros(manualPausedIntervalsMs),
    );
  }

  static List<MicrosecondInterval> _unionIntervals(
    List<MicrosecondInterval> intervals,
  ) {
    final valid = <MicrosecondInterval>[
      for (final interval in intervals)
        if (interval.isValid) interval,
    ];
    if (valid.isEmpty) return const [];
    valid.sort((a, b) {
      final byStart = a.startUs.compareTo(b.startUs);
      return byStart != 0 ? byStart : a.endUs.compareTo(b.endUs);
    });
    final merged = <MicrosecondInterval>[valid.first];
    for (var i = 1; i < valid.length; i++) {
      final current = valid[i];
      final last = merged.last;
      if (current.startUs <= last.endUs) {
        if (current.endUs > last.endUs) {
          merged[merged.length - 1] = MicrosecondInterval(
            startUs: last.startUs,
            endUs: current.endUs,
          );
        }
      } else {
        merged.add(current);
      }
    }
    return merged;
  }

  static List<MicrosecondInterval> _intersectSets(
    List<MicrosecondInterval> a,
    List<MicrosecondInterval> b,
  ) {
    if (a.isEmpty || b.isEmpty) return const [];
    final result = <MicrosecondInterval>[];
    var i = 0;
    var j = 0;
    while (i < a.length && j < b.length) {
      final start = a[i].startUs > b[j].startUs ? a[i].startUs : b[j].startUs;
      final end = a[i].endUs < b[j].endUs ? a[i].endUs : b[j].endUs;
      if (end > start) {
        result.add(MicrosecondInterval(startUs: start, endUs: end));
      }
      if (a[i].endUs < b[j].endUs) {
        i++;
      } else {
        j++;
      }
    }
    return result;
  }

  static List<MicrosecondInterval> _subtractSet(
    List<MicrosecondInterval> source,
    List<MicrosecondInterval> cut,
  ) {
    if (source.isEmpty || cut.isEmpty) return source;
    final result = <MicrosecondInterval>[];
    var j = 0;
    for (final interval in source) {
      var cursor = interval.startUs;
      while (j < cut.length && cut[j].endUs <= cursor) {
        j++;
      }
      var k = j;
      while (k < cut.length && cut[k].startUs < interval.endUs) {
        if (cut[k].startUs > cursor) {
          result.add(
            MicrosecondInterval(startUs: cursor, endUs: cut[k].startUs),
          );
        }
        if (cut[k].endUs > cursor) {
          cursor = cut[k].endUs;
        }
        if (cursor >= interval.endUs) break;
        k++;
      }
      if (cursor < interval.endUs) {
        result.add(MicrosecondInterval(startUs: cursor, endUs: interval.endUs));
      }
    }
    return result;
  }

  static int _totalLengthUs(List<MicrosecondInterval> intervals) {
    var total = 0;
    for (final interval in intervals) {
      total += interval.lengthUs;
    }
    return total;
  }

  static QuantizedCoveragePartition _quantizeOnce({
    required int elapsedUs,
    required int movingUs,
    required int stationaryUs,
    required int unknownUs,
    required int manualPausedUs,
    required int conflictingOverlapUs,
  }) {
    final elapsedMs = elapsedUs ~/ 1000;
    final pausedMs = manualPausedUs ~/ 1000;

    if (elapsedMs == 0) {
      return QuantizedCoveragePartition(
        elapsedActiveMs: 0,
        manualPausedMs: pausedMs,
        supportedMovingMs: 0,
        confirmedStationaryMs: 0,
        unknownActiveMs: 0,
        coverageCompleteness: CoverageCompleteness.empty,
        movingAvailability: MovingAvailability.empty,
        conflictingOverlapUs: conflictingOverlapUs,
      );
    }

    var movingMs = movingUs ~/ 1000;
    var stationaryMs = stationaryUs ~/ 1000;
    var unknownMs = unknownUs ~/ 1000;

    final remM = movingUs % 1000;
    final remS = stationaryUs % 1000;
    final remU = unknownUs % 1000;

    var remaining = elapsedMs - (movingMs + stationaryMs + unknownMs);
    if (remaining > 0) {
      // Tie-break order strictly conservative: unknown (0) > stationary (1) > moving (2).
      final candidates = <({int priority, int rem, int slot})>[
        if (remU > 0) (priority: 0, rem: remU, slot: 0),
        if (remS > 0) (priority: 1, rem: remS, slot: 1),
        if (remM > 0) (priority: 2, rem: remM, slot: 2),
      ];
      candidates.sort((a, b) {
        final byRem = b.rem.compareTo(a.rem);
        return byRem != 0 ? byRem : a.priority.compareTo(b.priority);
      });
      for (final candidate in candidates) {
        if (remaining == 0) break;
        if (candidate.slot == 0) {
          unknownMs += 1;
        } else if (candidate.slot == 1) {
          stationaryMs += 1;
        } else {
          movingMs += 1;
        }
        remaining -= 1;
      }
    }

    // Never falsely promote genuinely incomplete microsecond coverage to
    // unknown_active_ms == 0 (`complete_positive` or `confirmed_zero`).
    if (unknownUs > 0 && unknownMs == 0) {
      if (movingMs >= stationaryMs && movingMs > 0) {
        movingMs -= 1;
        unknownMs += 1;
      } else if (stationaryMs > 0) {
        stationaryMs -= 1;
        unknownMs += 1;
      }
    }

    // Never falsely emit `confirmed_zero` when positive moving microseconds
    // existed but were sub-millisecond.
    if (movingUs > 0 && movingMs == 0 && stationaryMs == elapsedMs) {
      stationaryMs -= 1;
      unknownMs += 1;
    }

    final completeness = deriveCoverageCompleteness(
      elapsedActiveMs: elapsedMs,
      supportedMovingMs: movingMs,
      confirmedStationaryMs: stationaryMs,
      unknownActiveMs: unknownMs,
    );
    final movingAvail = deriveMovingAvailability(
      elapsedActiveMs: elapsedMs,
      supportedMovingMs: movingMs,
      unknownActiveMs: unknownMs,
    );

    return QuantizedCoveragePartition(
      elapsedActiveMs: elapsedMs,
      manualPausedMs: pausedMs,
      supportedMovingMs: movingMs,
      confirmedStationaryMs: stationaryMs,
      unknownActiveMs: unknownMs,
      coverageCompleteness: completeness,
      movingAvailability: movingAvail,
      conflictingOverlapUs: conflictingOverlapUs,
    );
  }
}

const Set<String> _kCoverageAllowedKeys = {
  'coverage_version',
  'elapsed_active_ms',
  'manual_paused_ms',
  'supported_moving_ms',
  'confirmed_stationary_ms',
  'unknown_active_ms',
  'coverage_completeness',
  'moving_availability',
  'moving_support_sources',
  'stationary_evidence_basis',
  'clock_basis',
  'distance_time_alignment',
  'metric_availability',
  'weight_kg_used',
  'weight_provenance',
  'energy_basis',
  'met_code_used',
  'met_value_used',
  'source_generation',
};

const Set<String> _kClockBasisAllowedKeys = {
  'elapsed_clock',
  'capture_clock_mapping',
  'wall_clock_reversal_observed',
};

const Set<String> _kMetricAvailabilityAllowedKeys = {
  'distance',
  'avg_speed',
  'avg_pace',
  'moving_speed',
  'moving_pace',
  'cadence',
  'calories',
  'max_speed',
};

final RegExp _kCompendiumCodePattern = RegExp(r'^[0-9]{5}$');

/// Extracts and validates `container['coverage']`, distinguishing cleanly
/// between `valid`, `legacy_absent`, and `malformed`.
///
/// - `container == null` -> `legacy_absent` (pre-contract row without metadata).
/// - `container` not a JSON object -> `malformed` (`container_not_object`).
/// - `container` lacks key `'coverage'` -> `legacy_absent`.
/// - `container` contains key `'coverage'` (even if `null`) -> strictly
///   validated via [parseMeasurementCoverage] (`valid` or `malformed`).
MeasurementCoverageResolution extractMeasurementCoverage(
  Object? container, {
  int? storedDurationSec,
  int? storedMovingTimeSec,
  String? activityType,
}) {
  if (container == null) {
    return MeasurementCoverageResolution.legacyAbsent(
      LegacyCoverageView.fromLegacyScalars(
        storedDurationSec: storedDurationSec,
        storedMovingTimeSec: storedMovingTimeSec,
        activityType: activityType,
      ),
    );
  }
  if (container is! Map) {
    return MeasurementCoverageResolution.malformed(const [
      CoverageValidationError(
        code: CoverageErrorCode.containerNotObject,
        field: '',
        message: 'Metadata container must be a JSON object or null.',
      ),
    ]);
  }
  if (!container.containsKey(kMeasurementCoverageKey)) {
    return MeasurementCoverageResolution.legacyAbsent(
      LegacyCoverageView.fromLegacyScalars(
        storedDurationSec: storedDurationSec,
        storedMovingTimeSec: storedMovingTimeSec,
        activityType: activityType,
      ),
    );
  }
  return parseMeasurementCoverage(container[kMeasurementCoverageKey]);
}

/// Strictly validates a raw `coverage` block payload (fail-closed).
///
/// Emits deterministic ordered [CoverageValidationError] codes matching
/// `backend/supabase/functions/_shared/measurement_coverage_contract.ts`.
MeasurementCoverageResolution parseMeasurementCoverage(Object? raw) {
  if (raw is! Map) {
    return MeasurementCoverageResolution.malformed(const [
      CoverageValidationError(
        code: CoverageErrorCode.coverageNotObject,
        field: '',
        message: 'Coverage payload must be a JSON object.',
      ),
    ]);
  }

  final map = <String, Object?>{};
  for (final entry in raw.entries) {
    if (entry.key is! String) {
      return MeasurementCoverageResolution.malformed(const [
        CoverageValidationError(
          code: CoverageErrorCode.coverageNotObject,
          field: '',
          message: 'Coverage payload keys must be strings.',
        ),
      ]);
    }
    map[entry.key as String] = entry.value;
  }

  final errors = <CoverageValidationError>[];

  // 1. Version check.
  final version = map['coverage_version'];
  if (!_isNonNegativeSafeInt(version) || version != kMeasurementCoverageVersion) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.unsupportedCoverageVersion,
        field: 'coverage_version',
        message: 'coverage_version must be integer 1.',
      ),
    );
  }

  // 2. Reject unknown / forbidden confidence keys in deterministic order.
  _checkUnknownKeys(map, _kCoverageAllowedKeys, '', errors);

  // 3. Millisecond backing fields.
  final elapsedActiveMs = _parseMsField(map, 'elapsed_active_ms', errors);
  final manualPausedMs = _parseMsField(map, 'manual_paused_ms', errors);
  final supportedMovingMs = _parseMsField(map, 'supported_moving_ms', errors);
  final confirmedStationaryMs = _parseMsField(
    map,
    'confirmed_stationary_ms',
    errors,
  );
  final unknownActiveMs = _parseMsField(map, 'unknown_active_ms', errors);

  final hasValidMs =
      elapsedActiveMs != null &&
      manualPausedMs != null &&
      supportedMovingMs != null &&
      confirmedStationaryMs != null &&
      unknownActiveMs != null;

  var partitionValid = false;
  if (hasValidMs) {
    if (elapsedActiveMs == 0 &&
        (supportedMovingMs > 0 ||
            confirmedStationaryMs > 0 ||
            unknownActiveMs > 0)) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.nonzeroComponentsWhenEmpty,
          field: 'elapsed_active_ms',
          message:
              'When elapsed_active_ms is 0, supported_moving_ms, confirmed_stationary_ms, and unknown_active_ms must all be 0.',
        ),
      );
    } else {
      final sumFits =
          supportedMovingMs <= elapsedActiveMs &&
          confirmedStationaryMs <= elapsedActiveMs - supportedMovingMs &&
          unknownActiveMs ==
              elapsedActiveMs - supportedMovingMs - confirmedStationaryMs;
      if (!sumFits) {
        errors.add(
          const CoverageValidationError(
            code: CoverageErrorCode.partitionSumMismatch,
            field: 'elapsed_active_ms',
            message:
                'supported_moving_ms + confirmed_stationary_ms + unknown_active_ms must equal elapsed_active_ms exactly.',
          ),
        );
      } else {
        partitionValid = true;
      }
    }
  }

  // 4. coverage_completeness.
  CoverageCompleteness? completeness;
  if (!map.containsKey('coverage_completeness')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'coverage_completeness',
        message: 'coverage_completeness is required.',
      ),
    );
  } else {
    final parsed = CoverageCompleteness.fromWireValue(
      map['coverage_completeness'],
    );
    if (parsed == null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: 'coverage_completeness',
          message: 'Invalid coverage_completeness enum value.',
        ),
      );
    } else if (parsed == CoverageCompleteness.legacyUnspecified) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidV1LegacyState,
          field: 'coverage_completeness',
          message:
              'legacy_unspecified is invalid inside a serialized coverage_version: 1 block.',
        ),
      );
    } else {
      completeness = parsed;
      if (partitionValid) {
        final expected = deriveCoverageCompleteness(
          elapsedActiveMs: elapsedActiveMs!,
          supportedMovingMs: supportedMovingMs!,
          confirmedStationaryMs: confirmedStationaryMs!,
          unknownActiveMs: unknownActiveMs!,
        );
        if (completeness != expected) {
          errors.add(
            CoverageValidationError(
              code: CoverageErrorCode.inconsistentCoverageCompleteness,
              field: 'coverage_completeness',
              message:
                  'coverage_completeness "${completeness.wireValue}" does not match derived "${expected.wireValue}".',
            ),
          );
        }
      }
    }
  }

  // 5. moving_availability.
  MovingAvailability? movingAvailability;
  if (!map.containsKey('moving_availability')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'moving_availability',
        message: 'moving_availability is required.',
      ),
    );
  } else {
    final parsed = MovingAvailability.fromWireValue(map['moving_availability']);
    if (parsed == null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: 'moving_availability',
          message: 'Invalid moving_availability enum value.',
        ),
      );
    } else if (parsed == MovingAvailability.legacyUnspecified) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidV1LegacyState,
          field: 'moving_availability',
          message:
              'legacy_unspecified is invalid inside a serialized coverage_version: 1 block.',
        ),
      );
    } else {
      movingAvailability = parsed;
      if (partitionValid) {
        final expected = deriveMovingAvailability(
          elapsedActiveMs: elapsedActiveMs!,
          supportedMovingMs: supportedMovingMs!,
          unknownActiveMs: unknownActiveMs!,
        );
        if (movingAvailability != expected) {
          errors.add(
            CoverageValidationError(
              code: CoverageErrorCode.inconsistentMovingAvailability,
              field: 'moving_availability',
              message:
                  'moving_availability "${movingAvailability.wireValue}" does not match derived "${expected.wireValue}".',
            ),
          );
        }
      }
    }
  }

  // 6. moving_support_sources.
  List<MovingSupportSource>? movingSources;
  if (!map.containsKey('moving_support_sources')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'moving_support_sources',
        message: 'moving_support_sources is required.',
      ),
    );
  } else {
    final rawSources = map['moving_support_sources'];
    if (rawSources is! List || rawSources.isEmpty) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidMovingSupportSources,
          field: 'moving_support_sources',
          message: 'moving_support_sources must be a non-empty array.',
        ),
      );
    } else {
      final parsedList = <MovingSupportSource>[];
      final seen = <MovingSupportSource>{};
      var sourceListValid = true;
      for (var i = 0; i < rawSources.length; i++) {
        final parsed = MovingSupportSource.fromWireValue(rawSources[i]);
        if (parsed == null) {
          errors.add(
            CoverageValidationError(
              code: CoverageErrorCode.invalidEnumValue,
              field: 'moving_support_sources[$i]',
              message: 'Invalid moving_support_sources entry.',
            ),
          );
          sourceListValid = false;
        } else if (!seen.add(parsed)) {
          errors.add(
            const CoverageValidationError(
              code: CoverageErrorCode.invalidMovingSupportSources,
              field: 'moving_support_sources',
              message: 'moving_support_sources must not contain duplicates.',
            ),
          );
          sourceListValid = false;
        } else {
          parsedList.add(parsed);
        }
      }
      if (sourceListValid) {
        if (seen.contains(MovingSupportSource.none) && parsedList.length > 1) {
          errors.add(
            const CoverageValidationError(
              code: CoverageErrorCode.invalidMovingSupportSources,
              field: 'moving_support_sources',
              message:
                  '"none" cannot be combined with positive moving_support_sources.',
            ),
          );
        } else {
          movingSources = parsedList;
          if (supportedMovingMs != null) {
            final isNone =
                parsedList.length == 1 &&
                parsedList.first == MovingSupportSource.none;
            if ((supportedMovingMs > 0 && isNone) ||
                (supportedMovingMs == 0 && !isNone)) {
              errors.add(
                const CoverageValidationError(
                  code: CoverageErrorCode.inconsistentMovingSupportSources,
                  field: 'moving_support_sources',
                  message:
                      'moving_support_sources must be ["none"] iff supported_moving_ms == 0.',
                ),
              );
            }
          }
        }
      }
    }
  }

  // 7. stationary_evidence_basis.
  StationaryEvidenceBasis? stationaryBasis;
  if (!map.containsKey('stationary_evidence_basis')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'stationary_evidence_basis',
        message: 'stationary_evidence_basis is required.',
      ),
    );
  } else {
    final parsed = StationaryEvidenceBasis.fromWireValue(
      map['stationary_evidence_basis'],
    );
    if (parsed == null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: 'stationary_evidence_basis',
          message: 'Invalid stationary_evidence_basis enum value.',
        ),
      );
    } else {
      stationaryBasis = parsed;
      if (confirmedStationaryMs != null) {
        if ((confirmedStationaryMs > 0 &&
                stationaryBasis == StationaryEvidenceBasis.none) ||
            (confirmedStationaryMs == 0 &&
                stationaryBasis != StationaryEvidenceBasis.none)) {
          errors.add(
            const CoverageValidationError(
              code: CoverageErrorCode.inconsistentStationaryEvidenceBasis,
              field: 'stationary_evidence_basis',
              message:
                  'stationary_evidence_basis must be "none" iff confirmed_stationary_ms == 0.',
            ),
          );
        }
      }
    }
  }

  // 8. clock_basis.
  CoverageClockBasis? clockBasis;
  if (!map.containsKey('clock_basis')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'clock_basis',
        message: 'clock_basis is required.',
      ),
    );
  } else {
    clockBasis = _parseClockBasis(map['clock_basis'], errors);
  }

  // 9. distance_time_alignment.
  DistanceTimeAlignment? alignment;
  if (!map.containsKey('distance_time_alignment')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'distance_time_alignment',
        message: 'distance_time_alignment is required.',
      ),
    );
  } else {
    final parsed = DistanceTimeAlignment.fromWireValue(
      map['distance_time_alignment'],
    );
    if (parsed == null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: 'distance_time_alignment',
          message: 'Invalid distance_time_alignment enum value.',
        ),
      );
    } else {
      alignment = parsed;
      if (movingSources != null && supportedMovingMs != null) {
        final hasGpsTicks = movingSources.contains(
          MovingSupportSource.gpsAcceptedEdgeTicks,
        );
        final hasStepSupport =
            movingSources.contains(MovingSupportSource.nativePedometerGait) ||
            movingSources.contains(
              MovingSupportSource.oakEstimatedPositiveIntervals,
            ) ||
            movingSources.contains(
              MovingSupportSource.legacyStepTickerHeuristic,
            );
        if (alignment == DistanceTimeAlignment.alignedGpsEdges &&
            (!hasGpsTicks || supportedMovingMs == 0)) {
          errors.add(
            const CoverageValidationError(
              code: CoverageErrorCode.inconsistentDistanceTimeAlignment,
              field: 'distance_time_alignment',
              message:
                  'aligned_gps_edges requires gps_accepted_edge_ticks and supported_moving_ms > 0.',
            ),
          );
        } else if (alignment ==
                DistanceTimeAlignment.alignedSupportedStepIntervals &&
            (!hasStepSupport || supportedMovingMs == 0)) {
          errors.add(
            const CoverageValidationError(
              code: CoverageErrorCode.inconsistentDistanceTimeAlignment,
              field: 'distance_time_alignment',
              message:
                  'aligned_supported_step_intervals requires step moving support and supported_moving_ms > 0.',
            ),
          );
        }
      }
    }
  }

  // 10. metric_availability.
  CoverageMetricAvailability? metricAvailability;
  if (!map.containsKey('metric_availability')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'metric_availability',
        message: 'metric_availability is required.',
      ),
    );
  } else {
    metricAvailability = _parseMetricAvailability(
      map['metric_availability'],
      errors,
    );
  }

  // 11. Energy / weight provenance.
  double? weightKgUsed;
  var weightFieldValid = false;
  if (!map.containsKey('weight_kg_used')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'weight_kg_used',
        message: 'weight_kg_used is required (nullable).',
      ),
    );
  } else {
    final rawWeight = map['weight_kg_used'];
    if (rawWeight == null) {
      weightKgUsed = null;
      weightFieldValid = true;
    } else if (rawWeight is num &&
        rawWeight.isFinite &&
        rawWeight > 0 &&
        rawWeight <= kMeasurementMaxWeightKg) {
      weightKgUsed = rawWeight.toDouble();
      weightFieldValid = true;
    } else {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidWeightKgUsed,
          field: 'weight_kg_used',
          message:
              'weight_kg_used must be null or a positive finite number <= 500.0.',
        ),
      );
    }
  }

  WeightProvenance? weightProvenance;
  if (!map.containsKey('weight_provenance')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'weight_provenance',
        message: 'weight_provenance is required.',
      ),
    );
  } else {
    final parsed = WeightProvenance.fromWireValue(map['weight_provenance']);
    if (parsed == null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: 'weight_provenance',
          message: 'Invalid weight_provenance enum value.',
        ),
      );
    } else {
      weightProvenance = parsed;
      if (weightFieldValid) {
        final consistent = switch (weightProvenance) {
          WeightProvenance.unavailable => weightKgUsed == null,
          WeightProvenance.userProfile => weightKgUsed != null,
          WeightProvenance.defaultFallback60kg =>
            weightKgUsed == kMeasurementDefaultFallbackWeightKg,
        };
        if (!consistent) {
          errors.add(
            const CoverageValidationError(
              code: CoverageErrorCode.inconsistentWeightProvenance,
              field: 'weight_provenance',
              message:
                  'weight_provenance does not match weight_kg_used value.',
            ),
          );
        }
      }
    }
  }

  EnergyBasis? energyBasis;
  if (!map.containsKey('energy_basis')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'energy_basis',
        message: 'energy_basis is required.',
      ),
    );
  } else {
    final parsed = EnergyBasis.fromWireValue(map['energy_basis']);
    if (parsed == null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: 'energy_basis',
          message: 'Invalid energy_basis enum value.',
        ),
      );
    } else {
      energyBasis = parsed;
    }
  }

  String? metCodeUsed;
  var metCodeValid = false;
  if (!map.containsKey('met_code_used')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'met_code_used',
        message: 'met_code_used is required (nullable).',
      ),
    );
  } else {
    final rawCode = map['met_code_used'];
    if (rawCode == null) {
      metCodeUsed = null;
      metCodeValid = true;
    } else if (rawCode is String && _kCompendiumCodePattern.hasMatch(rawCode)) {
      metCodeUsed = rawCode;
      metCodeValid = true;
    } else {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidMetCodeUsed,
          field: 'met_code_used',
          message:
              'met_code_used must be null or a 5-digit Compendium code string.',
        ),
      );
    }
  }

  double? metValueUsed;
  var metValueValid = false;
  if (!map.containsKey('met_value_used')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'met_value_used',
        message: 'met_value_used is required (nullable).',
      ),
    );
  } else {
    final rawMet = map['met_value_used'];
    if (rawMet == null) {
      metValueUsed = null;
      metValueValid = true;
    } else if (rawMet is num &&
        rawMet.isFinite &&
        rawMet > 0 &&
        rawMet <= kMeasurementMaxMetValue) {
      metValueUsed = rawMet.toDouble();
      metValueValid = true;
    } else {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidMetValueUsed,
          field: 'met_value_used',
          message:
              'met_value_used must be null or a positive finite number <= 30.0.',
        ),
      );
    }
  }

  if (metCodeValid && metValueValid) {
    if ((metCodeUsed == null) != (metValueUsed == null)) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.inconsistentMetProvenance,
          field: 'met_code_used',
          message:
              'met_code_used and met_value_used must either both be null or both be present.',
        ),
      );
    } else if (energyBasis == EnergyBasis.unavailable && metCodeUsed != null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.inconsistentMetProvenance,
          field: 'energy_basis',
          message:
              'met_code_used and met_value_used must be null when energy_basis is unavailable.',
        ),
      );
    }
  }

  // 12. Optional source_generation.
  Object? sourceGeneration;
  if (map.containsKey('source_generation') &&
      map['source_generation'] != null) {
    final rawGen = map['source_generation'];
    if (rawGen is String && rawGen.trim().isNotEmpty) {
      sourceGeneration = rawGen;
    } else if (_isNonNegativeSafeInt(rawGen)) {
      sourceGeneration = rawGen;
    } else {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidSourceGeneration,
          field: 'source_generation',
          message:
              'source_generation must be null, a non-empty string, or a nonnegative safe integer.',
        ),
      );
    }
  }

  // 13. Anti-overclaiming cross-checks across alignment, availability, and energy.
  if (metricAvailability != null) {
    final unaligned =
        alignment == DistanceTimeAlignment.unalignedPartialOrAggregate ||
        alignment == DistanceTimeAlignment.notApplicable;
    final noPositiveMoving =
        movingAvailability == MovingAvailability.unavailable ||
        movingAvailability == MovingAvailability.confirmedZero ||
        movingAvailability == MovingAvailability.empty;

    if ((unaligned || noPositiveMoving) &&
        _isClaimedAvailableOrPartial(metricAvailability.movingSpeed)) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.overclaimedMetricAvailability,
          field: 'metric_availability.moving_speed',
          message:
              'moving_speed cannot be available or partial_estimate without aligned positive moving support.',
        ),
      );
    }
    if ((unaligned || noPositiveMoving) &&
        _isClaimedAvailableOrPartial(metricAvailability.movingPace)) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.overclaimedMetricAvailability,
          field: 'metric_availability.moving_pace',
          message:
              'moving_pace cannot be available or partial_estimate without aligned positive moving support.',
        ),
      );
    }

    final caloriesUnavailableByMoving =
        movingAvailability == MovingAvailability.unavailable &&
        _isClaimedAvailableOrPartial(metricAvailability.calories);
    final caloriesFullOverclaim =
        metricAvailability.calories == MetricAvailabilityStatus.available &&
        (movingAvailability == MovingAvailability.partial ||
            movingAvailability == MovingAvailability.empty ||
            alignment == DistanceTimeAlignment.unalignedPartialOrAggregate);
    if (caloriesUnavailableByMoving || caloriesFullOverclaim) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.overclaimedMetricAvailability,
          field: 'metric_availability.calories',
          message:
              'calories availability overclaims unsupported, partial, empty, or unaligned motion coverage.',
        ),
      );
    }

    if (energyBasis == EnergyBasis.unavailable &&
        _isClaimedAvailableOrPartial(metricAvailability.calories)) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.inconsistentMetProvenance,
          field: 'metric_availability.calories',
          message:
              'calories cannot be available or partial_estimate when energy_basis is unavailable.',
        ),
      );
    } else if (energyBasis == EnergyBasis.grossCompendium2024_1kcalPerKgH &&
        weightFieldValid &&
        weightKgUsed == null &&
        _isClaimedAvailableOrPartial(metricAvailability.calories)) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.inconsistentMetProvenance,
          field: 'weight_kg_used',
          message:
              'Compendium calories availability requires a non-null positive weight_kg_used.',
        ),
      );
    }
  }

  if (errors.isNotEmpty) {
    return MeasurementCoverageResolution.malformed(errors);
  }

  return MeasurementCoverageResolution.valid(
    MeasurementCoverage(
      coverageVersion: kMeasurementCoverageVersion,
      elapsedActiveMs: elapsedActiveMs!,
      manualPausedMs: manualPausedMs!,
      supportedMovingMs: supportedMovingMs!,
      confirmedStationaryMs: confirmedStationaryMs!,
      unknownActiveMs: unknownActiveMs!,
      coverageCompleteness: completeness!,
      movingAvailability: movingAvailability!,
      movingSupportSources: movingSources!,
      stationaryEvidenceBasis: stationaryBasis!,
      clockBasis: clockBasis!,
      distanceTimeAlignment: alignment!,
      metricAvailability: metricAvailability!,
      weightKgUsed: weightKgUsed,
      weightProvenance: weightProvenance!,
      energyBasis: energyBasis!,
      metCodeUsed: metCodeUsed,
      metValueUsed: metValueUsed,
      sourceGeneration: sourceGeneration,
    ),
  );
}

bool _isNonNegativeSafeInt(Object? value) =>
    value is int && value >= 0 && value <= kMeasurementMaxSafeInteger;

bool _isClaimedAvailableOrPartial(MetricAvailabilityStatus status) =>
    status == MetricAvailabilityStatus.available ||
    status == MetricAvailabilityStatus.partialEstimate;

int? _parseMsField(
  Map<String, Object?> map,
  String field,
  List<CoverageValidationError> errors,
) {
  if (!map.containsKey(field)) {
    errors.add(
      CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: field,
        message: '$field is required.',
      ),
    );
    return null;
  }
  final value = map[field];
  if (!_isNonNegativeSafeInt(value)) {
    errors.add(
      CoverageValidationError(
        code: CoverageErrorCode.invalidMsField,
        field: field,
        message: '$field must be a nonnegative safe integer.',
      ),
    );
    return null;
  }
  return value as int;
}

void _checkUnknownKeys(
  Map<String, Object?> map,
  Set<String> allowed,
  String prefix,
  List<CoverageValidationError> errors,
) {
  final unknown = <String>[
    for (final key in map.keys)
      if (!allowed.contains(key)) key,
  ]..sort();

  for (final key in unknown) {
    final path = prefix.isEmpty ? key : '$prefix.$key';
    if (key.toLowerCase().contains('confidence')) {
      errors.add(
        CoverageValidationError(
          code: CoverageErrorCode.forbiddenConfidenceField,
          field: path,
          message:
              'Invented confidence probability fields are forbidden in coverage_version: 1.',
        ),
      );
    } else {
      errors.add(
        CoverageValidationError(
          code: CoverageErrorCode.unknownField,
          field: path,
          message: 'Unknown field "$path" in coverage_version: 1.',
        ),
      );
    }
  }
}

CoverageClockBasis? _parseClockBasis(
  Object? raw,
  List<CoverageValidationError> errors,
) {
  if (raw is! Map) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.invalidClockBasis,
        field: 'clock_basis',
        message: 'clock_basis must be a JSON object.',
      ),
    );
    return null;
  }
  final map = <String, Object?>{};
  for (final entry in raw.entries) {
    if (entry.key is! String) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidClockBasis,
          field: 'clock_basis',
          message: 'clock_basis keys must be strings.',
        ),
      );
      return null;
    }
    map[entry.key as String] = entry.value;
  }

  _checkUnknownKeys(map, _kClockBasisAllowedKeys, 'clock_basis', errors);

  ElapsedClockBasis? elapsedClock;
  if (!map.containsKey('elapsed_clock')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'clock_basis.elapsed_clock',
        message: 'clock_basis.elapsed_clock is required.',
      ),
    );
  } else {
    elapsedClock = ElapsedClockBasis.fromWireValue(map['elapsed_clock']);
    if (elapsedClock == null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: 'clock_basis.elapsed_clock',
          message: 'Invalid clock_basis.elapsed_clock enum value.',
        ),
      );
    }
  }

  CaptureClockMapping? captureMapping;
  if (!map.containsKey('capture_clock_mapping')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'clock_basis.capture_clock_mapping',
        message: 'clock_basis.capture_clock_mapping is required.',
      ),
    );
  } else {
    captureMapping = CaptureClockMapping.fromWireValue(
      map['capture_clock_mapping'],
    );
    if (captureMapping == null) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: 'clock_basis.capture_clock_mapping',
          message: 'Invalid clock_basis.capture_clock_mapping enum value.',
        ),
      );
    }
  }

  bool? reversal;
  if (!map.containsKey('wall_clock_reversal_observed')) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.missingRequiredField,
        field: 'clock_basis.wall_clock_reversal_observed',
        message: 'clock_basis.wall_clock_reversal_observed is required.',
      ),
    );
  } else if (map['wall_clock_reversal_observed'] is! bool) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.invalidClockBasis,
        field: 'clock_basis.wall_clock_reversal_observed',
        message: 'clock_basis.wall_clock_reversal_observed must be a boolean.',
      ),
    );
  } else {
    reversal = map['wall_clock_reversal_observed'] as bool;
  }

  if (captureMapping != null && reversal != null) {
    final mappingSaysReversal =
        captureMapping == CaptureClockMapping.wallReversalObserved;
    if (reversal != mappingSaysReversal) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.inconsistentClockBasis,
          field: 'clock_basis',
          message:
              'wall_clock_reversal_observed must be true iff capture_clock_mapping is "wall_reversal_observed".',
        ),
      );
    }
  }

  if (elapsedClock == null || captureMapping == null || reversal == null) {
    return null;
  }
  return CoverageClockBasis(
    elapsedClock: elapsedClock,
    captureClockMapping: captureMapping,
    wallClockReversalObserved: reversal,
  );
}

CoverageMetricAvailability? _parseMetricAvailability(
  Object? raw,
  List<CoverageValidationError> errors,
) {
  if (raw is! Map) {
    errors.add(
      const CoverageValidationError(
        code: CoverageErrorCode.invalidMetricAvailability,
        field: 'metric_availability',
        message: 'metric_availability must be a JSON object.',
      ),
    );
    return null;
  }
  final map = <String, Object?>{};
  for (final entry in raw.entries) {
    if (entry.key is! String) {
      errors.add(
        const CoverageValidationError(
          code: CoverageErrorCode.invalidMetricAvailability,
          field: 'metric_availability',
          message: 'metric_availability keys must be strings.',
        ),
      );
      return null;
    }
    map[entry.key as String] = entry.value;
  }

  _checkUnknownKeys(
    map,
    _kMetricAvailabilityAllowedKeys,
    'metric_availability',
    errors,
  );

  MetricAvailabilityStatus? parseMetric(String key) {
    final path = 'metric_availability.$key';
    if (!map.containsKey(key)) {
      errors.add(
        CoverageValidationError(
          code: CoverageErrorCode.missingRequiredField,
          field: path,
          message: '$path is required.',
        ),
      );
      return null;
    }
    final status = MetricAvailabilityStatus.fromWireValue(map[key]);
    if (status == null) {
      errors.add(
        CoverageValidationError(
          code: CoverageErrorCode.invalidEnumValue,
          field: path,
          message: 'Invalid $path enum value.',
        ),
      );
      return null;
    }
    return status;
  }

  final distance = parseMetric('distance');
  final avgSpeed = parseMetric('avg_speed');
  final avgPace = parseMetric('avg_pace');
  final movingSpeed = parseMetric('moving_speed');
  final movingPace = parseMetric('moving_pace');
  final cadence = parseMetric('cadence');
  final calories = parseMetric('calories');
  final maxSpeed = parseMetric('max_speed');

  if (distance == null ||
      avgSpeed == null ||
      avgPace == null ||
      movingSpeed == null ||
      movingPace == null ||
      cadence == null ||
      calories == null ||
      maxSpeed == null) {
    return null;
  }

  return CoverageMetricAvailability(
    distance: distance,
    avgSpeed: avgSpeed,
    avgPace: avgPace,
    movingSpeed: movingSpeed,
    movingPace: movingPace,
    cadence: cadence,
    calories: calories,
    maxSpeed: maxSpeed,
  );
}
