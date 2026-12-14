import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class OpticalEdgePainter extends CustomPainter {
  const OpticalEdgePainter({
    required this.radius,
    required this.dark,
    this.customBorderRadius,
    this.press = 0.0,
    this.emphasis = false,
    this.touch,
  }) : super(repaint: touch);

  final double radius;
  final bool dark;
  final BorderRadius? customBorderRadius;
  final double press;
  final bool emphasis;
  final ValueListenable<Alignment>? touch;

  double _resolveTopAlpha() {
    if (dark) {
      return KineticTokens.scaleGlassAlpha(0.28);
    }
    return KineticTokens.scaleGlassAlpha(emphasis ? 0.42 : 0.84);
  }

  Color _resolveBottomRimColor() {
    if (emphasis) {
      return Colors.transparent;
    }
    return dark
        ? Colors.black.withValues(alpha: 0.08)
        : const Color.fromRGBO(60, 60, 67, 0.14);
  }

  Radius _clampCorner(Radius c, double inset, double cap) => Radius.elliptical(
    (c.x - inset).clamp(0.0, cap).toDouble(),
    (c.y - inset).clamp(0.0, cap).toDouble(),
  );

  RSuperellipse _buildOutline(Rect rect, double inset) {
    final cap = rect.shortestSide / 2;
    final br = customBorderRadius;
    if (br == null) {
      final r = (radius - inset).clamp(0.0, cap).toDouble();
      return RSuperellipse.fromRectAndRadius(rect, Radius.circular(r));
    }
    return RSuperellipse.fromRectAndCorners(
      rect,
      topLeft: _clampCorner(br.topLeft, inset, cap),
      topRight: _clampCorner(br.topRight, inset, cap),
      bottomRight: _clampCorner(br.bottomRight, inset, cap),
      bottomLeft: _clampCorner(br.bottomLeft, inset, cap),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 3 || size.height < 3) {
      return;
    }
    final rect = (Offset.zero & size).deflate(0.65);
    final outline = _buildOutline(rect, 0.0);
    final topAlpha = _resolveTopAlpha();
    final light = Colors.white.withValues(alpha: topAlpha);
    final shade = _resolveBottomRimColor();
    canvas.drawRSuperellipse(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            light,
            light.withValues(alpha: topAlpha * 0.38),
            shade,
            light.withValues(alpha: topAlpha * 0.72),
          ],
          stops: const [0.0, 0.34, 0.68, 1.0],
        ).createShader(rect),
    );
    if (press > 0.001) {
      _paintTouchGlow(canvas, rect, outline);
    }
    if (emphasis) {
      return;
    }
    final inner = rect.deflate(1.2);
    if (inner.isEmpty) {
      return;
    }
    final topInsetAlpha =
        KineticTokens.scaleGlassAlpha(dark ? 0.09 : 0.17) + press * 0.16;
    final bottomInsetAlpha =
        KineticTokens.scaleGlassAlpha(dark ? 0.05 : 0.25) + press * 0.10;
    canvas.drawRSuperellipse(
      _buildOutline(inner, 1.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: topInsetAlpha.clamp(0.0, 1.0)),
            Colors.transparent,
            Colors.white.withValues(alpha: bottomInsetAlpha.clamp(0.0, 1.0)),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(inner),
    );
  }

  void _paintTouchGlow(Canvas canvas, Rect rect, RSuperellipse outline) {
    final center = touch?.value ?? Alignment.topLeft;
    final glowAlpha = (press * (dark ? 0.55 : 0.72)).clamp(0.0, 1.0);
    canvas.drawRSuperellipse(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..shader = RadialGradient(
          center: center,
          radius: 0.72,
          colors: [
            Colors.white.withValues(alpha: glowAlpha),
            Colors.transparent,
          ],
        ).createShader(rect),
    );
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(covariant OpticalEdgePainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.dark != dark ||
      oldDelegate.customBorderRadius != customBorderRadius ||
      oldDelegate.press != press ||
      oldDelegate.emphasis != emphasis ||
      oldDelegate.touch != touch;
}
