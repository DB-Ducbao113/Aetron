import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_telemetry_helpers.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

class _CoverageCacheEntry {
  final String id;
  final int endedAtMicros;
  final int durationSec;
  final int movingTimeSec;
  final String activityType;
  final double distanceKm;
  final String routeMatchMetricsJson;
  final MeasurementCoverageResolution resolution;

  const _CoverageCacheEntry({
    required this.id,
    required this.endedAtMicros,
    required this.durationSec,
    required this.movingTimeSec,
    required this.activityType,
    required this.distanceKm,
    required this.routeMatchMetricsJson,
    required this.resolution,
  });

  bool matches(WorkoutSession workout) =>
      id == workout.id &&
      endedAtMicros == workout.endedAt.microsecondsSinceEpoch &&
      durationSec == workout.durationSec &&
      movingTimeSec == workout.movingTimeSec &&
      activityType == workout.activityType &&
      (distanceKm == workout.distanceKm ||
          (distanceKm.isNaN && workout.distanceKm.isNaN)) &&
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
  double totalCalories = 0;
  int knownCalorieWorkouts = 0;
  int missingCalorieWorkouts = 0;
  bool caloriesEstimated = false;
  int subOneCalorieWorkouts = 0;
  bool singleWorkoutLessThanOne = false;
  int totalSteps = 0;

  void add(
    WorkoutSession workout,
    MeasurementCoverageResolution resolved,
    double? calories,
    bool? measuredLessThanOne,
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
    _accumulateCalories(
      calories,
      availability?.calories == MetricAvailabilityStatus.partialEstimate,
      measuredLessThanOne == true,
    );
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

  void _accumulateCalories(
    double? calories,
    bool partial,
    bool measuredLessThanOne,
  ) {
    if (calories == null) {
      missingCalorieWorkouts++;
      return;
    }
    knownCalorieWorkouts++;
    singleWorkoutLessThanOne =
        knownCalorieWorkouts == 1 && measuredLessThanOne;
    totalCalories += calories;
    caloriesEstimated = caloriesEstimated || partial;
    if (partial && calories == 0) {
      subOneCalorieWorkouts++;
    }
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
      calories: knownCalorieWorkouts > 0 ? totalCalories : null,
      caloriesEstimated: caloriesEstimated,
      missingCalorieWorkouts: missingCalorieWorkouts,
      subOneCalorieWorkouts: subOneCalorieWorkouts,
      singleWorkoutLessThanOne: singleWorkoutLessThanOne,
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
      distanceKm: workout.distanceKm,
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

  double? displayCalories(WorkoutSession workout) =>
      workout.displayCaloriesKcal;

  CaloriesMetricResult calorieMetric(WorkoutSession workout, AppLanguage lang) {
    final resolved = resolve(workout);
    final projected = SavedCalorieProjection.resolve(
      workout,
      proof: LocalCalorieProofStore.resolveForWorkout(workout),
    );
    return resolveCaloriesMetric(
      caloriesKcal: projected.roundedKcal?.toDouble() ?? -1,
      measuredLessThanOne: projected.available ? projected.lessThanOne : null,
      isProofOverride: projected.available && projected.isPartial,
      distanceKm: workout.distanceKm,
      coverage: resolved.coverage,
      isMalformed: resolved.isMalformed,
      usesRecordedGps: ScientificResultMetadata.usesRecordedGpsDistance(
        workout.routeMatchMetricsJson,
      ),
      lang: lang,
    );
  }

  HistorySummaryData computeSummary(List<WorkoutSession> workouts) {
    if (workouts.isEmpty) {
      return _emptySummary;
    }
    final accumulator = _SummaryAccumulator();
    for (final workout in workouts) {
      final measurement = resolve(workout);
      final projected = SavedCalorieProjection.resolve(
        workout,
        proof: LocalCalorieProofStore.resolveForWorkout(workout),
      );
      accumulator.add(
        workout,
        measurement,
        projected.roundedKcal?.toDouble(),
        projected.available ? projected.lessThanOne : null,
      );
    }
    return accumulator.build();
  }
}
