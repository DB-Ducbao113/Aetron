import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_surface_style.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_tab_spec.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

class DockSlidingIndicator extends StatefulWidget {
  const DockSlidingIndicator({
    super.key,
    required this.currentIndex,
    required this.pillRadius,
    required this.opaque,
    required this.useGlass,
    this.dragSlot,
  });

  final int currentIndex;
  final double pillRadius;
  final bool opaque;
  final bool useGlass;
  final double? dragSlot;

  @override
  State<DockSlidingIndicator> createState() => _DockSlidingIndicatorState();
}

class _DockSlidingIndicatorState extends State<DockSlidingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: dockVisualSlotFor(widget.currentIndex).toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant DockSlidingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex == activityTabIndex) {
      return;
    }
    final nextSlot = dockVisualSlotFor(widget.currentIndex).toDouble();
    final prevSlot = dockVisualSlotFor(oldWidget.currentIndex).toDouble();
    if (nextSlot == prevSlot) {
      return;
    }
    final returningFromRecord = oldWidget.currentIndex == activityTabIndex;
    if (NativeLiquidGlass.reduceMotionOf(context) || returningFromRecord) {
      _controller.stop();
      _controller.value = nextSlot;
      return;
    }
    final simulation = SpringSimulation(
      KineticTokens.springSnappy,
      _controller.value,
      nextSlot,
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

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final isRecord =
        widget.currentIndex == activityTabIndex && widget.dragSlot == null;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final pill = AnimatedOpacity(
      opacity: isRecord ? 0.0 : 1.0,
      duration: reduceMotion
          ? Duration.zero
          : KineticTokens.reducedCrossfadeDuration,
      curve: Curves.easeOut,
      child: DecoratedBox(
        key: const ValueKey('glass-tab-indicator'),
        decoration: dockActivePillDecoration(
          colors,
          radius: BorderRadius.circular(widget.pillRadius),
          opaque: widget.opaque,
          useGlass: widget.useGlass,
        ),
      ),
    );

    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!constraints.maxWidth.isFinite) {
            return const SizedBox.shrink();
          }
          final slotCount = kDockTabSpecs.length;
          final slotWidth = constraints.maxWidth / slotCount;
          final pillWidth = slotWidth - 6.0;
          if (slotWidth <= 0 || pillWidth <= 0) {
            return const SizedBox.shrink();
          }
          return AnimatedBuilder(
            animation: _controller,
            child: pill,
            builder: (context, child) {
              final visualIndex = isRtl
                  ? (slotCount - 1) - (widget.dragSlot ?? _controller.value)
                  : (widget.dragSlot ?? _controller.value);
              final dx = visualIndex * slotWidth;
              return Stack(
                children: [
                  Positioned(
                    left: 3.0,
                    top: 4.0,
                    bottom: 4.0,
                    width: pillWidth,
                    child: Transform.translate(
                      offset: Offset(dx, 0.0),
                      child: child,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
