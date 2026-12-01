import 'dart:convert';

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  final epoch = DateTime.utc(2026, 1, 1);
  final profile = UserProfile(
    id: 'synthetic',
    userId: 'synthetic',
    weightKg: 70,
    heightCm: 174,
    gender: 'male',
    createdAt: epoch,
    updatedAt: epoch,
  );
  final raw = Position(
    latitude: 10,
    longitude: 106,
    timestamp: epoch,
    accuracy: 5,
    altitude: 10,
    altitudeAccuracy: 1,
    heading: 0,
    headingAccuracy: 1,
    speed: 2,
    speedAccuracy: 0.2,
  );
  const duration = 3600;
  const moving = 1800;
  const throughFinalizer = WorkoutSessionFinalizer();
  // Expected results are derived from the fixed published rows 17190, 12070,
  // 01050 and the exact mile conversion, independently of the app lookup.
  for (final (mode, meters, gross) in [
    ('Walking', 2414.016, 133),
    ('Running', 5632.704, 385),
    ('Cycling', 13679.424, 420),
  ]) {
    test('M1-$mode retains independently derived terminal gross energy', () {
      final terminal = WorkoutMetricsCalculator.computeCaloriesKcal(
        profile: profile,
        activityType: mode,
        distanceMeters: meters,
        durationSec: duration,
        movingDurationSec: moving,
      );
      expect(terminal, gross);
      final result = throughFinalizer.finalize(
        state: WorkoutSessionState(
          status: RecordingState.finished,
          activityType: mode,
          trackingMode: 'outdoor',
          durationSeconds: duration,
          movingTimeSeconds: moving,
          distanceMeters: meters,
          gpsDistanceMeters: meters,
          caloriesBurned: 17,
          startedAt: epoch,
        ),
        userId: profile.userId,
        finishedAt: epoch.add(const Duration(seconds: duration)),
        caloriesBurned: gross,
        userProfile: profile,
        fallbackStrideLengthMeters: 0.75,
        trackingEngine: const WorkoutTrackingEngine(),
        rawGpsPositions: [raw],
        filteredRouteSegments: [],
        enableTrajectoryPreprocessing: false,
        enableTrajectoryReconstruction: false,
      );
      final metadata = jsonDecode(result.session.routeMatchMetricsJson) as Map;
      expect(metadata['distance_selection_policy'], 'recorded_gps_distance');
      expect(result.session.distanceKm, closeTo(meters / 1000, 1e-9));
      expect(result.session.avgSpeedKmh, closeTo(meters / 1000, 1e-9));
      expect(result.session.movingTimeSec, moving);
      expect(
        result.session.caloriesKcal,
        gross,
        reason:
            'published policy gross result must replace stale live snapshot',
      );
    });
  }
}
