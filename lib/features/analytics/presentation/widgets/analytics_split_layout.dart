import 'dart:math' as math;

import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class AnalyticsSplitLayout extends StatelessWidget {
  const AnalyticsSplitLayout({
    super.key,
    required this.metrics,
    required this.horizontalPadding,
    required this.transitionKey,
    required this.primary,
    required this.secondary,
  });

  final KineticLayoutMetrics metrics;
  final double horizontalPadding;
  final Key transitionKey;
  final Widget primary;
  final Widget secondary;

  Widget _buildCreaseRow(BuildContext context, double maxWidth) {
    final rightInset = MediaQuery.viewPaddingOf(context).right;
    final leftOffset = math.max(
      0.0,
      metrics.size.width - maxWidth - rightInset - horizontalPadding,
    );
    final gap = math.min(metrics.creaseGap, maxWidth);
    final maxLeft = math.max(0.0, maxWidth - gap);
    final leftWidth = (metrics.primaryPaneExtent - leftOffset).clamp(
      0.0,
      maxLeft,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: leftWidth, child: primary),
        SizedBox(width: gap),
        Expanded(child: secondary),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final honorCrease =
        !metrics.isTabletop &&
        (metrics.hasHinge ||
            metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer);
    final switchDuration = analyticsMotionDuration(
      context,
      KineticTokens.motionTab,
    );
    final layout = honorCrease
        ? LayoutBuilder(
            builder: (context, constraints) =>
                _buildCreaseRow(context, constraints.maxWidth),
          )
        : KineticAdaptiveSplitPane(
            spacing: KineticTokens.spaceMD,
            primary: primary,
            secondary: secondary,
          );
    return AnimatedSwitcher(
      duration: switchDuration,
      child: KeyedSubtree(key: transitionKey, child: layout),
    );
  }
}
