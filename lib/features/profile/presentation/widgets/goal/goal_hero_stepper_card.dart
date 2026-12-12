import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_bar.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_stepper_button.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

const ValueKey<String> kGoalStepperDecrementKey = ValueKey<String>(
  'goal_stepper_decrement',
);
const ValueKey<String> kGoalStepperIncrementKey = ValueKey<String>(
  'goal_stepper_increment',
);

class GoalHeroStepperCard extends StatelessWidget {
  const GoalHeroStepperCard({
    super.key,
    required this.goalType,
    required this.period,
    required this.targetValue,
    required this.minValue,
    required this.maxValue,
    required this.step,
    required this.unit,
    required this.accent,
    required this.isVi,
    required this.onAdjust,
    this.onTargetChanged,
    required this.onEditDirect,
  });

  final GoalType goalType;
  final GoalPeriod period;
  final double targetValue;
  final double minValue;
  final double maxValue;
  final double step;
  final String unit;
  final Color accent;
  final bool isVi;
  final ValueChanged<double> onAdjust;
  final ValueChanged<double>? onTargetChanged;
  final VoidCallback onEditDirect;

  String _periodTitle() {
    if (period == GoalPeriod.weekly) {
      return isVi ? 'Mục tiêu tuần' : 'Weekly target';
    }
    return isVi ? 'Mục tiêu tháng' : 'Monthly target';
  }

  Widget _buildHeader(KineticColors colors) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          _periodTitle(),
          maxLines: 1,
          style: KineticTypography.label.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
            letterSpacing: 0.0,
          ),
        ),
      ),
    );
  }

  Widget _buildHeroTapTarget({
    required KineticColors colors,
    required TargetPlatform platform,
    required Color accentText,
    required String displayValue,
  }) {
    final editHint = isVi ? 'Nhập số' : 'Enter value';
    final semanticLabel = isVi
        ? '$displayValue $unit. Chạm để nhập trực tiếp mức mục tiêu'
        : '$displayValue $unit. Tap to enter exact target';
    void handleEdit() {
      HapticFeedback.lightImpact();
      onEditDirect();
    }

    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: handleEdit,
      child: KineticPressable(
        onTap: handleEdit,
        pressedOpacity: 0.72,
        pressedScale: 0.98,
        minHeight: 56,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    displayValue,
                    style: KineticTypography.tabular(
                      KineticTypography.displayXL.copyWith(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                        color: colors.textPrimary,
                        letterSpacing: -0.6,
                      ),
                      platform: platform,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    unit,
                    style: KineticTypography.label.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BladeIcon(BladeIconName.edit, size: 12, color: accentText),
                  const SizedBox(width: 4),
                  Text(
                    editHint,
                    maxLines: 1,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = isGoalHighContrast(context, colors);
    final readableAccent = readableGoalAccent(
      accent,
      colors,
      highContrast: highContrast,
    );
    final displayValue = formatGoalTargetValue(targetValue, goalType);
    final stepText = formatGoalEditableValue(step);
    final ratio = computeGoalProgressRatio(
      value: targetValue,
      minValue: minValue,
      maxValue: maxValue,
    );
    final intensity = resolveGoalIntensity(
      ratio: ratio,
      colors: colors,
      highContrast: highContrast,
    );
    final decrementLabel = isVi
        ? 'Giảm mục tiêu $stepText $unit'
        : 'Decrease target by $stepText $unit';
    final incrementLabel = isVi
        ? 'Tăng mục tiêu $stepText $unit'
        : 'Increase target by $stepText $unit';

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusHero,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        children: [
          _buildHeader(colors),
          const SizedBox(height: 12),
          Row(
            children: [
              GoalStepperButton(
                key: kGoalStepperDecrementKey,
                isIncrement: false,
                accentColor: readableAccent,
                enabled: targetValue > minValue,
                semanticLabel: decrementLabel,
                onStep: () => onAdjust(-step),
              ),
              Expanded(
                child: _buildHeroTapTarget(
                  colors: colors,
                  platform: platform,
                  accentText: readableAccent,
                  displayValue: displayValue,
                ),
              ),
              GoalStepperButton(
                key: kGoalStepperIncrementKey,
                isIncrement: true,
                accentColor: readableAccent,
                enabled: targetValue < maxValue,
                semanticLabel: incrementLabel,
                onStep: () => onAdjust(step),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GoalIntensityBar(
            goalType: goalType,
            value: targetValue,
            minValue: minValue,
            maxValue: maxValue,
            step: step,
            unit: unit,
            intensity: intensity,
            isVi: isVi,
            onChanged:
                onTargetChanged ?? (next) => onAdjust(next - targetValue),
          ),
        ],
      ),
    );
  }
}
