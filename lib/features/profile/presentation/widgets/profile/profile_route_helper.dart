import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Theme;

class _InstantSwipeBackCupertinoRoute<T> extends CupertinoPageRoute<T> {
  _InstantSwipeBackCupertinoRoute({required super.builder});

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;
}

Route<T> buildProfilePageRoute<T>(BuildContext context, WidgetBuilder builder) {
  if (NativeLiquidGlass.reduceMotionOf(context)) {
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return _InstantSwipeBackCupertinoRoute<T>(builder: builder);
    }
    return PageRouteBuilder<T>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (ctx, _, _) => builder(ctx),
    );
  }
  return buildKineticAdaptiveRoute<T>(context, builder);
}

double estimateProfileHeaderInset(
  BuildContext context, {
  bool hasEyebrow = false,
  double bottomExtent = 0.0,
}) {
  final topSafe = MediaQuery.paddingOf(context).top;
  final scaler = MediaQuery.textScalerOf(context);
  final rawTitle = scaler.scale(18.0) * 1.3;
  final titleHeight = rawTitle.isFinite ? rawTitle : 24.0;
  final rawEyebrow = hasEyebrow ? scaler.scale(11.0) * 1.2 + 2.0 : 0.0;
  final eyebrowHeight = rawEyebrow.isFinite ? rawEyebrow : 0.0;
  final chromeHeight = math.max(
    KineticTokens.minTouchTarget,
    titleHeight + eyebrowHeight,
  );
  final extraBottom = bottomExtent > 0.0 ? 8.0 + bottomExtent : 0.0;
  return topSafe + chromeHeight + 16.0 + extraBottom;
}

double measureProfileHeaderTextHeight(
  BuildContext context, {
  required String text,
  required TextStyle style,
  required double maxWidth,
  int maxLines = 2,
}) {
  final safeWidth = maxWidth.isFinite && maxWidth > 0.0 ? maxWidth : 0.0;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    maxLines: maxLines,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: safeWidth);
  final height = painter.height;
  painter.dispose();
  return height.isFinite ? height : 0.0;
}
