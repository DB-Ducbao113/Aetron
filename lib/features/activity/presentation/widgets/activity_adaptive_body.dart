import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class ActivityAdaptiveBody extends StatelessWidget {
  const ActivityAdaptiveBody({
    super.key,
    required this.primary,
    required this.secondary,
    required this.compactChild,
  });

  final Widget primary;
  final Widget secondary;
  final Widget compactChild;

  @override
  Widget build(BuildContext context) {
    final metrics = KineticAdaptiveLayout.of(context);
    if (!metrics.isSplitHorizontal && !metrics.isTabletop) {
      return compactChild;
    }
    final honorCrease =
        metrics.hasHinge ||
        metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer;
    return LayoutBuilder(
      builder: (context, constraints) {
        final rightInset = MediaQuery.viewPaddingOf(context).right;
        final leftOffset = math.max(
          0.0,
          metrics.size.width - constraints.maxWidth - rightInset,
        );
        if (metrics.isSplitHorizontal &&
            honorCrease &&
            leftOffset > 1.0 &&
            constraints.hasBoundedWidth) {
          final available = math.max(0.0, constraints.maxWidth);
          final gap = math.min(metrics.creaseGap, available);
          final maxLeft = math.max(0.0, available - gap);
          final leftWidth = (metrics.primaryPaneExtent - leftOffset).clamp(
            0.0,
            maxLeft,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: leftWidth, child: primary),
              SizedBox(width: gap),
              Expanded(child: secondary),
            ],
          );
        }
        return KineticAdaptiveSplitPane(
          primary: primary,
          secondary: secondary,
          compactChild: compactChild,
        );
      },
    );
  }
}
