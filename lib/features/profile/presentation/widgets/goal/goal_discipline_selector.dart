import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

class _DisciplineOption {
  const _DisciplineOption({
    required this.type,
    required this.icon,
    required this.title,
    required this.badge,
    required this.accent,
  });

  final GoalType type;
  final BladeIconName icon;
  final String title;
  final String badge;
  final Color accent;
}

class GoalDisciplineSelector extends StatelessWidget {
  const GoalDisciplineSelector({
    super.key,
    required this.selectedType,
    required this.useMetricUnits,
    required this.isVi,
    required this.onChanged,
  });

  final GoalType selectedType;
  final bool useMetricUnits;
  final bool isVi;
  final ValueChanged<GoalType> onChanged;

  List<_DisciplineOption> _buildOptions(KineticColors colors) => [
    _DisciplineOption(
      type: GoalType.distance,
      icon: BladeIconName.run,
      title: goalTypeLabel(GoalType.distance, isVi: isVi),
      badge: goalUnitLabel(
        GoalType.distance,
        useMetricUnits: useMetricUnits,
        isVi: isVi,
      ).toUpperCase(),
      accent: colors.primary,
    ),
    _DisciplineOption(
      type: GoalType.workouts,
      icon: BladeIconName.pulse,
      title: goalTypeLabel(GoalType.workouts, isVi: isVi),
      badge: isVi ? 'buổi' : 'sessions',
      accent: colors.secondary,
    ),
    _DisciplineOption(
      type: GoalType.calories,
      icon: BladeIconName.flame,
      title: goalTypeLabel(GoalType.calories, isVi: isVi),
      badge: 'KCAL',
      accent: colors.tertiary,
    ),
  ];

  void _select(GoalType type) {
    if (type == selectedType) {
      return;
    }
    onChanged(type);
  }

  Border _resolveBorder(KineticColors colors, {required bool highContrast}) {
    if (highContrast) {
      return Border.all(color: colors.borderControl, width: 1.5);
    }
    return Border.all(color: colors.borderSubtle, width: 0.5);
  }

  BoxDecoration _resolveLensDecoration(
    KineticColors colors, {
    required bool highContrast,
  }) {
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    return BoxDecoration(
      color: colors.isDark ? colors.surface3 : colors.surface1,
      borderRadius: pillRadius,
      border: _resolveBorder(colors, highContrast: highContrast),
      boxShadow: !colors.isDark ? KineticTokens.shadowCardLight() : null,
    );
  }

  Color _resolveSegmentFill(KineticColors colors, {required bool isSelected}) {
    if (!isSelected) {
      return Colors.transparent;
    }
    return colors.isDark ? colors.surface3 : colors.surface1;
  }

  Widget _buildSegment({
    required KineticColors colors,
    required _DisciplineOption option,
    required SelectionItemView<GoalType> view,
    required bool highContrast,
    required Duration duration,
  }) {
    final isSelected = view.isCommittedMatch || view.isPreviewCandidate;
    final readable = readableGoalAccent(
      option.accent,
      colors,
      highContrast: highContrast,
    );
    final accentTone = isSelected ? readable : colors.textMuted;
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    final activeBorder = isSelected
        ? _resolveBorder(colors, highContrast: highContrast)
        : null;

    return AnimatedContainer(
      key: view.layoutKey,
      duration: duration,
      curve: KineticTokens.animCurve,
      constraints: const BoxConstraints(
        minHeight: KineticTokens.minTouchTarget,
      ),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _resolveSegmentFill(colors, isSelected: isSelected),
        borderRadius: pillRadius,
        border: activeBorder,
        boxShadow: isSelected && !colors.isDark
            ? KineticTokens.shadowCardLight()
            : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BladeIcon(option.icon, size: 14, color: accentTone),
                const SizedBox(width: 5),
                Text(
                  option.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected
                        ? colors.textPrimary
                        : colors.textSecondary,
                  ),
                ),
              ],
            ),
            Text(
              option.badge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accentTone,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNativeControl(List<_DisciplineOption> options, String label) {
    final selectedIndex = options.indexWhere(
      (item) => item.type == selectedType,
    );
    return Semantics(
      container: true,
      label: label,
      child: SizedBox(
        height: KineticTokens.minTouchTarget,
        child: NativeGlassSegmentedControl(
          labels: options.map((item) => item.title).toList(growable: false),
          symbols: options
              .map((item) => BladeIcon.sfSymbolFor(item.icon))
              .toList(growable: false),
          selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
          onChanged: (index) => _selectByIndex(options, index),
        ),
      ),
    );
  }

  void _selectByIndex(List<_DisciplineOption> options, int index) {
    if (index >= 0 && index < options.length) {
      HapticFeedback.selectionClick();
      _select(options[index].type);
    }
  }

  Widget _buildFallbackTrack({
    required BuildContext context,
    required KineticColors colors,
    required List<_DisciplineOption> options,
    required String label,
  }) {
    final highContrast = isGoalHighContrast(context, colors);
    final duration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : KineticTokens.motionTab;
    final byType = {for (final item in options) item.type: item};
    return Semantics(
      container: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.all(KineticTokens.spaceXXS),
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          border: _resolveBorder(colors, highContrast: highContrast),
        ),
        child: KineticDragSelection<GoalType>(
          expandItems: true,
          itemSpacing: KineticTokens.spaceXXS,
          lensRadius: KineticTokens.radiusPill,
          showLensOnlyWhileDragging: true,
          lensDecoration: _resolveLensDecoration(
            colors,
            highContrast: highContrast,
          ),
          snapshot: SelectionSnapshot<GoalType>(
            items: [
              for (final item in options)
                SelectionItem<GoalType>(
                  id: item.type,
                  label: '${item.title}, ${item.badge}',
                ),
            ],
            visualMatchIds: {selectedType},
            lensAnchorId: selectedType,
          ),
          feedback: HapticFeedback.selectionClick,
          commitFeedback: true,
          notifySameValue: false,
          isSameValue: (id) => id == selectedType,
          onCommit: _select,
          itemBuilder: (context, view) => _buildSegment(
            colors: colors,
            option: byType[view.id]!,
            view: view,
            highContrast: highContrast,
            duration: duration,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final options = _buildOptions(colors);
    final label = isVi ? 'Loại mục tiêu' : 'Goal type';
    if (NativeLiquidGlass.enabledOf(context)) {
      return _buildNativeControl(options, label);
    }
    return _buildFallbackTrack(
      context: context,
      colors: colors,
      options: options,
      label: label,
    );
  }
}
