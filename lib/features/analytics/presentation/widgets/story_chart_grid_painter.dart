import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

({Color gridColor, Color ruleColor}) resolveStoryGridPalette(
  KineticColors colors,
  bool highContrast,
) {
  final subtleGrid = colors.isDark
      ? const Color(0x26FFFFFF)
      : const Color(0x1F3C3C43);
  final baseRule = colors.isDark
      ? const Color(0xFF9FB0C5)
      : const Color(0xFF556476);
  return (
    gridColor: highContrast ? colors.borderControl : subtleGrid,
    ruleColor: highContrast ? colors.textSecondary : baseRule,
  );
}

String formatStoryAxisTick(double value) {
  if (value <= 0) {
    return '0';
  }
  if (value >= 10) {
    return value.round().toString();
  }
  return value.toStringAsFixed(1);
}

double computeStoryAxisGutterWidth(
  BuildContext context,
  double maxDisplayValue,
  double chartScale,
) {
  final topLabel = formatStoryAxisTick(maxDisplayValue);
  final midLabel = formatStoryAxisTick(maxDisplayValue * 0.5);
  final scaledFont = MediaQuery.textScalerOf(context).scale(11.0);
  final maxChars = math.max(topLabel.length, midLabel.length);
  final estimated = maxChars * scaledFont * 0.72 + 10.0;
  return math.max(32.0 * chartScale, estimated).ceilToDouble();
}

class StoryChartYAxis extends StatelessWidget {
  const StoryChartYAxis({
    super.key,
    required this.gutterWidth,
    required this.plotHeight,
    required this.topInset,
    required this.bottomInset,
    required this.maxDisplayValue,
    required this.labelColor,
  });

  final double gutterWidth;
  final double plotHeight;
  final double topInset;
  final double bottomInset;
  final double maxDisplayValue;
  final Color labelColor;

  Widget _buildTick(double y, String text, TextStyle style) {
    return PositionedDirectional(
      top: y,
      start: 0.0,
      end: 6.0,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.end,
        style: style,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final gridHeight = math.max(0.0, plotHeight - topInset - bottomInset);
    final lineHeight = MediaQuery.textScalerOf(context).scale(11.0) * 1.15;
    final maxTop = math.max(0.0, plotHeight - lineHeight);
    final topY = (topInset - lineHeight * 0.5).clamp(0.0, maxTop);
    final midY = (topInset + gridHeight * 0.5 - lineHeight * 0.5).clamp(
      0.0,
      maxTop,
    );
    final showTop = gridHeight > 8.0;
    final showMid = showTop && midY >= topY + lineHeight;
    final style = KineticTypography.tabular(
      KineticTypography.caption.copyWith(
        fontSize: 11.0,
        height: 1.15,
        fontWeight: FontWeight.w600,
        color: labelColor,
      ),
      platform: platform,
    );

    return SizedBox(
      width: gutterWidth,
      height: plotHeight,
      child: ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (showTop)
              _buildTick(topY, formatStoryAxisTick(maxDisplayValue), style),
            if (showMid)
              _buildTick(
                midY,
                formatStoryAxisTick(maxDisplayValue * 0.5),
                style,
              ),
          ],
        ),
      ),
    );
  }
}

class StoryChartGridPainter extends CustomPainter {
  const StoryChartGridPainter({
    required this.topInset,
    required this.bottomInset,
    required this.averageRatio,
    required this.gridColor,
    required this.ruleColor,
  });

  final double topInset;
  final double bottomInset;
  final double averageRatio;
  final Color gridColor;
  final Color ruleColor;

  void _paintDashedLine(Canvas canvas, double width, double y, Paint paint) {
    const dashWidth = 4.0;
    const dashGap = 4.0;
    var x = 0.0;
    while (x < width) {
      final endX = (x + dashWidth).clamp(0.0, width);
      canvas.drawLine(Offset(x, y), Offset(endX, y), paint);
      x += dashWidth + dashGap;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plotHeight = size.height - topInset - bottomInset;
    if (plotHeight <= 8 || size.width <= 0) {
      return;
    }
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.6;
    const fractions = [0.0, 0.5, 1.0];
    for (final fraction in fractions) {
      final y = topInset + plotHeight * (1.0 - fraction);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (averageRatio > 0.02 && averageRatio <= 1.0) {
      final avgY = topInset + plotHeight * (1.0 - averageRatio);
      final rulePaint = Paint()
        ..color = ruleColor.withValues(alpha: 0.8)
        ..strokeWidth = 1.0;
      _paintDashedLine(canvas, size.width, avgY, rulePaint);
    }
  }

  @override
  bool shouldRepaint(covariant StoryChartGridPainter oldDelegate) =>
      oldDelegate.topInset != topInset ||
      oldDelegate.bottomInset != bottomInset ||
      oldDelegate.averageRatio != averageRatio ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.ruleColor != ruleColor;
}

class StoryZeroBarPainter extends CustomPainter {
  const StoryZeroBarPainter({required this.strokeColor, this.radius = 5.0});

  final Color strokeColor;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final capHeight = math.min(3.5, size.height);
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, size.height - capHeight, size.width, capHeight),
      Radius.circular(capHeight / 2),
    );
    final paint = Paint()
      ..color = strokeColor.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant StoryZeroBarPainter oldDelegate) =>
      oldDelegate.strokeColor != strokeColor || oldDelegate.radius != radius;
}
