import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_adaptive_layout.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';

class KineticAdaptiveSplitPane extends StatelessWidget {
  const KineticAdaptiveSplitPane({
    super.key,
    required this.primary,
    required this.secondary,
    this.compactChild,
    this.spacing = KineticTokens.spaceMD,
    this.primaryFlex = 45,
    this.secondaryFlex = 55,
  });

  final Widget primary;
  final Widget secondary;
  final Widget? compactChild;
  final double spacing;
  final int primaryFlex;
  final int secondaryFlex;

  Widget _buildTabletop(
    BuildContext context,
    KineticLayoutMetrics metrics,
    BoxConstraints constraints,
  ) {
    if (!constraints.hasBoundedHeight) {
      return compactChild ??
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              primary,
              SizedBox(height: spacing),
              secondary,
            ],
          );
    }
    final consumedTop = math.max(
      0.0,
      MediaQuery.viewPaddingOf(context).top - MediaQuery.paddingOf(context).top,
    );
    final available = math.max(0.0, constraints.maxHeight);
    final gap = math.min(metrics.creaseGap, available);
    final maxTop = math.max(0.0, available - gap);
    return Column(
      children: [
        SizedBox(
          height: (metrics.primaryPaneExtent - consumedTop).clamp(0.0, maxTop),
          child: primary,
        ),
        SizedBox(height: gap),
        Expanded(child: secondary),
      ],
    );
  }

  Widget _buildHorizontal(
    BuildContext context,
    KineticLayoutMetrics metrics,
    BoxConstraints constraints,
  ) {
    if (!constraints.hasBoundedWidth) {
      return compactChild ?? primary;
    }
    final crossAxis = constraints.hasBoundedHeight
        ? CrossAxisAlignment.stretch
        : CrossAxisAlignment.start;
    final available = math.max(0.0, constraints.maxWidth);
    final honorCrease =
        metrics.hasHinge ||
        metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer;
    if (honorCrease) {
      final consumedLeft = math.max(
        0.0,
        MediaQuery.viewPaddingOf(context).left -
            MediaQuery.paddingOf(context).left,
      );
      final gap = math.min(metrics.creaseGap, available);
      final maxLeft = math.max(0.0, available - gap);
      return Row(
        crossAxisAlignment: crossAxis,
        children: [
          SizedBox(
            width: (metrics.primaryPaneExtent - consumedLeft).clamp(
              0.0,
              maxLeft,
            ),
            child: primary,
          ),
          SizedBox(width: gap),
          Expanded(child: secondary),
        ],
      );
    }
    final gap = math.min(math.max(0.0, spacing), available);
    return Row(
      crossAxisAlignment: crossAxis,
      children: [
        Expanded(flex: primaryFlex, child: primary),
        SizedBox(width: gap),
        Expanded(flex: secondaryFlex, child: secondary),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = KineticAdaptiveLayout.of(context);
    if (!metrics.isSplitHorizontal && !metrics.isTabletop) {
      return compactChild ?? primary;
    }
    return LayoutBuilder(
      builder: (context, constraints) => metrics.isTabletop
          ? _buildTabletop(context, metrics, constraints)
          : _buildHorizontal(context, metrics, constraints),
    );
  }
}
