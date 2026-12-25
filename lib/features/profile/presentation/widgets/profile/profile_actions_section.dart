import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/services/achievement_evaluator.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/achievements_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_profile_action_tile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_goal_badge_formatter.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_route_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfileActionsSection extends ConsumerStatefulWidget {
  const ProfileActionsSection({
    super.key,
    required this.currentLang,
    required this.onOpenSecurity,
    required this.onLogout,
  });

  final AppLanguage currentLang;
  final VoidCallback onOpenSecurity;
  final VoidCallback onLogout;

  @override
  ConsumerState<ProfileActionsSection> createState() =>
      _ProfileActionsSectionState();
}

class _ProfileActionsSectionState extends ConsumerState<ProfileActionsSection> {
  List<WorkoutSession>? _cachedWorkouts;
  int? _cachedCurrentStreak;
  int? _cachedLongestStreak;
  String? _cachedAchievementBadge;

  String _resolveAchievementBadge({
    required List<WorkoutSession>? workouts,
    required int currentStreak,
    required int longestStreak,
  }) {
    if (workouts == null) {
      return '--';
    }
    final isSame =
        listEquals(workouts, _cachedWorkouts) &&
        currentStreak == _cachedCurrentStreak &&
        longestStreak == _cachedLongestStreak;
    if (isSame && _cachedAchievementBadge != null) {
      return _cachedAchievementBadge!;
    }
    final totalDistanceKm = WorkoutEligibility.credited(
      workouts,
      metric: FitnessCreditMetric.distance,
    ).fold<double>(0.0, (sum, workout) => sum + workout.distanceKm);
    final badges = AchievementEvaluator.evaluateAchievements(
      workouts: workouts,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      totalDistanceKm: totalDistanceKm,
    );
    final unlocked = badges.where((badge) => badge.isUnlocked).length;
    final formatted = '$unlocked/${badges.length}';
    _cachedWorkouts = List<WorkoutSession>.unmodifiable(workouts);
    _cachedCurrentStreak = currentStreak;
    _cachedLongestStreak = longestStreak;
    _cachedAchievementBadge = formatted;
    return formatted;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final lang = widget.currentLang;
    final isVi = lang == AppLanguage.vi;
    final workouts = ref.watch(
      workoutListProvider.select((async) => async.valueOrNull),
    );
    final currentStreak = ref.watch(
      streakProvider.select((state) => state.currentStreak),
    );
    final longestStreak = ref.watch(
      streakProvider.select((state) => state.longestStreak),
    );
    final activeGoal = ref.watch(
      userGoalProvider.select((async) => async.valueOrNull),
    );
    final useMetricUnits = ref.watch(
      metricUnitsPreferenceProvider.select((async) => async.value ?? true),
    );
    final goalBadge = formatProfileGoalBadge(
      activeGoal: activeGoal,
      useMetricUnits: useMetricUnits,
      currentLang: lang,
    );
    final achievementBadge = _resolveAchievementBadge(
      workouts: workouts,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KineticTokens.spaceXXS,
          ),
          child: Semantics(
            header: true,
            child: Text(
              AppTranslations.get('system_actions', lang),
              style: KineticTypography.cardEyebrowOf(
                colors,
                color: colors.textMuted,
              ),
            ),
          ),
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        KineticCard(
          useLiquidGlass: false,
          borderRadius: KineticTokens.radiusInsetGrouped,
          padding: EdgeInsets.zero,
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(
              KineticTokens.radiusInsetGrouped,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                KineticProfileActionTile(
                  bladeIcon: BladeIconName.target,
                  iconColor: colors.primary,
                  label: isVi ? 'Mục tiêu rèn luyện' : 'Training Goals',
                  badgeText: goalBadge,
                  onTap: () => Navigator.of(context).push(
                    buildProfilePageRoute<void>(
                      context,
                      (_) => const GoalScreen(),
                    ),
                  ),
                ),
                KineticProfileActionTile(
                  bladeIcon: BladeIconName.trophy,
                  iconColor: colors.tertiaryText,
                  label: AppTranslations.get('achievements', lang),
                  badgeText: achievementBadge,
                  onTap: () => Navigator.of(context).push(
                    buildProfilePageRoute<void>(
                      context,
                      (_) => const AchievementsScreen(),
                    ),
                  ),
                ),
                KineticProfileActionTile(
                  bladeIcon: BladeIconName.shield,
                  iconColor: colors.secondary,
                  showChevron: false,
                  label: AppTranslations.get('security', lang),
                  onTap: widget.onOpenSecurity,
                ),
                KineticProfileActionTile(
                  bladeIcon: BladeIconName.logout,
                  isDestructive: true,
                  showDivider: false,
                  label: AppTranslations.get('logout', lang),
                  onTap: widget.onLogout,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
