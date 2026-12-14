import 'dart:convert';

import 'capture_calorie_evidence.dart';

import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';

/// Keeps client research evidence separate from server validation. The full
/// original geometry stays in the cloud client_research_result_json archive;
/// cached metadata intentionally contains only its metrics and audit.
class ScientificResultMetadata {
  const ScientificResultMetadata._();

  static Map<String, dynamic> decode(Object? value) {
    try {
      final data = value is String ? jsonDecode(value) : value;
      return data is Map<String, dynamic>
          ? Map<String, dynamic>.from(data)
          : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  static double? validatedMetric(Object? metadata, String key) {
    final data = decode(metadata);
    final summary = data['client_research_summary'];
    final audit = summary is Map ? summary['audit'] : null;
    final value = data[key] ?? (audit is Map ? audit[key] : null);
    return value is num && value.isFinite && value > 0
        ? value.toDouble()
        : null;
  }

  static double? supportedCadence(Object? metadata) {
    final data = decode(metadata);
    final summary = data['client_research_summary'];
    final audit = summary is Map ? summary['audit'] : null;
    final motion =
        data['motion_validation'] ??
        (audit is Map ? audit['motion_validation'] : null);
    final value = motion is Map ? motion['supported_cadence_spm'] : null;
    return value is num && value.isFinite && value > 0
        ? value.toDouble()
        : null;
  }

  /// Observed native step deltas before motion corroboration; diagnostic only.
  static int? observedSensorSteps(Object? metadata) {
    final data = decode(metadata);
    final summary = data['client_research_summary'];
    final audit = summary is Map ? summary['audit'] : null;
    final motion =
        data['motion_validation'] ??
        (audit is Map ? audit['motion_validation'] : null);
    if (motion is! Map) return null;
    final counts = [
      motion['accepted_steps'],
      motion['rejected_steps'],
      motion['uncertain_steps'],
    ];
    if (counts.any((count) => count is! int || count < 0)) return null;
    return (counts[0] as int) + (counts[1] as int) + (counts[2] as int);
  }

  static String fromRemote(Map<String, dynamic> row) {
    final server = decode(row['route_match_metrics_json']);
    // Route metadata is client-writable during recording. It must never serve
    // as an authoritative eligibility verdict when the dedicated server column
    // is missing (for example, before the migration is deployed).
    server.remove('achievement_eligibility');
    final eligibilityStatus = row['achievement_eligibility_status'];
    if (eligibilityStatus is String) {
      server['achievement_eligibility'] = {
        'version': row['achievement_eligibility_version'],
        'status': eligibilityStatus,
        'authority': 'server',
        'reasons': row['achievement_eligibility_reasons'],
        'evidence': row['achievement_eligibility_evidence'],
        'decided_at': row['achievement_eligibility_decided_at'],
      };
    } else {
      // An older or incompatible backend cannot identify new vs grandfathered
      // sessions. Only the migrated server may issue explicit legacy credit.
      server['achievement_eligibility'] = {
        'version': 1,
        'status': 'pending',
        'authority': 'client',
      };
    }
    final client = decode(row['client_research_result_json']);
    if (client['version'] == 1) {
      final clientAudit = decode(client['audit']);
      clientAudit.remove('achievement_eligibility');
      server['client_research_summary'] = {
        for (final key in [
          'version',
          'session_id',
          'activity_type',
          'mode',
          'distance_km',
          'duration_sec',
          'moving_time_sec',
          'steps',
          'avg_speed_kmh',
          'calories_kcal',
          'reconstruction_status',
          kMeasurementCoverageKey,
        ])
          if (client.containsKey(key)) key: client[key],
        if (client.containsKey('audit')) 'audit': clientAudit,
      };
      server['scientific_server_processing_status'] = row['processing_status'];
    }
    if (_isMovementRejection(server['workout_validity_reason'])) {
      final version = row['metrics_version'];
      if (row['processing_status'] == 'client_finalized' &&
          version is num &&
          version >= 2) {
        server['scientific_server_processing_status'] = 'client_finalized';
      } else {
        server.remove('workout_validity_reason');
      }
    }
    return jsonEncode(server);
  }

  /// Resolves the nested `coverage` block from `route_match_metrics_json`
  /// (checking top-level first, then `client_research_summary.coverage`).
  ///
  /// Legacy rows lacking any `coverage` block resolve to
  /// [CoverageResolutionStatus.legacyAbsent] (`legacy_unspecified`); malformed
  /// payloads fail closed to [CoverageResolutionStatus.malformed].
  static MeasurementCoverageResolution resolveCoverage(
    Object? metadata, {
    int? storedDurationSec,
    int? storedMovingTimeSec,
    String? activityType,
    double? canonicalDistanceKm,
  }) {
    final data = decode(metadata);
    if (data['client_coverage_status'] == 'malformed') {
      return MeasurementCoverageResolution.malformed([
        for (final code in switch (data['client_coverage_errors']) {
          List codes => codes,
          _ => const [],
        })
          if (code is String)
            CoverageValidationError(
              code: code,
              field: kMeasurementCoverageKey,
              message: 'Worker rejected the client coverage.',
            ),
      ]);
    }
    final summary = data['client_research_summary'];
    final audit = summary is Map && summary['audit'] is Map
        ? summary['audit'] as Map
        : data;
    final source = data.containsKey(kMeasurementCoverageKey)
        ? data
        : summary is Map && summary.containsKey(kMeasurementCoverageKey)
        ? summary
        : data.isEmpty
        ? null
        : data;
    final result = extractMeasurementCoverage(
      source,
      storedDurationSec: storedDurationSec,
      storedMovingTimeSec: storedMovingTimeSec,
      activityType: activityType,
    );
    final summaryDistance = summary is Map ? summary['distance_km'] : null;
    final distance =
        canonicalDistanceKm ??
        (summaryDistance is num ? summaryDistance.toDouble() : null);
    if (captureCalorieEvidenceValid(data, result.coverage, distance) &&
        captureCalorieEvidenceValid(audit, result.coverage, distance)) {
      return result;
    }
    final c = result.coverage;
    if (c == null) return result;
    final m = c.metricAvailability;
    return MeasurementCoverageResolution.valid(
      MeasurementCoverage(
        coverageVersion: c.coverageVersion,
        elapsedActiveMs: c.elapsedActiveMs,
        manualPausedMs: c.manualPausedMs,
        supportedMovingMs: c.supportedMovingMs,
        confirmedStationaryMs: c.confirmedStationaryMs,
        unknownActiveMs: c.unknownActiveMs,
        coverageCompleteness: c.coverageCompleteness,
        movingAvailability: c.movingAvailability,
        movingSupportSources: c.movingSupportSources,
        stationaryEvidenceBasis: c.stationaryEvidenceBasis,
        clockBasis: c.clockBasis,
        distanceTimeAlignment: c.distanceTimeAlignment,
        metricAvailability: CoverageMetricAvailability(
          distance: m.distance,
          avgSpeed: m.avgSpeed,
          avgPace: m.avgPace,
          movingSpeed: m.movingSpeed,
          movingPace: m.movingPace,
          cadence: m.cadence,
          calories: MetricAvailabilityStatus.unavailable,
          maxSpeed: m.maxSpeed,
        ),
        weightKgUsed: c.weightKgUsed,
        weightProvenance: c.weightProvenance,
        energyBasis: c.energyBasis,
        metCodeUsed: c.metCodeUsed,
        metValueUsed: c.metValueUsed,
        sourceGeneration: c.sourceGeneration,
      ),
    );
  }

  /// A finalized server verdict is authoritative over the cached route.
  /// Pending rows preserve the local evidence.
  static bool hasFinalServerVerdict(Object? metadata) {
    final data = decode(metadata);
    return data['scientific_server_processing_status'] == 'client_finalized' &&
        (data['client_scientific_reconciliation'] is Map ||
            _hasMovementRejection(data));
  }

  static String? movementRejectionReason(Object? metadata) {
    final data = decode(metadata);
    return _hasMovementRejection(data)
        ? data['workout_validity_reason'] as String
        : null;
  }

  static bool _hasMovementRejection(Map<String, dynamic> data) =>
      data['scientific_server_processing_status'] == 'client_finalized' &&
      data['workout_validity_status'] == 'unverified' &&
      _isMovementRejection(data['workout_validity_reason']);

  static bool _isMovementRejection(Object? reason) =>
      reason == 'stationary_gps' || reason == 'gps_displacement_unconfirmed';

  static bool hasResearchSummary(Object? metadata) =>
      decode(metadata)['client_research_summary'] is Map;

  static bool usesRecordedGpsDistance(Object? metadata) {
    final data = decode(metadata);
    final summary = data['client_research_summary'];
    final audit = summary is Map ? summary['audit'] : null;
    return data['distance_selection_policy'] == kRecordedGpsDistancePolicy ||
        (audit is Map &&
            audit['distance_selection_policy'] == kRecordedGpsDistancePolicy);
  }

  static String mergeCache(String local, String remote) {
    final previous = decode(local);
    final next = decode(remote);
    if (next.isEmpty) return local;
    if (previous['client_research_summary'] is Map &&
        !next.containsKey('client_research_summary')) {
      next['client_research_summary'] = previous['client_research_summary'];
    } else if (previous['scientific_result_version'] == 1 &&
        !next.containsKey('client_research_summary')) {
      // Legacy/pending server row: never discard the local research audit.
      next['client_research_summary'] = {'version': 1, 'audit': previous};
    }
    return jsonEncode(next);
  }
}

extension WorkoutDistanceDisplay on WorkoutSession {
  MeasurementCoverageResolution get measurementCoverage =>
      ScientificResultMetadata.resolveCoverage(
        routeMatchMetricsJson,
        storedDurationSec: durationSec,
        storedMovingTimeSec: movingTimeSec,
        activityType: activityType,
        canonicalDistanceKm: distanceKm,
      );

  int get elapsedActiveMs =>
      measurementCoverage.coverage?.elapsedActiveMs ??
      durationSec * Duration.millisecondsPerSecond;

  double? get displayCaloriesKcal {
    final result = measurementCoverage;
    final availability = result.coverage?.metricAvailability.calories;
    final data = ScientificResultMetadata.decode(routeMatchMetricsJson);
    final summary = data['client_research_summary'];
    final audit = summary is Map && summary['audit'] is Map
        ? summary['audit'] as Map
        : data;
    if (!captureCalorieEvidenceValid(data, result.coverage, distanceKm) ||
        !captureCalorieEvidenceValid(audit, result.coverage, distanceKm) ||
        result.isMalformed ||
        availability == MetricAvailabilityStatus.unavailable ||
        availability == MetricAvailabilityStatus.notApplicable ||
        !caloriesKcal.isFinite ||
        caloriesKcal < 0) {
      return null;
    }
    return caloriesKcal;
  }

  /// Recorded canonical workout distance displayed consistently in history,
  /// summary and detail views. This getter does not authorize fitness credit:
  /// goals, analytics, achievements and PRs must first filter with
  /// WorkoutEligibility.credited(metric: FitnessCreditMetric.distance).
  ///
  /// Raw audit [WorkoutGpsAnalysis.validDistanceKm] must never silently override
  /// canonical [distanceKm].
  double get displayDistanceKm => distanceKm;

  /// Explicitly labeled raw GPS audit distance, kept strictly separate from
  /// canonical [distanceKm] / [displayDistanceKm].
  double? get auditValidDistanceKm =>
      gpsAnalysis.validDistanceKm > 0 ? gpsAnalysis.validDistanceKm : null;
}
