import 'package:fitness_exercise_application/shared/kinetic/kinetic_runtime_env.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class ShellFadeIndexedStack extends StatefulWidget {
  const ShellFadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<ShellFadeIndexedStack> createState() => _ShellFadeIndexedStackState();
}

class _ShellFadeIndexedStackState extends State<ShellFadeIndexedStack>
    with SingleTickerProviderStateMixin {
  static final _fadeTween = CurveTween(curve: Curves.easeOutCubic);
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: KineticTokens.motionTab,
      value: 1.0,
    );
    _opacity = _controller.drive(_fadeTween);
  }

  @override
  void didUpdateWidget(ShellFadeIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == oldWidget.index) {
      return;
    }
    if (isFlutterTest || NativeLiquidGlass.reduceMotionOf(context)) {
      _controller.value = 1.0;
    } else {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stack = IndexedStack(index: widget.index, children: widget.children);
    final suppressMotion =
        isFlutterTest || NativeLiquidGlass.reduceMotionOf(context);
    return FadeTransition(
      opacity: suppressMotion ? kAlwaysCompleteAnimation : _opacity,
      child: stack,
    );
  }
}
