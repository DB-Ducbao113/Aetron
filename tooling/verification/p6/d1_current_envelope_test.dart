import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('current uploader uses outer v1 with or without nested coverage', () {
    final start = DateTime.utc(2026, 12, 1);
    const audit = <String, Object>{
      'scientific_result_version': 1,
      'distance_selection_policy': 'live_step_distance_only ',
      'step_distance_m': 6.0,
      'gps_live_distance_m': 0.0,
      'raw_gps_fix_count': 0,
    };
    const coverage = <String, Object?>{
      'coverage_version': 1,
      'elapsed_active_ms': 6000,
      'manual_paused_ms': 0,
      'supported_moving_ms': 3000,
      'confirmed_stationary_ms': 0,
      'unknown_active_ms': 3000,
      'coverage_completeness': 'partial',
      'moving_availability': 'partial',
      'moving_support_sources': ['oak_estimated_positive_intervals'],
      'stationary_evidence_basis': 'none',
      'clock_basis': {
        'elapsed_clock': 'monotonic_stopwatch',
        'capture_clock_mapping': 'compatible_utc_wall',
        'wall_clock_reversal_observed': false,
      },
      'distance_time_alignment': 'aligned_supported_step_intervals',
      'metric_availability': {
        'distance': 'available',
        'avg_speed': 'available',
        'avg_pace': 'available',
        'moving_speed': 'unavailable',
        'moving_pace': 'unavailable',
        'cadence': 'unavailable',
        'calories': 'unavailable',
        'max_speed': 'unavailable',
      },
      'weight_kg_used': null,
      'weight_provenance': 'unavailable',
      'energy_basis': 'unavailable',
      'met_code_used': null,
      'met_value_used': null,
      'source_generation': 'walking-epoch-A',
    };
    final session = WorkoutSession(
      id: 'synthetic-envelope',
      userId: 'synthetic-owner',
      activityType: 'Walking',
      startedAt: start,
      endedAt: start.add(const Duration(seconds: 6)),
      createdAt: start,
      durationSec: 6,
      movingTimeSec: 3,
      distanceKm: 0.006,
      steps: 4,
      avgSpeedKmh: 3.6,
      caloriesKcal: 0,
      mode: 'indoor',
    );
    final modern = WorkoutRemoteDataSource.buildResearchResult(
      session.copyWith(
        routeMatchMetricsJson: jsonEncode({...audit, 'coverage': coverage}),
      ),
    )!;
    final noCoverage = WorkoutRemoteDataSource.buildResearchResult(
      session.copyWith(routeMatchMetricsJson: jsonEncode(audit)),
    )!;

    expect(modern['version'], 1);
    expect(noCoverage['version'], 1);
    expect(modern['coverage'], coverage);
    expect((modern['audit'] as Map)['coverage'], coverage);
    expect(noCoverage.containsKey('coverage'), isFalse);
    expect((noCoverage['audit'] as Map).containsKey('coverage'), isFalse);

    final stripped = {
      ...modern,
      'audit': {...modern['audit'] as Map}..remove('coverage'),
    }..remove('coverage');
    expect(stripped, noCoverage);

    final output = Platform.environment['AETRON_D1_CURRENT_ENVELOPE'];
    if (output != null) {
      File(
        output,
      ).writeAsStringSync(jsonEncode({'modern': modern, 'stripped': stripped}));
    }
  });
}
