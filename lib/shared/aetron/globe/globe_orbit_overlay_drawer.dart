import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fitness_exercise_application/shared/aetron/globe/globe_continent_coordinates.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/material.dart';

void _drawAtmosphereGlow(Canvas canvas, KineticColors colors, Paint fillPaint) {
  final primaryGlow = colors.isDark ? colors.primary : const Color(0xFF0EA5E9);
  final secondaryGlow = colors.isDark
      ? colors.secondary
      : const Color(0xFF38BDF8);
  const double outerRadius = globeRadius + 56.0;
  fillPaint
    ..style = PaintingStyle.fill
    ..shader = ui.Gradient.radial(
      Offset.zero,
      outerRadius,
      <Color>[
        secondaryGlow.withValues(alpha: colors.isDark ? 0.22 : 0.28),
        primaryGlow.withValues(alpha: colors.isDark ? 0.14 : 0.18),
        Colors.transparent,
      ],
      const <double>[0.45, 0.74, 1.0],
    );
  canvas.drawCircle(Offset.zero, outerRadius, fillPaint);
}

void _drawOceanSphere({
  required Canvas canvas,
  required Rect globeRect,
  required Path globeClipPath,
  required KineticColors colors,
  required Paint fillPaint,
  required Paint strokePaint,
}) {
  final rimColor = colors.isDark ? colors.primary : const Color(0xFF0284C7);
  strokePaint
    ..style = PaintingStyle.stroke
    ..shader = null
    ..color = rimColor.withValues(alpha: colors.highContrast ? 0.85 : 0.45)
    ..strokeWidth = colors.highContrast ? 2.0 : 1.5;
  canvas.drawCircle(Offset.zero, globeRadius + 1.5, strokePaint);
  canvas.save();
  canvas.clipPath(globeClipPath);
  final oceanColors = colors.isDark
      ? const <Color>[Color(0xFF1E3A8A), Color(0xFF0F172A), Color(0xFF020617)]
      : const <Color>[Color(0xFF2563EB), Color(0xFF1D4ED8), Color(0xFF0F172A)];
  fillPaint
    ..style = PaintingStyle.fill
    ..shader = RadialGradient(
      center: const Alignment(-0.35, -0.35),
      radius: 0.95,
      colors: oceanColors,
      stops: const <double>[0.0, 0.55, 1.0],
    ).createShader(globeRect);
  canvas.drawRect(globeRect, fillPaint);
  _drawLatitudeGrid(canvas, colors, strokePaint);
  canvas.restore();
}

void drawGlobeAtmosphereAndOcean({
  required Canvas canvas,
  required Rect globeRect,
  required Path globeClipPath,
  required KineticColors colors,
  required Paint fillPaint,
  required Paint strokePaint,
}) {
  if (!colors.highContrast) {
    _drawAtmosphereGlow(canvas, colors, fillPaint);
  }
  drawGlobeOrbitTrack(
    canvas: canvas,
    colors: colors,
    strokePaint: strokePaint,
    radiusX: globeOrbitRadiusX,
    radiusY: globeOrbitRadiusY,
    tilt: globeOrbitTilt,
    isFrontHalf: false,
  );
  _drawOceanSphere(
    canvas: canvas,
    globeRect: globeRect,
    globeClipPath: globeClipPath,
    colors: colors,
    fillPaint: fillPaint,
    strokePaint: strokePaint,
  );
}

void _drawLatitudeGrid(Canvas canvas, KineticColors colors, Paint strokePaint) {
  final gridColor = colors.isDark
      ? colors.primary.withValues(alpha: 0.22)
      : const Color(0xFF93C5FD).withValues(alpha: 0.45);
  final equatorColor = colors.isDark
      ? colors.secondary.withValues(alpha: 0.38)
      : const Color(0xFFFBBF24).withValues(alpha: 0.65);
  strokePaint.shader = null;
  for (final lat in globeLatitudeAngles) {
    final radians = lat * globeDegreesToRadians;
    final yOffset = -globeFiniteOr(math.sin(radians), 0.0) * globeRadius;
    final rSlice = globeClampFinite(
      globeFiniteOr(math.cos(radians), 0.0) * globeRadius,
      0.0,
      globeRadius,
    );
    final isEquator = lat == 0.0;
    strokePaint
      ..color = isEquator ? equatorColor : gridColor
      ..strokeWidth = isEquator ? 1.2 : 0.9;
    final rect = Rect.fromCenter(
      center: Offset(0.0, yOffset),
      width: rSlice * 2.0,
      height: rSlice * 0.38,
    );
    canvas.drawOval(rect, strokePaint);
  }
}

void drawGlobeOrbitTrack({
  required Canvas canvas,
  required KineticColors colors,
  required Paint strokePaint,
  required double radiusX,
  required double radiusY,
  required double tilt,
  required bool isFrontHalf,
}) {
  const double sweepAngle = math.pi;
  const int segments = 24;
  final segAngle = globeSafeDivide(sweepAngle, segments.toDouble());
  if (segAngle <= 0.0) {
    return;
  }
  final startAngle = isFrontHalf ? 0.0 : math.pi;
  final orbitRect = Rect.fromCenter(
    center: Offset.zero,
    width: globeClampFinite(radiusX * 2.0, 0.0, 1000.0),
    height: globeClampFinite(radiusY * 2.0, 0.0, 1000.0),
  );
  final outerOrbitRect = Rect.fromCenter(
    center: Offset.zero,
    width: globeClampFinite((radiusX + 9.0) * 2.0, 0.0, 1000.0),
    height: globeClampFinite((radiusY + 5.0) * 2.0, 0.0, 1000.0),
  );

  canvas.save();
  canvas.rotate(globeFiniteOr(tilt, 0.0));
  strokePaint
    ..style = PaintingStyle.stroke
    ..shader = null
    ..strokeWidth = 0.8
    ..color = colors.primary.withValues(alpha: isFrontHalf ? 0.18 : 0.06);
  canvas.drawArc(outerOrbitRect, startAngle, sweepAngle, false, strokePaint);

  strokePaint
    ..strokeWidth = isFrontHalf ? 1.4 : 0.8
    ..color = colors.primary.withValues(alpha: isFrontHalf ? 0.40 : 0.14);
  for (var i = 0; i < segments; i += 2) {
    canvas.drawArc(
      orbitRect,
      startAngle + (i * segAngle),
      segAngle * 0.75,
      false,
      strokePaint,
    );
  }
  canvas.restore();
}

void drawGlobeOrbitBeacon({
  required Canvas canvas,
  required KineticColors colors,
  required Paint fillPaint,
  required Paint strokePaint,
  required double radiusX,
  required double radiusY,
  required double tilt,
  required double phase,
}) {
  const int trailCount = 14;
  final safePhase = globeClampFinite(phase, 0.0, 1.0);
  final orbitAngle = globeNormalizeRadians(safePhase * globeTwoPi);
  final localX = radiusX * globeFiniteOr(math.cos(orbitAngle), 1.0);
  final localY = radiusY * globeFiniteOr(math.sin(orbitAngle), 0.0);
  final cosT = globeFiniteOr(math.cos(tilt), 1.0);
  final sinT = globeFiniteOr(math.sin(tilt), 0.0);
  final beaconPos = Offset(
    globeFiniteOr(localX * cosT - localY * sinT, 0.0),
    globeFiniteOr(localX * sinT + localY * cosT, 0.0),
  );
  final opacity = localY >= -radiusY * 0.4 ? 1.0 : 0.35;

  fillPaint
    ..style = PaintingStyle.fill
    ..shader = null;
  for (var i = 1; i <= trailCount; i++) {
    final trailAngle = globeNormalizeRadians(orbitAngle - (i * 0.035));
    final tx = radiusX * globeFiniteOr(math.cos(trailAngle), 1.0);
    final ty = radiusY * globeFiniteOr(math.sin(trailAngle), 0.0);
    final ptX = globeFiniteOr(tx * cosT - ty * sinT, 0.0);
    final ptY = globeFiniteOr(tx * sinT + ty * cosT, 0.0);
    final ratio = globeSafeDivide(i.toDouble(), trailCount.toDouble());
    final trailAlpha = globeClampFinite(
      (1.0 - ratio) * 0.70 * opacity,
      0.0,
      1.0,
    );
    final trailRadius = globeClampFinite(3.2 - (i * 0.18), 0.8, 3.2);
    fillPaint.color = colors.primary.withValues(alpha: trailAlpha);
    canvas.drawCircle(Offset(ptX, ptY), trailRadius, fillPaint);
  }

  final pulseScale = globeClampFinite((safePhase * 4.0) % 1.0, 0.0, 1.0);
  final pulseRadius = globeClampFinite(5.0 + (pulseScale * 14.0), 5.0, 19.0);
  final pulseAlpha = globeClampFinite(
    (1.0 - pulseScale) * 0.75 * opacity,
    0.0,
    1.0,
  );
  strokePaint
    ..style = PaintingStyle.stroke
    ..shader = null
    ..strokeWidth = 1.2
    ..color = colors.secondary.withValues(alpha: pulseAlpha);
  canvas.drawCircle(beaconPos, pulseRadius, strokePaint);

  final haloAlpha = globeClampFinite(0.45 * opacity, 0.0, 1.0);
  fillPaint
    ..color = colors.primary
    ..shader = ui.Gradient.radial(beaconPos, 12.0, <Color>[
      colors.primary.withValues(alpha: haloAlpha),
      Colors.transparent,
    ]);
  canvas.drawCircle(beaconPos, 12.0, fillPaint);

  fillPaint
    ..shader = null
    ..color = colors.primary.withValues(
      alpha: globeClampFinite(0.95 * opacity, 0.0, 1.0),
    );
  canvas.drawCircle(beaconPos, 4.2, fillPaint);
  fillPaint.color = const Color(0xFFFFFFFF).withValues(alpha: opacity);
  canvas.drawCircle(beaconPos, 2.0, fillPaint);
}

void drawGlobeStarfield({
  required Canvas canvas,
  required KineticColors colors,
  required Paint fillPaint,
  required double phase,
}) {
  final safePhase = globeClampFinite(phase, 0.0, 1.0);
  fillPaint
    ..style = PaintingStyle.fill
    ..shader = null;
  for (var i = 0; i < globeStarfieldPoints.length; i++) {
    final star = globeStarfieldPoints[i];
    final angle = globeNormalizeRadians((safePhase * math.pi * 4.0) + i);
    final twinkle = globeFiniteOr(math.sin(angle), 0.0);
    final alpha = globeClampFinite(star[3] + (twinkle * 0.2), 0.1, 0.85);
    final radius = globeClampFinite(star[2], 0.5, 4.0);
    fillPaint.color = colors.primary.withValues(alpha: alpha);
    canvas.drawCircle(Offset(star[0], star[1]), radius, fillPaint);
  }
}
