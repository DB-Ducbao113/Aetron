import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/workout_share_card_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

export 'share/share_aspect_selector.dart' show ShareCardAspect;
export 'share/share_card_themes.dart' show ShareCardTheme;
export 'share/workout_share_card_sheet.dart' show WorkoutShareCardSheet;

Future<void> showWorkoutShareCardSheet({
  required BuildContext context,
  required String activityType,
  required double distanceKm,
  required int durationSeconds,
  required double avgSpeedKmh,
  required int calories,
  MeasurementCoverage? coverage,
  bool isCoverageMalformed = false,
  required int steps,
  required bool useMetricUnits,
  required AppLanguage currentLang,
  DateTime? startedAt,
}) => showKineticGlassSheet<void>(
  context: context,
  builder: (_) => WorkoutShareCardSheet(
    activityType: activityType,
    distanceKm: distanceKm,
    durationSeconds: durationSeconds,
    avgSpeedKmh: avgSpeedKmh,
    calories: calories,
    coverage: coverage,
    isCoverageMalformed: isCoverageMalformed,
    steps: steps,
    useMetricUnits: useMetricUnits,
    currentLang: currentLang,
    startedAt: startedAt,
  ),
);
