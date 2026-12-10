import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_segmented_control.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/widgets.dart';

class HistorySegmentedStrip extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final String semanticLabel;
  final ValueChanged<int> onChanged;

  const HistorySegmentedStrip({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.semanticLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final needsScroll =
            (constraints.maxWidth < 360 && textScale >= 1.3) ||
            textScale >= 1.6;
        final control = KineticSegmentedControl(
          labels: labels,
          selectedIndex: selectedIndex,
          height: KineticTokens.minTouchTarget,
          semanticLabel: semanticLabel,
          onChanged: onChanged,
        );
        if (!needsScroll) {
          return control;
        }
        final scaledFactor = (textScale / 1.3).clamp(1.0, 1.85);
        final contentWidth = math.max(
          constraints.maxWidth,
          340.0 * scaledFactor,
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsetsDirectional.only(end: KineticTokens.spaceMD),
          child: SizedBox(width: contentWidth, child: control),
        );
      },
    );
  }
}
