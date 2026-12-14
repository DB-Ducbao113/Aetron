import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_empty_panel.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_goal_progress_card.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_split_layout.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_activity_mix_bento.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_analytics_header.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_key_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_performance_story_bento.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_recovery_guidance_card.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/personal_records_trophy_wall.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_calculator.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_chart_data_table.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class AnalyticsScreenBody extends StatelessWidget {
  const AnalyticsScreenBody({
    super.key,
    required this.hasAnyWorkouts,
    required this.filtered,
    required this.telemetryFiltered,
    required this.comparison,
    required this.records,
    required this.coverageById,
    required this.workoutSportById,
    required this.period,
    required this.selectedSport,
    required this.onPeriodChanged,
    required this.onSportChanged,
    required this.onStartWorkout,
    required this.goalProgress,
    required this.goalPeriod,
    required this.currentLang,
    required this.useMetricUnits,
    required this.isOffline,
    required this.horizontalPadding,
    this.showTitleInHeader = true,
  });

  final bool hasAnyWorkouts;
  final List<WorkoutSession> filtered;
  final List<WorkoutSession> telemetryFiltered;
  final AnalyticsPeriodComparison comparison;
  final DetailedPersonalRecords records;
  final Map<String, CachedWorkoutCoverage> coverageById;
  final Map<String, String> workoutSportById;
  final TimePeriod period;
  final String selectedSport;
  final ValueChanged<TimePeriod> onPeriodChanged;
  final ValueChanged<String> onSportChanged;
  final VoidCallback onStartWorkout;
  final GoalProgress? goalProgress;
  final GoalPeriod? goalPeriod;
  final AppLanguage currentLang;
  final bool useMetricUnits;
  final bool isOffline;
  final double horizontalPadding;
  final bool showTitleInHeader;

  bool get _isVi => currentLang == AppLanguage.vi;

  Widget _header() => KineticAnalyticsHeader(
    selectedPeriod: period,
    onPeriodChanged: onPeriodChanged,
    isOffline: isOffline,
    isVi: _isVi,
    showTitle: showTitleInHeader,
  );

  Widget _story({required bool showTableToggle}) => RepaintBoundary(
    child: KineticPerformanceStoryBento(
      workouts: filtered,
      period: period,
      currentDistanceKm: comparison.currentDistanceKm,
      previousDistanceKm: comparison.previousDistanceKm,
      useMetricUnits: useMetricUnits,
      isVi: _isVi,
      showInlineTableToggle: showTableToggle,
      coverageById: coverageById,
    ),
  );

  Widget _keyMetrics() => RepaintBoundary(
    child: KineticKeyTelemetryBento(
      workouts: telemetryFiltered,
      useMetricUnits: useMetricUnits,
      isVi: _isVi,
      coverageById: coverageById,
    ),
  );

  Widget _activityMix() => RepaintBoundary(
    child: KineticActivityMixBento(
      workouts: filtered,
      useMetricUnits: useMetricUnits,
      isVi: _isVi,
      coverageById: coverageById,
    ),
  );

  Widget _trophyWall() => RepaintBoundary(
    child: PersonalRecordsTrophyWall(
      records: records,
      useMetricUnits: useMetricUnits,
      currentLang: currentLang,
      selectedSport: selectedSport,
      onSportChanged: onSportChanged,
      workoutSportById: workoutSportById,
    ),
  );

  Widget _goalOnly() => AnalyticsGoalProgressCard(
    progress: goalProgress,
    goalPeriod: goalPeriod,
    currentLang: currentLang,
  );

  Widget _goalRecoveryGroup() => RepaintBoundary(
    child: KineticCard(
      useLiquidGlass: false,
      padding: EdgeInsets.zero,
      borderRadius: KineticTokens.radiusCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(17),
            child: AnalyticsGoalProgressCard(
              progress: goalProgress,
              goalPeriod: goalPeriod,
              currentLang: currentLang,
              embedded: true,
            ),
          ),
          const KineticHairline(indent: 17, endIndent: 17),
          Padding(
            padding: const EdgeInsets.all(17),
            child: KineticRecoveryGuidanceCard(
              workouts: filtered,
              isVi: _isVi,
              period: period,
              embedded: true,
              coverageById: coverageById,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _emptyPanel() => AnalyticsEmptyPanel(
    period: period,
    currentLang: currentLang,
    onStartWorkout: onStartWorkout,
  );

  Widget _splitStoryTable(KineticColors colors) {
    final metrics = computeStoryBentoMetrics(
      workouts: filtered,
      period: period,
      currentDistanceKm: comparison.currentDistanceKm,
      previousDistanceKm: comparison.previousDistanceKm,
      useMetricUnits: useMetricUnits,
      isVi: _isVi,
      coverageById: coverageById,
    );
    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.all(16),
      borderRadius: KineticTokens.radiusCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              _isVi ? 'Chi tiết theo thứ' : 'Weekday breakdown',
              style: KineticTypography.cardEyebrowOf(
                colors,
                color: colors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          StoryChartDataTable(metrics: metrics),
        ],
      ),
    );
  }

  Widget _spacedColumn(List<Widget> items) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(height: KineticTokens.spaceMD),
        items[i],
      ],
    ],
  );

  List<Widget> _compactItems(bool isPeriodEmpty) {
    if (isPeriodEmpty) {
      return [
        _emptyPanel(),
        if (hasAnyWorkouts) _goalOnly(),
        if (hasAnyWorkouts) _trophyWall(),
      ];
    }
    return [
      KineticEntrance(index: 0, child: _story(showTableToggle: true)),
      KineticEntrance(index: 1, child: _keyMetrics()),
      KineticEntrance(index: 2, child: _activityMix()),
      KineticEntrance(index: 3, child: _goalRecoveryGroup()),
      KineticEntrance(index: 4, child: _trophyWall()),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isPeriodEmpty = !hasAnyWorkouts || filtered.isEmpty;
    final key = ValueKey('analytics_${period.name}_$isPeriodEmpty');
    final metrics = KineticAdaptiveLayout.of(context);
    if (metrics.isSplitHorizontal || metrics.isTabletop) {
      final primary = _spacedColumn([
        _header(),
        if (isPeriodEmpty)
          _emptyPanel()
        else ...[
          _story(showTableToggle: false),
          _activityMix(),
        ],
      ]);
      final secondary = _spacedColumn(
        isPeriodEmpty
            ? [
                if (hasAnyWorkouts) _goalOnly(),
                if (hasAnyWorkouts) _trophyWall(),
              ]
            : [
                _splitStoryTable(context.kinetic),
                _keyMetrics(),
                _goalRecoveryGroup(),
                _trophyWall(),
              ],
      );
      return AnalyticsSplitLayout(
        metrics: metrics,
        horizontalPadding: horizontalPadding,
        transitionKey: key,
        primary: primary,
        secondary: secondary,
      );
    }
    final duration = analyticsMotionDuration(context, KineticTokens.motionTab);
    return _spacedColumn([
      _header(),
      AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: KeyedSubtree(
          key: key,
          child: _spacedColumn(_compactItems(isPeriodEmpty)),
        ),
      ),
    ]);
  }
}
