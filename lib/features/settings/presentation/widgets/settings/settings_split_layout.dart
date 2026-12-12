import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

double _finitePositive(double value) =>
    value.isFinite ? math.max(0.0, value) : 0.0;

double _safeClamp(double value, double minVal, double maxVal) {
  final safeMax = maxVal.isFinite ? math.max(minVal, maxVal) : minVal;
  if (!value.isFinite) {
    return minVal;
  }
  return value.clamp(minVal, safeMax);
}

class SettingsSplitLayout extends StatelessWidget {
  const SettingsSplitLayout({
    super.key,
    required this.horizontalPadding,
    this.topPadding = 8.0,
    required this.bottomPadding,
    required this.primaryController,
    required this.secondaryController,
    required this.primaryChildren,
    required this.secondaryChildren,
    required this.footer,
    this.compactChildren,
  });

  final double horizontalPadding;
  final double topPadding;
  final double bottomPadding;
  final ScrollController primaryController;
  final ScrollController secondaryController;
  final List<Widget> primaryChildren;
  final List<Widget> secondaryChildren;
  final Widget footer;
  final List<Widget>? compactChildren;

  Widget _buildPaneScroll({
    required ScrollController controller,
    required bool isPrimary,
    required List<Widget> children,
    required EdgeInsets padding,
  }) {
    return SingleChildScrollView(
      controller: controller,
      primary: isPrimary,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildTabletop(
    BuildContext context,
    KineticLayoutMetrics metrics,
    BoxConstraints constraints,
  ) {
    final available = _finitePositive(constraints.maxHeight);
    final bottomInset = _finitePositive(
      MediaQuery.viewInsetsOf(context).bottom,
    );
    final topOffset = _finitePositive(
      metrics.size.height - available - bottomInset,
    );
    final gap = math.min(_finitePositive(metrics.creaseGap), available);
    final topHeight = _safeClamp(
      metrics.primaryPaneExtent - topOffset,
      0.0,
      available - gap,
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Column(
        children: [
          SizedBox(
            height: topHeight,
            child: _buildPaneScroll(
              controller: primaryController,
              isPrimary: false,
              padding: EdgeInsets.only(top: topPadding, bottom: 8.0),
              children: primaryChildren,
            ),
          ),
          SizedBox(height: gap),
          Expanded(
            child: _buildPaneScroll(
              controller: secondaryController,
              isPrimary: false,
              padding: EdgeInsets.only(top: 8.0, bottom: bottomPadding),
              children: [
                ...secondaryChildren,
                const SizedBox(height: KineticTokens.spaceMD),
                footer,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontal(
    BuildContext context,
    KineticLayoutMetrics metrics,
    BoxConstraints constraints,
  ) {
    final available = _finitePositive(constraints.maxWidth);
    final rightInset =
        _finitePositive(MediaQuery.viewPaddingOf(context).right) +
        _finitePositive(horizontalPadding);
    final leftOffset = _finitePositive(
      metrics.size.width - available - rightInset,
    );
    final honorCrease =
        metrics.hasHinge ||
        metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer;
    final panePadding = EdgeInsets.only(top: topPadding, bottom: bottomPadding);
    final leftPane = _buildPaneScroll(
      controller: primaryController,
      isPrimary: false,
      padding: panePadding,
      children: [
        ...primaryChildren,
        const SizedBox(height: KineticTokens.spaceMD),
        footer,
      ],
    );
    final rightPane = _buildPaneScroll(
      controller: secondaryController,
      isPrimary: false,
      padding: panePadding,
      children: secondaryChildren,
    );
    if (metrics.isSplitHorizontal && honorCrease && leftOffset > 1.0) {
      final gap = math.min(_finitePositive(metrics.creaseGap), available);
      final leftWidth = _safeClamp(
        metrics.primaryPaneExtent - leftOffset,
        0.0,
        available - gap,
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: leftWidth, child: leftPane),
          SizedBox(width: gap),
          Expanded(child: rightPane),
        ],
      );
    }
    if (honorCrease) {
      final gap = math.min(_finitePositive(metrics.creaseGap), available);
      final leftWidth = _safeClamp(
        metrics.primaryPaneExtent,
        0.0,
        available - gap,
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: leftWidth, child: leftPane),
          SizedBox(width: gap),
          Expanded(child: rightPane),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: leftPane),
        const SizedBox(width: KineticTokens.spaceLG),
        Expanded(child: rightPane),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = KineticAdaptiveLayout.of(context);
    if (!metrics.isSplitHorizontal && !metrics.isTabletop) {
      final bodyChildren =
          compactChildren ??
          [
            ...primaryChildren,
            const SizedBox(height: KineticTokens.spaceLG),
            ...secondaryChildren,
          ];
      return ListView(
        controller: primaryController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          topPadding,
          horizontalPadding,
          bottomPadding,
        ),
        children: [
          ...bodyChildren,
          const SizedBox(height: KineticTokens.spaceMD),
          footer,
        ],
      );
    }
    if (metrics.isTabletop) {
      return LayoutBuilder(
        builder: (ctx, constraints) =>
            _buildTabletop(ctx, metrics, constraints),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: LayoutBuilder(
        builder: (ctx, constraints) =>
            _buildHorizontal(ctx, metrics, constraints),
      ),
    );
  }
}
