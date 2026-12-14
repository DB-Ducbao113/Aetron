import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:intl/intl.dart';

final DateFormat _timeFormat = DateFormat('HH:mm', 'en_US');

class HistoryCardMetrics {
  final BladeIconName activityIcon;
  final String activityName;
  final String timeLabel;
  final String distanceValue;
  final String distanceUnit;
  final bool hasDistance;
  final String durationLabel;
  final String paceSpeedLabel;
  final bool isCycling;
  final String semanticLabel;
  final String? verificationLabel;

  const HistoryCardMetrics({
    required this.activityIcon,
    required this.activityName,
    required this.timeLabel,
    required this.distanceValue,
    required this.distanceUnit,
    required this.hasDistance,
    required this.durationLabel,
    required this.paceSpeedLabel,
    required this.isCycling,
    required this.semanticLabel,
    this.verificationLabel,
  });
}

BladeIconName historyActivityIcon(String type) {
  switch (type.toLowerCase()) {
    case 'cycling':
      return BladeIconName.bike;
    case 'walking':
      return BladeIconName.walk;
    case 'running':
    default:
      return BladeIconName.run;
  }
}

String historyActivityName(String type, AppLanguage lang) {
  final isVi = lang == AppLanguage.vi;
  switch (type.toLowerCase()) {
    case 'cycling':
      return isVi ? 'Đạp xe' : 'Cycling';
    case 'walking':
      return isVi ? 'Đi bộ' : 'Walking';
    case 'running':
    default:
      return isVi ? 'Chạy bộ' : 'Running';
  }
}

String formatHistoryEnglishWorkoutWord(int count) =>
    count == 1 ? 'workout' : 'workouts';

String formatHistoryUnavailableText(AppLanguage lang) =>
    lang == AppLanguage.vi ? 'chưa có dữ liệu' : 'unavailable';

String formatHistoryDuration(int durationSec) => durationSec > 0
    ? WorkoutFormatters.formatDurationFromSeconds(durationSec)
    : '00:00';

String formatHistorySpeed(double speedKmh, {required bool useMetricUnits}) {
  final value = useMetricUnits
      ? speedKmh
      : WorkoutFormatters.kmhToMph(speedKmh);
  final unit = WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits);
  return '${value.toStringAsFixed(1)} $unit';
}

String _formatDistanceDigits(
  double distanceKm, {
  required bool hasDistance,
  required bool useMetricUnits,
}) {
  if (!hasDistance) {
    return '—';
  }
  final converted = useMetricUnits
      ? distanceKm
      : WorkoutFormatters.kmToMi(distanceKm);
  return converted.toStringAsFixed(2);
}

String _formatCardRate({
  required bool isCycling,
  required double distanceKm,
  required int durationSec,
  required MeasurementCoverageResolution resolved,
  required bool useMetricUnits,
}) {
  if (isCycling) {
    final speedKmh = WorkoutFormatters.computePrimaryAvgSpeedKmh(
      distanceKm: distanceKm,
      elapsedActiveSec: durationSec,
      coverage: resolved.coverage,
      isCoverageMalformed: resolved.isMalformed,
    );
    if (speedKmh == null) {
      return '—';
    }
    return formatHistorySpeed(speedKmh, useMetricUnits: useMetricUnits);
  }
  return WorkoutFormatters.formatPaceFromDistanceAndDuration(
    distanceKm: distanceKm,
    durationSec: durationSec,
    coverage: resolved.coverage,
    isCoverageMalformed: resolved.isMalformed,
    useMetric: useMetricUnits,
  );
}

String _resolveRateTitle(bool isCycling, bool isVi) {
  if (isCycling) {
    return isVi ? 'tốc độ trung bình' : 'average speed';
  }
  return isVi ? 'nhịp độ trung bình' : 'average pace';
}

String _buildCardSemanticLabel({
  required AppLanguage lang,
  required bool isCycling,
  required String activityName,
  required String timeLabel,
  required bool hasDistance,
  required String distanceValue,
  required String unitLower,
  required String durationLabel,
  required String paceSpeedLabel,
}) {
  final isVi = lang == AppLanguage.vi;
  final unavailable = isVi ? 'chưa có' : 'unavailable';
  final noDistanceText = isVi ? 'chưa có quãng đường' : 'no distance data';
  final distanceSpoken = hasDistance
      ? '$distanceValue $unitLower'
      : noDistanceText;
  final rateTitle = _resolveRateTitle(isCycling, isVi);
  final rateMissing = paceSpeedLabel == '—' || paceSpeedLabel == '--';
  final rateSpoken = rateMissing
      ? '$rateTitle $unavailable'
      : '$rateTitle $paceSpeedLabel';
  return '$activityName, $timeLabel, $distanceSpoken, '
      '$durationLabel, $rateSpoken';
}

String? historyVerificationLabel(WorkoutSession workout, AppLanguage language) {
  final isVi = language == AppLanguage.vi;
  return switch (WorkoutEligibility.status(workout)) {
    WorkoutEligibilityStatus.pending =>
      isVi ? 'Đang chờ xác minh' : 'Verification pending',
    WorkoutEligibilityStatus.unverified =>
      isVi ? 'Chưa xác minh · Không được tính' : 'Unverified · Not credited',
    WorkoutEligibilityStatus.invalid =>
      isVi
          ? 'Không đủ điều kiện · Không được tính'
          : 'Ineligible · Not credited',
    _ => null,
  };
}

HistoryCardMetrics formatHistoryCardMetrics({
  required WorkoutSession workout,
  required bool useMetricUnits,
  required AppLanguage currentLang,
  MeasurementCoverageResolution? measurement,
}) {
  final isCycling = workout.activityType.toLowerCase() == 'cycling';
  final activityName = historyActivityName(workout.activityType, currentLang);
  final timeLabel = _timeFormat.format(workout.startedAt.toLocal());
  final resolved = measurement ?? workout.measurementCoverage;
  final hasDistance = WorkoutFormatters.canDisplayDistance(
    distanceKm: workout.distanceKm,
    distanceAvailability: resolved.coverage?.metricAvailability.distance,
    isCoverageMalformed: resolved.isMalformed,
  );
  final unitLower = WorkoutFormatters.distanceUnitLabel(
    useMetric: useMetricUnits,
  );
  final distanceValue = _formatDistanceDigits(
    workout.distanceKm,
    hasDistance: hasDistance,
    useMetricUnits: useMetricUnits,
  );
  final durationLabel = formatHistoryDuration(workout.durationSec);
  final paceSpeedLabel = _formatCardRate(
    isCycling: isCycling,
    distanceKm: workout.distanceKm,
    durationSec: workout.durationSec,
    resolved: resolved,
    useMetricUnits: useMetricUnits,
  );
  final verificationLabel = historyVerificationLabel(workout, currentLang);
  return HistoryCardMetrics(
    activityIcon: historyActivityIcon(workout.activityType),
    activityName: activityName,
    timeLabel: timeLabel,
    distanceValue: distanceValue,
    distanceUnit: hasDistance ? unitLower.toUpperCase() : '',
    hasDistance: hasDistance,
    durationLabel: durationLabel,
    paceSpeedLabel: paceSpeedLabel,
    isCycling: isCycling,
    verificationLabel: verificationLabel,
    semanticLabel:
        _buildCardSemanticLabel(
          lang: currentLang,
          isCycling: isCycling,
          activityName: activityName,
          timeLabel: timeLabel,
          hasDistance: hasDistance,
          distanceValue: distanceValue,
          unitLower: unitLower,
          durationLabel: durationLabel,
          paceSpeedLabel: paceSpeedLabel,
        ) +
        (verificationLabel == null ? '' : ', $verificationLabel'),
  );
}
