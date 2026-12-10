import 'package:fitness_exercise_application/features/analytics/presentation/widgets/activity_mix_models.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class ActivityMixPatternPainter extends CustomPainter {
  const ActivityMixPatternPainter({
    required this.pattern,
    required this.fillColor,
    required this.inkColor,
  });

  final ActivityMixPattern pattern;
  final Color fillColor;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(rect, Paint()..color = fillColor);
    if (pattern == ActivityMixPattern.dots) {
      _paintDots(canvas, size);
    } else if (pattern == ActivityMixPattern.diagonalStripes) {
      _paintDiagonalStripes(canvas, size);
    }
    canvas.restore();
  }

  void _paintDots(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = inkColor
      ..isAntiAlias = true;
    const step = 5.0;
    const radius = 1.4;
    for (var y = 2.5; y <= size.height + radius; y += step) {
      for (var x = 2.5; x <= size.width + radius; x += step) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  void _paintDiagonalStripes(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = inkColor
      ..strokeWidth = 1.5
      ..isAntiAlias = true;
    const step = 5.0;
    for (var x = -size.height; x <= size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant ActivityMixPatternPainter oldDelegate) =>
      oldDelegate.pattern != pattern ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.inkColor != inkColor;
}

class ActivityMixPatternSwatch extends StatelessWidget {
  const ActivityMixPatternSwatch({
    super.key,
    required this.segment,
    this.size = 14.0,
  });

  final ActivityMixSegment segment;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(KineticTokens.radiusXS),
        child: SizedBox.square(
          dimension: size,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: ActivityMixPatternPainter(
                pattern: segment.pattern,
                fillColor: segment.fillColor,
                inkColor: segment.patternInkColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepMixSelectionIntent extends Intent {
  const _StepMixSelectionIntent(this.delta);

  final int delta;
}

class ActivityMixStackedBar extends StatefulWidget {
  const ActivityMixStackedBar({
    super.key,
    required this.segments,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.summaryLabel,
  });

  final List<ActivityMixSegment> segments;
  final int? selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final String summaryLabel;

  @override
  State<ActivityMixStackedBar> createState() => _ActivityMixStackedBarState();
}

class _ActivityMixStackedBarState extends State<ActivityMixStackedBar> {
  static const double _barHeight = 14.0;
  static const double _segmentGap = 2.0;
  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.arrowLeft): _StepMixSelectionIntent(-1),
    SingleActivator(LogicalKeyboardKey.arrowRight): _StepMixSelectionIntent(1),
  };

  bool _focused = false;

  void _stepSelection(int delta) {
    final count = widget.segments.length;
    if (count == 0) {
      return;
    }
    final current = widget.selectedIndex ?? (delta > 0 ? -1 : count);
    final next = (current + delta) % count;
    widget.onSelectIndex(next < 0 ? next + count : next);
  }

  void _handleFocusHighlight(bool value) {
    if (_focused != value) {
      setState(() => _focused = value);
    }
  }

  Widget _buildVisualSlice(KineticColors colors, int index) {
    final segment = widget.segments[index];
    final isSelected = widget.selectedIndex == index;
    final painted = RepaintBoundary(
      child: CustomPaint(
        painter: ActivityMixPatternPainter(
          pattern: segment.pattern,
          fillColor: segment.fillColor,
          inkColor: segment.patternInkColor,
        ),
        child: const SizedBox.expand(),
      ),
    );
    if (!isSelected) {
      return painted;
    }
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(color: colors.textPrimary, width: 1.5),
      ),
      child: painted,
    );
  }

  Widget _buildInteractiveBar(
    KineticColors colors,
    List<int> visibleIndices,
    bool highContrast,
  ) {
    final radius = BorderRadius.circular(KineticTokens.radiusSM);
    final visualTrack = ClipRRect(
      borderRadius: radius,
      child: Container(
        height: _barHeight,
        width: double.infinity,
        color: colors.surface1,
        child: visibleIndices.isEmpty
            ? ColoredBox(color: colors.surface3)
            : Row(
                children: [
                  for (var i = 0; i < visibleIndices.length; i++) ...[
                    if (i > 0)
                      SizedBox(
                        width: _segmentGap,
                        height: _barHeight,
                        child: ColoredBox(color: colors.surface1),
                      ),
                    Expanded(
                      flex: widget.segments[visibleIndices[i]].displayPercent,
                      child: _buildVisualSlice(colors, visibleIndices[i]),
                    ),
                  ],
                ],
              ),
      ),
    );
    final ringColor = highContrast ? colors.borderControl : colors.primary;
    final ringedTrack = _focused
        ? DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(KineticTokens.radiusSM + 2),
              border: Border.all(color: ringColor, width: 2.0),
            ),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: visualTrack,
            ),
          )
        : visualTrack;

    return SizedBox(
      height: KineticTokens.minTouchTarget,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ringedTrack,
          if (visibleIndices.isNotEmpty)
            Positioned.fill(
              child: Row(
                children: [
                  for (var i = 0; i < visibleIndices.length; i++) ...[
                    if (i > 0) const SizedBox(width: _segmentGap),
                    Expanded(
                      flex: widget.segments[visibleIndices[i]].displayPercent,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.onSelectIndex(visibleIndices[i]);
                        },
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = analyticsHighContrastOf(context, colors);
    final visibleIndices = [
      for (var i = 0; i < widget.segments.length; i++)
        if (widget.segments[i].displayPercent > 0) i,
    ];
    final actions = <Type, Action<Intent>>{
      _StepMixSelectionIntent: CallbackAction<_StepMixSelectionIntent>(
        onInvoke: (intent) {
          _stepSelection(intent.delta);
          return null;
        },
      ),
    };

    return Semantics(
      container: true,
      label: widget.summaryLabel,
      child: FocusableActionDetector(
        shortcuts: _shortcuts,
        actions: actions,
        onShowFocusHighlight: _handleFocusHighlight,
        child: ExcludeSemantics(
          child: _buildInteractiveBar(colors, visibleIndices, highContrast),
        ),
      ),
    );
  }
}
