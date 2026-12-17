import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/foundation.dart';

@immutable
class CachedWorkoutCoverage {
  const CachedWorkoutCoverage({
    required this.sessionId,
    required this.userId,
    required this.rawJson,
    required this.endedAtMicros,
    required this.durationSec,
    required this.movingTimeSec,
    required this.activityType,
    required this.caloriesKcal,
    required this.distanceKm,
    required this.isCoverageMalformed,
    required this.distanceAvailability,
    required this.elapsedActiveMs,
    required this.displayCaloriesKcal,
  });

  final String sessionId;
  final String userId;
  final String rawJson;
  final int endedAtMicros;
  final int durationSec;
  final int movingTimeSec;
  final String activityType;
  final double caloriesKcal;
  final double distanceKm;
  final bool isCoverageMalformed;
  final MetricAvailabilityStatus? distanceAvailability;
  final int elapsedActiveMs;
  final double? displayCaloriesKcal;

  bool matches(WorkoutSession workout) {
    final sameCalories =
        caloriesKcal == workout.caloriesKcal ||
        (caloriesKcal.isNaN && workout.caloriesKcal.isNaN);
    final sameJson =
        identical(rawJson, workout.routeMatchMetricsJson) ||
        rawJson == workout.routeMatchMetricsJson;
    final sameDistance =
        distanceKm == workout.distanceKm ||
        (distanceKm.isNaN && workout.distanceKm.isNaN);
    return sessionId == workout.id &&
        userId == workout.userId &&
        endedAtMicros == workout.endedAt.microsecondsSinceEpoch &&
        durationSec == workout.durationSec &&
        movingTimeSec == workout.movingTimeSec &&
        activityType == workout.activityType &&
        sameDistance &&
        sameCalories &&
        sameJson;
  }
}

CachedWorkoutCoverage? matchingCachedCoverage(
  WorkoutSession workout,
  Map<String, CachedWorkoutCoverage>? coverageById,
) {
  final candidate = coverageById?[workout.id];
  if (candidate != null && candidate.matches(workout)) {
    return candidate;
  }
  return null;
}

double? displayableDistanceKm(
  WorkoutSession workout, [
  Map<String, CachedWorkoutCoverage>? coverageById,
]) {
  if (!WorkoutEligibility.countsTowardMetric(
    workout,
    FitnessCreditMetric.distance,
  )) {
    return null;
  }
  final cached = matchingCachedCoverage(workout, coverageById);
  final bool isMalformed;
  final MetricAvailabilityStatus? availability;
  if (cached != null) {
    isMalformed = cached.isCoverageMalformed;
    availability = cached.distanceAvailability;
  } else {
    final resolution = workout.measurementCoverage;
    isMalformed = resolution.isMalformed;
    availability = resolution.coverage?.metricAvailability.distance;
  }
  final visible = WorkoutFormatters.canDisplayDistance(
    distanceKm: workout.distanceKm,
    distanceAvailability: availability,
    isCoverageMalformed: isMalformed,
  );
  return visible ? workout.distanceKm : null;
}
