import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/stop_sheet_telemetry_grid.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

String _resolvePaceOrSpeedValue({
  required bool isCycling,
  required bool useMetricUnits,
  required double effectiveKmh,
}) {
  if (isCycling) {
    final converted = useMetricUnits
        ? effectiveKmh
        : safeNonNegativeFinite(WorkoutFormatters.kmhToMph(effectiveKmh));
    return converted.toStringAsFixed(1);
  }
  if (effectiveKmh <= 0.1) {
    return '—';
  }
  return WorkoutFormatters.formatPaceFromSpeedKmh(
    effectiveKmh,
    useMetric: useMetricUnits,
  ).replaceAll('/km', '').replaceAll('/mi', '');
}

String _resolvePaceOrSpeedUnit({
  required bool isCycling,
  required bool useMetricUnits,
  required String value,
}) {
  if (value == '—') {
    return '';
  }
  if (isCycling) {
    return WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits);
  }
  return useMetricUnits ? '/km' : '/mi';
}

List<StopSheetTelemetryCell> buildStopSheetTelemetryItems({
  required double distanceMeters,
  required int durationSeconds,
  required int caloriesBurned,
  required double speedKmh,
  required double? avgSpeedKmh,
  required String distanceSource,
  required bool caloriesAvailable,
  bool caloriesLessThanOne = false,
  required String activityType,
  required bool useMetricUnits,
  required bool isVi,
}) {
  final distance = formatLiveDistance(
    distanceMeters: distanceMeters,
    useMetricUnits: useMetricUnits,
    distanceSource: distanceSource,
    isVi: isVi,
  );
  final durationDisplay = WorkoutFormatters.formatElapsedClock(
    safeNonNegativeInt(durationSeconds),
  );
  final isCycling = ActivityVisualSpec.isCyclingType(activityType);
  final effectiveKmh = safeNonNegativeFinite(avgSpeedKmh ?? speedKmh);
  final cycleLabel = isVi ? 'Tốc độ TB' : 'Avg Speed';
  final runLabel = isVi ? 'Nhịp độ TB' : 'Avg Pace';
  final paceValue = _resolvePaceOrSpeedValue(
    isCycling: isCycling,
    useMetricUnits: useMetricUnits,
    effectiveKmh: effectiveKmh,
  );
  final safeCalories = safeNonNegativeInt(caloriesBurned);

  return <StopSheetTelemetryCell>[
    StopSheetTelemetryCell(
      label: isVi ? 'Quãng đường' : 'Distance',
      value: distance.valueText,
      unit: distance.unitText,
    ),
    StopSheetTelemetryCell(
      label: isVi ? 'Thời gian' : 'Duration',
      value: durationDisplay,
      unit: '',
    ),
    StopSheetTelemetryCell(
      label: isCycling ? cycleLabel : runLabel,
      value: paceValue,
      unit: _resolvePaceOrSpeedUnit(
        isCycling: isCycling,
        useMetricUnits: useMetricUnits,
        value: paceValue,
      ),
    ),
    if (caloriesAvailable)
      StopSheetTelemetryCell(
        label: isVi ? 'Calo' : 'Calories',
        value: formatLiveCalories(
          safeCalories,
          lessThanOne: caloriesLessThanOne,
        ),
        unit: 'kcal',
      ),
  ];
}
