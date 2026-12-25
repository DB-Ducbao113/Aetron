import 'package:fitness_exercise_application/shared/kinetic/blade_icon_symbols.dart';
import 'package:flutter/material.dart';

bool isBladeSportVector(BladeIconName name) => switch (name) {
  BladeIconName.run ||
  BladeIconName.bike ||
  BladeIconName.walk ||
  BladeIconName.hike => true,
  _ => false,
};

double resolveBladeStrokeWidth(double size) {
  if (size <= 18) {
    return 1.75;
  }
  if (size <= 22) {
    return 1.85;
  }
  return 2.0;
}

class BladeSportPainter extends CustomPainter {
  const BladeSportPainter({
    required this.name,
    required this.color,
    required this.strokeWidth,
  });

  final BladeIconName name;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (name) {
      case BladeIconName.run:
        _paintRun(canvas, paint);
      case BladeIconName.bike:
        _paintBike(canvas, paint);
      case BladeIconName.walk:
        _paintWalk(canvas, paint);
      case BladeIconName.hike:
        _paintHike(canvas, paint);
      default:
        break;
    }

    canvas.restore();
  }

  void _paintRun(Canvas canvas, Paint paint) {
    canvas.drawCircle(const Offset(14, 4), 2, paint);
    canvas.drawPath(
      Path()
        ..moveTo(8, 21)
        ..lineTo(11, 14)
        ..lineTo(15, 16)
        ..lineTo(19, 21)
        ..moveTo(5, 12)
        ..lineTo(11, 8)
        ..lineTo(15, 12)
        ..lineTo(19, 13)
        ..moveTo(8, 8)
        ..lineTo(5, 7),
      paint,
    );
  }

  void _paintBike(Canvas canvas, Paint paint) {
    canvas.drawCircle(const Offset(6, 16.5), 3.5, paint);
    canvas.drawCircle(const Offset(18, 16.5), 3.5, paint);
    canvas.drawPath(
      Path()
        ..moveTo(6, 16.5)
        ..lineTo(11, 16.5)
        ..lineTo(14, 10.5)
        ..lineTo(9.5, 10.5)
        ..lineTo(6, 16.5)
        ..moveTo(11, 16.5)
        ..lineTo(8.5, 9.5)
        ..moveTo(7.5, 9.5)
        ..lineTo(10, 9.5)
        ..moveTo(18, 16.5)
        ..lineTo(14.5, 9)
        ..lineTo(16, 8),
      paint,
    );
  }

  void _paintWalk(Canvas canvas, Paint paint) {
    canvas.drawCircle(const Offset(13, 4), 2, paint);
    canvas.drawPath(
      Path()
        ..moveTo(13, 7.5)
        ..lineTo(12, 13)
        ..lineTo(9, 20)
        ..moveTo(12, 13)
        ..lineTo(15.5, 17)
        ..lineTo(17.5, 20)
        ..moveTo(10, 11)
        ..lineTo(12.5, 8.5)
        ..lineTo(15, 11),
      paint,
    );
  }

  void _paintHike(Canvas canvas, Paint paint) {
    canvas.drawCircle(const Offset(12.5, 4), 2, paint);
    canvas.drawPath(
      Path()
        ..moveTo(12, 7.5)
        ..lineTo(11, 13)
        ..lineTo(8.5, 20.5)
        ..moveTo(11, 13)
        ..lineTo(14.5, 16.5)
        ..lineTo(15.5, 20.5)
        ..moveTo(11.5, 9)
        ..lineTo(16, 12)
        ..moveTo(17.5, 9.5)
        ..lineTo(18.5, 20.5)
        ..moveTo(8.5, 8)
        ..lineTo(7, 13)
        ..lineTo(9.5, 13.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant BladeSportPainter oldDelegate) =>
      oldDelegate.name != name ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}
