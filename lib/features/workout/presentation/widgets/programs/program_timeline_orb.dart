import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class ProgramTimelineOrb extends StatelessWidget {
  const ProgramTimelineOrb({
    super.key,
    required this.style,
    required this.child,
  });

  final ProgramPhaseStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 32,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.glassInnerTint(
              context,
              style.fgInk,
              opaqueFallback: style.tintFill,
            ),
            border: Border.all(
              color: highContrast
                  ? style.fgInk
                  : style.fgInk.withValues(alpha: 0.48),
              width: highContrast ? 1.5 : 1.0,
            ),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class ProgramTimelineConnectorPainter extends CustomPainter {
  const ProgramTimelineConnectorPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final startY = math.min(35.0, size.height);
    if (size.height <= startY) {
      return;
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(16, startY), Offset(16, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant ProgramTimelineConnectorPainter oldDelegate) =>
      oldDelegate.color != color;
}
