import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/aetron/globe/globe_continent_coordinates.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

double globeFiniteOr(double value, double fallback) =>
    value.isFinite ? value : fallback;

double globeClampFinite(
  double value,
  double min,
  double max, {
  double? fallback,
}) {
  if (!min.isFinite || !max.isFinite || min > max) {
    return 0.0;
  }
  if (!value.isFinite) {
    final raw = fallback ?? min;
    if (!raw.isFinite) {
      return min;
    }
    return raw.clamp(min, max).toDouble();
  }
  return value.clamp(min, max).toDouble();
}

double globeClampExtent(double value, double min, double max) {
  if (!min.isFinite || !max.isFinite || min > max) {
    return 0.0;
  }
  if (value.isNaN || value == double.negativeInfinity) {
    return min;
  }
  if (value == double.infinity) {
    return max;
  }
  return value.clamp(min, max).toDouble();
}

double globeSafeDivide(
  double numerator,
  double denominator, {
  double fallback = 0.0,
}) {
  if (!numerator.isFinite || !denominator.isFinite || denominator == 0.0) {
    return fallback;
  }
  final result = numerator / denominator;
  return result.isFinite ? result : fallback;
}

double globeNormalizeRadians(double radians) {
  if (!radians.isFinite) {
    return 0.0;
  }
  final normalized = radians.remainder(globeTwoPi);
  return normalized.isFinite ? normalized : 0.0;
}

@immutable
class AetronSplitBounds {
  const AetronSplitBounds({
    required this.primaryWidth,
    required this.gap,
    required this.secondaryWidth,
  });

  final double primaryWidth;
  final double gap;
  final double secondaryWidth;
}

bool shouldUseAetronSplitLayout(KineticLayoutMetrics layout) =>
    (layout.hasHinge ||
        layout.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer) &&
    layout.isSplitHorizontal &&
    layout.secondaryPaneExtent > 0.0;

double resolveLeftSafeInset(BuildContext context) {
  final viewLeft = globeFiniteOr(MediaQuery.viewPaddingOf(context).left, 0.0);
  final padLeft = globeFiniteOr(MediaQuery.paddingOf(context).left, 0.0);
  return math.max(0.0, math.max(viewLeft, padLeft));
}

AetronSplitBounds resolveAetronSplitBounds({
  required KineticLayoutMetrics layout,
  required double availableWidth,
  required double leftInset,
}) {
  final available = globeClampExtent(availableWidth, 0.0, 10000.0);
  final gap = globeClampFinite(layout.creaseGap, 0.0, available);
  final safePrimary = globeClampFinite(layout.primaryPaneExtent, 0.0, 10000.0);
  final safeLeft = globeClampFinite(leftInset, 0.0, 10000.0);
  final maxPrimary = math.max(0.0, available - gap);
  final primaryWidth = globeClampFinite(
    safePrimary - safeLeft,
    0.0,
    maxPrimary,
  );
  final secondaryWidth = math.max(0.0, available - primaryWidth - gap);
  return AetronSplitBounds(
    primaryWidth: primaryWidth,
    gap: gap,
    secondaryWidth: secondaryWidth,
  );
}

KineticColors resolveAetronContextColors(
  BuildContext context, {
  bool forceDark = false,
}) {
  final base = context.kinetic;
  final highContrast =
      base.highContrast || NativeLiquidGlass.increaseContrastOf(context);
  final dark = forceDark || base.isDark;
  if (highContrast) {
    return dark
        ? KineticColors.darkHighContrast
        : KineticColors.lightHighContrast;
  }
  return forceDark ? KineticColors.dark : base;
}

ThemeData applyAetronEffectiveColors(ThemeData theme, KineticColors colors) {
  final updated = Map<Object, ThemeExtension<dynamic>>.of(theme.extensions);
  updated[KineticColors] = colors;
  return theme.copyWith(
    brightness: colors.isDark ? Brightness.dark : Brightness.light,
    extensions: updated.values,
  );
}
