import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class WelcomeHeroCache {
  static const int _routeSampleCount = 120;
  static const List<double> ringScales = [0.72, 1.0, 1.28];
  static const List<double> glowStops = [0.0, 0.42, 0.76, 1.0];
  static const List<double> routeMarkerOffsets = [0.0, 0.42, 0.78];

  final Paint glowPaint = Paint();
  final Paint ringPaint = Paint()..style = PaintingStyle.stroke;
  final Paint sweepPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round;
  final Paint arcPrimaryPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0
    ..strokeCap = StrokeCap.round;
  final Paint arcSecondaryPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0
    ..strokeCap = StrokeCap.round;
  final Paint dotPaint = Paint();
  final Paint routeHaloPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 10.0
    ..strokeCap = StrokeCap.round;
  final Paint routePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.6
    ..strokeCap = StrokeCap.round;
  final Paint barPaint = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 9.0;
  final Paint linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.8
    ..strokeCap = StrokeCap.round;
  final Paint medalPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.4
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint innerCirclePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;

  final Path routePath = Path();
  final Path chartPath = Path();
  final Path starPath = Path();
  final List<Offset> routeSamples = <Offset>[];

  Size _size = Size.zero;
  Color? _primary;
  Color? _secondary;
  Color? _tertiary;
  Color? _ringColor;
  bool? _flatGlow;

  bool ready = false;
  Offset center = Offset.zero;
  double radius = 0.0;
  Rect arcRect = Rect.zero;

  bool _matches({
    required Size size,
    required Color primary,
    required Color secondary,
    required Color tertiary,
    required Color ringColor,
    required bool flatGlow,
  }) =>
      size == _size &&
      primary == _primary &&
      secondary == _secondary &&
      tertiary == _tertiary &&
      ringColor == _ringColor &&
      flatGlow == _flatGlow;

  void _releaseShaders() {
    final glow = glowPaint.shader;
    final sweep = sweepPaint.shader;
    glowPaint.shader = null;
    sweepPaint.shader = null;
    glow?.dispose();
    sweep?.dispose();
  }

  void _configureShaders({
    required Color primary,
    required Color secondary,
    required bool flatGlow,
  }) {
    _releaseShaders();
    final glowRect = Rect.fromCircle(center: center, radius: radius * 1.55);
    glowPaint.shader = flatGlow
        ? null
        : RadialGradient(
            stops: glowStops,
            colors: [
              primary.withValues(alpha: 0.24),
              primary.withValues(alpha: 0.12),
              primary.withValues(alpha: 0.03),
              primary.withValues(alpha: 0.0),
            ],
          ).createShader(glowRect);
    final sweepRect = Rect.fromCircle(
      center: Offset.zero,
      radius: radius * 1.16,
    );
    sweepPaint.shader = SweepGradient(
      colors: [
        primary.withValues(alpha: 0.0),
        primary,
        secondary,
        primary.withValues(alpha: 0.0),
      ],
    ).createShader(sweepRect);
  }

  void prepare({
    required Size size,
    required Color primary,
    required Color secondary,
    required Color tertiary,
    required Color ringColor,
    required bool flatGlow,
  }) {
    if (_matches(
      size: size,
      primary: primary,
      secondary: secondary,
      tertiary: tertiary,
      ringColor: ringColor,
      flatGlow: flatGlow,
    )) {
      return;
    }
    _size = size;
    _primary = primary;
    _secondary = secondary;
    _tertiary = tertiary;
    _ringColor = ringColor;
    _flatGlow = flatGlow;

    if (size.isEmpty || !size.width.isFinite || !size.height.isFinite) {
      _releaseShaders();
      routeSamples.clear();
      ready = false;
      return;
    }
    final nextRadius = math.min(size.width, size.height) * 0.29;
    if (!nextRadius.isFinite || nextRadius <= 1.0) {
      _releaseShaders();
      routeSamples.clear();
      ready = false;
      return;
    }
    center = Offset(size.width * 0.5, size.height * 0.5);
    radius = nextRadius;
    arcRect = Rect.fromCircle(center: center, radius: nextRadius * 0.86);
    _configureShaders(
      primary: primary,
      secondary: secondary,
      flatGlow: flatGlow,
    );
    ringPaint
      ..strokeWidth = flatGlow ? 1.5 : 1.3
      ..color = ringColor;
    arcPrimaryPaint.color = primary.withValues(alpha: 0.45);
    arcSecondaryPaint.color = secondary.withValues(alpha: 0.48);
    dotPaint.color = primary.withValues(alpha: 0.78);
    routeHaloPaint.color = primary.withValues(alpha: 0.16);
    routePaint.color = primary;
    barPaint.color = primary.withValues(alpha: 0.68);
    linePaint.color = tertiary;
    medalPaint.color = tertiary;
    innerCirclePaint.color = primary.withValues(alpha: 0.72);
    routePath
      ..reset()
      ..moveTo(center.dx - nextRadius * 1.12, center.dy + nextRadius * 0.44)
      ..cubicTo(
        center.dx - nextRadius * 0.68,
        center.dy - nextRadius * 0.78,
        center.dx + nextRadius * 0.34,
        center.dy + nextRadius * 0.82,
        center.dx + nextRadius * 1.08,
        center.dy - nextRadius * 0.34,
      );
    _populateRouteSamples();
    ready = true;
  }

  void _populateRouteSamples() {
    routeSamples.clear();
    final iterator = routePath.computeMetrics(forceClosed: false).iterator;
    if (!iterator.moveNext()) {
      return;
    }
    final metric = iterator.current;
    final length = metric.length;
    if (!length.isFinite || length <= 0.0) {
      return;
    }
    const lastIndex = _routeSampleCount - 1;
    for (var i = 0; i < _routeSampleCount; i++) {
      final tangent = metric.getTangentForOffset((length * i) / lastIndex);
      if (tangent != null) {
        routeSamples.add(tangent.position);
      }
    }
  }

  Offset sampleRouteMarker(double fraction) {
    final count = routeSamples.length;
    if (count == 0) {
      return center;
    }
    if (count == 1) {
      return routeSamples.first;
    }
    final safe = fraction.isFinite ? fraction : 0.0;
    final t = safe - safe.floorToDouble();
    final scaled = t * (count - 1);
    final lower = scaled.floor().clamp(0, count - 1);
    final upper = math.min(lower + 1, count - 1);
    final localT = scaled - lower;
    final a = routeSamples[lower];
    final b = routeSamples[upper];
    return Offset(a.dx + (b.dx - a.dx) * localT, a.dy + (b.dy - a.dy) * localT);
  }

  void dispose() {
    ready = false;
    _size = Size.zero;
    _releaseShaders();
    routeSamples.clear();
    routePath.reset();
    chartPath.reset();
    starPath.reset();
  }
}
