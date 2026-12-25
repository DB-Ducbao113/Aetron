import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/foundation.dart';

@immutable
class FormattedWorkoutTarget {
  const FormattedWorkoutTarget({
    required this.targetLabel,
    required this.remainingLabel,
    required this.percentLabel,
    required this.progress,
    required this.isDone,
    required this.isUnavailable,
  });

  final String targetLabel;
  final String remainingLabel;
  final String percentLabel;
  final double progress;
  final bool isDone;
  final bool isUnavailable;
}

String _doneLabel(bool isVi) => isVi ? 'Đã đạt mục tiêu' : 'Target reached';

FormattedWorkoutTarget _formatDistanceTarget({
  required double targetKm,
  required double distanceMeters,
  required bool useMetricUnits,
  required String distanceSource,
  required bool isVi,
}) {
  final unit = WorkoutFormatters.distanceUnitLabel(useMetric: useMetricUnits);
  final displayTarget = useMetricUnits
      ? targetKm
      : safeNonNegativeFinite(WorkoutFormatters.kmToMi(targetKm));
  final targetStr = displayTarget.toStringAsFixed(1);
  final targetLabel = isVi
      ? 'Mục tiêu: $targetStr $unit'
      : 'Target: $targetStr $unit';
  final rawKm = distanceMeters / 1000.0;
  final canDisplay = WorkoutFormatters.canDisplayDistance(distanceKm: rawKm);
  final valid = distanceSource != 'unavailable' && canDisplay;
  final currentKm = canDisplay ? safeNonNegativeFinite(rawKm) : 0.0;
  if (!valid && currentKm <= 0.0) {
    return FormattedWorkoutTarget(
      targetLabel: targetLabel,
      remainingLabel: '—',
      percentLabel: '—',
      progress: 0.0,
      isDone: false,
      isUnavailable: true,
    );
  }
  final progress = safeUnitProgress(currentKm, targetKm);
  final remKm = safeNonNegativeFinite(targetKm - currentKm);
  final remDisplay = useMetricUnits
      ? remKm
      : safeNonNegativeFinite(WorkoutFormatters.kmToMi(remKm));
  final isDone = progress >= 1.0 || remKm <= 0.0;
  final remText = remDisplay.toStringAsFixed(1);
  final remainingLabel = isDone
      ? _doneLabel(isVi)
      : _remainingWithUnit(isVi: isVi, value: remText, unit: unit);
  return FormattedWorkoutTarget(
    targetLabel: targetLabel,
    remainingLabel: remainingLabel,
    percentLabel: '${(progress * 100.0).round()}%',
    progress: progress,
    isDone: isDone,
    isUnavailable: false,
  );
}

FormattedWorkoutTarget _formatDurationTarget({
  required double targetMins,
  required int durationSeconds,
  required bool isVi,
}) {
  final safeTargetMins = targetMins.clamp(0.0, 1000000.0).toDouble();
  final roundedMins = safeTargetMins.round();
  final unit = isVi ? 'phút' : 'mins';
  final targetLabel = isVi
      ? 'Mục tiêu: $roundedMins $unit'
      : 'Target: $roundedMins $unit';
  final targetSec = (safeTargetMins * 60.0).round();
  final safeDuration = safeNonNegativeInt(durationSeconds);
  final progress = safeUnitProgress(safeDuration, targetSec);
  final remSec = safeNonNegativeInt(targetSec - safeDuration);
  final remMins = (remSec / 60.0).ceil();
  final isDone = progress >= 1.0 || remSec <= 0;
  final remainingLabel = isDone
      ? _doneLabel(isVi)
      : _remainingWithUnit(isVi: isVi, value: '$remMins', unit: unit);
  return FormattedWorkoutTarget(
    targetLabel: targetLabel,
    remainingLabel: remainingLabel,
    percentLabel: '${(progress * 100.0).round()}%',
    progress: progress,
    isDone: isDone,
    isUnavailable: false,
  );
}

FormattedWorkoutTarget _formatCaloriesTarget({
  required double targetKcal,
  required bool caloriesLessThanOne,
  required int? calories,
  required bool isVi,
}) {
  final safeTargetKcal = targetKcal.clamp(0.0, 10000000.0).toDouble();
  final rounded = safeTargetKcal.round();
  final targetLabel = isVi
      ? 'Mục tiêu: $rounded kcal'
      : 'Target: $rounded kcal';
  if (calories == null) {
    return FormattedWorkoutTarget(
      targetLabel: targetLabel,
      remainingLabel: '—',
      percentLabel: '—',
      progress: 0.0,
      isDone: false,
      isUnavailable: true,
    );
  }
  final safeCal = safeNonNegativeInt(calories);
  final progress = safeUnitProgress(safeCal, safeTargetKcal);
  final rem = safeNonNegativeInt(rounded - safeCal);
  final isDone = progress >= 1.0 || rem <= 0;
  final remaining = isDone
      ? _doneLabel(isVi)
      : _remainingWithUnit(isVi: isVi, value: '$rem', unit: 'kcal');
  final remainingLabel = caloriesLessThanOne
      ? '<1 kcal · $remaining'
      : remaining;
  return FormattedWorkoutTarget(
    targetLabel: targetLabel,
    remainingLabel: remainingLabel,
    percentLabel: '${(progress * 100.0).round()}%',
    progress: progress,
    isDone: isDone,
    isUnavailable: false,
  );
}

String _remainingWithUnit({
  required bool isVi,
  required String value,
  required String unit,
}) => isVi ? 'Còn $value $unit' : '$value $unit left';

FormattedWorkoutTarget? formatWorkoutTargetProgress({
  required WorkoutTarget target,
  required double distanceMeters,
  required int durationSeconds,
  required int? calories,
  required bool useMetricUnits,
  required bool isVi,
  String distanceSource = 'gps',
  bool caloriesLessThanOne = false,
}) {
  if (target.type == WorkoutTargetType.none ||
      !target.value.isFinite ||
      target.value <= 0.0) {
    return null;
  }
  return switch (target.type) {
    WorkoutTargetType.distance => _formatDistanceTarget(
      targetKm: target.value,
      distanceMeters: distanceMeters,
      useMetricUnits: useMetricUnits,
      distanceSource: distanceSource,
      isVi: isVi,
    ),
    WorkoutTargetType.duration => _formatDurationTarget(
      targetMins: target.value,
      durationSeconds: durationSeconds,
      isVi: isVi,
    ),
    WorkoutTargetType.calories => _formatCaloriesTarget(
      targetKcal: target.value,
      caloriesLessThanOne: caloriesLessThanOne,
      calories: calories,
      isVi: isVi,
    ),
    WorkoutTargetType.none => null,
  };
}
