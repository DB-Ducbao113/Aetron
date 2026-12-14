import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_surface_finish.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

class KineticSlidingSelection extends StatefulWidget {
  const KineticSlidingSelection({
    super.key,
    required this.index,
    required this.count,
    required this.child,
    this.gap = 0,
  });

  final int index;
  final int count;
  final double gap;
  final Widget child;

  @override
  State<KineticSlidingSelection> createState() =>
      _KineticSlidingSelectionState();
}

class _KineticSlidingSelectionState extends State<KineticSlidingSelection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  double _clampedTarget(int index, int count) {
    if (count <= 1) {
      return 0.0;
    }
    return index.clamp(0, count - 1).toDouble();
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: _clampedTarget(widget.index, widget.count),
    );
  }

  @override
  void didUpdateWidget(covariant KineticSlidingSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextTarget = _clampedTarget(widget.index, widget.count);
    final oldTarget = _clampedTarget(oldWidget.index, oldWidget.count);
    if (nextTarget == oldTarget && oldWidget.count == widget.count) {
      return;
    }
    if (NativeLiquidGlass.reduceMotionOf(context)) {
      _controller.stop();
      _controller.value = nextTarget;
      return;
    }
    final simulation = SpringSimulation(
      KineticTokens.springSnappy,
      _controller.value,
      nextTarget,
      _controller.velocity,
      snapToEnd: true,
    );
    _controller.animateWith(simulation);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  BoxDecoration _buildLensDecoration(
    KineticColors colors, {
    required bool solidFallback,
    required bool isIOS,
  }) {
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    if (solidFallback) {
      return BoxDecoration(
        color: colors.surface1,
        border: Border.all(color: colors.primary, width: 1.5),
        borderRadius: pillRadius,
      );
    }
    final isDark = colors.isDark;
    final fillColor = isIOS || isDark ? colors.recessedPill : colors.surface1;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color.fromRGBO(60, 60, 67, 0.12);
    final shadows = isDark
        ? null
        : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ];
    return BoxDecoration(
      color: fillColor,
      border: Border.all(color: borderColor, width: 0.75),
      boxShadow: shadows,
      borderRadius: pillRadius,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.count < 1) {
      return widget.child;
    }
    final colors = context.kinetic;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final highContrast = NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final solidFallback = highContrast || reduceTransparency;

    final lensBox = DecoratedBox(
      key: const ValueKey('kinetic-sliding-lens'),
      decoration: _buildLensDecoration(
        colors,
        solidFallback: solidFallback,
        isIOS: isIOS,
      ),
    );
    final lens = isIOS && !solidFallback
        ? KineticSurfaceFinish(
            radius: KineticTokens.radiusPill,
            emphasis: true,
            child: lensBox,
          )
        : lensBox;

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final count = widget.count;
                final slot =
                    (constraints.maxWidth - widget.gap * (count - 1)) / count;
                if (slot <= 0) {
                  return const SizedBox.shrink();
                }
                final stride = slot + widget.gap;
                return AnimatedBuilder(
                  animation: _controller,
                  child: lens,
                  builder: (context, child) {
                    final visualIndex = isRtl
                        ? (count - 1) - _controller.value
                        : _controller.value;
                    final dx = visualIndex * stride;
                    return Stack(
                      children: [
                        Positioned(
                          top: 0,
                          bottom: 0,
                          left: 0,
                          width: slot,
                          child: Transform.translate(
                            offset: Offset(dx, 0),
                            child: child,
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}
