import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_preset_constants.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class GoalPresetCard extends StatelessWidget {
  const GoalPresetCard({
    super.key,
    required this.option,
    required this.goalType,
    required this.unitLabel,
    required this.isSelected,
    required this.onTap,
  });

  final GoalPresetOption option;
  final GoalType goalType;
  final String unitLabel;
  final bool isSelected;
  final VoidCallback onTap;

  BorderSide _resolveBorderSide(
    KineticColors colors,
    Color selectedAccent,
    bool highContrast,
  ) {
    if (isSelected) {
      final selectedAlpha = colors.isDark ? 0.65 : 0.48;
      return BorderSide(
        color: highContrast
            ? selectedAccent
            : selectedAccent.withValues(alpha: selectedAlpha),
        width: highContrast ? 2.0 : 1.5,
      );
    }
    return BorderSide(
      color: highContrast ? colors.borderControl : colors.borderSubtle,
      width: highContrast ? 1.5 : 0.5,
    );
  }

  Color _resolveBackground(KineticColors colors, Color selectedAccent) {
    if (!isSelected) {
      return colors.surface1;
    }
    final alpha = colors.isDark ? 0.20 : 0.11;
    return Color.alphaBlend(
      selectedAccent.withValues(alpha: alpha),
      colors.surface1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = isGoalHighContrast(context, colors);
    final selectedAccent = readableGoalAccent(
      colors.primary,
      colors,
      highContrast: highContrast,
    );
    final duration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : KineticTokens.motionTab;
    final displayValue = formatGoalTargetValue(option.targetValue, goalType);
    final radius = BorderRadius.circular(KineticTokens.radiusMD);
    final background = _resolveBackground(colors, selectedAccent);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${option.title}, $displayValue $unitLabel, ${option.tag}',
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.78,
        pressedScale: 0.98,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: radius,
        child: AnimatedContainer(
          duration: duration,
          curve: KineticTokens.animCurve,
          width: double.infinity,
          constraints: const BoxConstraints(
            minHeight: KineticTokens.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: ShapeDecoration(
            color: background,
            shape: KineticTokens.squircleBorder(
              KineticTokens.radiusMD,
              side: _resolveBorderSide(colors, selectedAccent, highContrast),
            ),
            shadows: !colors.isDark && !isSelected
                ? KineticTokens.shadowCardLight()
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BladeIcon(
                option.icon,
                size: 15,
                color: isSelected ? selectedAccent : colors.textSecondary,
              ),
              const SizedBox(height: 4),
              Text(
                option.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.caption.copyWith(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? selectedAccent : colors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$displayValue $unitLabel',
                  maxLines: 1,
                  style: KineticTypography.tabular(
                    KineticTypography.caption.copyWith(
                      fontSize: 12.5,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w700,
                      color: isSelected
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                    platform: platform,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  option.tag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? selectedAccent : colors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
