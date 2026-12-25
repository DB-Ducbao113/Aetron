import 'dart:math' as math;

import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

class SculptedMedalPainter extends CustomPainter {
  const SculptedMedalPainter({
    required this.metal,
    required this.dark,
    required this.rim,
    required this.edge,
    required this.face,
    required this.unlocked,
    required this.tier,
  });

  final Color metal;
  final Color dark;
  final Color rim;
  final Color edge;
  final Color face;
  final bool unlocked;
  final BadgeTier tier;

  static const Offset _center = Offset(50, 47.5);
  static const double _radius = 44.0;

  int _grooveDivisions() => switch (tier) {
    BadgeTier.bronze => 24,
    BadgeTier.silver => 32,
    BadgeTier.gold => 40,
    BadgeTier.quantum => 48,
  };

  void _drawFilledCircle(
    Canvas canvas,
    Paint paint,
    double radius,
    Shader shader,
  ) {
    paint
      ..shader = shader
      ..style = PaintingStyle.fill;
    canvas.drawCircle(_center, radius, paint);
  }

  void _drawGrooves(Canvas canvas, Paint paint, Color white, Color black) {
    if (!unlocked) {
      return;
    }
    final divisions = _grooveDivisions();
    paint.strokeWidth = 0.55;
    for (var i = 0; i < divisions; i++) {
      final angle = i * 2 * math.pi / divisions;
      final vector = Offset(math.cos(angle), math.sin(angle));
      paint.color = i.isEven
          ? white.withValues(alpha: 0.28)
          : black.withValues(alpha: 0.36);
      canvas.drawLine(_center + vector * 40.4, _center + vector * 42.7, paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 100.0;
    if (!scale.isFinite || scale <= 0) {
      return;
    }
    canvas.save();
    canvas.scale(scale);
    final rect = Rect.fromCircle(center: _center, radius: _radius);
    final white = Color.lerp(rim, Colors.white, unlocked ? 0.8 : 0.02)!;
    final black = Color.lerp(edge, Colors.black, 0.45)!;
    final paint = Paint()..isAntiAlias = true;
    final side = Rect.fromCenter(
      center: const Offset(50, 53),
      width: 88,
      height: 84,
    );
    paint
      ..shader = LinearGradient(
        colors: [black, dark, rim, edge, black, metal, black],
        stops: const [0, 0.12, 0.25, 0.45, 0.69, 0.88, 1],
      ).createShader(side)
      ..style = PaintingStyle.fill;
    canvas.drawOval(side, paint);
    _drawFilledCircle(
      canvas,
      paint,
      _radius,
      SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [edge, metal, white, dark, black, rim, white, metal, edge],
        stops: const [0, 0.11, 0.23, 0.34, 0.48, 0.62, 0.73, 0.87, 1],
      ).createShader(rect),
    );
    _drawFilledCircle(
      canvas,
      paint,
      39.5,
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [black, edge, rim, dark],
        stops: const [0, 0.35, 0.82, 1],
      ).createShader(rect),
    );
    _drawFilledCircle(
      canvas,
      paint,
      36.8,
      RadialGradient(
        center: const Alignment(-0.45, -0.52),
        radius: 1.12,
        colors: [rim, face, dark, black],
        stops: const [0, 0.24, 0.69, 1],
      ).createShader(rect),
    );
    paint
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = rim.withValues(alpha: unlocked ? 0.62 : 0.28);
    canvas.drawCircle(_center, 38.3, paint);
    paint.color = black.withValues(alpha: 0.65);
    canvas.drawCircle(_center, 35.8, paint);
    _drawGrooves(canvas, paint, white, black);
    paint
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.15
      ..color = white.withValues(alpha: unlocked ? 0.85 : 0.20);
    canvas.drawArc(
      rect.deflate(1.0),
      math.pi * 1.05,
      math.pi * 0.54,
      false,
      paint,
    );
    paint
      ..strokeWidth = 0.65
      ..color = rim.withValues(alpha: unlocked ? 0.65 : 0.25);
    canvas.drawArc(
      rect.deflate(3.2),
      math.pi * 0.02,
      math.pi * 0.34,
      false,
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SculptedMedalPainter oldDelegate) {
    return oldDelegate.metal != metal ||
        oldDelegate.dark != dark ||
        oldDelegate.rim != rim ||
        oldDelegate.edge != edge ||
        oldDelegate.face != face ||
        oldDelegate.unlocked != unlocked ||
        oldDelegate.tier != tier;
  }
}
