import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_eval_cache.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_records_sliver.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_sliver_builders.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_achievements_top_bar.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_next_milestone_spotlight.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_overall_progress_card.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_route_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AchievementsScreen extends ConsumerStatefulWidget {
  const AchievementsScreen({super.key});

  @override
  ConsumerState<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends ConsumerState<AchievementsScreen> {
  static const List<WorkoutSession> _emptyWorkouts = <WorkoutSession>[];

  final _scrollController = ScrollController();
  final _evalCache = AchievementEvaluationCache();
  BadgeCategory _selectedCategory = BadgeCategory.all;
  bool _showRecords = false;
  bool _scrolled = false;
  String _recordActivity = 'running';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _evalCache.clear();
    super.dispose();
  }

  void _handleScroll() {
    if (!mounted || _scrollController.positions.length != 1) {
      return;
    }
    final offset = _scrollController.offset;
    if (!offset.isFinite) {
      return;
    }
    final next = offset > 4.0;
    if (next != _scrolled) {
      setState(() => _scrolled = next);
    }
  }

  String? _watchSafeUserId() {
    try {
      return ref.watch(currentUserIdProvider);
    } catch (_) {
      return null;
    }
  }

  List<Widget> _buildSlivers({
    required BuildContext context,
    required AppLanguage currentLang,
    required bool useMetricUnits,
    required String? userId,
    required AchievementBadgeSummary summary,
    required List<WorkoutSession> workouts,
    required int longestStreak,
    required double hPad,
    required double topPadding,
    required double contentWidth,
    required KineticLayoutMetrics metrics,
  }) {
    final totalCount = summary.badges.length;
    final progress = totalCount > 0 ? summary.unlockedCount / totalCount : 0.0;
    final nextMilestone = summary.nextMilestone;
    final progressCard = KineticOverallProgressCard(
      currentLang: currentLang,
      unlockedCount: summary.unlockedCount,
      totalCount: totalCount,
      overallProgress: progress,
      totalWorkouts: summary.workoutCount,
      longestStreak: longestStreak,
      totalDistanceKm: summary.totalDistanceKm,
      useMetricUnits: useMetricUnits,
    );
    final spotlight = nextMilestone == null
        ? null
        : KineticNextMilestoneSpotlight(
            badge: nextMilestone,
            currentLang: currentLang,
            useMetricUnits: useMetricUnits,
          );
    final bottomSpace =
        MediaQuery.viewPaddingOf(context).bottom + KineticTokens.spaceXL;
    final overviewSliver = buildAchievementOverviewSliver(
      currentLang: currentLang,
      hPad: hPad,
      topPadding: topPadding,
      contentWidth: contentWidth,
      metrics: metrics,
      progressCard: progressCard,
      spotlight: spotlight,
      showRecords: _showRecords,
      onShowRecordsChanged: (value) => setState(() => _showRecords = value),
    );
    if (_showRecords) {
      return [
        overviewSliver,
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, bottomSpace),
          sliver: SliverToBoxAdapter(
            child: AchievementRecordsSection(
              currentLang: currentLang,
              recordActivity: _recordActivity,
              records: _evalCache.evaluateRecords(
                workouts,
                _recordActivity,
                userId: userId,
              ),
              useMetricUnits: useMetricUnits,
              onActivityChanged: (value) =>
                  setState(() => _recordActivity = value),
            ),
          ),
        ),
      ];
    }
    return [
      overviewSliver,
      ...buildAchievementBadgeSlivers(
        currentLang: currentLang,
        useMetricUnits: useMetricUnits,
        selectedCategory: _selectedCategory,
        allBadges: summary.badges,
        spotlight: spotlight,
        splitOverview: shouldSplitAchievementOverview(
          metrics: metrics,
          contentWidth: contentWidth,
          hasSpotlight: spotlight != null,
        ),
        hPad: hPad,
        bottomSpace: bottomSpace,
        contentWidth: contentWidth,
        metrics: metrics,
        onSelectCategory: (cat) => setState(() => _selectedCategory = cat),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final userId = _watchSafeUserId();
    final workoutState = ref.watch(workoutListProvider);
    if (workoutState.isLoading && !workoutState.hasValue) {
      return Scaffold(
        backgroundColor: colors.background,
        body: Center(
          child: Semantics(
            label: currentLang == AppLanguage.vi
                ? 'Đang tải thành tích'
                : 'Loading achievements',
            child: KineticActivitySpinner(color: colors.primary, size: 28),
          ),
        ),
      );
    }
    final workouts = workoutState.valueOrNull ?? _emptyWorkouts;
    final streak = ref.watch(streakProvider);
    final useMetricUnits =
        ref.watch(metricUnitsPreferenceProvider).valueOrNull ?? true;
    final summary = _evalCache.evaluateBadges(workouts, streak, userId: userId);
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final headerInset = estimateProfileHeaderInset(context);
    final metrics = KineticAdaptiveLayout.of(context);

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        topSafeArea: false,
        showBottomScrim: false,
        child: Stack(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final maxWidth = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : 390.0;
                final contentWidth = (maxWidth - hPad * 2)
                    .clamp(0.0, maxWidth)
                    .toDouble();
                return CustomScrollView(
                  controller: _scrollController,
                  slivers: _buildSlivers(
                    context: context,
                    currentLang: currentLang,
                    useMetricUnits: useMetricUnits,
                    userId: userId,
                    summary: summary,
                    workouts: workouts,
                    longestStreak: streak.longestStreak,
                    hPad: hPad,
                    topPadding: headerInset + KineticTokens.spaceXS,
                    contentWidth: contentWidth,
                    metrics: metrics,
                  ),
                );
              },
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: KineticAchievementsTopBar(
                currentLang: currentLang,
                unlockedCount: summary.unlockedCount,
                totalCount: summary.badges.length,
                scrolled: _scrolled,
                horizontalPadding: hPad,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
