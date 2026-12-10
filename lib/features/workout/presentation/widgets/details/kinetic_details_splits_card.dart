import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_splits_card.dart';
import 'package:flutter/widgets.dart';

class KineticDetailsSplitsCard extends StatelessWidget {
  const KineticDetailsSplitsCard({
    super.key,
    required this.lapSplits,
    required this.useMetricUnits,
    required this.currentLang,
    this.showSpeed = false,
  });

  final List<WorkoutLapSplit> lapSplits;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final bool showSpeed;

  @override
  Widget build(BuildContext context) => KineticSummarySplitsCard(
    lapSplits: lapSplits,
    useMetricUnits: useMetricUnits,
    currentLang: currentLang,
    showSpeed: showSpeed,
  );
}
