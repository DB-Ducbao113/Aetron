import 'dart:ui' show PathMetric;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class KineticCheckbox extends StatefulWidget {
  const KineticCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.semanticsLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? label;
  final String? semanticsLabel;

  @override
  State<KineticCheckbox> createState() => _KineticCheckboxState();
}

class _KineticCheckboxState extends State<KineticCheckbox>
    with SingleTickerProviderStateMixin {
  static const double _visualSize = 24.0;

  late final AnimationController _checkController;

  @override
  void initState() {
    super.initState();
    _checkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: widget.value ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant KineticCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) {
      return;
    }
    final target = widget.value ? 1.0 : 0.0;
    if (NativeLiquidGlass.reduceMotionOf(context)) {
      _checkController.value = target;
      return;
    }
    if (widget.value) {
      _checkController.forward();
    } else {
      _checkController.reverse();
    }
  }

  @override
  void dispose() {
    _checkController.dispose();
    super.dispose();
  }

  void _toggle() {
    widget.onChanged?.call(!widget.value);
  }

  Color _uncheckedBorderColor(KineticColors colors, bool highContrast) {
    if (highContrast) {
      return colors.borderControl;
    }
    return colors.isDark ? const Color(0x5CEBEBF5) : const Color(0x473C3C43);
  }

  Widget _buildCircle(
    KineticColors colors,
    bool highContrast,
    Duration duration,
  ) {
    final ringColor = widget.value
        ? colors.accentFill
        : _uncheckedBorderColor(colors, highContrast);
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      width: _visualSize,
      height: _visualSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.value ? colors.accentFill : const Color(0x00000000),
        border: Border.all(color: ringColor, width: 1.5),
      ),
      child: AnimatedBuilder(
        animation: _checkController,
        builder: (_, _) => _checkController.value <= 0.001
            ? const SizedBox.shrink()
            : CustomPaint(
                painter: _CheckmarkPainter(
                  progress: Curves.easeOutCubic.transform(
                    _checkController.value,
                  ),
                  color: const Color(0xFFFFFFFF),
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final enabled = widget.onChanged != null;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final circle = _buildCircle(colors, highContrast, duration);
    final body = widget.label == null
        ? Center(widthFactor: 1.0, child: circle)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 28.0, child: Center(child: circle)),
              const SizedBox(width: 8.0),
              Flexible(child: widget.label!),
            ],
          );
    final control = KineticPressable(
      onTap: enabled ? _toggle : null,
      haptic: true,
      pressedOpacity: 0.72,
      pressedScale: 0.95,
      minWidth: KineticTokens.minTouchTarget,
      minHeight: KineticTokens.minTouchTarget,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: body,
    );
    return Semantics(
      checked: widget.value,
      enabled: enabled,
      label: widget.semanticsLabel,
      excludeSemantics: widget.label == null || widget.semanticsLabel != null,
      onTap: enabled ? _toggle : null,
      child: enabled ? control : Opacity(opacity: 0.45, child: control),
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  const _CheckmarkPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.26, size.height * 0.52)
      ..lineTo(size.width * 0.43, size.height * 0.69)
      ..lineTo(size.width * 0.74, size.height * 0.34);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final PathMetric metric in path.computeMetrics()) {
      final segment = metric.extractPath(0.0, metric.length * progress);
      canvas.drawPath(segment, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
