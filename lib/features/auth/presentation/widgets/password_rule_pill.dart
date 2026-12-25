import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class PasswordRulePill extends StatelessWidget {
  const PasswordRulePill({
    super.key,
    required this.label,
    required this.isMet,
    required this.isVi,
  });

  final String label;
  final bool isMet;
  final bool isVi;

  String _statusLabel() {
    if (isMet) {
      return isVi ? 'đã đạt' : 'met';
    }
    return isVi ? 'chưa đạt' : 'not met';
  }

  Widget _buildIndicator(Color color) {
    if (isMet) {
      return BladeIcon(BladeIconName.check, size: 12.0, color: color);
    }
    return SizedBox.square(
      dimension: 11.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1.4),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final duration = reduceMotion ? Duration.zero : KineticTokens.motionTab;
    final indicatorColor = isMet ? colors.successText : colors.textSecondary;
    final metFillAlpha = colors.isDark ? 0.18 : 0.12;
    final fillColor = isMet
        ? colors.success.withValues(alpha: metFillAlpha)
        : colors.surface1;
    final restBorder = isMet ? colors.successText : colors.borderControl;
    final borderColor = highContrast
        ? colors.borderControl
        : restBorder.withValues(alpha: 0.45);

    return Semantics(
      label: '$label, ${_statusLabel()}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
          border: Border.all(
            color: borderColor,
            width: highContrast ? 1.2 : 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildIndicator(indicatorColor),
            const SizedBox(width: 5.0),
            Flexible(
              child: Text(
                label,
                style: KineticTypography.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: isMet ? FontWeight.w700 : FontWeight.w500,
                  color: isMet ? colors.textPrimary : colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
