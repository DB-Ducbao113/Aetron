import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/widgets.dart';

Shader buildKineticWheelFadeShader(Rect bounds) => const LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [
    Color(0x00000000),
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0x00000000),
  ],
  stops: [0.0, 0.24, 0.76, 1.0],
).createShader(bounds);

Widget buildKineticWheelLoupe({
  required KineticColors colors,
  required double itemExtent,
  required bool highContrast,
}) {
  final fillColor = colors.isDark
      ? const Color(0x26FFFFFF)
      : const Color(0x14787880);
  final borderColor = highContrast
      ? colors.borderControl
      : (colors.isDark ? const Color(0x33FFFFFF) : const Color(0x1F3C3C43));
  return IgnorePointer(
    child: Center(
      child: Container(
        height: itemExtent,
        decoration: ShapeDecoration(
          color: fillColor,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12.0),
            side: BorderSide(
              color: borderColor,
              width: highContrast ? 1.5 : 0.75,
            ),
          ),
        ),
      ),
    ),
  );
}

class KineticWheelStepper extends StatelessWidget {
  const KineticWheelStepper({
    super.key,
    required this.increment,
    required this.enabled,
    required this.highContrast,
    required this.onTap,
  });

  final bool increment;
  final bool enabled;
  final bool highContrast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final bgColor = colors.isDark
        ? const Color(0x2EFFFFFF)
        : const Color(0x14787880);
    final glyph = CustomPaint(
      size: const Size.square(14.0),
      painter: _StepperGlyphPainter(
        increment: increment,
        color: colors.textPrimary,
      ),
    );
    final button = KineticPressable(
      onTap: enabled ? onTap : null,
      haptic: false,
      minWidth: KineticTokens.minTouchTarget,
      minHeight: KineticTokens.minTouchTarget,
      pressedOpacity: 0.6,
      pressedScale: 0.94,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: Center(
        child: Container(
          width: 34.0,
          height: 34.0,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bgColor,
            border: highContrast
                ? Border.all(color: colors.borderControl, width: 1.5)
                : null,
          ),
          child: Center(child: glyph),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: increment ? 'Increase' : 'Decrease',
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: enabled ? button : Opacity(opacity: 0.35, child: button),
    );
  }
}

class _StepperGlyphPainter extends CustomPainter {
  const _StepperGlyphPainter({required this.increment, required this.color});

  final bool increment;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2.0, size.height / 2.0);
    final half = size.shortestSide * 0.42;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx - half, center.dy),
      Offset(center.dx + half, center.dy),
      paint,
    );
    if (increment) {
      canvas.drawLine(
        Offset(center.dx, center.dy - half),
        Offset(center.dx, center.dy + half),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StepperGlyphPainter oldDelegate) =>
      oldDelegate.increment != increment || oldDelegate.color != color;
}
