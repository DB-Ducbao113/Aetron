import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:flutter/widgets.dart';

const Set<String> _cyclingTypes = {'cycling', 'bike'};
const String _emDash = '—';

@immutable
class RecentActivityViewData {
  final String title;
  final String subtitle;
  final BladeIconName activityBlade;
  final IconData activityIcon;
  final String distanceValue;
  final String distanceLabel;
  final String distanceSemantic;
  final String durationValue;
  final String durationLabel;
  final String secondaryValue;
  final String secondaryLabel;
  final String secondarySemantic;
  final bool expectGpsRoute;
  final String semanticSummary;

  const RecentActivityViewData({
    required this.title,
    required this.subtitle,
    required this.activityBlade,
    required this.activityIcon,
    required this.distanceValue,
    required this.distanceLabel,
    required this.distanceSemantic,
    required this.durationValue,
    required this.durationLabel,
    required this.secondaryValue,
    required this.secondaryLabel,
    required this.secondarySemantic,
    required this.expectGpsRoute,
    required this.semanticSummary,
  });
}

BladeIconName _resolveBladeIcon(String normalizedType) {
  if (_cyclingTypes.contains(normalizedType)) {
    return BladeIconName.bike;
  }
  if (normalizedType == 'walking' || normalizedType == 'walk') {
    return BladeIconName.walk;
  }
  return BladeIconName.run;
}

String _pickLocaleMode(
  String viIn,
  String viOut,
  String enIn,
  String enOut,
  bool isIndoor,
  bool isVi,
) {
  final pair = isVi ? (viIn, viOut) : (enIn, enOut);
  return isIndoor ? pair.$1 : pair.$2;
}

String _resolveTitle(
  String rawType,
  String normalizedType,
  bool isIndoor,
  bool isVi,
) {
  final known = switch (normalizedType) {
    'cycling' || 'bike' => _pickLocaleMode(
      'Đạp xe trong nhà',
      'Đạp xe ngoài trời',
      'Indoor cycling',
      'Outdoor cycling',
      isIndoor,
      isVi,
    ),
    'running' || 'run' => _pickLocaleMode(
      'Chạy bộ trong nhà',
      'Chạy bộ ngoài trời',
      'Indoor run',
      'Outdoor run',
      isIndoor,
      isVi,
    ),
    'walking' || 'walk' => _pickLocaleMode(
      'Đi bộ trong nhà',
      'Đi bộ ngoài trời',
      'Indoor walk',
      'Outdoor walk',
      isIndoor,
      isVi,
    ),
    _ => null,
  };
  if (known != null) return known;
  if (isVi) return 'Buổi tập';
  if (rawType.isEmpty) return 'Workout';
  return '${rawType[0].toUpperCase()}${rawType.substring(1)}';
}

String _formatTimestamp(DateTime startedAt, bool isVi) {
  final local = startedAt.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final workoutDay = DateTime(local.year, local.month, local.day);
  final dayDiff = today.difference(workoutDay).inDays;
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  final timeText = '$hh:$mm';
  if (dayDiff == 0) {
    return isVi ? 'Hôm nay, $timeText' : 'Today, $timeText';
  }
  if (dayDiff == 1) {
    return isVi ? 'Hôm qua, $timeText' : 'Yesterday, $timeText';
  }
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return '$day/$month, $timeText';
}

(String, String, String) _resolveDistance(
  WorkoutSession workout,
  MeasurementCoverageResolution measurement,
  bool useMetricUnits,
  bool isVi,
) {
  final available = WorkoutFormatters.canDisplayDistance(
    distanceKm: workout.distanceKm,
    distanceAvailability: measurement.coverage?.metricAvailability.distance,
    isCoverageMalformed: measurement.isMalformed,
  );
  if (!available) {
    final label = isVi ? 'Quãng đường' : 'Distance';
    final semantic = isVi
        ? 'Quãng đường chưa có dữ liệu'
        : 'Distance unavailable';
    return (_emDash, label, semantic);
  }
  final amount = useMetricUnits
      ? workout.distanceKm
      : WorkoutFormatters.kmToMi(workout.distanceKm);
  final value = amount.toStringAsFixed(2);
  final unit = WorkoutFormatters.distanceUnitLabel(useMetric: useMetricUnits);
  return (value, unit, '$value $unit');
}

(String, String, String) _resolveSecondary(
  WorkoutSession workout,
  MeasurementCoverageResolution measurement,
  bool isCycling,
  bool useMetricUnits,
  bool isVi,
) {
  if (isCycling) {
    final speedKmh = WorkoutFormatters.computePrimaryAvgSpeedKmh(
      distanceKm: workout.distanceKm,
      elapsedActiveSec: workout.durationSec,
      coverage: measurement.coverage,
      isCoverageMalformed: measurement.isMalformed,
    );
    if (speedKmh == null) {
      final label = isVi ? 'Tốc độ' : 'Speed';
      final semantic = isVi ? 'Tốc độ chưa có dữ liệu' : 'Speed unavailable';
      return (_emDash, label, semantic);
    }
    final speed = useMetricUnits
        ? speedKmh
        : WorkoutFormatters.kmhToMph(speedKmh);
    final value = speed.toStringAsFixed(1);
    final unit = WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits);
    return (value, unit, '$value $unit');
  }
  final pace = WorkoutFormatters.formatPaceFromDistanceAndDuration(
    distanceKm: workout.distanceKm,
    durationSec: workout.durationSec,
    coverage: measurement.coverage,
    isCoverageMalformed: measurement.isMalformed,
    useMetric: useMetricUnits,
  ).trim();
  final label = isVi ? 'Nhịp độ' : 'Pace';
  if (pace.isEmpty || pace == '--') {
    final semantic = isVi ? 'Nhịp độ chưa có dữ liệu' : 'Pace unavailable';
    return (_emDash, label, semantic);
  }
  return (pace, label, '$label $pace');
}

RecentActivityViewData mapRecentActivity(
  WorkoutSession workout, {
  required bool useMetricUnits,
  required bool isVi,
}) {
  final rawType = workout.activityType.trim();
  final normalizedType = rawType.toLowerCase();
  final isCycling = _cyclingTypes.contains(normalizedType);
  final isIndoor = workout.mode.trim().toLowerCase() == 'indoor';
  final measurement = workout.measurementCoverage;
  final blade = _resolveBladeIcon(normalizedType);
  final icon = BladeIcon.iconDataFor(blade);
  final title = _resolveTitle(rawType, normalizedType, isIndoor, isVi);
  final subtitle = _formatTimestamp(workout.startedAt, isVi);
  final (distVal, distLabel, distSem) = _resolveDistance(
    workout,
    measurement,
    useMetricUnits,
    isVi,
  );
  final durationValue = WorkoutFormatters.formatElapsedClock(
    workout.durationSec,
  );
  final durationLabel = isVi ? 'Thời gian' : 'Duration';
  final (secVal, secLabel, secSem) = _resolveSecondary(
    workout,
    measurement,
    isCycling,
    useMetricUnits,
    isVi,
  );
  final actionHint = isVi ? 'nhấn để xem chi tiết' : 'tap to view details';
  final summary =
      '$title, $subtitle, $distSem, $durationLabel $durationValue, $secSem, $actionHint';

  return RecentActivityViewData(
    title: title,
    subtitle: subtitle,
    activityBlade: blade,
    activityIcon: icon,
    distanceValue: distVal,
    distanceLabel: distLabel,
    distanceSemantic: distSem,
    durationValue: durationValue,
    durationLabel: durationLabel,
    secondaryValue: secVal,
    secondaryLabel: secLabel,
    secondarySemantic: secSem,
    expectGpsRoute: !isIndoor,
    semanticSummary: summary,
  );
}
