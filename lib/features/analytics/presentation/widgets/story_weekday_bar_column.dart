import 'dart:math' as math;

import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_calculator.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_chart_grid_painter.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class StoryWeekdayBarColumn extends StatelessWidget {
  const StoryWeekdayBarColumn({
    super.key,
    required this.metrics,
    required this.index,
    required this.isSelected,
    required this.tagHeight,
    required this.colWidth,
    required this.barDuration,
    required this.onToggle,
  });

  final StoryBentoMetrics metrics;
  final int index;
  final bool isSelected;
  final double tagHeight;
  final double colWidth;
  final Duration barDuration;
  final VoidCallback onToggle;

  Color _peakFillOf(KineticColors colors, bool highContrast) {
    if (highContrast) {
      return colors.primary;
    }
    return colors.isDark ? const Color(0xFF93BFFF) : colors.mixRun;
  }

  Color _peakInkOf(KineticColors colors, bool highContrast) {
    if (colors.isDark && !highContrast) {
      return const Color(0xFF061426);
    }
    return colors.onPrimary;
  }

  AlignmentGeometry _peakTagAlignment() {
    if (index == 0) {
      return AlignmentDirectional.centerStart;
    }
    if (index == 6) {
      return AlignmentDirectional.centerEnd;
    }
    return Alignment.center;
  }

  double _resolveBarWidth(bool isPeak) {
    if (isSelected) {
      return 14.0;
    }
    return isPeak ? 12.0 : 9.0;
  }

  Widget _buildPeakTag(
    KineticColors colors,
    TargetPlatform platform,
    bool highContrast,
    double dayDistKm,
  ) {
    final labelText =
        '${metrics.toDisplayDistance(dayDistKm).toStringAsFixed(1)} ${metrics.distanceUnit}';
    return SizedBox(
      height: tagHeight,
      child: OverflowBox(
        alignment: _peakTagAlignment(),
        minWidth: 0,
        maxWidth: math.max(92.0, colWidth * 1.85),
        maxHeight: tagHeight,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
            color: _peakFillOf(colors, highContrast),
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          ),
          child: Text(
            labelText,
            maxLines: 1,
            softWrap: false,
            style: KineticTypography.tabular(
              KineticTypography.unitLabel.copyWith(
                fontWeight: FontWeight.w800,
                color: _peakInkOf(colors, highContrast),
                letterSpacing: 0.2,
              ),
              platform: platform,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBarGlyph(
    KineticColors colors,
    bool highContrast,
    double dayDistKm,
    bool isPeak,
  ) {
    final width = _resolveBarWidth(isPeak);
    if (dayDistKm <= 0 && !isSelected) {
      final zeroStroke = colors.isDark
          ? const Color(0xFF6B8299)
          : const Color(0xFF7B8B9E);
      return SizedBox(
        width: width,
        child: CustomPaint(
          painter: StoryZeroBarPainter(strokeColor: zeroStroke),
          child: const SizedBox.expand(),
        ),
      );
    }
    final fillColor = isSelected || isPeak
        ? _peakFillOf(colors, highContrast)
        : colors.storyBar;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }

  String _periodSuffix() {
    if (metrics.period == TimePeriod.week) {
      return '';
    }
    return metrics.isVi
        ? ', tổng theo thứ trong kỳ'
        : ', weekday total in period';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = analyticsHighContrastOf(context, colors);
    final dayDist = metrics.dayDistancesKm[index];
    final isPeak = index == metrics.peakDayIndex && metrics.peakValueKm > 0.05;
    final ratio = (dayDist / metrics.maxBarHeightKm).clamp(0.06, 1.0);
    final semanticLabel =
        '${metrics.dayNames[index]}, ${metrics.exactDayDistance(dayDist)} ${metrics.distanceUnit}${_periodSuffix()}';
    final emphasisColor = _peakFillOf(colors, highContrast);

    return Expanded(
      child: Semantics(
        key: Key('stats05-weekday-$index'),
        button: true,
        selected: isSelected,
        label: semanticLabel,
        excludeSemantics: true,
        onTap: onToggle,
        child: KineticPressable(
          onTap: onToggle,
          haptic: true,
          pressedOpacity: 0.72,
          borderRadius: BorderRadius.circular(10),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (isPeak)
                _buildPeakTag(colors, platform, highContrast, dayDist)
              else
                SizedBox(height: tagHeight),
              Flexible(
                child: AnimatedFractionallySizedBox(
                  duration: barDuration,
                  curve: Curves.easeOutCubic,
                  heightFactor: ratio,
                  child: _buildBarGlyph(colors, highContrast, dayDist, isPeak),
                ),
              ),
              const SizedBox(height: KineticTokens.spaceXS),
              Text(
                metrics.dayNames[index],
                maxLines: 1,
                softWrap: false,
                style: KineticTypography.tabular(
                  KineticTypography.caption.copyWith(
                    fontWeight: isSelected || isPeak
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: isSelected || isPeak
                        ? emphasisColor
                        : colors.textSecondary,
                  ),
                  platform: platform,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
