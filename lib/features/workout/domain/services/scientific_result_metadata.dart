import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';

/// Local-only raw activity inputs; excluded from cloud/field-client projection.
const kPlatformMotionActivityKey = 'platform_motion_activity';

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

  static String fromRemote(Map<String, dynamic> row) {
    final server = decode(row['route_match_metrics_json']);
    final client = decode(row['client_research_result_json']);
    if (client['version'] == 1) {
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
          'audit',
          kMeasurementCoverageKey,
        ])
          if (client.containsKey(key)) key: client[key],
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
    if (data.containsKey(kMeasurementCoverageKey)) {
      return extractMeasurementCoverage(
        data,
        storedDurationSec: storedDurationSec,
        storedMovingTimeSec: storedMovingTimeSec,
        activityType: activityType,
      );
    }
    final summary = data['client_research_summary'];
    if (summary is Map && summary.containsKey(kMeasurementCoverageKey)) {
      return extractMeasurementCoverage(
        summary,
        storedDurationSec: storedDurationSec,
        storedMovingTimeSec: storedMovingTimeSec,
        activityType: activityType,
      );
    }
    return extractMeasurementCoverage(
      data.isEmpty ? null : data,
      storedDurationSec: storedDurationSec,
      storedMovingTimeSec: storedMovingTimeSec,
      activityType: activityType,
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

  /// The raw platform timeline stays on this device, including nested cache
  /// summaries. Other audit values preserve their existing wire meaning.
  static Map<String, dynamic> withoutLocalEvidence(Map<String, dynamic> data) {
    Object? project(Object? value) {
      if (value is Map) {
        return <String, dynamic>{
          for (final entry in value.entries)
            if (entry.key != kPlatformMotionActivityKey)
              entry.key as String: project(entry.value),
        };
      }
      if (value is List) return value.map(project).toList();
      return value;
    }

    return project(data) as Map<String, dynamic>;
  }

  static String mergeCache(String local, String remote) {
    final previous = decode(local);
    final next = decode(remote);
    if (next.isEmpty) return local;
    if (previous.containsKey(kPlatformMotionActivityKey)) {
      next[kPlatformMotionActivityKey] = previous[kPlatformMotionActivityKey];
    } else {
      next.remove(kPlatformMotionActivityKey);
    }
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
      );

  int get elapsedActiveMs =>
      measurementCoverage.coverage?.elapsedActiveMs ??
      durationSec * Duration.millisecondsPerSecond;

  double? get displayCaloriesKcal {
    final result = measurementCoverage;
    final availability = result.coverage?.metricAvailability.calories;
    if (result.isMalformed ||
        availability == MetricAvailabilityStatus.unavailable ||
        availability == MetricAvailabilityStatus.notApplicable ||
        !caloriesKcal.isFinite ||
        caloriesKcal < 0) {
      return null;
    }
    return caloriesKcal;
  }

  /// Canonical official workout distance displayed consistently across all screens.
  ///
  /// Raw audit [WorkoutGpsAnalysis.validDistanceKm] must never silently override
  /// canonical [distanceKm].
  double get displayDistanceKm => distanceKm;

  /// Explicitly labeled raw GPS audit distance, kept strictly separate from
  /// canonical [distanceKm] / [displayDistanceKm].
  double? get auditValidDistanceKm =>
      gpsAnalysis.validDistanceKm > 0 ? gpsAnalysis.validDistanceKm : null;
}
