import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

class _CoverageCacheEntry {
  final String id;
  final int endedAtMicros;
  final int durationSec;
  final int movingTimeSec;
  final String activityType;
  final String routeMatchMetricsJson;
  final MeasurementCoverageResolution resolution;

  const _CoverageCacheEntry({
    required this.id,
    required this.endedAtMicros,
    required this.durationSec,
    required this.movingTimeSec,
    required this.activityType,
    required this.routeMatchMetricsJson,
    required this.resolution,
  });

  bool matches(WorkoutSession workout) =>
      id == workout.id &&
      endedAtMicros == workout.endedAt.microsecondsSinceEpoch &&
      durationSec == workout.durationSec &&
      movingTimeSec == workout.movingTimeSec &&
      activityType == workout.activityType &&
      routeMatchMetricsJson == workout.routeMatchMetricsJson;
}

class _SummaryAccumulator {
  int count = 0;
  double totalDist = 0.0;
  int totalDurationMs = 0;
  bool hasPace = true;
  bool hasSpeed = true;
  bool hasValidDistance = false;
  bool hasConfirmedZero = false;
  int? totalCalories = 0;
  int totalSteps = 0;

  void add(
    WorkoutSession workout,
    MeasurementCoverageResolution resolved,
    double? calories,
  ) {
    count++;
    final availability = resolved.coverage?.metricAvailability;
    final canDisplayDist = WorkoutFormatters.canDisplayDistance(
      distanceKm: workout.distanceKm,
      distanceAvailability: availability?.distance,
      isCoverageMalformed: resolved.isMalformed,
    );
    if (canDisplayDist) {
      totalDist += workout.distanceKm;
      hasValidDistance = true;
      if (workout.distanceKm == 0 &&
          availability?.distance == MetricAvailabilityStatus.available) {
        hasConfirmedZero = true;
      }
    }
    final fallbackMs = workout.durationSec * Duration.millisecondsPerSecond;
    totalDurationMs += resolved.coverage?.elapsedActiveMs ?? fallbackMs;
    _accumulateCalories(calories);
    final validCoverage = canDisplayDist && !resolved.isMalformed;
    hasPace =
        hasPace &&
        validCoverage &&
        WorkoutFormatters.isMetricAvailable(availability?.avgPace);
    hasSpeed =
        hasSpeed &&
        validCoverage &&
        WorkoutFormatters.isMetricAvailable(availability?.avgSpeed);
    totalSteps += workout.steps;
  }

  void _accumulateCalories(double? calories) {
    final current = totalCalories;
    if (calories == null || current == null) {
      totalCalories = null;
      return;
    }
    totalCalories = current + calories.round();
  }

  HistorySummaryData build() {
    final showDistance =
        hasValidDistance &&
        totalDist.isFinite &&
        (totalDist > 0 || hasConfirmedZero);
    return HistorySummaryData(
      workouts: count,
      distanceKm: totalDist,
      durationSec: totalDurationMs ~/ Duration.millisecondsPerSecond,
      elapsedActiveMs: totalDurationMs,
      hasPace: hasPace,
      hasSpeed: hasSpeed,
      hasDistance: showDistance,
      calories: totalCalories,
      steps: totalSteps,
    );
  }
}

class HistoryCoverageCache {
  static const int _maxEntries = 512;
  static const HistorySummaryData _emptySummary = HistorySummaryData(
    workouts: 0,
    distanceKm: 0.0,
    durationSec: 0,
    elapsedActiveMs: 0,
    hasPace: false,
    hasSpeed: false,
    hasDistance: false,
    calories: 0,
    steps: 0,
  );

  final Map<String, _CoverageCacheEntry> _entries =
      <String, _CoverageCacheEntry>{};

  MeasurementCoverageResolution resolve(WorkoutSession workout) {
    final cached = _entries[workout.id];
    if (cached != null && cached.matches(workout)) {
      return cached.resolution;
    }
    if (!_entries.containsKey(workout.id) && _entries.length >= _maxEntries) {
      _entries.clear();
    }
    final resolved = workout.measurementCoverage;
    _entries[workout.id] = _CoverageCacheEntry(
      id: workout.id,
      endedAtMicros: workout.endedAt.microsecondsSinceEpoch,
      durationSec: workout.durationSec,
      movingTimeSec: workout.movingTimeSec,
      activityType: workout.activityType,
      routeMatchMetricsJson: workout.routeMatchMetricsJson,
      resolution: resolved,
    );
    return resolved;
  }

  bool canDisplayDistance(WorkoutSession workout) {
    final resolved = resolve(workout);
    return WorkoutFormatters.canDisplayDistance(
      distanceKm: workout.distanceKm,
      distanceAvailability: resolved.coverage?.metricAvailability.distance,
      isCoverageMalformed: resolved.isMalformed,
    );
  }

  double? _displayCaloriesFrom(
    WorkoutSession workout,
    MeasurementCoverageResolution resolved,
  ) {
    final availability = resolved.coverage?.metricAvailability.calories;
    if (resolved.isMalformed ||
        availability == MetricAvailabilityStatus.unavailable ||
        availability == MetricAvailabilityStatus.notApplicable ||
        !workout.caloriesKcal.isFinite ||
        workout.caloriesKcal < 0) {
      return null;
    }
    return workout.caloriesKcal;
  }

  double? displayCalories(WorkoutSession workout) =>
      _displayCaloriesFrom(workout, resolve(workout));

  HistorySummaryData computeSummary(List<WorkoutSession> workouts) {
    if (workouts.isEmpty) {
      return _emptySummary;
    }
    final accumulator = _SummaryAccumulator();
    for (final workout in workouts) {
      final measurement = resolve(workout);
      accumulator.add(
        workout,
        measurement,
        _displayCaloriesFrom(workout, measurement),
      );
    }
    return accumulator.build();
  }
}
