import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

const double kMaxMercatorLat = 85.05112878;
const double kMaxLongitude = 180.0;
const double kMinRouteBoundsSpan = 0.00009;

bool isValidRouteLatLng(LatLng point) =>
    point.latitude.isFinite &&
    point.longitude.isFinite &&
    point.latitude >= -90.0 &&
    point.latitude <= 90.0 &&
    point.longitude >= -kMaxLongitude &&
    point.longitude <= kMaxLongitude;

List<LatLng> filterValidRoutePoints(List<LatLng> points) =>
    List<LatLng>.unmodifiable(points.where(isValidRouteLatLng));

List<List<LatLng>> filterValidRouteSegments(List<List<LatLng>> segments) =>
    List<List<LatLng>>.unmodifiable(
      segments
          .map(filterValidRoutePoints)
          .where((segment) => segment.length >= 2),
    );

bool _hasTwoValidPoints(List<LatLng> points) {
  var count = 0;
  for (final point in points) {
    if (isValidRouteLatLng(point)) {
      count++;
      if (count >= 2) {
        return true;
      }
    }
  }
  return false;
}

bool hasDisplayableRoute(
  List<LatLng> points, [
  List<List<LatLng>> segments = const [],
]) => _hasTwoValidPoints(points) || segments.any(_hasTwoValidPoints);

Widget buildFullMapTopScrim(
  KineticColors colors,
  double topPad, {
  bool isSatellite = false,
}) {
  final scrimColors = isSatellite
      ? [
          Colors.black.withValues(alpha: 0.56),
          Colors.black.withValues(alpha: 0.34),
          Colors.black.withValues(alpha: 0.0),
        ]
      : [
          colors.background.withValues(alpha: 0.86),
          colors.background.withValues(alpha: 0.54),
          colors.background.withValues(alpha: 0.0),
        ];
  return Positioned(
    top: 0,
    left: 0,
    right: 0,
    height: topPad + 124.0,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: scrimColors,
            stops: const [0.0, 0.66, 1.0],
          ),
        ),
      ),
    ),
  );
}

@immutable
class MemoizedRouteGeometry {
  const MemoizedRouteGeometry({
    required this.signature,
    required this.sessionId,
    required this.activityType,
    required this.inputPoints,
    required this.inputSegments,
    required this.segments,
    required this.route,
    required this.bounds,
  });

  final int signature;
  final String? sessionId;
  final String activityType;
  final List<LatLng> inputPoints;
  final List<List<LatLng>> inputSegments;
  final List<List<LatLng>> segments;
  final List<LatLng> route;
  final LatLngBounds? bounds;

  bool matchesInputs({
    required int nextSignature,
    required String? nextSessionId,
    required String nextActivityType,
    required List<LatLng> cleanPoints,
    required List<List<LatLng>> cleanSegments,
  }) {
    if (signature != nextSignature ||
        sessionId != nextSessionId ||
        activityType != nextActivityType) {
      return false;
    }
    if (!listEquals(inputPoints, cleanPoints) ||
        inputSegments.length != cleanSegments.length) {
      return false;
    }
    for (var i = 0; i < inputSegments.length; i++) {
      if (!listEquals(inputSegments[i], cleanSegments[i])) {
        return false;
      }
    }
    return true;
  }

  static int computeSignature({
    required String? sessionId,
    required String activityType,
    required List<LatLng> cleanPoints,
    required List<List<LatLng>> cleanSegments,
  }) {
    var segHash = cleanSegments.length;
    for (final segment in cleanSegments) {
      segHash = Object.hash(segHash, _hashPoints(segment));
    }
    return Object.hash(
      sessionId,
      activityType,
      _hashPoints(cleanPoints),
      segHash,
    );
  }

  static MemoizedRouteGeometry build({
    required int signature,
    required String? sessionId,
    required String activityType,
    required List<LatLng> cleanPoints,
    required List<List<LatLng>> cleanSegments,
  }) {
    final segments = refineRouteSegmentsForSavedDisplay(
      routePoints: cleanPoints,
      routeSegments: cleanSegments,
      activityType: activityType,
    );
    var route = segments.expand((segment) => segment).toList(growable: false);
    if (route.isEmpty && cleanPoints.isNotEmpty) {
      route = refineRouteForSavedDisplay(
        cleanPoints,
        activityType: activityType,
      );
    }
    return MemoizedRouteGeometry(
      signature: signature,
      sessionId: sessionId,
      activityType: activityType,
      inputPoints: cleanPoints,
      inputSegments: cleanSegments,
      segments: segments,
      route: route,
      bounds: route.isEmpty ? null : _computeBounds(route),
    );
  }

  static int _hashPoints(List<LatLng> points) {
    var hash = points.length;
    for (final pt in points) {
      hash = Object.hash(hash, pt.latitude.hashCode, pt.longitude.hashCode);
    }
    return hash;
  }

  static (double, double) _paddedRange(
    double minVal,
    double maxVal,
    double pad,
    double limit,
  ) {
    var low = (minVal - pad).clamp(-limit, limit).toDouble();
    var high = (maxVal + pad).clamp(-limit, limit).toDouble();
    if (high - low < kMinRouteBoundsSpan) {
      if (low + kMinRouteBoundsSpan <= limit) {
        high = low + kMinRouteBoundsSpan;
      } else {
        low = high - kMinRouteBoundsSpan;
      }
    }
    return (low, high);
  }

  static LatLngBounds _computeBounds(List<LatLng> points) {
    var minLat = points.first.latitude
        .clamp(-kMaxMercatorLat, kMaxMercatorLat)
        .toDouble();
    var maxLat = minLat;
    var minLng = points.first.longitude
        .clamp(-kMaxLongitude, kMaxLongitude)
        .toDouble();
    var maxLng = minLng;
    for (final pt in points) {
      final lat = pt.latitude
          .clamp(-kMaxMercatorLat, kMaxMercatorLat)
          .toDouble();
      final lng = pt.longitude.clamp(-kMaxLongitude, kMaxLongitude).toDouble();
      if (lat < minLat) minLat = lat;
      if (lat > maxLat) maxLat = lat;
      if (lng < minLng) minLng = lng;
      if (lng > maxLng) maxLng = lng;
    }
    final latPad = math.max((maxLat - minLat) * 0.14, kMinRouteBoundsSpan);
    final lngPad = math.max((maxLng - minLng) * 0.14, kMinRouteBoundsSpan);
    final (south, north) = _paddedRange(
      minLat,
      maxLat,
      latPad,
      kMaxMercatorLat,
    );
    final (west, east) = _paddedRange(minLng, maxLng, lngPad, kMaxLongitude);
    return LatLngBounds(LatLng(south, west), LatLng(north, east));
  }
}

class RouteMapGlassBadge extends StatelessWidget {
  const RouteMapGlassBadge({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final double alpha;
    if (reduceTransparency) {
      alpha = 1.0;
    } else if (highContrast) {
      alpha = 0.96;
    } else {
      alpha = 0.88;
    }
    final fillColor = isLight
        ? Colors.white.withValues(alpha: alpha)
        : KineticColors.dark.surface1.withValues(alpha: alpha);
    final borderColor = highContrast || reduceTransparency
        ? colors.borderControl
        : colors.borderSubtle;
    final double borderWidth;
    if (highContrast) {
      borderWidth = 1.5;
    } else if (reduceTransparency) {
      borderWidth = 1.0;
    } else {
      borderWidth = 0.5;
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: fillColor,
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusMD,
            side: BorderSide(color: borderColor, width: borderWidth),
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
