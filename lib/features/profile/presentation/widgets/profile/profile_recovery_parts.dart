import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class ProfileGoogleMark extends StatelessWidget {
  const ProfileGoogleMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Google',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GoogleMarkPainter()),
      ),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  static const Color _blue = Color(0xFF4285F4);
  static const Color _green = Color(0xFF34A853);
  static const Color _yellow = Color(0xFFFBBC05);
  static const Color _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.21;
    final radius = (size.shortestSide - stroke) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    arcPaint.color = _red;
    canvas.drawArc(rect, -math.pi * 0.80, math.pi * 0.56, false, arcPaint);
    arcPaint.color = _yellow;
    canvas.drawArc(rect, math.pi * 0.78, math.pi * 0.44, false, arcPaint);
    arcPaint.color = _green;
    canvas.drawArc(rect, math.pi * 0.20, math.pi * 0.60, false, arcPaint);
    arcPaint.color = _blue;
    canvas.drawArc(rect, -math.pi * 0.04, math.pi * 0.28, false, arcPaint);

    final barPaint = Paint()
      ..color = _blue
      ..style = PaintingStyle.fill;
    final barTop = center.dy - stroke / 2;
    final barRect = Rect.fromLTRB(
      center.dx,
      barTop,
      size.width - size.shortestSide * 0.02,
      barTop + stroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(barRect, Radius.circular(stroke * 0.18)),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleMarkPainter oldDelegate) => false;
}

class ProfileGoogleStatusCard extends StatelessWidget {
  const ProfileGoogleStatusCard({
    super.key,
    required this.label,
    required this.linked,
    required this.border,
  });

  final String label;
  final bool linked;
  final BorderSide border;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final accent = linked ? colors.successText : colors.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(
        color: linked
            ? colors.glassInnerTint(
                context,
                accent,
                opaqueFallback: accent.withValues(
                  alpha: colors.isDark ? 0.16 : 0.10,
                ),
              )
            : colors.glassInnerSurface(context, subtle: true),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusMD,
          side: border,
        ),
      ),
      child: Row(
        children: [
          BladeIcon(
            linked ? BladeIconName.shield : BladeIconName.user,
            color: accent,
            size: 19,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: KineticTypography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileRecoveryBanner extends StatelessWidget {
  const ProfileRecoveryBanner({
    super.key,
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final accent = isError ? colors.dangerText : colors.successText;
    final iconName = isError ? BladeIconName.info : BladeIconName.check;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
          color: accent.withValues(alpha: colors.isDark ? 0.18 : 0.11),
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusMD,
            side: BorderSide(
              color: highContrast
                  ? colors.borderControl
                  : colors.glassInnerBorder(context),
              width: highContrast ? 1.2 : 0.5,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: BladeIcon(iconName, color: accent, size: 16),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: KineticTypography.bodySmall.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
