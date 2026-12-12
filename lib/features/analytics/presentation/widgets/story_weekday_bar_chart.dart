import 'dart:math' as math;

import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_calculator.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_chart_grid_painter.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_weekday_bar_column.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class _MoveBarFocusIntent extends Intent {
  const _MoveBarFocusIntent(this.delta);

  final int delta;
}

class _JumpBarFocusIntent extends Intent {
  const _JumpBarFocusIntent(this.index);

  final int index;
}

class _ClearBarSelectionIntent extends Intent {
  const _ClearBarSelectionIntent();
}

class StoryWeekdayBarChart extends StatelessWidget {
  const StoryWeekdayBarChart({
    super.key,
    required this.metrics,
    required this.selectedDayIndex,
    required this.onToggleDay,
    required this.onScrubDay,
    required this.onClearSelection,
  });

  final StoryBentoMetrics metrics;
  final int? selectedDayIndex;
  final ValueChanged<int> onToggleDay;
  final ValueChanged<int> onScrubDay;
  final VoidCallback onClearSelection;

  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.arrowLeft): _MoveBarFocusIntent(-1),
    SingleActivator(LogicalKeyboardKey.arrowRight): _MoveBarFocusIntent(1),
    SingleActivator(LogicalKeyboardKey.home): _JumpBarFocusIntent(0),
    SingleActivator(LogicalKeyboardKey.end): _JumpBarFocusIntent(6),
    SingleActivator(LogicalKeyboardKey.escape): _ClearBarSelectionIntent(),
  };

  void _moveSelection(int delta) {
    final current = selectedDayIndex ?? (delta > 0 ? -1 : 7);
    onScrubDay((current + delta).clamp(0, 6));
  }

  void _scrubFromLocalX(
    BuildContext context,
    double dx,
    double chartWidth,
    double gutterWidth,
  ) {
    final plotWidth = chartWidth - gutterWidth;
    if (plotWidth <= 0) {
      return;
    }
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final effectiveDx = (isRtl ? chartWidth - dx : dx) - gutterWidth;
    onScrubDay(((effectiveDx / plotWidth) * 7.0).floor().clamp(0, 6));
  }

  Widget _buildPlotCanvas({
    required BuildContext context,
    required KineticColors colors,
    required double chartWidth,
    required double gutterWidth,
    required double maxDisplayValue,
    required double plotHeight,
    required double chartScale,
  }) {
    final tagHeight = 22.0 * chartScale;
    final captionHeight =
        (KineticTypography.caption.fontSize ?? 11.0) * 1.3 * chartScale +
        KineticTokens.spaceXS;
    final plotWidth = math.max(0.0, chartWidth - gutterWidth);
    final colWidth = plotWidth / 7.0;
    final barDuration = analyticsMotionDuration(
      context,
      KineticTokens.motionCardEntrance,
    );
    final palette = resolveStoryGridPalette(
      colors,
      analyticsHighContrastOf(context, colors),
    );
    final avgRatio = metrics.dailyAverageKm > 0
        ? (metrics.dailyAverageKm / metrics.maxBarHeightKm).clamp(0.0, 1.0)
        : 0.0;

    return SizedBox(
      width: chartWidth,
      height: plotHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StoryChartYAxis(
            gutterWidth: gutterWidth,
            plotHeight: plotHeight,
            topInset: tagHeight,
            bottomInset: captionHeight,
            maxDisplayValue: maxDisplayValue,
            labelColor: palette.ruleColor,
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: StoryChartGridPainter(
                          topInset: tagHeight,
                          bottomInset: captionHeight,
                          averageRatio: avgRatio,
                          gridColor: palette.gridColor,
                          ruleColor: palette.ruleColor,
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(
                    7,
                    (index) => StoryWeekdayBarColumn(
                      metrics: metrics,
                      index: index,
                      isSelected: index == selectedDayIndex,
                      tagHeight: tagHeight,
                      colWidth: colWidth,
                      barDuration: barDuration,
                      onToggle: () => onToggleDay(index),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScrollCueOverlay(KineticColors colors) {
    return PositionedDirectional(
      top: 0,
      end: 0,
      bottom: 0,
      width: 22,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [colors.surface1.withValues(alpha: 0.0), colors.surface1],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResponsivePlot(
    BuildContext context,
    KineticColors colors,
    double maxWidth,
    double plotHeight,
    double chartScale,
  ) {
    final maxDisplayValue = metrics.toDisplayDistance(metrics.maxBarHeightKm);
    final gutterWidth = computeStoryAxisGutterWidth(
      context,
      maxDisplayValue,
      chartScale,
    );
    final needsScroll = maxWidth < 296.0 || chartScale >= 1.35;
    if (!needsScroll) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (details) => _scrubFromLocalX(
          context,
          details.localPosition.dx,
          maxWidth,
          gutterWidth,
        ),
        onHorizontalDragUpdate: (details) => _scrubFromLocalX(
          context,
          details.localPosition.dx,
          maxWidth,
          gutterWidth,
        ),
        child: _buildPlotCanvas(
          context: context,
          colors: colors,
          chartWidth: maxWidth,
          gutterWidth: gutterWidth,
          maxDisplayValue: maxDisplayValue,
          plotHeight: plotHeight,
          chartScale: chartScale,
        ),
      );
    }
    final minCol = math.max(50.0, 44.0 * chartScale);
    final scrollWidth = math.max(
      maxWidth * chartScale,
      gutterWidth + 7 * minCol,
    );
    return Stack(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: _buildPlotCanvas(
            context: context,
            colors: colors,
            chartWidth: scrollWidth,
            gutterWidth: gutterWidth,
            maxDisplayValue: maxDisplayValue,
            plotHeight: plotHeight,
            chartScale: chartScale,
          ),
        ),
        _buildScrollCueOverlay(colors),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final captionSize = KineticTypography.caption.fontSize ?? 11.0;
    final chartScale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(captionSize) / captionSize,
    );
    final viewport = MediaQuery.sizeOf(context);
    final wideMax = viewport.width >= KineticTokens.sidebarBreakpoint
        ? 240.0
        : 210.0;
    final maxPlotHeight = viewport.height <= 700
        ? KineticTokens.duoCoverMaxChartHeight
        : wideMax;
    final plotHeight = (130.0 * chartScale).clamp(120.0, maxPlotHeight);

    return Semantics(
      container: true,
      label: metrics.chartSummaryLabel(),
      child: Focus(
        skipTraversal: true,
        canRequestFocus: false,
        child: Shortcuts(
          shortcuts: _shortcuts,
          child: Actions(
            actions: <Type, Action<Intent>>{
              _MoveBarFocusIntent: CallbackAction<_MoveBarFocusIntent>(
                onInvoke: (intent) {
                  _moveSelection(intent.delta);
                  return null;
                },
              ),
              _JumpBarFocusIntent: CallbackAction<_JumpBarFocusIntent>(
                onInvoke: (intent) {
                  onScrubDay(intent.index);
                  return null;
                },
              ),
              _ClearBarSelectionIntent:
                  CallbackAction<_ClearBarSelectionIntent>(
                    onInvoke: (_) {
                      onClearSelection();
                      return null;
                    },
                  ),
            },
            child: LayoutBuilder(
              builder: (context, constraints) => _buildResponsivePlot(
                context,
                colors,
                constraints.maxWidth,
                plotHeight,
                chartScale,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
