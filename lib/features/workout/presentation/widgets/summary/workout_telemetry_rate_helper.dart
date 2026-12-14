import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_telemetry_helpers.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

double? _computePrimarySpeed({
  required double? distanceKm,
  required bool hasDistance,
  required int durationSec,
  required double avgSpeedKmh,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
}) {
  final availability = coverage?.metricAvailability.avgSpeed;
  if (isMalformed || !WorkoutFormatters.isMetricAvailable(availability)) {
    return null;
  }
  if (distanceKm != null) {
    if (!hasDistance) {
      return null;
    }
    return WorkoutFormatters.computePrimaryAvgSpeedKmh(
      distanceKm: distanceKm,
      elapsedActiveSec: durationSec,
      coverage: coverage,
      isCoverageMalformed: isMalformed,
    );
  }
  if (coverage == null &&
      avgSpeedKmh.isFinite &&
      avgSpeedKmh > 0 &&
      durationSec > 0) {
    return avgSpeedKmh;
  }
  return null;
}

double? _computePrimaryPace({
  required double? distanceKm,
  required bool hasDistance,
  required int durationSec,
  required double? speedKmh,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
}) {
  if (distanceKm != null) {
    if (!hasDistance) {
      return null;
    }
    return WorkoutFormatters.computePrimaryPaceMinPerKm(
      distanceKm: distanceKm,
      elapsedActiveSec: durationSec,
      coverage: coverage,
      isCoverageMalformed: isMalformed,
    );
  }
  if (speedKmh == null || !speedKmh.isFinite || speedKmh <= 0) {
    return null;
  }
  final pace = 60.0 / speedKmh;
  return pace.isFinite && pace > 0 ? pace : null;
}

(String, String, String?) _resolveCyclingRate(
  double? speedKmh,
  bool useMetric,
  bool isVi,
) {
  final label = isVi ? 'Tốc độ TB' : 'Avg Speed';
  if (speedKmh == null) {
    return (label, kWorkoutMissingMetric, null);
  }
  final display = useMetric ? speedKmh : WorkoutFormatters.kmhToMph(speedKmh);
  if (!display.isFinite) {
    return (label, kWorkoutMissingMetric, null);
  }
  final unit = WorkoutFormatters.speedUnitLabel(useMetric: useMetric);
  return (
    label,
    normalizeWorkoutMissingMetric(display.toStringAsFixed(1)),
    unit,
  );
}

(String, String, String?) _resolvePaceRate({
  required double? distanceKm,
  required bool hasDistance,
  required int durationSec,
  required double? speedKmh,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
  required bool useMetric,
  required bool isVi,
}) {
  final label = isVi ? 'Nhịp độ TB' : 'Avg Pace';
  final availability = coverage?.metricAvailability.avgPace;
  if (isMalformed || !WorkoutFormatters.isMetricAvailable(availability)) {
    return (label, kWorkoutMissingMetric, null);
  }
  final pace = _computePrimaryPace(
    distanceKm: distanceKm,
    hasDistance: hasDistance,
    durationSec: durationSec,
    speedKmh: speedKmh,
    coverage: coverage,
    isMalformed: isMalformed,
  );
  if (pace == null) {
    return (label, kWorkoutMissingMetric, null);
  }
  return (label, formatSafeSplitPace(pace, useMetric: useMetric), null);
}

(String, String, String?) resolvePrimaryRateMetric({
  required bool isCycling,
  required double? distanceKm,
  required bool hasDistance,
  required int durationSec,
  required double avgSpeedKmh,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
  required bool useMetric,
  required bool isVi,
}) {
  final speed = _computePrimarySpeed(
    distanceKm: distanceKm,
    hasDistance: hasDistance,
    durationSec: durationSec,
    avgSpeedKmh: avgSpeedKmh,
    coverage: coverage,
    isMalformed: isMalformed,
  );
  if (isCycling) {
    return _resolveCyclingRate(speed, useMetric, isVi);
  }
  return _resolvePaceRate(
    distanceKm: distanceKm,
    hasDistance: hasDistance,
    durationSec: durationSec,
    speedKmh: speed,
    coverage: coverage,
    isMalformed: isMalformed,
    useMetric: useMetric,
    isVi: isVi,
  );
}
