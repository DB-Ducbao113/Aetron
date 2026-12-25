import 'package:fitness_exercise_application/shared/kinetic/kinetic_dock_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

export 'kinetic_dock_metrics.dart';

class KineticTokens {
  const KineticTokens._();

  static const double spaceXXS = 4;
  static const double spaceXS = 8;
  static const double spaceSM = 12;
  static const double spaceMD = 16;
  static const double spaceLG = 20;
  static const double spaceXL = 24;
  static const double spaceXXL = 32;
  static const double spaceXXXL = 48;
  static const double page = 20;
  static const double compactPageWidth = 370;

  static const double radiusXS = 4;
  static const double radiusSM = 8;
  static const double radiusMin = 8;
  static const double radiusMD = 12;
  static const double radiusLG = 16;
  static const double radiusXL = 20;
  static const double radiusCard = 20;
  static const double radiusCardLarge = 22;
  static const double radiusHero = 24;
  static const double radiusInsetGrouped = 26;
  static const double radiusXXL = 28;
  static const double radiusAuthFormCard = 28;
  static const double radiusPartialSheet = 28;
  static const double radiusDuoCoverLeft = 2.67;
  static const double radiusDuoCoverRight = 20;
  static const double radiusPill = 999;

  static const double blurDroplet = 10.0;
  static const double blurPill = 20.0;
  static const double blurPane = 36.0;
  static const double defaultGlassOpacityScale = 0.50;

  static double scaleGlassAlpha(double baseAlpha) =>
      (baseAlpha * defaultGlassOpacityScale).clamp(0.0, 1.0);

  static const double modalFullHeightOpaqueThreshold = 0.88;
  static const double sheetMaxWidthTablet = 540.0;
  static const double sheetMaxWidthDuoPane = 440.0;
  static const double dialogMaxWidth = 420.0;

  static const double sidebarBreakpoint = 768.0;
  static const double sidebarCollapsedWidth = 68.0;
  static const double sidebarExpandedWidth = 228.0;

  static const double hingeCenterX = 475.5;
  static const double hingeHalfClearance = 24.0;
  static const double tabletopCenterY = 334.5;
  static const double duoCoverMaxChartHeight = 190.0;

  static const double minTouchTarget = 44;
  static const double iconControlVisualSize = 37;
  static const double segmentedControlHeight = 36;
  static const double buttonHeight = 44;
  static const double buttonHeightPrimary = 44;
  static const double buttonHeightLarge = 46;
  static const double buttonHeightHero = 48;
  static const double liveControlHeight = 44;
  static const double liveMotionControlMin = 56;
  static const double bottomDockHeight = 60;
  static const double bottomDockHeightCompact = 56;
  static const double bottomDockCenterSize = 38;
  static const double bottomDockCenterOrbSize = 34;

  static const Duration animFast = Duration(milliseconds: 150);
  static const Duration animNormal = Duration(milliseconds: 200);
  static const Duration animSlow = Duration(milliseconds: 300);
  static const Duration animSlowest = Duration(milliseconds: 500);
  static const Duration reducedCrossfadeDuration = Duration(milliseconds: 60);

  static const Curve animCurve = Curves.easeOutCubic;
  static const Curve animCurveSpring = Curves.easeOutBack;

  static const Duration motionPress = Duration(milliseconds: 120);
  static const Duration motionTab = Duration(milliseconds: 200);
  static const Duration motionCardEntrance = Duration(milliseconds: 320);
  static const Duration motionCounter = Duration(milliseconds: 450);
  static const Duration motionSuccess = Duration(milliseconds: 550);

  static const Curve motionPageCurve = Curves.easeInOutCubic;
  static const Curve motionCounterCurve = Curves.easeOutCubic;
  static const Curve motionSuccessCurve = Curves.easeOutBack;
  static const Curve motionPressCurve = Curves.easeOut;
  static const Curve motionEntranceCurve = Curves.easeOutCubic;

  static final SpringDescription springSmooth =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 500),
        bounce: 0.0,
      );

  static final SpringDescription springSnappy =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 350),
        bounce: 0.05,
      );

  static final SpringDescription springBouncy =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 500),
        bounce: 0.27,
      );

  static final SpringDescription springInteractive =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 150),
        bounce: 0.14,
      );

  static final SpringDescription springGestureRelease =
      SpringDescription.withDurationAndBounce(
        duration: const Duration(milliseconds: 350),
        bounce: 0.05,
      );

  static SpringSimulation gestureReleaseSimulation({
    required double start,
    required double end,
    required double velocity,
  }) => SpringSimulation(springGestureRelease, start, end, velocity);

  static double concentricRadius(
    double outer,
    double padding, {
    double min = radiusMin,
  }) {
    final computed = outer - padding;
    return computed < min ? min : computed;
  }

  static RoundedSuperellipseBorder squircleBorder(
    double radius, {
    BorderSide side = BorderSide.none,
  }) => RoundedSuperellipseBorder(
    borderRadius: BorderRadius.circular(radius),
    side: side,
  );

  static bool isDuoCoverGeometry(Size size, EdgeInsets viewPadding) =>
      isKineticDuoCoverGeometry(size, viewPadding);

  static BorderRadius adaptiveShellBorderRadius(
    BuildContext context, {
    double symmetricRadius = radiusPartialSheet,
    bool flushBottom = false,
  }) {
    final size = MediaQuery.sizeOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    if (isDuoCoverGeometry(size, viewPadding)) {
      return BorderRadius.only(
        topLeft: const Radius.circular(radiusDuoCoverLeft),
        topRight: const Radius.circular(radiusDuoCoverRight),
        bottomLeft: flushBottom
            ? Radius.zero
            : const Radius.circular(radiusDuoCoverLeft),
        bottomRight: flushBottom
            ? Radius.zero
            : const Radius.circular(radiusDuoCoverRight),
      );
    }
    if (flushBottom) {
      return BorderRadius.vertical(top: Radius.circular(symmetricRadius));
    }
    return BorderRadius.circular(symmetricRadius);
  }

  static KineticDockMetrics dockMetricsFor(
    Size size,
    EdgeInsets viewPadding,
    TargetPlatform platform,
  ) => resolveKineticDockMetrics(
    size,
    viewPadding,
    platform,
    standardHeight: bottomDockHeight,
    compactHeight: bottomDockHeightCompact,
    centerOrbSize: bottomDockCenterOrbSize,
  );

  static double horizontalPagePaddingOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width < compactPageWidth ? spaceMD : page;
  }

  static double bottomFootprintOf(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    if (size.width >= sidebarBreakpoint) {
      return viewPadding.bottom;
    }
    return dockMetricsFor(
      size,
      viewPadding,
      Theme.of(context).platform,
    ).footprint;
  }

  static double scrollBottomPaddingOf(BuildContext context) =>
      bottomFootprintOf(context) + 28.0;

  static bool reduceMotionOf(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration respectingReduceMotion(
    BuildContext context,
    Duration duration,
  ) => reduceMotionOf(context) ? Duration.zero : duration;

  static List<BoxShadow> shadowCardLight() => [
    BoxShadow(
      color: const Color(0xFF0F172A).withValues(alpha: 0.048),
      blurRadius: 16,
      offset: const Offset(0, 4),
      spreadRadius: -2,
    ),
    BoxShadow(
      color: const Color(0xFF0F172A).withValues(alpha: 0.025),
      blurRadius: 3,
      offset: const Offset(0, 1),
      spreadRadius: 0,
    ),
  ];

  static List<BoxShadow> shadowCardDark() => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.22),
      blurRadius: 22,
      offset: const Offset(0, 8),
      spreadRadius: 0,
    ),
  ];

  static List<BoxShadow> shadowPanel(Color tint) => [
    BoxShadow(
      color: tint.withValues(alpha: 0.14),
      blurRadius: 20,
      offset: const Offset(0, 6),
      spreadRadius: -4,
    ),
  ];

  static List<BoxShadow> shadowGlassPanel(Color tint) => [
    BoxShadow(
      color: tint.withValues(alpha: 0.14),
      blurRadius: 20,
      offset: const Offset(0, 6),
      blurStyle: BlurStyle.outer,
    ),
  ];
}
