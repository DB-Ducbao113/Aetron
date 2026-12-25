import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/aetron/globe/globe_continent_coordinates.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_orbit_overlay_drawer.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum GlobeLayer {
  background,
  surface,
  foreground,
  telemetry;

  bool get animated => this == surface || this == telemetry;
}

class GlobeOrbitPainter extends CustomPainter {
  GlobeOrbitPainter({
    required this.progress,
    required this.userRotation,
    required this.colors,
    required this.layer,
    required Listenable motion,
  }) : super(repaint: layer.animated ? motion : null);

  final Animation<double> progress;
  final ValueListenable<double> userRotation;
  final KineticColors colors;
  final GlobeLayer layer;

  static final Rect _globeRect = Rect.fromCircle(
    center: Offset.zero,
    radius: globeRadius,
  );
  static final Path _globeClipPath = Path()..addOval(_globeRect);

  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _strokePaint = Paint()..style = PaintingStyle.stroke;
  final Path _continentPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    if (!size.width.isFinite || !size.height.isFinite) {
      return;
    }
    final scale = globeSafeDivide(size.shortestSide, globeCanonicalSize);
    if (scale <= 0.0) {
      return;
    }
    final phase = globeClampFinite(progress.value, 0.0, 1.0);
    final userOffset = globeFiniteOr(userRotation.value, 0.0);
    final earthRotation = globeNormalizeRadians(
      (phase * globeTwoPi) + userOffset,
    );

    canvas.save();
    canvas.translate(size.width / 2.0, size.height / 2.0);
    canvas.scale(scale);
    switch (layer) {
      case GlobeLayer.background:
        drawGlobeAtmosphereAndOcean(
          canvas: canvas,
          globeRect: _globeRect,
          globeClipPath: _globeClipPath,
          colors: colors,
          fillPaint: _fillPaint,
          strokePaint: _strokePaint,
        );
      case GlobeLayer.surface:
        _paintSurface(canvas, earthRotation);
      case GlobeLayer.foreground:
        _paintForeground(canvas);
      case GlobeLayer.telemetry:
        _paintTelemetry(canvas, phase);
    }
    canvas.restore();
  }

  void _paintSurface(Canvas canvas, double earthRotation) {
    canvas.save();
    canvas.clipPath(_globeClipPath);
    final meridianColor = colors.isDark
        ? colors.primary
        : const Color(0xFF93C5FD);
    const int meridianCount = 12;
    final step = globeSafeDivide(globeTwoPi, meridianCount.toDouble());
    _strokePaint.shader = null;
    for (var i = 0; i < meridianCount; i++) {
      final angle = globeNormalizeRadians(earthRotation + (i * step));
      final cosA = globeFiniteOr(math.cos(angle), 0.0);
      final isFront = cosA > 0.0;
      final alpha = isFront
          ? globeClampFinite(0.10 + 0.18 * cosA, 0.0, 1.0)
          : 0.05;
      _strokePaint
        ..color = meridianColor.withValues(alpha: alpha)
        ..strokeWidth = isFront ? 1.0 : 0.6;
      final width = globeClampFinite(
        globeRadius * 2.0 * cosA.abs(),
        0.0,
        globeRadius * 2.0,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: width,
          height: globeRadius * 2.0,
        ),
        _strokePaint,
      );
    }
    _paintContinents(canvas, earthRotation);
    canvas.restore();
  }

  void _paintContinents(Canvas canvas, double earthRotation) {
    final landColor = colors.isDark
        ? const Color(0xFF10B981)
        : const Color(0xFF059669);
    final coastColor = colors.isDark ? colors.primary : const Color(0xFF38BDF8);
    _fillPaint
      ..shader = null
      ..color = landColor.withValues(alpha: colors.isDark ? 0.35 : 0.44);
    _strokePaint
      ..shader = null
      ..color = coastColor.withValues(alpha: 0.95)
      ..strokeWidth = 1.25;
    for (final polygon in globeContinentPolygons) {
      if (_traceContinent(polygon, earthRotation)) {
        canvas.drawPath(_continentPath, _fillPaint);
        canvas.drawPath(_continentPath, _strokePaint);
      }
    }
  }

  bool _traceContinent(List<List<double>> polygon, double earthRotation) {
    _continentPath.reset();
    var hasPoint = false;
    for (final point in polygon) {
      final lat = point[0] * globeDegreesToRadians;
      final lon = globeNormalizeRadians(
        (point[1] * globeDegreesToRadians) + earthRotation,
      );
      final cosLat = globeFiniteOr(math.cos(lat), 0.0);
      final sinLat = globeFiniteOr(math.sin(lat), 0.0);
      final cosLon = globeFiniteOr(math.cos(lon), 0.0);
      final sinLon = globeFiniteOr(math.sin(lon), 0.0);
      if (cosLat * cosLon <= -0.15) {
        continue;
      }
      final x = globeFiniteOr(globeRadius * cosLat * sinLon, 0.0);
      final y = globeFiniteOr(-globeRadius * sinLat, 0.0);
      if (!hasPoint) {
        _continentPath.moveTo(x, y);
        hasPoint = true;
      } else {
        _continentPath.lineTo(x, y);
      }
    }
    if (hasPoint) {
      _continentPath.close();
    }
    return hasPoint;
  }

  void _paintForeground(Canvas canvas) {
    canvas.save();
    canvas.clipPath(_globeClipPath);
    final specularColor = colors.isDark
        ? colors.primary
        : const Color(0xFF60A5FA);
    _fillPaint.shader = RadialGradient(
      center: const Alignment(-0.55, -0.55),
      radius: 0.75,
      colors: <Color>[
        const Color(0xFFFFFFFF).withValues(alpha: 0.30),
        specularColor.withValues(alpha: 0.16),
        Colors.transparent,
      ],
      stops: const <double>[0.0, 0.45, 1.0],
    ).createShader(_globeRect);
    canvas.drawRect(_globeRect, _fillPaint);

    const Color nightColor = Color(0xFF020617);
    _fillPaint.shader = RadialGradient(
      center: const Alignment(0.65, 0.65),
      radius: 0.85,
      colors: <Color>[
        nightColor.withValues(alpha: 0.72),
        nightColor.withValues(alpha: 0.35),
        Colors.transparent,
      ],
      stops: const <double>[0.0, 0.55, 1.0],
    ).createShader(_globeRect);
    canvas.drawRect(_globeRect, _fillPaint);
    canvas.restore();

    final crescentColor = colors.isDark
        ? colors.primary
        : const Color(0xFF0EA5E9);
    _strokePaint
      ..shader = null
      ..color = crescentColor.withValues(alpha: 0.75)
      ..strokeWidth = 2.0;
    canvas.drawArc(
      _globeRect,
      math.pi * 0.95,
      math.pi * 0.85,
      false,
      _strokePaint,
    );
    drawGlobeOrbitTrack(
      canvas: canvas,
      colors: colors,
      strokePaint: _strokePaint,
      radiusX: globeOrbitRadiusX,
      radiusY: globeOrbitRadiusY,
      tilt: globeOrbitTilt,
      isFrontHalf: true,
    );
  }

  void _paintTelemetry(Canvas canvas, double phase) {
    drawGlobeStarfield(
      canvas: canvas,
      colors: colors,
      fillPaint: _fillPaint,
      phase: phase,
    );
    drawGlobeOrbitBeacon(
      canvas: canvas,
      colors: colors,
      fillPaint: _fillPaint,
      strokePaint: _strokePaint,
      radiusX: globeOrbitRadiusX,
      radiusY: globeOrbitRadiusY,
      tilt: globeOrbitTilt,
      phase: phase,
    );
  }

  @override
  bool shouldRepaint(covariant GlobeOrbitPainter oldDelegate) =>
      oldDelegate.layer != layer ||
      oldDelegate.progress != progress ||
      oldDelegate.userRotation != userRotation ||
      oldDelegate.colors != colors;
}
