import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_week_strip.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/weekly_goal_progress_bar.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticYourWeekBento extends StatelessWidget {
  final double weeklyDistanceKm;
  final int workoutCount;
  final double targetDistanceKm;
  final int targetWorkoutCount;
  final String dateRangeText;
  final VoidCallback? onSetGoalTap;
  final VoidCallback? onWeekStripTap;
  final bool isVi;
  final bool useMetricUnits;
  final Set<int> activeWeekdays;
  final double? goalCurrent;
  final bool goalUnavailable;
  final bool goalEstimated;
  final double? goalTarget;
  final String? goalUnit;
  final bool includesPartialEstimates;
  final int subOneCalorieWorkouts;
  final bool singleWorkoutLessThanOne;

  const KineticYourWeekBento({
    super.key,
    required this.weeklyDistanceKm,
    required this.workoutCount,
    required this.targetDistanceKm,
    this.targetWorkoutCount = 5,
    required this.dateRangeText,
    this.onSetGoalTap,
    this.onWeekStripTap,
    this.isVi = true,
    this.useMetricUnits = true,
    this.activeWeekdays = const <int>{},
    this.goalCurrent,
    this.goalUnavailable = false,
    this.goalEstimated = false,
    this.goalTarget,
    this.goalUnit,
    bool? includesPartialEstimates,
    this.subOneCalorieWorkouts = 0,
    this.singleWorkoutLessThanOne = false,
  }) : includesPartialEstimates = includesPartialEstimates ?? goalEstimated;

  String _goalSubtitle(String unit) {
    switch (unit.trim().toLowerCase()) {
      case 'kcal':
        final qualifier = GoalProgress(
          current: goalCurrent ?? 0,
          target: goalTarget ?? 0,
          unit: 'kcal',
          available: !goalUnavailable,
          includesPartialEstimates: includesPartialEstimates,
          subOneCalorieWorkouts: subOneCalorieWorkouts,
          singleWorkoutLessThanOne: singleWorkoutLessThanOne,
        ).calorieQualifier(isVi: isVi);
        final heading = isVi ? 'Calo tuần này' : "This week's calories";
        return qualifier == null ? heading : '$heading · $qualifier';
      case 'buổi':
      case 'sessions':
      case 'session':
        return isVi ? 'Số buổi tuần này' : "This week's workouts";
      default:
        return isVi ? 'Quãng đường tuần này' : "This week's distance";
    }
  }

  Widget _responsivePair(
    bool stacked,
    Widget leading,
    Widget trailing, {
    bool expandTrailing = false,
  }) {
    if (stacked) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [leading, trailing],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          flex: 3,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: leading,
          ),
        ),
        if (expandTrailing) Flexible(flex: 2, child: trailing) else trailing,
      ],
    );
  }

  Widget _buildHeader(
    KineticColors colors,
    TargetPlatform platform,
    bool stacked,
    int percent,
  ) {
    final title = Semantics(
      header: true,
      child: Text(
        isVi ? 'Mục tiêu tuần' : 'Weekly goal',
        style: KineticTypography.sectionTitleOf(colors),
      ),
    );
    final rawStatus = isVi ? '$percent% hoàn thành' : '$percent% complete';
    final statusText = goalUnavailable ? '—' : rawStatus;
    final unavailableLabel = isVi
        ? 'Tiến độ chưa có dữ liệu'
        : 'Progress unavailable';
    final status = Semantics(
      label: goalUnavailable ? unavailableLabel : statusText,
      child: ExcludeSemantics(
        child: Text(
          statusText,
          textAlign: stacked ? TextAlign.start : TextAlign.end,
          style: KineticTypography.tabular(
            KineticTypography.caption.copyWith(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            platform: platform,
          ),
        ),
      ),
    );
    return _responsivePair(stacked, title, status, expandTrailing: true);
  }

  Widget _buildAdjustButton(KineticColors colors) {
    final label = isVi ? 'Điều chỉnh' : 'Adjust';
    return Semantics(
      container: true,
      button: true,
      enabled: onSetGoalTap != null,
      label: label,
      child: KineticPressable(
        onTap: onSetGoalTap,
        pressedOpacity: 0.48,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
            BladeIcon(BladeIconName.chevR, size: 14, color: colors.primary),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final stacked = MediaQuery.textScalerOf(context).scale(1.0) >= 1.8;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final baseCurrent = useMetricUnits
        ? weeklyDistanceKm
        : WorkoutFormatters.kmToMi(weeklyDistanceKm);
    final current = goalUnavailable ? 0.0 : (goalCurrent ?? baseCurrent);
    final baseTarget = useMetricUnits
        ? targetDistanceKm
        : WorkoutFormatters.kmToMi(targetDistanceKm);
    final target = goalTarget ?? baseTarget;
    final unit = goalUnit ?? (useMetricUnits ? 'km' : 'mi');
    final ratio = target > 0 ? current / target : 0.0;
    final progress = ratio.clamp(0.0, 1.0);
    final percent = (ratio * 100).round().clamp(0, 999);
    final subtitle = _goalSubtitle(unit);
    final range = dateRangeText.trim();
    final headingText = range.isEmpty ? subtitle : '$subtitle · $range';
    final subtitleWidget = Text(
      headingText,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: KineticTypography.tabular(
        KineticTypography.caption.copyWith(
          color: colors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        platform: platform,
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: hPad,
        vertical: KineticTokens.spaceXS,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(colors, platform, stacked, percent),
          const SizedBox(height: KineticTokens.spaceXS),
          KineticCard(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            borderRadius: KineticTokens.radiusHero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _responsivePair(
                  stacked,
                  subtitleWidget,
                  _buildAdjustButton(colors),
                ),
                const SizedBox(height: 2),
                WeeklyGoalHeroMetric(
                  subtitle: subtitle,
                  current: current,
                  target: target,
                  unit: unit,
                  unavailable: goalUnavailable,
                  isVi: isVi,
                ),
                const SizedBox(height: 12),
                WeeklyGoalProgressBar(
                  label: subtitle,
                  progress: progress,
                  percent: percent,
                  unavailable: goalUnavailable,
                  isVi: isVi,
                ),
                const SizedBox(height: 12),
                StreakWeekStrip.compact(
                  activeWeekdays: activeWeekdays,
                  todayWeekday: DateTime.now().weekday,
                  isVi: isVi,
                  onTap: onWeekStripTap,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
