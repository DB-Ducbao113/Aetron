import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_runtime_env.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class KineticActivitySpinner extends StatefulWidget {
  const KineticActivitySpinner({
    super.key,
    required this.color,
    this.size = 16.0,
    this.spokeCount = 8,
  }) : assert(spokeCount >= 2);

  final Color color;
  final double size;
  final int spokeCount;

  @override
  State<KineticActivitySpinner> createState() => _KineticActivitySpinnerState();
}

class _KineticActivitySpinnerState extends State<KineticActivitySpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isStatic = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isStatic = isFlutterTest || NativeLiquidGlass.reduceMotionOf(context);
    if (_isStatic) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: _isStatic
          ? CustomPaint(
              painter: _ActivitySpinnerPainter(
                color: widget.color,
                spokeCount: widget.spokeCount,
                progress: 0.0,
              ),
            )
          : AnimatedBuilder(
              animation: _controller,
              builder: (_, _) => CustomPaint(
                painter: _ActivitySpinnerPainter(
                  color: widget.color,
                  spokeCount: widget.spokeCount,
                  progress: _controller.value,
                ),
              ),
            ),
    );
  }
}

class _ActivitySpinnerPainter extends CustomPainter {
  const _ActivitySpinnerPainter({
    required this.color,
    required this.spokeCount,
    required this.progress,
  }) : assert(spokeCount >= 2);

  final Color color;
  final int spokeCount;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outer = size.shortestSide / 2;
    final inner = outer * 0.48;
    final stroke = (outer * 0.21).clamp(1.4, 2.6).toDouble();
    final activeStep = (progress * spokeCount).floor() % spokeCount;
    final paint = Paint()
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < spokeCount; i++) {
      final delta = (i - activeStep) % spokeCount;
      final opacity = 0.22 + (delta / (spokeCount - 1)) * 0.78;
      final angle = (i * 2 * math.pi) / spokeCount - math.pi / 2;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      paint.color = color.withValues(
        alpha: (color.a * opacity).clamp(0.0, 1.0),
      );
      canvas.drawLine(
        Offset(center.dx + cosA * inner, center.dy + sinA * inner),
        Offset(center.dx + cosA * outer, center.dy + sinA * outer),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ActivitySpinnerPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.spokeCount != spokeCount ||
      (oldDelegate.progress * spokeCount).floor() !=
          (progress * spokeCount).floor();
}
