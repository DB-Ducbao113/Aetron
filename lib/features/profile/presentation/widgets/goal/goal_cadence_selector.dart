import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Colors, Theme;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

class GoalCadenceSelector extends StatelessWidget {
  const GoalCadenceSelector({
    super.key,
    required this.selectedPeriod,
    required this.isVi,
    required this.onChanged,
  });

  final GoalPeriod selectedPeriod;
  final bool isVi;
  final ValueChanged<GoalPeriod> onChanged;

  void _select(GoalPeriod period) {
    if (period == selectedPeriod) {
      return;
    }
    HapticFeedback.selectionClick();
    onChanged(period);
  }

  Border _resolveBorder(KineticColors colors, {required bool highContrast}) {
    if (highContrast) {
      return Border.all(color: colors.borderControl, width: 1.5);
    }
    return Border.all(color: colors.borderSubtle, width: 0.5);
  }

  Color _resolveTabFill(KineticColors colors, {required bool isSelected}) {
    if (!isSelected) {
      return Colors.transparent;
    }
    return colors.isDark ? colors.surface3 : colors.surface1;
  }

  Widget _buildTab({
    required BuildContext context,
    required KineticColors colors,
    required GoalPeriod period,
    required String title,
    required String subtitle,
    required BladeIconName icon,
    required bool highContrast,
    required Duration duration,
  }) {
    final isSelected = selectedPeriod == period;
    final platform = Theme.of(context).platform;
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    final selectedAccent = readableGoalAccent(
      colors.primary,
      colors,
      highContrast: highContrast,
    );
    final accentTone = isSelected ? selectedAccent : colors.textMuted;
    final border = isSelected
        ? _resolveBorder(colors, highContrast: highContrast)
        : null;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$title $subtitle',
      excludeSemantics: true,
      onTap: () => _select(period),
      child: KineticPressable(
        onTap: () => _select(period),
        pressedOpacity: 0.78,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: pillRadius,
        child: AnimatedContainer(
          duration: duration,
          curve: KineticTokens.animCurve,
          constraints: const BoxConstraints(
            minHeight: KineticTokens.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _resolveTabFill(colors, isSelected: isSelected),
            borderRadius: pillRadius,
            border: border,
            boxShadow: isSelected && !colors.isDark
                ? KineticTokens.shadowCardLight()
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BladeIcon(icon, size: 13, color: accentTone),
                const SizedBox(width: 5),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected
                        ? colors.textPrimary
                        : colors.textSecondary,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.tabular(
                    KineticTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: accentTone,
                    ),
                    platform: platform,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final semanticLabel = isVi ? 'Chu kỳ mục tiêu' : 'Goal cadence';
    final weeklyTitle = isVi ? 'Tuần' : 'Weekly';
    final monthlyTitle = isVi ? 'Tháng' : 'Monthly';
    if (NativeLiquidGlass.enabledOf(context)) {
      return KineticSegmentedControl(
        labels: [weeklyTitle, monthlyTitle],
        icons: const [BladeIconName.bolt, BladeIconName.flag],
        selectedIndex: selectedPeriod == GoalPeriod.monthly ? 1 : 0,
        height: KineticTokens.minTouchTarget,
        semanticLabel: semanticLabel,
        onChanged: (index) =>
            _select(index == 1 ? GoalPeriod.monthly : GoalPeriod.weekly),
      );
    }
    final colors = context.kinetic;
    final highContrast = isGoalHighContrast(context, colors);
    final duration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : KineticTokens.motionTab;

    return Semantics(
      container: true,
      label: semanticLabel,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          border: _resolveBorder(colors, highContrast: highContrast),
        ),
        child: KineticDragSelection<GoalPeriod>(
          expandItems: true,
          itemSpacing: 3,
          lensRadius: KineticTokens.radiusPill,
          showLensOnlyWhileDragging: true,
          snapshot: SelectionSnapshot<GoalPeriod>(
            items: [
              SelectionItem<GoalPeriod>(
                id: GoalPeriod.weekly,
                label: '$weeklyTitle, ${isVi ? '7 ngày' : '7 days'}',
              ),
              SelectionItem<GoalPeriod>(
                id: GoalPeriod.monthly,
                label: '$monthlyTitle, ${isVi ? '30 ngày' : '30 days'}',
              ),
            ],
            visualMatchIds: {selectedPeriod},
            lensAnchorId: selectedPeriod,
          ),
          feedback: HapticFeedback.selectionClick,
          commitFeedback: true,
          notifySameValue: false,
          isSameValue: (id) => id == selectedPeriod,
          onCommit: _select,
          itemBuilder: (context, view) {
            final isWeekly = view.id == GoalPeriod.weekly;
            return KeyedSubtree(
              key: view.layoutKey,
              child: _buildTab(
                context: context,
                colors: colors,
                period: view.id,
                title: isWeekly ? weeklyTitle : monthlyTitle,
                subtitle: isWeekly
                    ? (isVi ? '7 ngày' : '7 days')
                    : (isVi ? '30 ngày' : '30 days'),
                icon: isWeekly ? BladeIconName.bolt : BladeIconName.flag,
                highContrast: highContrast,
                duration: duration,
              ),
            );
          },
        ),
      ),
    );
  }
}
