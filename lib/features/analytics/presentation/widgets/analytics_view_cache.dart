import 'dart:collection';

import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_coverage_values.dart';

export 'analytics_coverage_values.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

double? _resolveCalories(
  WorkoutSession workout,
  bool isMalformed,
  MetricAvailabilityStatus? availability,
) {
  final unavailable =
      availability == MetricAvailabilityStatus.unavailable ||
      availability == MetricAvailabilityStatus.notApplicable;
  if (isMalformed ||
      unavailable ||
      !workout.caloriesKcal.isFinite ||
      workout.caloriesKcal < 0) {
    return null;
  }
  return workout.displayCaloriesKcal;
}

class WorkoutCoverageLruCache {
  static const int _maxEntries = 1000;

  final LinkedHashMap<String, CachedWorkoutCoverage> _entries =
      LinkedHashMap<String, CachedWorkoutCoverage>();

  CachedWorkoutCoverage resolve(WorkoutSession workout) {
    final existing = _entries.remove(workout.id);
    if (existing != null && existing.matches(workout)) {
      _entries[workout.id] = existing;
      return existing;
    }
    final resolution = workout.measurementCoverage;
    final metricCoverage = resolution.coverage;
    final elapsedActiveMs =
        metricCoverage?.elapsedActiveMs ??
        workout.durationSec * Duration.millisecondsPerSecond;
    final displayCalories = _resolveCalories(
      workout,
      resolution.isMalformed,
      metricCoverage?.metricAvailability.calories,
    );
    final entry = CachedWorkoutCoverage(
      sessionId: workout.id,
      userId: workout.userId,
      rawJson: workout.routeMatchMetricsJson,
      endedAtMicros: workout.endedAt.microsecondsSinceEpoch,
      durationSec: workout.durationSec,
      movingTimeSec: workout.movingTimeSec,
      activityType: workout.activityType,
      caloriesKcal: workout.caloriesKcal,
      distanceKm: workout.distanceKm,
      isCoverageMalformed: resolution.isMalformed,
      distanceAvailability: metricCoverage?.metricAvailability.distance,
      elapsedActiveMs: elapsedActiveMs,
      displayCaloriesKcal: displayCalories,
    );
    _entries[workout.id] = entry;
    if (_entries.length > _maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    return entry;
  }

  void clear() => _entries.clear();
}

@immutable
class AnalyticsPeriodSnapshot {
  const AnalyticsPeriodSnapshot({
    required this.filtered,
    required this.telemetryFiltered,
    required this.comparison,
  });

  final List<WorkoutSession> filtered;
  final List<WorkoutSession> telemetryFiltered;
  final AnalyticsPeriodComparison comparison;
}

String? _readSafeUserId(Ref ref) {
  try {
    return ref.watch(currentUserIdProvider);
  } catch (_) {
    return null;
  }
}

final analyticsCoverageCacheProvider =
    Provider.autoDispose<WorkoutCoverageLruCache>((ref) {
      _readSafeUserId(ref);
      final cache = WorkoutCoverageLruCache();
      ref.onDispose(cache.clear);
      return cache;
    });

final analyticsCoverageIndexProvider =
    Provider.autoDispose<Map<String, CachedWorkoutCoverage>>((ref) {
      final workouts = ref.watch(
        workoutListProvider.select((async) => async.valueOrNull),
      );
      if (workouts == null || workouts.isEmpty) {
        return const <String, CachedWorkoutCoverage>{};
      }
      final cache = ref.watch(analyticsCoverageCacheProvider);
      return <String, CachedWorkoutCoverage>{
        for (final workout in workouts) workout.id: cache.resolve(workout),
      };
    });

final analyticsSelectedTrophySportProvider = StateProvider.autoDispose<String>(
  (ref) => 'all',
);

final analyticsRecordsProvider = Provider.autoDispose<DetailedPersonalRecords>((
  ref,
) {
  final workouts =
      ref.watch(workoutListProvider.select((async) => async.valueOrNull)) ??
      const <WorkoutSession>[];
  return DetailedPersonalRecords.fromWorkouts(workouts);
});

final analyticsRecordsBySportProvider = Provider.autoDispose
    .family<DetailedPersonalRecords, String>((ref, sport) {
      if (sport == 'all') {
        return ref.watch(analyticsRecordsProvider);
      }
      final workouts =
          ref.watch(workoutListProvider.select((async) => async.valueOrNull)) ??
          const <WorkoutSession>[];
      final scoped = workouts
          .where((workout) => workout.activityType.toLowerCase() == sport)
          .toList(growable: false);
      return DetailedPersonalRecords.fromWorkouts(scoped);
    });

final analyticsWorkoutSportMapProvider =
    Provider.autoDispose<Map<String, String>>((ref) {
      final workouts = ref.watch(
        workoutListProvider.select((async) => async.valueOrNull),
      );
      if (workouts == null || workouts.isEmpty) {
        return const <String, String>{};
      }
      return <String, String>{
        for (final workout in workouts)
          workout.id: workout.activityType.toLowerCase(),
      };
    });

final analyticsPeriodSnapshotProvider = Provider.autoDispose
    .family<AnalyticsPeriodSnapshot, TimePeriod>((ref, period) {
      final workouts =
          ref.watch(workoutListProvider.select((async) => async.valueOrNull)) ??
          const <WorkoutSession>[];
      final coverageById = ref.watch(analyticsCoverageIndexProvider);
      final today = ref.watch(localDateProvider);
      final telemetryFiltered = filterAnalyticsWorkouts(
        workouts,
        period,
        now: today,
      );
      final filtered = filterAnalyticsWorkouts(
        WorkoutEligibility.creditedForMetrics(workouts, [
          FitnessCreditMetric.distance,
          FitnessCreditMetric.workout,
        ]),
        period,
        now: today,
      );
      final comparison = computeAnalyticsComparison(
        workouts,
        filtered,
        period,
        coverageById: coverageById,
        now: today,
      );
      return AnalyticsPeriodSnapshot(
        filtered: filtered,
        telemetryFiltered: telemetryFiltered,
        comparison: comparison,
      );
    });
