import 'dart:convert';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('indoor running with native pedometer distance persists source audit', () {
    final result = const WorkoutSessionFinalizer().finalize(
      state: WorkoutSessionState(
        status: RecordingState.stopping,
        activityType: 'Running',
        trackingMode: 'indoor',
        recordingSource: 'step_fallback',
        distanceMeters: 250,
        stepDistanceMeters: 250,
        stepLengthSource: 'apple_cmpedometer_distance',
        stepCount: 200,
        xuDetectedSteps: 200,
        durationSeconds: 90,
        movingTimeSeconds: 85,
      ),
      userId: 'test',
      finishedAt: DateTime.utc(2026, 11, 18),
      caloriesBurned: 0,
      trackingEngine: const WorkoutTrackingEngine(),
      rawGpsPositions: const [],
      filteredRouteSegments: const [],
    );
    final audit = jsonDecode(result.session.routeMatchMetricsJson);
    expect(result.session.distanceKm, closeTo(.25, 1e-9));
    expect(audit['step_length_source'], 'apple_cmpedometer_distance');
    expect(audit['xu_detected_step_count'], 200);
    expect(audit['oxford_detected_step_count'], 0);
    expect(audit['distance_selection_policy'], 'live_step_distance_only');
  });

  test('indoor running without native distance marks distance unavailable', () {
    final result = const WorkoutSessionFinalizer().finalize(
      state: WorkoutSessionState(
        status: RecordingState.stopping,
        activityType: 'Running',
        trackingMode: 'indoor',
        recordingSource: 'step_fallback',
        distanceMeters: 0,
        stepDistanceMeters: 0,
        stepLengthSource: 'unavailable',
        hasUnavailableStepDistance: true,
        stepCount: 200,
        durationSeconds: 90,
        movingTimeSeconds: 85,
      ),
      userId: 'test',
      finishedAt: DateTime.utc(2026, 11, 18),
      caloriesBurned: 0,
      trackingEngine: const WorkoutTrackingEngine(),
      rawGpsPositions: const [],
      filteredRouteSegments: const [],
    );
    final audit = jsonDecode(result.session.routeMatchMetricsJson);
    expect(result.session.distanceKm, 0.0);
    expect(result.session.steps, 200);
    expect(audit['step_length_source'], 'unavailable');
    expect(audit['step_distance_unavailable'], isTrue);
    expect(audit['distance_selection_policy'], 'step_distance_unavailable');
  });
}
