import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' show Icons;
import 'dart:ui' as ui;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

const Color _kWhite = Color(0xFFFFFFFF);

class MapUserAvatarMarker extends StatefulWidget {
  const MapUserAvatarMarker({
    super.key,
    this.avatarImage,
    required this.initials,
    this.tiltAnimation,
    this.isVi = true,
    this.headingDegrees,
  });

  final ImageProvider? avatarImage;
  final String initials;
  final Animation<double>? tiltAnimation;
  final bool isVi;
  final double? headingDegrees;

  @override
  State<MapUserAvatarMarker> createState() => _MapUserAvatarMarkerState();
}

class _MapUserAvatarMarkerState extends State<MapUserAvatarMarker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disablePulse =
        isFlutterTest || NativeLiquidGlass.reduceMotionOf(context);
    if (disablePulse) {
      if (_pulseController.isAnimating) {
        _pulseController.stop();
      }
      _pulseController.value = 0.0;
      return;
    }
    if (!_pulseController.isAnimating) {
      unawaited(_pulseController.repeat());
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Widget _buildInitialsFallback(KineticColors colors) => ColoredBox(
    color: colors.surface1,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            widget.initials,
            maxLines: 1,
            style: KineticTypography.headlineSmall.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildAvatarContent(KineticColors colors) {
    final imageProvider = widget.avatarImage;
    if (imageProvider == null) {
      return _buildInitialsFallback(colors);
    }
    return Image(
      image: imageProvider,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) =>
          _buildInitialsFallback(colors),
    );
  }

  Widget _buildStandingPin(KineticColors colors) {
    final pin = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _kWhite, width: 2.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: colors.primary.withValues(alpha: 0.55),
                blurRadius: 12,
                spreadRadius: 1.5,
              ),
              const BoxShadow(
                color: Color(0x88000000),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ClipOval(child: _buildAvatarContent(colors)),
        ),
        CustomPaint(
          size: const Size(12, 7),
          painter: _PinTipPainter(color: colors.primary),
        ),
      ],
    );

    final tiltAnimation = widget.tiltAnimation;
    if (tiltAnimation == null) {
      return pin;
    }
    return AnimatedBuilder(
      animation: tiltAnimation,
      builder: (context, child) {
        final rawTilt = tiltAnimation.value;
        final safeTilt = rawTilt.isFinite ? rawTilt : 0.0;
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()..rotateX(-safeTilt),
          child: child,
        );
      },
      child: pin,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final disablePulse =
        isFlutterTest || NativeLiquidGlass.reduceMotionOf(context);
    final label = widget.isVi ? 'Vị trí hiện tại' : 'Current location';

    return Semantics(
      label: label,
      readOnly: true,
      excludeSemantics: true,
      child: SizedBox(
        width: 48,
        height: 56,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            if (!disablePulse)
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final raw = _pulseController.value;
                  final val = raw.isFinite
                      ? raw.clamp(0.0, 1.0).toDouble()
                      : 0.0;
                  final alpha = ((1.0 - val) * 0.7).clamp(0.0, 1.0).toDouble();
                  return Positioned(
                    bottom: -2,
                    child: Container(
                      width: 24.0 + (val * 24.0),
                      height: 8.0 + (val * 8.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          KineticTokens.radiusPill,
                        ),
                        border: Border.all(
                          color: colors.primary.withValues(alpha: alpha),
                          width: 1.5,
                        ),
                      ),
                    ),
                  );
                },
              ),
            Positioned(bottom: 0, child: _buildStandingPin(colors)),
            if (widget.headingDegrees case final heading?
                when heading.isFinite && heading >= 0)
              Positioned(
                top: 0,
                child: Transform.rotate(
                  angle: heading * math.pi / 180,
                  child: Icon(
                    Icons.navigation_rounded,
                    color: colors.primary,
                    size: 22,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PinTipPainter extends CustomPainter {
  const _PinTipPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PinTipPainter oldDelegate) =>
      oldDelegate.color != color;
}
