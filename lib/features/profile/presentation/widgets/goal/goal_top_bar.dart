import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/widgets.dart';

void _noopGoalAction() {}

class GoalTopBar extends StatelessWidget {
  const GoalTopBar({
    super.key,
    required this.isVi,
    required this.hasGoal,
    required this.scrolled,
    required this.horizontalPadding,
    required this.onBack,
    required this.onDelete,
  });

  final bool isVi;
  final bool hasGoal;
  final bool scrolled;
  final double horizontalPadding;
  final VoidCallback onBack;
  final VoidCallback? onDelete;

  Widget? _buildTrailing(KineticColors colors) {
    if (!hasGoal) {
      return null;
    }
    final label = isVi ? 'Xóa mục tiêu' : 'Delete goal';
    final deleteHandler = onDelete;
    final button = KineticGlassIconButton(
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      blurBackdrop: !scrolled,
      label: label,
      icon: BladeIcon(
        BladeIconName.trash,
        size: 18,
        color: colors.dangerText,
        strokeWidth: 1.8,
      ),
      onPressed: deleteHandler ?? _noopGoalAction,
    );
    if (deleteHandler != null) {
      return button;
    }
    return IgnorePointer(
      child: Opacity(
        opacity: 0.42,
        child: Semantics(
          button: true,
          enabled: false,
          label: label,
          excludeSemantics: true,
          child: button,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return KineticScrollEdgeHeader(
      title: isVi ? 'Mục tiêu rèn luyện' : 'Fitness Goals',
      scrolled: scrolled,
      padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 8),
      leading: KineticGlassIconButton(
        size: KineticTokens.minTouchTarget,
        visualSize: KineticTokens.iconControlVisualSize,
        blurBackdrop: !scrolled,
        label: isVi ? 'Quay lại' : 'Back',
        icon: BladeIcon(
          BladeIconName.chevL,
          size: 18,
          color: colors.textPrimary,
          strokeWidth: 1.8,
        ),
        onPressed: onBack,
      ),
      trailing: _buildTrailing(colors),
    );
  }
}
