import 'package:flutter/widgets.dart';

class AnalyticsNavigationIcon extends StatelessWidget {
  const AnalyticsNavigationIcon({
    super.key,
    required this.size,
    required this.color,
    required this.strokeWidth,
  });

  final double size;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _AnalyticsNavigationPainter(color, strokeWidth),
      ),
    ),
  );
}

class _AnalyticsNavigationPainter extends CustomPainter {
  const _AnalyticsNavigationPainter(this.color, this.strokeWidth);
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    const tops = [0.42, 0.14, 0.48, 0.27];
    for (var i = 0; i < tops.length; i++) {
      final x = size.width * (0.2 + 0.2 * i);
      canvas.drawLine(
        Offset(x, size.height * tops[i]),
        Offset(x, size.height * 0.82),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AnalyticsNavigationPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}
