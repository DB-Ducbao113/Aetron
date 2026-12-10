import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class AchievementPillSegmented extends StatelessWidget {
  const AchievementPillSegmented({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.semanticLabel,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final baseFont = KineticTypography.segmentedLabel.fontSize ?? 12.0;
    final rawScale =
        MediaQuery.textScalerOf(context).scale(baseFont) / baseFont;
    final textScale = rawScale.isFinite ? rawScale : 1.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        final needsScroll =
            textScale >= 1.35 && maxWidth < labels.length * 108.0;
        final control = KineticSegmentedControl(
          labels: labels,
          selectedIndex: selectedIndex,
          onChanged: onChanged,
          height: KineticTokens.minTouchTarget,
          semanticLabel: semanticLabel,
          preferNativeGlass: !needsScroll,
        );
        if (!needsScroll) {
          return control;
        }
        final scaledWidth = labels.length * 104.0 * textScale.clamp(1.0, 1.8);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          primary: false,
          clipBehavior: Clip.none,
          child: SizedBox(
            width: math.max(maxWidth, scaledWidth),
            child: control,
          ),
        );
      },
    );
  }
}
