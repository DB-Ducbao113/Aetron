import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import '../entities/workout_session.dart';
import '../models/measurement_coverage_contract.dart';
import 'scientific_result_metadata.dart';
import 'capture_calorie_evidence.dart';
import 'workout_eligibility.dart';

/// Personal display only. This projection never grants achievement credit.
class PersonalCalories {
  const PersonalCalories({
    required this.kcal,
    required this.roundedKcal,
    required this.includesPartialEstimates,
  });

  final double? kcal;
  final int? roundedKcal;
  final bool includesPartialEstimates;

  static PersonalCalories summarize(
    List<WorkoutSession> workouts, {
    required DateTime start,
    required DateTime end,
  }) {
    double? total = 0;
    int? rounded = 0;
    var partial = false;
    final selected = <(String, String), WorkoutSession>{
      for (final workout in WorkoutEligibility.credited(
        workouts,
        metric: FitnessCreditMetric.calories,
      ))
        (workout.userId, workout.id): workout,
    };
    final auditById = <(String, String), String>{};
    final ambiguous = <(String, String)>{};
    for (final workout in workouts) {
      final key = (workout.userId, workout.id);
      final previous = auditById[key];
      if (previous != null && previous != workout.routeMatchMetricsJson) {
        ambiguous.add(key);
      }
      auditById[key] = workout.routeMatchMetricsJson;
    }
    // Extra estimates retain workout validity and duplicate/owner isolation.
    for (final workout in WorkoutEligibility.credited(workouts)) {
      final key = (workout.userId, workout.id);
      if (!selected.containsKey(key) &&
          !ambiguous.contains(key) &&
          _supportedPartial(workout)) {
        selected[key] = workout;
      }
    }
    for (final workout in selected.values) {
      final date = DateTimeHelper.localDateOnly(workout.startedAt);
      if (date.isBefore(start) || date.isAfter(end)) continue;
      final calories = workout.displayCaloriesKcal;
      partial |=
          workout.measurementCoverage.coverage?.metricAvailability.calories ==
          MetricAvailabilityStatus.partialEstimate;
      total = total != null && calories != null ? total + calories : null;
      rounded = rounded != null && calories != null
          ? rounded + calories.round()
          : null;
    }
    return PersonalCalories(
      kcal: total,
      roundedKcal: rounded,
      includesPartialEstimates: partial,
    );
  }

  static bool _supportedPartial(WorkoutSession workout) {
    if (WorkoutEligibility.status(workout) != WorkoutEligibilityStatus.valid ||
        workout.displayCaloriesKcal == null ||
        !workout.distanceKm.isFinite ||
        workout.distanceKm <= 0) {
      return false;
    }
    final resolution = workout.measurementCoverage;
    final coverage = resolution.coverage;
    if (!resolution.isValid ||
        coverage == null ||
        coverage.metricAvailability.calories !=
            MetricAvailabilityStatus.partialEstimate ||
        coverage.supportedMovingMs <= 0 ||
        coverage.weightProvenance != WeightProvenance.userProfile ||
        coverage.energyBasis != EnergyBasis.grossCompendium2024_1kcalPerKgH ||
        coverage.clockBasis.captureClockMapping !=
            CaptureClockMapping.compatibleUtcWall ||
        coverage.clockBasis.wallClockReversalObserved) {
      return false;
    }
    final data = ScientificResultMetadata.decode(workout.routeMatchMetricsJson);
    final summary = data['client_research_summary'];
    final audit = summary is Map && summary['audit'] is Map
        ? summary['audit'] as Map
        : data;
    final snapshot = audit['adaptive_tracking'];
    if (snapshot is! Map || snapshot['calories_available'] != true) {
      return false;
    }

    final hasGps = audit.containsKey('calorie_supported_gps_distance_m');
    final hasSteps = audit.containsKey('calorie_supported_step_distance_m');
    final scope = audit['calorie_scope'];
    final supportedScope = switch ((hasGps, hasSteps)) {
      (true, true) => scope == null,
      (true, false) =>
        scope == 'supported_gps_edges_only' || scope == captureCalorieScope,
      (false, true) => scope == nativeCalorieScope,
      _ => false,
    };
    if (!supportedScope) return false;
    double metres = 0;
    int milliseconds = 0;
    for (final (source, key) in [
      (MovingSupportSource.gpsAcceptedEdgeTicks, 'gps'),
      (MovingSupportSource.nativePedometerGait, 'step'),
    ]) {
      final distance = audit['calorie_supported_${key}_distance_m'];
      final moving = audit['calorie_supported_${key}_moving_ms'];
      if (distance == null && moving == null) continue;
      if (!coverage.movingSupportSources.contains(source) ||
          distance is! num ||
          !distance.isFinite ||
          distance <= 0 ||
          moving is! num ||
          !moving.isFinite ||
          moving <= 0 ||
          moving > kMeasurementMaxSafeInteger ||
          moving != moving.truncateToDouble()) {
        return false;
      }
      if (key == 'step') {
        final stepDistance = audit['step_distance_m'];
        if (stepDistance is! num ||
            !stepDistance.isFinite ||
            distance > stepDistance) {
          return false;
        }
      }
      metres += distance.toDouble();
      milliseconds += moving.toInt();
    }
    return milliseconds > 0 &&
        milliseconds <= coverage.supportedMovingMs &&
        metres <= workout.distanceKm * 1000 + 1e-9;
  }
}
