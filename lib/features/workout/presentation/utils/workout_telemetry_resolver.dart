import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_telemetry_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_telemetry_rate_helper.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/foundation.dart';

const String kMissingMetricSymbol = kWorkoutMissingMetric;

String normalizeMissingMetric(String raw) => normalizeWorkoutMissingMetric(raw);

@immutable
class WorkoutTelemetrySnapshot {
  const WorkoutTelemetrySnapshot({
    required this.useMetricUnits,
    required this.isMalformed,
    required this.isCycling,
    required this.supportsSteps,
    required this.hasDistance,
    required this.displayDistanceValue,
    required this.totalDurationFormatted,
    required this.movingTimeFormatted,
    required this.hasMovingTime,
    required this.elapsedSubtitle,
    required this.stationaryTimeFormatted,
    required this.primaryRateLabel,
    required this.primaryRateValue,
    required this.primaryRateUnit,
    required this.movingPaceFormatted,
    required this.hasCalories,
    required this.caloriesValue,
    required this.caloriesSubtitle,
    required this.stepsValue,
    required this.stepsUnit,
    required this.cadenceSpm,
    required this.cadenceSubtitle,
    required this.maxSpeedValue,
    required this.maxSpeedUnit,
    this.sensorStepsSubtitle,
  });

  final bool useMetricUnits;
  final bool isMalformed;
  final bool isCycling;
  final bool supportsSteps;
  final bool hasDistance;
  final String displayDistanceValue;
  final String totalDurationFormatted;
  final String movingTimeFormatted;
  final bool hasMovingTime;
  final String? elapsedSubtitle;
  final String stationaryTimeFormatted;
  final String primaryRateLabel;
  final String primaryRateValue;
  final String? primaryRateUnit;
  final String movingPaceFormatted;
  final bool hasCalories;
  final String caloriesValue;
  final String caloriesSubtitle;
  final String stepsValue;
  final String? stepsUnit;
  final String? sensorStepsSubtitle;
  final int? cadenceSpm;
  final String cadenceSubtitle;
  final String maxSpeedValue;
  final String? maxSpeedUnit;

  String get distanceUnitLower =>
      WorkoutFormatters.distanceUnitLabel(useMetric: useMetricUnits);
  String get formattedDistanceWithUnit => hasDistance
      ? '$displayDistanceValue $distanceUnitLower'
      : kMissingMetricSymbol;
  String? get caloriesUnit => hasCalories ? 'kcal' : null;
  String get caloriesWithUnit =>
      hasCalories ? '$caloriesValue kcal' : kMissingMetricSymbol;
  String get primaryRateWithUnit => primaryRateUnit == null
      ? primaryRateValue
      : '$primaryRateValue $primaryRateUnit';
  String get stepsWithUnit =>
      stepsUnit == null ? stepsValue : '$stepsValue $stepsUnit';
  String get cadenceWithUnit =>
      cadenceSpm == null ? kMissingMetricSymbol : '$cadenceSpm spm';
  bool get hasMeasuredMaxSpeed => maxSpeedUnit != null;
}

abstract final class WorkoutTelemetryResolver {
  static String formatStepCount(int steps) => formatWorkoutStepCount(steps);

  static WorkoutTelemetrySnapshot fromSession(
    WorkoutSession workout, {
    required bool useMetricUnits,
    required AppLanguage currentLang,
  }) {
    final resolution = workout.measurementCoverage;
    final projectedCalories = SavedCalorieProjection.resolve(
      workout,
      proof: LocalCalorieProofStore.resolveForWorkout(workout),
    );
    return resolve(
      activityType: workout.activityType,
      durationSeconds: workout.durationSec,
      movingTimeSeconds: workout.movingTimeSec,
      distanceKm: workout.distanceKm,
      avgSpeedKmh: workout.avgSpeedKmh,
      supportedCadenceSpm: ScientificResultMetadata.supportedCadence(
        workout.routeMatchMetricsJson,
      ),
      maxSpeedKmh: ScientificResultMetadata.validatedMetric(
        workout.routeMatchMetricsJson,
        'max_validated_speed_kmh',
      ),
      caloriesKcal: projectedCalories.roundedKcal?.toDouble() ?? -1,
      measuredLessThanOne: projectedCalories.available
          ? projectedCalories.lessThanOne
          : null,
      isProofOverride: projectedCalories.available && projectedCalories.isPartial,
      steps: workout.steps,
      sensorObservedSteps: kFieldBenchmarkMode
          ? ScientificResultMetadata.observedSensorSteps(
              workout.routeMatchMetricsJson,
            )
          : null,
      coverage: resolution.coverage,
      isCoverageMalformed: resolution.isMalformed,
      usesRecordedGpsDistance: ScientificResultMetadata.usesRecordedGpsDistance(
        workout.routeMatchMetricsJson,
      ),
      useMetricUnits: useMetricUnits,
      currentLang: currentLang,
    );
  }

  static WorkoutTelemetrySnapshot resolve({
    required String activityType,
    required int durationSeconds,
    required int movingTimeSeconds,
    required double avgSpeedKmh,
    required double caloriesKcal,
    bool? measuredLessThanOne,
    bool isProofOverride = false,
    required int steps,
    required bool useMetricUnits,
    required AppLanguage currentLang,
    double? distanceKm,
    double? maxSpeedKmh,
    double? supportedCadenceSpm,
    int? sensorObservedSteps,
    MeasurementCoverage? coverage,
    bool isCoverageMalformed = false,
    bool usesRecordedGpsDistance = false,
    bool allowLegacyZeroCalories = false,
  }) {
    final isVi = currentLang == AppLanguage.vi;
    final isCycling = ActivityVisualSpec.isCyclingType(activityType);
    final supportsSteps = ActivityVisualSpec.supportsStepsType(activityType);
    final safeDuration = durationSeconds > 0 ? durationSeconds : 0;
    final total = WorkoutFormatters.formatDurationFromSeconds(safeDuration);
    final distValue = _convertDistance(
      distanceKm,
      coverage,
      isCoverageMalformed,
      useMetricUnits,
    );
    final hasDist = distValue != null;
    final moving = resolveMovingMetric(
      durationSec: safeDuration,
      movingSec: movingTimeSeconds,
      coverage: coverage,
      isMalformed: isCoverageMalformed,
    );
    final elapsedPrefix = isVi ? 'Tổng' : 'Elapsed';
    final (rateLabel, rateVal, rateUnit) = resolvePrimaryRateMetric(
      isCycling: isCycling,
      distanceKm: distanceKm,
      hasDistance: hasDist,
      durationSec: safeDuration,
      avgSpeedKmh: avgSpeedKmh,
      coverage: coverage,
      isMalformed: isCoverageMalformed,
      useMetric: useMetricUnits,
      isVi: isVi,
    );
    final calories = resolveCaloriesMetric(
      caloriesKcal: caloriesKcal,
      measuredLessThanOne: measuredLessThanOne,
      isProofOverride: isProofOverride,
      distanceKm: distanceKm,
      coverage: coverage,
      isMalformed: isCoverageMalformed,
      usesRecordedGps: usesRecordedGpsDistance,
      allowLegacyZeroCalories: allowLegacyZeroCalories,
      lang: currentLang,
    );
    final stepData = resolveStepsMetric(
      activityType: activityType,
      supportsSteps: supportsSteps,
      steps: steps,
      supportedMovingSec: moving.supportedSec,
      supportedCadenceSpm: supportedCadenceSpm,
      coverage: coverage,
      isMalformed: isCoverageMalformed,
      lang: currentLang,
    );
    final (maxVal, maxUnit) = resolveMaxSpeedMetric(
      maxSpeedKmh: maxSpeedKmh,
      coverage: coverage,
      isMalformed: isCoverageMalformed,
      useMetric: useMetricUnits,
    );
    return WorkoutTelemetrySnapshot(
      useMetricUnits: useMetricUnits,
      isMalformed: isCoverageMalformed,
      isCycling: isCycling,
      supportsSteps: supportsSteps,
      hasDistance: hasDist,
      displayDistanceValue: distValue ?? kMissingMetricSymbol,
      totalDurationFormatted: total,
      movingTimeFormatted: moving.formatted,
      hasMovingTime: moving.hasValue,
      elapsedSubtitle: moving.showElapsed ? '$elapsedPrefix: $total' : null,
      stationaryTimeFormatted: resolveStationaryMetric(
        coverage: coverage,
        isMalformed: isCoverageMalformed,
      ),
      primaryRateLabel: rateLabel,
      primaryRateValue: rateVal,
      primaryRateUnit: rateUnit,
      movingPaceFormatted: resolveMovingPaceMetric(
        distanceKm: distanceKm,
        hasDistance: hasDist,
        supportedMovingSec: moving.supportedSec,
        coverage: coverage,
        isMalformed: isCoverageMalformed,
        useMetric: useMetricUnits,
      ),
      hasCalories: calories.available,
      caloriesValue: calories.value,
      caloriesSubtitle: calories.subtitle,
      sensorStepsSubtitle:
          supportsSteps &&
              sensorObservedSteps != null &&
              sensorObservedSteps >= 0 &&
              sensorObservedSteps <= kMeasurementMaxSafeInteger &&
              sensorObservedSteps >= steps
          ? '${isVi ? 'Bước cảm biến' : 'Sensor steps'}: ${formatWorkoutStepCount(sensorObservedSteps)}'
          : null,
      stepsValue: stepData.value,
      stepsUnit: stepData.unit,
      cadenceSpm: stepData.cadenceSpm,
      cadenceSubtitle: stepData.cadenceSubtitle,
      maxSpeedValue: maxVal,
      maxSpeedUnit: maxUnit,
    );
  }

  static String? _convertDistance(
    double? distanceKm,
    MeasurementCoverage? coverage,
    bool isMalformed,
    bool useMetric,
  ) {
    if (distanceKm == null) return null;
    final allowed = WorkoutFormatters.canDisplayDistance(
      distanceKm: distanceKm,
      distanceAvailability: coverage?.metricAvailability.distance,
      isCoverageMalformed: isMalformed,
    );
    if (!allowed) return null;
    final value = useMetric ? distanceKm : WorkoutFormatters.kmToMi(distanceKm);
    return value.isFinite
        ? normalizeMissingMetric(value.toStringAsFixed(2))
        : null;
  }
}
