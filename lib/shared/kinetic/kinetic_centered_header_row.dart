import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/widgets.dart';

enum _HeaderSlot { leading, title, trailing }

double _resolveCenteredHeaderHeight(
  BuildContext context, {
  required bool hasEyebrow,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  final titleStyle = KineticTypography.headlineMedium;
  final titleFont = titleStyle.fontSize ?? 18.0;
  final titleRatio = titleStyle.height ?? 1.3;
  var textHeight = (scaler.scale(titleFont) * titleRatio).ceilToDouble();
  if (hasEyebrow) {
    final eyebrowStyle = KineticTypography.pageEyebrow;
    final eyebrowFont = eyebrowStyle.fontSize ?? 11.0;
    final eyebrowRatio = eyebrowStyle.height ?? 1.2;
    textHeight +=
        (scaler.scale(eyebrowFont) * eyebrowRatio).ceilToDouble() + 2.0;
  }
  final controlHeight = math.max(
    KineticTokens.minTouchTarget,
    (scaler.scale(14.0) * 1.2 + 20.0).ceilToDouble(),
  );
  return math.max(controlHeight, textHeight + 2.0);
}

class _CenteredHeaderLayoutDelegate extends MultiChildLayoutDelegate {
  _CenteredHeaderLayoutDelegate({required this.textDirection});

  final TextDirection textDirection;

  double _layoutSide(
    _HeaderSlot slot, {
    required Size size,
    required double maxFraction,
    required bool atEnd,
  }) {
    if (!hasChild(slot)) {
      return 0.0;
    }
    final childSize = layoutChild(
      slot,
      BoxConstraints(
        maxWidth: size.width * maxFraction,
        maxHeight: size.height,
      ),
    );
    final dx = atEnd ? size.width - childSize.width : 0.0;
    final dy = (size.height - childSize.height) / 2.0;
    positionChild(slot, Offset(dx, dy));
    return childSize.width;
  }

  @override
  void performLayout(Size size) {
    final isRtl = textDirection == TextDirection.rtl;
    final leadingWidth = _layoutSide(
      _HeaderSlot.leading,
      size: size,
      maxFraction: 0.45,
      atEnd: isRtl,
    );
    final trailingWidth = _layoutSide(
      _HeaderSlot.trailing,
      size: size,
      maxFraction: 0.55,
      atEnd: !isRtl,
    );
    if (!hasChild(_HeaderSlot.title)) {
      return;
    }
    const gap = 8.0;
    final startEdge = leadingWidth > 0 ? leadingWidth + gap : 0.0;
    final endEdge = trailingWidth > 0 ? trailingWidth + gap : 0.0;
    final leftEdge = isRtl ? endEdge : startEdge;
    final rightEdge = isRtl ? startEdge : endEdge;
    final available = math.max(0.0, size.width - leftEdge - rightEdge);
    final titleSize = layoutChild(
      _HeaderSlot.title,
      BoxConstraints(maxWidth: available, maxHeight: size.height),
    );
    final idealX = (size.width - titleSize.width) / 2.0;
    final maxX = math.max(leftEdge, size.width - rightEdge - titleSize.width);
    final clampedX = idealX.clamp(leftEdge, maxX).toDouble();
    final titleY = (size.height - titleSize.height) / 2.0;
    positionChild(_HeaderSlot.title, Offset(clampedX, titleY));
  }

  @override
  bool shouldRelayout(covariant _CenteredHeaderLayoutDelegate oldDelegate) =>
      oldDelegate.textDirection != textDirection;
}

class KineticCenteredHeaderRow extends StatelessWidget {
  const KineticCenteredHeaderRow({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
    this.hasEyebrow = false,
  });

  final Widget title;
  final Widget? leading;
  final Widget? trailing;
  final bool hasEyebrow;

  @override
  Widget build(BuildContext context) {
    final height = _resolveCenteredHeaderHeight(
      context,
      hasEyebrow: hasEyebrow,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KineticTokens.minTouchTarget,
      ),
      child: SizedBox(
        height: height,
        child: CustomMultiChildLayout(
          delegate: _CenteredHeaderLayoutDelegate(
            textDirection: Directionality.of(context),
          ),
          children: [
            if (leading != null)
              LayoutId(id: _HeaderSlot.leading, child: leading!),
            LayoutId(id: _HeaderSlot.title, child: title),
            if (trailing != null)
              LayoutId(id: _HeaderSlot.trailing, child: trailing!),
          ],
        ),
      ),
    );
  }
}
