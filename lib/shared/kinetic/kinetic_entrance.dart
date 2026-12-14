import 'dart:async';

import 'package:fitness_exercise_application/shared/kinetic/kinetic_runtime_env.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration stagger;

  const KineticEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.stagger = const Duration(milliseconds: 60),
  });

  @override
  State<KineticEntrance> createState() => _KineticEntranceState();
}

class _KineticEntranceState extends State<KineticEntrance>
    with SingleTickerProviderStateMixin {
  static const int _maxStaggerIndex = 6;
  static const Curve _slideCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  static final Animatable<double> _fadeTween = CurveTween(
    curve: KineticTokens.motionEntranceCurve,
  );

  static final Animatable<Offset> _slideTween = Tween<Offset>(
    begin: const Offset(0, 0.02),
    end: Offset.zero,
  ).chain(CurveTween(curve: _slideCurve));

  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  Timer? _timer;
  bool _motionStarted = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: KineticTokens.motionCardEntrance,
    );
    _fade = _controller.drive(_fadeTween);
    _slide = _controller.drive(_slideTween);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_motionStarted) {
      return;
    }
    _motionStarted = true;
    if (NativeLiquidGlass.reduceMotionOf(context) || isFlutterTest) {
      _controller.value = 1.0;
      return;
    }
    final clampedIndex = widget.index.clamp(0, _maxStaggerIndex);
    if (clampedIndex > 0) {
      _timer = Timer(widget.stagger * clampedIndex, () {
        if (mounted) {
          _controller.forward();
        }
      });
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: SlideTransition(position: _slide, child: widget.child),
  );
}
