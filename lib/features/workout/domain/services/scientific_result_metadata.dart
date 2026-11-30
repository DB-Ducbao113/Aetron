import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';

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
  double get displayDistanceKm {
    final auditDistance = gpsAnalysis.validDistanceKm;
    if (auditDistance > 0 &&
        !ScientificResultMetadata.usesRecordedGpsDistance(routeMatchMetricsJson)) {
      return auditDistance;
    }
    return distanceKm;
  }
}
