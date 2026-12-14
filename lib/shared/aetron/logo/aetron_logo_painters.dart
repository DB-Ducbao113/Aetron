import 'dart:ui' as ui;

import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_cache.dart';
import 'package:flutter/material.dart';

const Color defaultAetronDarkAccent = Color(0xFF93BFFF);
const Color defaultAetronLightAccent = Color(0xFF0E58BE);

double clampLogoUnit(double value) {
  if (!value.isFinite) {
    return 0.0;
  }
  return value.clamp(0.0, 1.0).toDouble();
}

bool isValidLogoCanvasSize(Size size) =>
    size.width.isFinite &&
    size.height.isFinite &&
    size.width > 0.0 &&
    size.height > 0.0;

class AetronBrandMarkPainter extends CustomPainter {
  final double strokeProgress;
  final double fillProgress;
  final double shimmerProgress;
  final Color color;
  final Color tipColor;

  const AetronBrandMarkPainter({
    required this.strokeProgress,
    required this.fillProgress,
    this.shimmerProgress = 0.0,
    this.color = defaultAetronDarkAccent,
    this.tipColor = const Color(0xFFFFFFFF),
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!isValidLogoCanvasSize(size)) {
      return;
    }
    final safeStroke = clampLogoUnit(strokeProgress);
    final safeFill = clampLogoUnit(fillProgress);
    final safeShimmer = clampLogoUnit(shimmerProgress);
    final cached = AetronLogoCache.markFor(size);

    if (safeStroke >= 0.999 && safeFill >= 0.999 && safeShimmer <= 0.001) {
      canvas.drawPath(
        cached.combined,
        Paint()
          ..style = PaintingStyle.fill
          ..color = color,
      );
      return;
    }

    final p1 = clampLogoUnit(safeStroke / 0.82);
    final p2 = clampLogoUnit((safeStroke - 0.16) / 0.84);
    final strokeWidth = (size.width * 0.016).clamp(1.6, 3.2).toDouble();

    _paintGlowStrokes(
      canvas,
      cached,
      p1,
      p2,
      safeStroke,
      safeFill,
      strokeWidth,
    );
    _paintOutlineStrokes(canvas, cached, p1, p2, safeFill, strokeWidth);
    _paintFillAndShimmer(canvas, size, cached.combined, safeFill, safeShimmer);
  }

  void _paintGlowStrokes(
    Canvas canvas,
    CachedAetronMark cached,
    double p1,
    double p2,
    double safeStroke,
    double safeFill,
    double strokeWidth,
  ) {
    if (safeStroke <= 0.01) {
      return;
    }
    final alpha = clampLogoUnit(0.28 * (1.0 - safeFill * 0.45));
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: alpha);
    _drawPartialContour(
      canvas,
      cached.primary,
      cached.primaryMetrics,
      p1,
      glowPaint,
      drawTip: false,
    );
    _drawPartialContour(
      canvas,
      cached.secondary,
      cached.secondaryMetrics,
      p2,
      glowPaint,
      drawTip: false,
    );
  }

  void _paintOutlineStrokes(
    Canvas canvas,
    CachedAetronMark cached,
    double p1,
    double p2,
    double safeFill,
    double strokeWidth,
  ) {
    final outlineAlpha = clampLogoUnit(1.0 - safeFill * 0.65);
    if (outlineAlpha <= 0.01) {
      return;
    }
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: outlineAlpha);
    _drawPartialContour(
      canvas,
      cached.primary,
      cached.primaryMetrics,
      p1,
      strokePaint,
      drawTip: p1 > 0.01 && p1 < 0.995,
    );
    _drawPartialContour(
      canvas,
      cached.secondary,
      cached.secondaryMetrics,
      p2,
      strokePaint,
      drawTip: p2 > 0.01 && p2 < 0.995,
    );
  }

  void _paintFillAndShimmer(
    Canvas canvas,
    Size size,
    Path fullPath,
    double safeFill,
    double safeShimmer,
  ) {
    if (safeFill <= 0.005) {
      return;
    }
    canvas.save();
    canvas.clipPath(fullPath);
    if (safeFill < 0.99) {
      final sweepWidth = size.width * (0.20 + 0.85 * safeFill);
      canvas.clipRect(Rect.fromLTWH(0.0, 0.0, sweepWidth, size.height));
    }
    canvas.drawPath(
      fullPath,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: safeFill),
    );
    if (safeShimmer > 0.01 && safeShimmer < 0.99) {
      final sweepX = -size.width * 0.35 + size.width * 1.7 * safeShimmer;
      final shimmerPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(sweepX - size.width * 0.18, 0.0),
          Offset(sweepX + size.width * 0.18, size.height * 0.45),
          <Color>[
            Colors.transparent,
            tipColor.withValues(alpha: 0.48),
            Colors.transparent,
          ],
          const <double>[0.0, 0.5, 1.0],
        );
      canvas.drawRect(Offset.zero & size, shimmerPaint);
    }
    canvas.restore();
  }

  void _drawPartialContour(
    Canvas canvas,
    Path path,
    List<ui.PathMetric> metrics,
    double t,
    Paint paint, {
    required bool drawTip,
  }) {
    if (t <= 0.001) {
      return;
    }
    if (t >= 0.999) {
      canvas.drawPath(path, paint);
      return;
    }
    if (metrics.isEmpty) {
      return;
    }
    final metric = metrics.first;
    final length = metric.length * t;
    if (!length.isFinite || length <= 0.0) {
      return;
    }
    canvas.drawPath(metric.extractPath(0.0, length), paint);
    if (!drawTip) {
      return;
    }
    final tangent = metric.getTangentForOffset(length);
    if (tangent == null) {
      return;
    }
    final pos = tangent.position;
    final haloRadius = paint.strokeWidth * 3.0;
    final haloPaint = Paint()
      ..shader = ui.Gradient.radial(pos, haloRadius, <Color>[
        color.withValues(alpha: 0.55),
        Colors.transparent,
      ]);
    canvas.drawCircle(pos, haloRadius, haloPaint);
    canvas.drawCircle(pos, paint.strokeWidth * 1.15, Paint()..color = tipColor);
  }

  @override
  bool shouldRepaint(covariant AetronBrandMarkPainter oldDelegate) =>
      oldDelegate.strokeProgress != strokeProgress ||
      oldDelegate.fillProgress != fillProgress ||
      oldDelegate.shimmerProgress != shimmerProgress ||
      oldDelegate.color != color ||
      oldDelegate.tipColor != tipColor;
}
