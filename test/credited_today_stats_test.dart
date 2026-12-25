import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedWorkouts extends WorkoutList {
  _FixedWorkouts(this.workouts);

  final List<WorkoutSession> workouts;

  @override
  Future<List<WorkoutSession>> build() async => workouts;
}

void main() {
  test(
    'TodayStats counts bound metrics without unverified recorded totals',
    () async {
      final now = DateTime.now();
      WorkoutSession saved({
        required String id,
        required double distanceKm,
        required int durationSec,
        required int steps,
        required double caloriesKcal,
        required String metadata,
      }) => WorkoutSession(
        id: id,
        userId: 'today-owner',
        activityType: 'running',
        startedAt: now,
        endedAt: now.add(Duration(seconds: durationSec)),
        createdAt: now,
        durationSec: durationSec,
        distanceKm: distanceKm,
        steps: steps,
        avgSpeedKmh: 200,
        caloriesKcal: caloriesKcal,
        mode: 'outdoor',
        routeMatchMetricsJson: metadata,
      );

      final verified = saved(
        id: 'verified',
        distanceKm: 5,
        durationSec: 1800,
        steps: 10000,
        caloriesKcal: 900,
        metadata: jsonEncode({
          'achievement_eligibility': {
            'version': 1,
            'authority': 'server',
            'status': 'valid',
            'evidence': {
              'credit_contract': {
                'version': 1,
                'distance': true,
                'duration': true,
                'steps': false,
                'calories': false,
                'workout': true,
                'personal_records': false,
                'distance_km': 5,
                'duration_sec': 1800,
                'steps_count': null,
                'calories_kcal': null,
              },
            },
          },
        }),
      );
      final unverified = saved(
        id: 'unverified',
        distanceKm: 900,
        durationSec: 36000,
        steps: 100000,
        caloriesKcal: 100000,
        metadata: jsonEncode({
          'achievement_eligibility': {
            'version': 1,
            'authority': 'server',
            'status': 'unverified',
          },
        }),
      );
      final container = ProviderContainer(
        overrides: [
          workoutListProvider.overrideWith(
            () => _FixedWorkouts([verified, unverified]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(workoutListProvider.future);

      final stats = container.read(todayStatsProvider);
      expect(stats.distanceKm, 5);
      expect(stats.durationSec, 1800);
      expect(stats.steps, 0);
      expect(stats.caloriesKcal, 0);
      expect(stats.workoutCount, 1);
      expect(verified.distanceKm, 5);
      expect(unverified.distanceKm, 900);
    },
  );
}
