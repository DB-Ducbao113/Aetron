import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_athlete_profile.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> audit(
    String activity,
    Map<String, double>? distanceSources,
  ) {
    final result = const WorkoutSessionFinalizer().finalize(
      state: WorkoutSessionState(
        status: RecordingState.stopping,
        activityType: activity,
        trackingMode: 'indoor',
        recordingSource: 'step_fallback',
        distanceMeters: 20,
        stepDistanceMeters: 20,
        stepCount: 20,
        adaptiveStepCount: 20,
        durationSeconds: 20,
        movingTimeSeconds: 20,
      ),
      userId: 'test',
      finishedAt: DateTime.utc(2026, 12, 11),
      caloriesBurned: 0,
      fallbackStrideLengthMeters: 0,
      trackingEngine: const WorkoutTrackingEngine(),
      rawGpsPositions: const [],
      filteredRouteSegments: const [],
      motionDistanceSources: distanceSources,
    );
    return jsonDecode(result.session.routeMatchMetricsJson)
        as Map<String, dynamic>;
  }

  test('Record Walking uses Pratama profile height and explicit category', () {
    final athlete = RecordAthleteProfile();
    expect(
      athlete.pedestrianStepMetres(activityType: 'Walking', cadenceSpm: 120),
      isNull,
    );
    athlete.update(heightCm: 170, gender: 'male');
    expect(
      athlete.pedestrianStepMetres(activityType: 'Walking', cadenceSpm: 90),
      closeTo(0.7055, 1e-12),
    );
    athlete.update(gender: 'female');
    expect(
      athlete.pedestrianStepMetres(activityType: 'Walking', cadenceSpm: 140),
      closeTo(0.7021, 1e-12),
    );
    expect(
      RecordAthleteProfile.startupStrideLength(
        activityType: 'Running',
        heightCm: 170,
        gender: 'female',
      ),
      0,
    );
    expect(
      athlete.pedestrianStepMetres(activityType: 'Cycling', cadenceSpm: 120),
      isNull,
    );
  });

  test('Running uses personal calibration first, then supported RBDS fit', () {
    final athlete = RecordAthleteProfile()
      ..update(heightCm: 175, gender: 'male');
    final modeled = athlete.pedestrianStepMetres(
      activityType: 'Running',
      cadenceSpm: 180,
    );
    expect(modeled, isNotNull);
    expect(
      athlete.pedestrianStepMetres(
        activityType: 'Running',
        cadenceSpm: 180,
        calibratedRunningMetres: 1.15,
      ),
      1.15,
    );
    expect(
      athlete.pedestrianStepMetres(activityType: 'Running', cadenceSpm: 142),
      isNull,
    );
  });

  test('Walking attribution requires credited Pratama population distance', () {
    expect(
      audit('Walking', {
        'android_pratama_population_estimate': 20,
      })['step_length_model'],
      'pratama2012_height_ratio',
    );
    expect(
      audit('Walking', {
        'ios_core_motion_device_estimate': 20,
      }).containsKey('step_length_model'),
      isFalse,
    );
    expect(audit('Walking', null).containsKey('step_length_model'), isFalse);
    expect(
      audit('Walking', {
        'ios_core_motion_device_estimate': 10,
        'ios_pratama_population_estimate': 10,
      })['step_length_model'],
      'pratama2012_height_ratio',
    );
  });

  test('Running model, calibration, native-only and mixed provenance', () {
    expect(
      audit('Running', {
        'android_rbds_height_cadence_running_development_estimate': 20,
      })['step_length_model'],
      'renaudin2012_rbds_fit',
    );
    expect(
      audit('Running', {
        'android_personally_calibrated_running_estimate': 20,
      })['step_length_model'],
      'personally_calibrated_running',
    );
    expect(
      audit('Running', {
        'ios_core_motion_device_estimate': 20,
      }).containsKey('step_length_model'),
      isFalse,
    );
    final mixed = audit('Running', {
      'android_rbds_height_cadence_running_development_estimate': 10,
      'android_personally_calibrated_running_estimate': 10,
    });
    expect(mixed.containsKey('step_length_model'), isFalse);
    expect(mixed['step_distance_sources_m'], hasLength(2));
  });

  test('No model label from unsupported activity, zero or unknown sources', () {
    expect(
      audit('Cycling', {
        'android_pratama_population_estimate': 20,
      }).containsKey('step_length_model'),
      isFalse,
    );
    expect(
      audit('Walking', {
        'android_pratama_population_estimate': 0,
      }).containsKey('step_length_model'),
      isFalse,
    );
    expect(
      audit('Walking', {'unknown_source': 20}).containsKey('step_length_model'),
      isFalse,
    );
  });
}
