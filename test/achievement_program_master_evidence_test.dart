import 'package:fitness_exercise_application/features/profile/domain/services/achievement_evaluator.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutSession _outdoorWorkout({
  required String id,
  List<WorkoutLapSplit> splits = const [],
  WorkoutGpsAnalysis gpsAnalysis = const WorkoutGpsAnalysis(),
  String routeMatchMetricsJson =
      '{"achievement_eligibility":{"version":1,"authority":"server","status":"legacy"}}',
}) {
  // Midday local time avoids unrelated dawn/night badge rules in this oracle.
  final started = DateTime(2026, 12, 6, 12);
  return WorkoutSession(
    id: id,
    userId: 'test-user',
    activityType: 'running',
    startedAt: started,
    endedAt: started.add(const Duration(minutes: 15)),
    durationSec: 900,
    distanceKm: 1.5,
    steps: 1500,
    avgSpeedKmh: 6,
    caloriesKcal: 75,
    mode: 'outdoor',
    createdAt: started,
    lapSplits: splits,
    gpsAnalysis: gpsAnalysis,
    routeMatchMetricsJson: routeMatchMetricsJson,
  );
}

void main() {
  group('Program Master requires persisted program-completion evidence', () {
    final ordinarySplit = WorkoutLapSplit(
      index: 1,
      distanceKm: 1.0,
      durationSeconds: 600,
      paceMinPerKm: 10.0,
    );

    test('ordinary outdoor lap splits and GPS analysis cannot unlock it', () {
      final workout = _outdoorWorkout(
        id: 'outdoor-with-splits-and-gps',
        splits: [ordinarySplit],
        gpsAnalysis: const WorkoutGpsAnalysis(validDistanceKm: 1.5),
      );
      final badges = AchievementEvaluator.evaluateAchievements(
        workouts: [workout],
        currentStreak: 1,
        longestStreak: 1,
        totalDistanceKm: 1.5,
      );

      final program = badges.singleWhere((b) => b.id == 'program_master');
      expect(program.isUnlocked, isFalse);
      expect(program.currentValue, 0);
      expect(program.targetValue, 1);

      // Existing badges must retain their legitimate eligibility.
      expect(badges.length, 18);
      expect(
        badges.singleWhere((b) => b.id == 'first_signal').isUnlocked,
        isTrue,
      );
      expect(
        badges.singleWhere((b) => b.id == 'gps_locked').isUnlocked,
        isTrue,
      );
      expect(
        badges.singleWhere((b) => b.id == 'pioneer_5k').isUnlocked,
        isFalse,
      );
      expect(badges.where((b) => b.isUnlocked).length, 2);
    });

    test('splits alone and GPS alone do not prove guided completion', () {
      for (final workout in [
        _outdoorWorkout(id: 'ordinary-split', splits: [ordinarySplit]),
        _outdoorWorkout(
          id: 'ordinary-gps',
          gpsAnalysis: const WorkoutGpsAnalysis(validDistanceKm: 1.5),
        ),
      ]) {
        final badges = AchievementEvaluator.evaluateAchievements(
          workouts: [workout],
          currentStreak: 0,
          longestStreak: 0,
          totalDistanceKm: workout.distanceKm,
        );
        expect(
          badges.singleWhere((b) => b.id == 'program_master').isUnlocked,
          isFalse,
          reason:
              'No persisted structured-program completion for ${workout.id}',
        );
      }
    });

    test(
      'freeform route metadata is not an authoritative completion record',
      () {
        // WorkoutSession does not define a validated program identity or a
        // completion event. Unrelated route metrics must not confer a badge.
        final workout = _outdoorWorkout(
          id: 'untrusted-route-metadata',
          splits: [ordinarySplit],
          routeMatchMetricsJson:
              '{"program_id":"couch_to_5k","program_completed":true}',
        );
        final program = AchievementEvaluator.evaluateAchievements(
          workouts: [workout],
          currentStreak: 0,
          longestStreak: 0,
          totalDistanceKm: workout.distanceKm,
        ).singleWhere((b) => b.id == 'program_master');

        expect(program.isUnlocked, isFalse);
        expect(program.currentValue, 0);
        expect(
          program.descriptionEn,
          'Complete a structured training program.',
        );
      },
    );
  });
}
