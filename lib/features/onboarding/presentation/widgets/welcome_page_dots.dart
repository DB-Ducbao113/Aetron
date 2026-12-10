import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class WelcomePageDots extends StatelessWidget {
  const WelcomePageDots({
    super.key,
    required this.count,
    required this.current,
    required this.isVi,
    required this.enabled,
    required this.onSelectPage,
  });

  final int count;
  final int current;
  final bool isVi;
  final bool enabled;
  final ValueChanged<int> onSelectPage;

  Color _resolveInactiveColor(KineticColors colors, bool highContrast) {
    if (highContrast) {
      return colors.borderControl;
    }
    return colors.textPrimary.withValues(alpha: 0.28);
  }

  BoxDecoration _buildPillDecoration(KineticColors colors, bool highContrast) {
    if (highContrast) {
      return BoxDecoration(
        color: colors.surface1,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: Border.all(color: colors.borderControl, width: 1.0),
      );
    }
    final fillAlpha = colors.isDark ? 0.10 : 0.06;
    return BoxDecoration(
      color: colors.textPrimary.withValues(alpha: fillAlpha),
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
    );
  }

  Widget _buildDot({
    required int index,
    required Color activeColor,
    required Color inactiveColor,
    required Duration duration,
  }) {
    final selected = index == current;
    final dotSize = selected ? 8.0 : 7.0;
    final dotLabel = isVi
        ? 'Chuyển đến trang ${index + 1}'
        : 'Go to page ${index + 1}';
    final onTap = enabled ? () => onSelectPage(index) : null;
    final dot = AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      width: dotSize,
      height: dotSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? activeColor : inactiveColor,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: dotLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        minWidth: dotSize + 8.0,
        minHeight: 24.0,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(widthFactor: 1.0, child: dot),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (count <= 0) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceMotion =
        NativeLiquidGlass.reduceMotionOf(context) || isFlutterTest;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final inactiveColor = _resolveInactiveColor(colors, highContrast);
    final groupLabel = isVi
        ? 'Trang ${current + 1} trên $count'
        : 'Page ${current + 1} of $count';

    return Semantics(
      container: true,
      label: groupLabel,
      child: Center(
        heightFactor: 1.0,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10.0),
          child: DecoratedBox(
            decoration: _buildPillDecoration(colors, highContrast),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: List<Widget>.generate(
                  count,
                  (index) => _buildDot(
                    index: index,
                    activeColor: colors.primary,
                    inactiveColor: inactiveColor,
                    duration: duration,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
