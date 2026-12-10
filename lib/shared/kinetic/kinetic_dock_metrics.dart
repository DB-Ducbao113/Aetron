import 'dart:math' as math;

import 'package:flutter/material.dart';

@immutable
class KineticDockMetrics {
  final double horizontalMargin;
  final double bottomMargin;
  final double height;
  final double maxWidth;
  final double centerOrbSize;

  const KineticDockMetrics({
    required this.horizontalMargin,
    required this.bottomMargin,
    required this.height,
    required this.maxWidth,
    required this.centerOrbSize,
  });

  double get footprint => height + bottomMargin;
}

bool isKineticDuoCoverGeometry(Size size, EdgeInsets viewPadding) =>
    size.width >= 450 &&
    size.width <= 480 &&
    size.height >= 660 &&
    size.height <= 700 &&
    viewPadding.top >= 64;

double _horizontalMarginFor(double width) {
  if (width < 370) {
    return 10.0;
  }
  if (width <= 390) {
    return 12.0;
  }
  if (width <= 415) {
    return 14.0;
  }
  return 16.0;
}

double _maxWidthFor(double width) {
  if (width < 370) {
    return 360.0;
  }
  if (width <= 390) {
    return 390.0;
  }
  if (width <= 415) {
    return 420.0;
  }
  return 430.0;
}

double _bottomMarginFor(
  Size size,
  EdgeInsets viewPadding,
  TargetPlatform platform,
) {
  if (platform == TargetPlatform.android) {
    return viewPadding.bottom + (size.height < 700 ? 8.0 : 12.0);
  }
  if (isKineticDuoCoverGeometry(size, viewPadding)) {
    return 24.0;
  }
  if (size.width > size.height) {
    return 25.0;
  }
  if (viewPadding.bottom >= 20) {
    return math.max(24.0, viewPadding.bottom - 8.0);
  }
  if (viewPadding.bottom > 0) {
    return (viewPadding.bottom + 2.0).clamp(10.0, 16.0);
  }
  return size.height < 700 ? 8.0 : 12.0;
}

KineticDockMetrics resolveKineticDockMetrics(
  Size size,
  EdgeInsets viewPadding,
  TargetPlatform platform, {
  required double standardHeight,
  required double compactHeight,
  required double centerOrbSize,
}) {
  final width = size.width;
  return KineticDockMetrics(
    horizontalMargin: _horizontalMarginFor(width),
    bottomMargin: _bottomMarginFor(size, viewPadding, platform),
    height: width < 360 ? compactHeight : standardHeight,
    maxWidth: _maxWidthFor(width),
    centerOrbSize: centerOrbSize,
  );
}
