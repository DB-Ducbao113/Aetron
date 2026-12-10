import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

enum LapDeltaDirection { faster, slower, steady, none }

@immutable
class LiveLapToastViewData {
  const LiveLapToastViewData({
    required this.indexLabel,
    required this.title,
    required this.paceText,
    required this.paceSubtitle,
    required this.deltaText,
    required this.accentColor,
    required this.direction,
    required this.announcement,
  });

  final String indexLabel;
  final String title;
  final String paceText;
  final String paceSubtitle;
  final String? deltaText;
  final Color accentColor;
  final LapDeltaDirection direction;
  final String announcement;
}

String _buildLapTitle(
  WorkoutLapSplit split, {
  required bool useMetricUnits,
  required bool isVi,
}) {
  final safeIndex = safeNonNegativeInt(split.index);
  if (useMetricUnits) {
    return isVi ? 'Hoàn thành KM $safeIndex' : 'KM $safeIndex complete';
  }
  final rawKm = safeNonNegativeFinite(split.distanceKm);
  final effectiveKm = rawKm > 0.0 ? rawKm : 1.0;
  final miles = safeNonNegativeFinite(
    WorkoutFormatters.kmToMi(effectiveKm),
  ).toStringAsFixed(2);
  if (isVi) {
    return 'Hoàn thành KM $safeIndex ($miles mi)';
  }
  return 'KM $safeIndex ($miles mi) complete';
}

({String text, Color color, LapDeltaDirection direction}) _buildLapDelta(
  WorkoutLapSplit split,
  WorkoutLapSplit prev, {
  required bool isVi,
  required KineticColors colors,
  required bool highContrast,
}) {
  final safeCurrent = safeNonNegativeInt(split.durationSeconds);
  final safePrev = safeNonNegativeInt(prev.durationSeconds);
  final prevIndex = safeNonNegativeInt(prev.index);
  final diffSec = safePrev - safeCurrent;
  if (diffSec > 1) {
    final text = isVi
        ? 'Nhanh hơn ${diffSec}s /km so với KM $prevIndex'
        : '${diffSec}s faster/km vs KM $prevIndex';
    return (
      text: text,
      color: resolveRecordSuccessInk(colors, highContrast: highContrast),
      direction: LapDeltaDirection.faster,
    );
  }
  if (diffSec < -1) {
    final absDiff = -diffSec;
    final text = isVi
        ? 'Chậm hơn ${absDiff}s /km so với KM $prevIndex'
        : '${absDiff}s slower/km vs KM $prevIndex';
    return (
      text: text,
      color: resolveRecordWarningInk(colors, highContrast: highContrast),
      direction: LapDeltaDirection.slower,
    );
  }
  return (
    text: isVi ? 'Giữ nhịp đều' : 'Steady pace',
    color: colors.primary,
    direction: LapDeltaDirection.steady,
  );
}

LiveLapToastViewData buildLiveLapToastData({
  required WorkoutLapSplit split,
  required WorkoutLapSplit? previousSplit,
  required bool useMetricUnits,
  required bool isVi,
  required KineticColors colors,
  required bool highContrast,
}) {
  final title = _buildLapTitle(
    split,
    useMetricUnits: useMetricUnits,
    isVi: isVi,
  );
  final safeDuration = safeNonNegativeInt(split.durationSeconds).toDouble();
  final rawKm = safeNonNegativeFinite(split.distanceKm);
  final paceSecPerKm = rawKm > 0.05 ? safeDuration / rawKm : safeDuration;
  final paceText = WorkoutFormatters.formatPaceFromSecondsPerKm(
    safeNonNegativeFinite(paceSecPerKm),
    useMetric: useMetricUnits,
  );
  final paceSubtitle = isVi ? 'Nhịp độ chặng' : 'Split pace';
  final delta = previousSplit == null
      ? null
      : _buildLapDelta(
          split,
          previousSplit,
          isVi: isVi,
          colors: colors,
          highContrast: highContrast,
        );
  final announcement = <String>[
    title,
    '$paceSubtitle $paceText',
    if (delta != null) delta.text,
  ].join(', ');
  return LiveLapToastViewData(
    indexLabel: '${safeNonNegativeInt(split.index)}',
    title: title,
    paceText: paceText,
    paceSubtitle: paceSubtitle,
    deltaText: delta?.text,
    accentColor: delta?.color ?? colors.primary,
    direction: delta?.direction ?? LapDeltaDirection.none,
    announcement: announcement,
  );
}
