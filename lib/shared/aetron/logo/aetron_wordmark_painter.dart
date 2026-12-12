import 'dart:ui' as ui;

import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_cache.dart';
import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_painters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/material.dart';

class AetronWordmarkPainter extends CustomPainter {
  final double progress;
  final double shimmerProgress;
  final Color accentColor;
  final Color color;
  final bool showUnderline;

  const AetronWordmarkPainter({
    required this.progress,
    this.shimmerProgress = 0.0,
    this.accentColor = defaultAetronLightAccent,
    this.color = const Color(0xFF1C1C1E),
    this.showUnderline = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!isValidLogoCanvasSize(size)) {
      return;
    }
    final safeProgress = clampLogoUnit(progress);
    final safeShimmer = clampLogoUnit(shimmerProgress);
    if (safeProgress <= 0.005) {
      return;
    }
    final cached = AetronLogoCache.wordmarkFor(size);
    if (cached.glyphs.isEmpty) {
      return;
    }
    _paintGlyphs(canvas, size, cached, safeProgress);
    _paintUnderline(canvas, size, safeProgress);
    _paintShimmer(canvas, size, cached, safeShimmer);
  }

  void _paintGlyphs(
    Canvas canvas,
    Size size,
    CachedAetronWordmark cached,
    double safeProgress,
  ) {
    final glyphs = cached.glyphs;
    final count = glyphs.length;
    final strokeWidth = (size.height * 0.042).clamp(1.0, 1.8).toDouble();
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = accentColor.withValues(alpha: 0.90);
    final fillPaint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < count; i++) {
      final start = (i / count) * 0.40;
      final localT = clampLogoUnit((safeProgress - start) / 0.60);
      if (localT <= 0.0) {
        continue;
      }
      final glyphColor = i <= 1 ? accentColor : color;
      final slideX = (1.0 - Curves.easeOutCubic.transform(localT)) * -10.0;
      canvas.save();
      canvas.translate(slideX, 0.0);
      if (localT < 0.72) {
        _traceGlyphMetrics(
          canvas,
          cached.glyphMetrics[i],
          clampLogoUnit(localT / 0.72),
          strokePaint,
        );
      }
      final fillT = clampLogoUnit((localT - 0.30) / 0.70);
      if (fillT > 0.0) {
        fillPaint.color = glyphColor.withValues(alpha: fillT);
        canvas.drawPath(glyphs[i], fillPaint);
      }
      canvas.restore();
    }
  }

  void _traceGlyphMetrics(
    Canvas canvas,
    List<ui.PathMetric> metrics,
    double traceT,
    Paint strokePaint,
  ) {
    for (final metric in metrics) {
      final length = metric.length * traceT;
      if (length.isFinite && length > 0.0) {
        canvas.drawPath(metric.extractPath(0.0, length), strokePaint);
      }
    }
  }

  void _paintUnderline(Canvas canvas, Size size, double safeProgress) {
    final lineT = clampLogoUnit((safeProgress - 0.48) / 0.52);
    if (!showUnderline || lineT <= 0.01) {
      return;
    }
    final eased = Curves.easeOutCubic.transform(lineT);
    final y = size.height * 0.96;
    final h = (size.height * 0.065).clamp(1.0, 2.8).toDouble();
    final left = size.width * 0.03;
    final fullW = size.width * 0.93 * eased;
    if (!fullW.isFinite || fullW <= 0.0) {
      return;
    }
    final streak = Path()
      ..moveTo(left + h * 0.7, y)
      ..lineTo(left + fullW, y)
      ..lineTo(left + fullW - h * 0.7, y + h)
      ..lineTo(left, y + h)
      ..close();
    canvas.drawPath(
      streak,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(left, y),
          Offset(left + fullW, y),
          <Color>[
            accentColor,
            accentColor.withValues(alpha: 0.55),
            Colors.transparent,
          ],
          const <double>[0.0, 0.55, 1.0],
        ),
    );
  }

  void _paintShimmer(
    Canvas canvas,
    Size size,
    CachedAetronWordmark cached,
    double safeShimmer,
  ) {
    if (safeShimmer <= 0.01 || safeShimmer >= 0.99) {
      return;
    }
    canvas.save();
    canvas.clipPath(cached.combined);
    final sweepX = -size.width * 0.25 + size.width * 1.5 * safeShimmer;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(sweepX - size.width * 0.16, 0.0),
          Offset(sweepX + size.width * 0.16, size.height * 0.5),
          <Color>[
            Colors.transparent,
            KineticColors.dark.textPrimary.withValues(alpha: 0.55),
            Colors.transparent,
          ],
          const <double>[0.0, 0.5, 1.0],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AetronWordmarkPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.shimmerProgress != shimmerProgress ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.color != color ||
      oldDelegate.showUnderline != showUnderline;
}
