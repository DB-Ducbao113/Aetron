import 'dart:async';

import 'package:flutter/material.dart' show Colors;
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

class MedalTouchTilt extends StatefulWidget {
  const MedalTouchTilt({
    super.key,
    required this.size,
    required this.enabled,
    required this.child,
  });

  final double size;
  final bool enabled;
  final Widget child;

  @override
  State<MedalTouchTilt> createState() => _MedalTouchTiltState();
}

class _MedalTouchTiltState extends State<MedalTouchTilt>
    with SingleTickerProviderStateMixin {
  static const SpringDescription _releaseSpring = SpringDescription(
    mass: 1.0,
    stiffness: 260.0,
    damping: 20.0,
  );

  late final AnimationController _controller;
  Offset _startPose = Offset.zero;
  Offset _targetPose = Offset.zero;
  bool _tracking = false;

  Offset get _interpolatedPose {
    final t = _controller.value;
    if (!t.isFinite) {
      return Offset.zero;
    }
    return Offset.lerp(_startPose, _targetPose, t) ?? Offset.zero;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void didUpdateWidget(covariant MedalTouchTilt oldWidget) {
    super.didUpdateWidget(oldWidget);
    final active =
        _tracking || _targetPose != Offset.zero || _controller.isAnimating;
    if (!widget.enabled && active) {
      _tracking = false;
      _startPose = Offset.zero;
      _targetPose = Offset.zero;
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _move(Offset localPosition) {
    final center = widget.size / 2.0;
    if (!center.isFinite || center <= 0) {
      return;
    }
    final rawX = (localPosition.dx - center) / center;
    final rawY = (localPosition.dy - center) / center;
    if (!rawX.isFinite || !rawY.isFinite) {
      return;
    }
    _startPose = _interpolatedPose;
    _targetPose = Offset(
      rawX.clamp(-1.0, 1.0).toDouble(),
      rawY.clamp(-1.0, 1.0).toDouble(),
    );
    _tracking = true;
    _controller.stop();
    _controller.value = 0.0;
    unawaited(
      _controller.animateTo(
        1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
      ),
    );
  }

  void _reset() {
    if (!_tracking) {
      return;
    }
    _tracking = false;
    _startPose = _interpolatedPose;
    _targetPose = Offset.zero;
    _controller.stop();
    _controller.value = 0.0;
    final simulation = SpringSimulation(
      _releaseSpring,
      0.0,
      1.0,
      0.0,
      snapToEnd: true,
    );
    unawaited(_controller.animateWith(simulation));
  }

  Widget _buildGlint(Offset pose) {
    return Positioned(
      top: widget.size * 0.035,
      width: widget.size * 0.88,
      height: widget.size * 0.88,
      child: IgnorePointer(
        child: ClipOval(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(
                  -0.42 - pose.dx * 0.55,
                  -0.55 - pose.dy * 0.45,
                ),
                radius: 0.50,
                colors: [
                  Colors.white.withValues(alpha: 0.34),
                  Colors.white.withValues(alpha: 0.025),
                  Colors.transparent,
                ],
                stops: const [0, 0.48, 1],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }
    return GestureDetector(
      key: const ValueKey('achievement-touch-tilt'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (details) => _move(details.localPosition),
      onHorizontalDragUpdate: (details) => _move(details.localPosition),
      onHorizontalDragEnd: (_) => _reset(),
      onHorizontalDragCancel: _reset,
      child: AnimatedBuilder(
        animation: _controller,
        child: RepaintBoundary(child: widget.child),
        builder: (context, child) {
          final pose = _interpolatedPose;
          return Transform(
            key: const ValueKey('achievement-touch-matrix'),
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0025)
              ..rotateY(pose.dx * 0.48)
              ..rotateX(-pose.dy * 0.38),
            child: Stack(
              alignment: Alignment.center,
              children: [child!, if (pose.distance > 0.015) _buildGlint(pose)],
            ),
          );
        },
      ),
    );
  }
}
