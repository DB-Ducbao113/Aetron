import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/home_weekly_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_your_week_bento.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_palette.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeWeeklyGoalSection extends ConsumerWidget {
  const HomeWeeklyGoalSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    final useMetricUnits = ref.watch(
      metricUnitsPreferenceProvider.select((async) => async.value ?? true),
    );
    final weekly = ref.watch(homeWeeklyStatsProvider);
    final hero = ref.watch(homeWeeklyHeroProvider);

    return KineticYourWeekBento(
      weeklyDistanceKm: weekly.weeklyDistanceKm,
      workoutCount: weekly.workoutCount,
      targetDistanceKm: hero.distanceTargetKm,
      targetWorkoutCount: 5,
      dateRangeText: formatHomeWeekDateRange(weekly.startOfWeek),
      isVi: isVi,
      useMetricUnits: useMetricUnits,
      activeWeekdays: weekly.activeWeekdays,
      goalCurrent: hero.current,
      goalEstimated: hero.estimated,
      goalUnavailable: hero.current == null,
      goalTarget: hero.target,
      goalUnit: hero.unit,
      onSetGoalTap: () => Navigator.of(context).push(
        buildKineticAdaptiveRoute<void>(context, (_) => const GoalScreen()),
      ),
      onWeekStripTap: () =>
          openHomeStreakSheet(context, ref.read(streakProvider)),
    );
  }
}
