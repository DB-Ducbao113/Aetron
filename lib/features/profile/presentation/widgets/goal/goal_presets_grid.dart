import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_preset_card.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_preset_constants.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

const double _kFourColumnBreakpoint = 390.0;

class GoalPresetsGrid extends StatelessWidget {
  const GoalPresetsGrid({
    super.key,
    required this.goalType,
    required this.period,
    required this.targetValue,
    required this.useMetricUnits,
    required this.isVi,
    required this.onSelect,
    this.forceTwoByTwo = false,
  });

  final GoalType goalType;
  final GoalPeriod period;
  final double targetValue;
  final bool useMetricUnits;
  final bool isVi;
  final ValueChanged<double> onSelect;
  final bool forceTwoByTwo;

  Widget _buildRow(List<GoalPresetOption> rowItems, String unitLabel) {
    return Row(
      children: [
        for (var i = 0; i < rowItems.length; i++) ...[
          if (i > 0) const SizedBox(width: KineticTokens.spaceXS),
          Expanded(
            child: GoalPresetCard(
              option: rowItems[i],
              goalType: goalType,
              unitLabel: unitLabel,
              isSelected:
                  targetValue.isFinite &&
                  (targetValue - rowItems[i].targetValue).abs() < 0.5,
              onTap: () => onSelect(rowItems[i].targetValue),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = isGoalHighContrast(context, colors);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final presets = buildGoalPresetsFor(
      type: goalType,
      period: period,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
      colors: colors,
      highContrast: highContrast,
    );
    final unitLabel = goalUnitLabel(
      goalType,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
    );
    final heading = isVi ? 'Gói mục tiêu đề xuất' : 'Recommended goal presets';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Row(
            children: [
              BladeIcon(
                BladeIconName.bolt,
                size: 14,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      heading,
                      maxLines: 1,
                      style: KineticTypography.label.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                        letterSpacing: 0.0,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        LayoutBuilder(
          builder: (_, constraints) {
            final useTwoByTwo =
                forceTwoByTwo ||
                constraints.maxWidth < _kFourColumnBreakpoint ||
                textScale >= 1.35;
            if (!useTwoByTwo) {
              return _buildRow(presets, unitLabel);
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildRow(presets.sublist(0, 2), unitLabel),
                const SizedBox(height: KineticTokens.spaceXS),
                _buildRow(presets.sublist(2, 4), unitLabel),
              ],
            );
          },
        ),
      ],
    );
  }
}
