import 'dart:math' as math;

import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

double estimateGoalDockBottomClearance(BuildContext context) {
  final rawScale = MediaQuery.textScalerOf(context).scale(14.0);
  final textExtra = rawScale.isFinite ? math.max(0.0, rawScale - 14.0) : 0.0;
  return MediaQuery.viewPaddingOf(context).bottom + 114.0 + textExtra * 1.5;
}

class GoalStickyActionDock extends StatelessWidget {
  const GoalStickyActionDock({
    super.key,
    required this.goalType,
    required this.period,
    required this.targetValue,
    required this.unit,
    required this.accent,
    required this.isVi,
    required this.hasGoal,
    required this.isSaving,
    this.isBusy = false,
    required this.horizontalPadding,
    required this.onSave,
    this.includeHorizontalMargin = true,
  });

  final GoalType goalType;
  final GoalPeriod period;
  final double targetValue;
  final String unit;
  final Color accent;
  final bool isVi;
  final bool hasGoal;
  final bool isSaving;
  final bool isBusy;
  final double horizontalPadding;
  final VoidCallback onSave;
  final bool includeHorizontalMargin;

  String _resolveCtaLabel() {
    if (hasGoal) {
      return isVi ? 'Lưu mục tiêu' : 'Update goal';
    }
    return isVi ? 'Kích hoạt mục tiêu' : 'Activate goal';
  }

  Widget _buildDockSurface({
    required KineticColors colors,
    required bool useNativeGlass,
    required Widget child,
  }) {
    if (useNativeGlass) {
      return Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: NativeGlassPanelBackdrop(
              dark: colors.isDark,
              capsule: true,
              tint: colors.isDark ? const Color(0x0AFFFFFF) : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: NativeLiquidGlassScope(
              enabled: false,
              child: GlassSurfaceScope(insideGlass: true, child: child),
            ),
          ),
        ],
      );
    }
    return KineticGlassSurface(
      borderRadius: KineticTokens.radiusXXL,
      sigma: KineticTokens.blurPill,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      shadows: colors.isDark
          ? KineticTokens.shadowCardDark()
          : KineticTokens.shadowCardLight(),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = isGoalHighContrast(context, colors);
    final displayValue = formatGoalTargetValue(targetValue, goalType);
    final accentText = readableGoalAccent(
      accent,
      colors,
      highContrast: highContrast,
    );
    final typeLabel = goalTypeLabel(goalType, isVi: isVi);
    final periodLabel = goalPeriodShortLabel(period, isVi: isVi);
    final isCompactWidth = MediaQuery.sizeOf(context).width < 360;
    final sidePad = includeHorizontalMargin ? horizontalPadding : 0.0;
    final disabled = isSaving || isBusy;
    final useNativeGlass =
        !highContrast &&
        !NativeLiquidGlass.reduceTransparencyOf(context) &&
        NativeLiquidGlass.enabledOf(context);
    final rowContent = Row(
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: isCompactWidth ? 64 : 72,
            maxWidth: isCompactWidth ? 112 : 132,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$typeLabel • $periodLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.caption.copyWith(
                  fontSize: 11,
                  color: colors.textMutedOnGlass,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      displayValue,
                      style: KineticTypography.tabular(
                        KineticTypography.metricCard.copyWith(
                          fontSize: 20,
                          color: colors.textPrimary,
                        ),
                        platform: platform,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      unit,
                      style: KineticTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accentText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: KineticTokens.spaceSM),
        Expanded(
          child: KineticButton(
            label: _resolveCtaLabel(),
            icon: BladeIcon.iconDataFor(BladeIconName.bolt),
            variant: KineticButtonVariant.primary,
            height: KineticTokens.buttonHeight,
            isLoading: isSaving,
            onPressed: disabled ? null : onSave,
          ),
        ),
      ],
    );

    return SafeArea(
      top: false,
      left: includeHorizontalMargin,
      right: includeHorizontalMargin,
      child: Padding(
        padding: EdgeInsets.fromLTRB(sidePad, 8, sidePad, 10),
        child: _buildDockSurface(
          colors: colors,
          useNativeGlass: useNativeGlass,
          child: rowContent,
        ),
      ),
    );
  }
}
