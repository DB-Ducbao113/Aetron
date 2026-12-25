import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

void openAnalyticsGoalScreen(BuildContext context) {
  Navigator.of(
    context,
  ).push(buildKineticAdaptiveRoute<void>(context, (_) => const GoalScreen()));
}

class AnalyticsGoalProgressCard extends StatelessWidget {
  const AnalyticsGoalProgressCard({
    super.key,
    required this.progress,
    required this.currentLang,
    this.goalPeriod,
    this.embedded = false,
  });

  final GoalProgress? progress;
  final AppLanguage currentLang;
  final GoalPeriod? goalPeriod;
  final bool embedded;

  String? _cadenceLabel(bool isVi) => switch (goalPeriod) {
    GoalPeriod.weekly => isVi ? 'Mục tiêu tuần' : 'Weekly goal',
    GoalPeriod.monthly => isVi ? 'Mục tiêu tháng' : 'Monthly goal',
    null => null,
  };

  String _remainingLabel(GoalProgress goal, bool isVi) {
    if (!goal.available || !goal.target.isFinite || !goal.current.isFinite) {
      return '—';
    }
    final remaining = (goal.target - goal.current).clamp(0.0, 99999.0);
    if (!remaining.isFinite) {
      return '—';
    }
    if (remaining == 0) {
      return isVi ? 'Đã hoàn thành mục tiêu!' : 'Goal achieved! Great job!';
    }
    final isDistance = goal.unit == 'km' || goal.unit == 'mi';
    final amount = isDistance
        ? remaining.toStringAsFixed(1)
        : formatWholeNumberWithCommas(remaining.toInt());
    final suffix = isVi ? 'còn lại' : 'remaining';
    return '$amount ${goal.unit} $suffix';
  }

  Widget _wrapSurface(BuildContext context, GoalProgress? goal, Widget body) {
    if (embedded) {
      return body;
    }
    final colors = context.kinetic;
    final achievedBorder = goal != null && goal.isAchieved
        ? colors.primary.withValues(alpha: 0.45)
        : null;
    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.all(17),
      borderRadius: KineticTokens.radiusCard,
      borderColor: achievedBorder,
      child: body,
    );
  }

  Widget _buildEmptyBody(
    BuildContext context,
    KineticColors colors,
    bool isVi,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            AppTranslations.get('goal_progress', currentLang),
            style: KineticTypography.cardEyebrowOf(
              colors,
              color: colors.textSecondary,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isVi ? 'Đặt mục tiêu tập luyện đầu tiên' : 'Set your fitness goal',
          style: KineticTypography.headlineSmall.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: KineticTokens.spaceXXS),
        Text(
          isVi
              ? 'Tạo mục tiêu để theo dõi tiến độ tuần hoặc tháng của bạn.'
              : 'Create a goal to start tracking your progress.',
          style: KineticTypography.bodySmall.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        KineticButton(
          label: isVi ? 'Đặt mục tiêu' : 'Set a goal',
          icon: BladeIcon.iconDataFor(BladeIconName.flag),
          variant: KineticButtonVariant.tinted,
          onPressed: () => openAnalyticsGoalScreen(context),
        ),
      ],
    );
  }

  Widget _buildHeaderRow(
    BuildContext context,
    KineticColors colors,
    TargetPlatform platform,
    GoalProgress goal,
    bool isVi,
  ) {
    final cadence = _cadenceLabel(isVi);
    final baseTitle =
        cadence ?? AppTranslations.get('goal_progress', currentLang);
    final title = goal.estimated
        ? '$baseTitle · ${isVi ? 'ước tính một phần' : 'partial estimate'}'
        : baseTitle;
    final pctText = goal.available ? '${goal.percent}%' : '—';
    final editHint = isVi ? 'Chỉnh sửa mục tiêu' : 'Edit goal';
    final semanticValue = goal.available
        ? '$title, $pctText'
        : '$title, ${isVi ? 'Chưa có dữ liệu' : 'Unavailable'}';

    return Semantics(
      button: true,
      label: '$semanticValue. $editHint',
      excludeSemantics: true,
      onTap: () => openAnalyticsGoalScreen(context),
      child: KineticPressable(
        onTap: () => openAnalyticsGoalScreen(context),
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.cardEyebrowOf(
                  colors,
                  color: colors.textSecondary,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: KineticTokens.spaceXS),
            Text(
              pctText,
              style: KineticTypography.tabular(
                KineticTypography.pageTitleCompact.copyWith(
                  color: goal.isAchieved ? colors.primary : colors.textPrimary,
                ),
                platform: platform,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primaryTint,
              ),
              child: Center(
                child: BladeIcon(
                  BladeIconName.sliders,
                  size: 15,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(width: 2),
            BladeIcon(BladeIconName.chevR, size: 15, color: colors.primary),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isVi = currentLang == AppLanguage.vi;
    final goal = progress;

    if (goal == null) {
      return _wrapSurface(
        context,
        null,
        _buildEmptyBody(context, colors, isVi),
      );
    }

    final unavailable = isVi ? 'Chưa có dữ liệu' : 'Unavailable';
    final isCalories = goal.unit == 'kcal';
    final readout = isCalories || goal.available
        ? '${goal.currentLabel} / ${goal.targetLabel} ${goal.unit}'
        : '—';
    final calorieQualifier = isCalories
        ? goal.calorieQualifier(isVi: isVi)
        : null;
    final progressLabel = isVi ? 'Tiến độ mục tiêu' : 'Goal progress';
    final progressValue = goal.available ? '${goal.percent}%' : unavailable;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeaderRow(context, colors, platform, goal, isVi),
        const SizedBox(height: KineticTokens.spaceXXS),
        Text(
          readout,
          semanticsLabel: goal.available ? readout : unavailable,
          style: KineticTypography.tabular(
            KineticTypography.metricSmall.copyWith(color: colors.textPrimary),
            platform: platform,
          ),
        ),
        if (calorieQualifier != null) ...[
          const SizedBox(height: 2),
          Text(
            calorieQualifier,
            style: KineticTypography.caption.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: KineticTokens.spaceXXS),
        Text(
          _remainingLabel(goal, isVi),
          style: KineticTypography.tabular(
            KineticTypography.bodySmall.copyWith(
              color: goal.isAchieved ? colors.primary : colors.textSecondary,
              fontWeight: goal.isAchieved ? FontWeight.w700 : FontWeight.w500,
            ),
            platform: platform,
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          label: progressLabel,
          value: progressValue,
          excludeSemantics: true,
          child: KineticProgressTrack(
            progress: goal.available ? goal.ratio : 0.0,
            height: 8.0,
            fillColor: colors.primary,
          ),
        ),
      ],
    );

    final wrapped = _wrapSurface(context, goal, body);
    if (!isCalories) return wrapped;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: goal.calorieSemantics(
        isVi: isVi,
        heading: AppTranslations.get('goal_progress', currentLang),
      ),
      child: wrapped,
    );
  }
}
