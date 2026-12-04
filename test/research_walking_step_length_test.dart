import 'dart:convert';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_walking_step_length.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Pratama Eq. (3) returns metres per individual step by sex and height', () {
    expect(
      ResearchWalkingStepLength.estimateHeightPriorMeters(
        heightMeters: 1.75,
        profileGroup: 'male',
      ),
      closeTo(0.72625, 1e-12),
    );
    expect(
      ResearchWalkingStepLength.estimateHeightPriorMeters(
        heightMeters: 1.75,
        profileGroup: 'female',
      ),
      closeTo(0.72275, 1e-12),
    );
  });

  test('missing, non-finite, non-positive or unknown group inputs return null', () {
    for (final (heightMeters, group) in [
      (0.0, 'male'),
      (-1.75, 'male'),
      (double.nan, 'male'),
      (double.infinity, 'female'),
      (1.75, 'other'),
      (1.75, ''),
    ]) {
      expect(
        ResearchWalkingStepLength.estimateHeightPriorMeters(
          heightMeters: heightMeters,
          profileGroup: group,
        ),
        isNull,
      );
    }
  });

  test('step contribution sums individual steps without doubling distance', () {
    final length = ResearchWalkingStepLength.estimateHeightPriorMeters(
      heightMeters: 1.75,
      profileGroup: 'male',
    )!;
    final c = const WorkoutTrackingEngine().computeIndoorStepContribution(
      stepDelta: 6,
      strideLengthMeters: length,
      now: DateTime.utc(2026, 1, 1, 0, 0, 3),
      lastStepTime: DateTime.utc(2026, 1, 1),
    );
    expect(c.addedDistanceMeters, closeTo(length * 6, 1e-9));
    expect(c.instantSpeedKmh, closeTo(length * 2 * 3.6, 1e-9));
  });
  test(
    'indoor session preserves step distance and source audit',
    () {
      final state = WorkoutSessionState(
        status: RecordingState.stopping,
        activityType: 'Walking',
        trackingMode: 'indoor',
        recordingSource: 'step_fallback',
        distanceMeters: 145.25,
        stepDistanceMeters: 145.25,
        stepLengthSource: 'pratama_2012_eq3',
        stepCount: 200,
        durationSeconds: 120,
        movingTimeSeconds: 110,
      );
      final result = const WorkoutSessionFinalizer().finalize(
        state: state,
        userId: 'test',
        finishedAt: DateTime.utc(2026, 11, 18),
        caloriesBurned: 0,
        trackingEngine: const WorkoutTrackingEngine(),
        rawGpsPositions: const [],
        filteredRouteSegments: const [],
      );
      expect(result.session.distanceKm, closeTo(.14525, 1e-9));
      final audit = jsonDecode(result.session.routeMatchMetricsJson);
      expect(audit['step_length_source'], 'pratama_2012_eq3');
      expect(
        audit['distance_selection_policy'],
        'live_step_distance_only',
      );
    },
  );
}
