import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_metrics.dart';

String _activityNoun(ShareActivityKind kind, {required bool isVi}) {
  if (isVi) {
    return switch (kind) {
      ShareActivityKind.cycling => 'đạp xe',
      ShareActivityKind.walking => 'đi bộ',
      ShareActivityKind.hiking => 'leo núi',
      ShareActivityKind.running || ShareActivityKind.other => 'chạy bộ',
    };
  }
  return switch (kind) {
    ShareActivityKind.cycling => 'cycling',
    ShareActivityKind.walking => 'walking',
    ShareActivityKind.hiking => 'hiking',
    ShareActivityKind.running || ShareActivityKind.other => 'running',
  };
}

String formatShareCaptionFromMetrics(
  ShareCardMetrics metrics, {
  required AppLanguage currentLang,
}) {
  final isVi = currentLang == AppLanguage.vi;
  final scope = metrics.hasPartialCalories
      ? (isVi ? ' (Chỉ phần GPS đủ dữ liệu)' : ' (Supported GPS portion only)')
      : '';
  final energy = metrics.hasCalories
      ? ' 🔥 ${metrics.caloriesDisplay}$scope'
      : '';
  final duration = metrics.durationDisplay;

  if (!metrics.canShowDistance) {
    final noun = _activityNoun(metrics.activityKind, isVi: isVi);
    if (isVi) {
      return 'Đã ghi buổi $noun $duration (Quãng đường: chưa có dữ liệu) cùng Aetron!$energy\n\n#Aetron #Fitness #Workout';
    }
    return 'Recorded a $noun session lasting $duration (Distance unavailable) with Aetron!$energy\n\n#Aetron #Fitness #Workout';
  }

  final distance = metrics.distanceDisplay;
  if (metrics.activityKind == ShareActivityKind.cycling) {
    final speed = metrics.speedDisplay;
    if (isVi) {
      return '🚴 Vừa hoàn thành $distance trong $duration (Tốc độ TB: $speed) cùng Aetron!$energy\n\n#Aetron #Fitness #DapXe #Workout';
    }
    return '🚴 Just completed $distance in $duration (Avg Speed: $speed) with Aetron!$energy\n\n#Aetron #Fitness #Cycling #Workout';
  }

  final pace = metrics.paceDisplay;
  if (metrics.activityKind == ShareActivityKind.walking) {
    if (isVi) {
      return '🚶 Vừa hoàn thành $distance trong $duration (Nhịp độ: $pace) cùng Aetron!$energy\n\n#Aetron #Fitness #DiBo #Workout';
    }
    return '🚶 Just walked $distance in $duration (Avg Pace: $pace) with Aetron!$energy\n\n#Aetron #Fitness #Walking #Workout';
  }

  if (metrics.activityKind == ShareActivityKind.hiking) {
    if (isVi) {
      return '🥾 Vừa hoàn thành $distance trong $duration (Nhịp độ: $pace) cùng Aetron!$energy\n\n#Aetron #Fitness #LeoNui #Workout';
    }
    return '🥾 Just hiked $distance in $duration (Avg Pace: $pace) with Aetron!$energy\n\n#Aetron #Fitness #Hiking #Workout';
  }

  if (isVi) {
    return '🏃 Vừa hoàn thành $distance trong $duration (Nhịp độ: $pace) cùng Aetron!$energy\n\n#Aetron #Fitness #ChayBo #Workout';
  }
  return '🏃 Just crushed $distance in $duration (Avg Pace: $pace) with Aetron!$energy\n\n#Aetron #Fitness #Running #Workout';
}

String buildShareCaption({
  required String activityType,
  required double distanceKm,
  required int durationSeconds,
  required double avgSpeedKmh,
  required int calories,
  MeasurementCoverage? coverage,
  bool isCoverageMalformed = false,
  required bool useMetricUnits,
  required AppLanguage currentLang,
}) {
  final metrics = ShareCardMetrics.resolve(
    activityType: activityType,
    distanceKm: distanceKm,
    durationSeconds: durationSeconds,
    avgSpeedKmh: avgSpeedKmh,
    calories: calories,
    steps: 0,
    useMetricUnits: useMetricUnits,
    currentLang: currentLang,
    coverage: coverage,
    isCoverageMalformed: isCoverageMalformed,
  );
  return formatShareCaptionFromMetrics(metrics, currentLang: currentLang);
}
