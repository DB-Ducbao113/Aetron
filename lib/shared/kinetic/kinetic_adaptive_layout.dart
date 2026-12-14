import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_modal_chrome.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';

enum KineticPosture {
  compact,
  duoCover,
  duoInnerSplit,
  duoTabletop,
  regularSidebar,
}

@immutable
class KineticLayoutMetrics {
  const KineticLayoutMetrics({
    required this.posture,
    required this.size,
    this.hingeRect,
    this.creaseGap = 0,
    required this.primaryPaneExtent,
    required this.secondaryPaneExtent,
  });

  final KineticPosture posture;
  final Size size;
  final Rect? hingeRect;
  final double creaseGap;
  final double primaryPaneExtent;
  final double secondaryPaneExtent;

  bool get hasHinge => hingeRect != null;
  bool get isTabletop => posture == KineticPosture.duoTabletop;
  bool get isSplitHorizontal =>
      posture == KineticPosture.duoInnerSplit ||
      posture == KineticPosture.regularSidebar;
}

abstract final class KineticAdaptiveLayout {
  static const double minCreaseBuffer = KineticTokens.hingeHalfClearance * 2;

  static KineticLayoutMetrics of(BuildContext context) => resolve(
    size: MediaQuery.sizeOf(context),
    viewPadding: MediaQuery.viewPaddingOf(context),
    displayFeatures: MediaQuery.maybeDisplayFeaturesOf(context) ?? const [],
  );

  static KineticLayoutMetrics _singlePane(KineticPosture posture, Size size) =>
      KineticLayoutMetrics(
        posture: posture,
        size: size,
        primaryPaneExtent: math.max(0.0, size.width),
        secondaryPaneExtent: 0,
      );

  static KineticLayoutMetrics _splitMetrics({
    required KineticPosture posture,
    required Size size,
    required double total,
    required double center,
    required double rawGap,
    Rect? hingeRect,
  }) {
    final safeTotal = math.max(0.0, total);
    final gap = math.min(math.max(rawGap, minCreaseBuffer), safeTotal);
    final maxPrimary = math.max(0.0, safeTotal - gap);
    final primary = (center - gap / 2).clamp(0.0, maxPrimary);
    return KineticLayoutMetrics(
      posture: posture,
      size: size,
      hingeRect: hingeRect,
      creaseGap: gap,
      primaryPaneExtent: primary,
      secondaryPaneExtent: math.max(0.0, safeTotal - primary - gap),
    );
  }

  static KineticLayoutMetrics? _resolveFold(Size size, DisplayFeature feature) {
    final bounds = feature.bounds;
    final horizontal = bounds.width > bounds.height;
    if (horizontal && feature.state == DisplayFeatureState.postureHalfOpened) {
      final cy = bounds.center.dy > 0
          ? bounds.center.dy
          : KineticTokens.tabletopCenterY;
      return _splitMetrics(
        posture: KineticPosture.duoTabletop,
        size: size,
        total: size.height,
        center: cy,
        rawGap: bounds.height,
        hingeRect: bounds,
      );
    }
    final verticalSplit =
        !horizontal && bounds.left > 0 && bounds.right < size.width;
    if (!verticalSplit) return null;
    final cx = bounds.center.dx > 0
        ? bounds.center.dx
        : KineticTokens.hingeCenterX;
    return _splitMetrics(
      posture: KineticPosture.duoInnerSplit,
      size: size,
      total: size.width,
      center: cx,
      rawGap: bounds.width,
      hingeRect: bounds,
    );
  }

  static KineticLayoutMetrics resolve({
    required Size size,
    required EdgeInsets viewPadding,
    List<DisplayFeature> displayFeatures = const [],
  }) {
    for (final feature in displayFeatures) {
      final isFold =
          feature.type == DisplayFeatureType.hinge ||
          feature.type == DisplayFeatureType.fold;
      final resolved = isFold ? _resolveFold(size, feature) : null;
      if (resolved != null) return resolved;
    }
    if (KineticTokens.isDuoCoverGeometry(size, viewPadding)) {
      return _singlePane(KineticPosture.duoCover, size);
    }
    if (size.width >= KineticTokens.sidebarBreakpoint) {
      if (isKineticDuoInnerViewport(size)) {
        return _splitMetrics(
          posture: KineticPosture.regularSidebar,
          size: size,
          total: size.width,
          center: size.width / 2.0,
          rawGap: minCreaseBuffer,
        );
      }
      final safeWidth = math.max(0.0, size.width);
      final gap = math.min(KineticTokens.spaceMD, safeWidth);
      final available = math.max(0.0, safeWidth - gap);
      final left = available * 0.45;
      return KineticLayoutMetrics(
        posture: KineticPosture.regularSidebar,
        size: size,
        creaseGap: gap,
        primaryPaneExtent: left,
        secondaryPaneExtent: math.max(0.0, available - left),
      );
    }
    return _singlePane(KineticPosture.compact, size);
  }
}
