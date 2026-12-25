import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

const Color _kWhite = Color(0xFFFFFFFF);
const double _kUserMarkerExtent = 68;
const double _kUserDotDiameter = 18;

class MapUserAvatarMarker extends StatefulWidget {
  const MapUserAvatarMarker({
    super.key,
    this.avatarImage,
    required this.initials,
    this.tiltAnimation,
    this.isVi = true,
    this.headingDegrees,
    this.mapRotationDegrees = 0,
  });

  final ImageProvider? avatarImage;
  final String initials;
  final Animation<double>? tiltAnimation;
  final bool isVi;
  final double? headingDegrees;
  final double mapRotationDegrees;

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

  Widget _buildLocationDot(KineticColors colors) {
    final dot = Container(
      key: const Key('map-user-blue-dot'),
      width: _kUserDotDiameter,
      height: _kUserDotDiameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.primary,
        border: Border.all(color: _kWhite, width: 3.0),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.45),
            blurRadius: 8,
            spreadRadius: 1,
          ),
          const BoxShadow(
            color: Color(0x4D000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
    );

    final tiltAnimation = widget.tiltAnimation;
    if (tiltAnimation == null) {
      return dot;
    }
    return AnimatedBuilder(
      animation: tiltAnimation,
      builder: (context, child) {
        final rawTilt = tiltAnimation.value;
        final safeTilt = rawTilt.isFinite ? rawTilt : 0.0;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()..rotateX(-safeTilt),
          child: child,
        );
      },
      child: dot,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final disablePulse =
        isFlutterTest || NativeLiquidGlass.reduceMotionOf(context);
    final label = widget.isVi ? 'Vị trí hiện tại' : 'Current location';
    final rawHeading = widget.headingDegrees;
    final hasHeading =
        rawHeading != null && rawHeading.isFinite && rawHeading >= 0;
    final rotation = widget.mapRotationDegrees.isFinite
        ? widget.mapRotationDegrees
        : 0.0;

    return Semantics(
      label: label,
      readOnly: true,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: _kUserMarkerExtent,
        child: Stack(
          alignment: Alignment.center,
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
                  final alpha = ((1.0 - val) * 0.5).clamp(0.0, 1.0).toDouble();
                  final diameter = _kUserDotDiameter + (val * 24.0);
                  return Container(
                    width: diameter,
                    height: diameter,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primary.withValues(alpha: alpha * 0.22),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: alpha),
                        width: 1.4,
                      ),
                    ),
                  );
                },
              ),
            if (hasHeading)
              Transform.rotate(
                key: const Key('map-user-direction-pointer'),
                // Marker.rotate counter-rotates the dot in flutter_map.
                angle: (rawHeading + rotation) * math.pi / 180,
                child: CustomPaint(
                  size: const Size.square(_kUserMarkerExtent),
                  painter: _UserHeadingBeamPainter(color: colors.primary),
                ),
              ),
            _buildLocationDot(colors),
          ],
        ),
      ),
    );
  }
}

/// Soft directional heading cone radiating from the small blue location dot.
class _UserHeadingBeamPainter extends CustomPainter {
  const _UserHeadingBeamPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final beamRadius = size.width / 2;

    // Translucent directional cone pointing North (0° = -pi/2 in canvas).
    const halfConeRad = 32 * math.pi / 180;
    final conePath = ui.Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: beamRadius),
        -math.pi / 2 - halfConeRad,
        halfConeRad * 2,
        false,
      )
      ..close();
    final conePaint = Paint()
      ..shader = ui.Gradient.radial(
        center,
        beamRadius,
        <Color>[
          color.withValues(alpha: 0.55),
          color.withValues(alpha: 0.22),
          color.withValues(alpha: 0.0),
        ],
        const <double>[0.22, 0.65, 1.0],
      );
    canvas.drawPath(conePath, conePaint);
  }

  @override
  bool shouldRepaint(covariant _UserHeadingBeamPainter oldDelegate) =>
      oldDelegate.color != color;
}
