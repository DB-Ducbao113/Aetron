import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_geo_math.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

const Distance _kRouteBridgeDistance = Distance();
const Color _kLightRouteCoreStart = Color(0xFF0057D8);
const Color _kRouteCoreMid = Color(0xFF2A85FF);
const Color _kLightCasingColor = Color(0xF5FFFFFF);
const Color _kDarkCasingColor = Color(0xDD0C1420);
const List<double> _kGradientStops = <double>[0.0, 0.55, 1.0];
const List<double> _kDashSegments = <double>[7.0, 7.0];

List<List<LatLng>> _sanitizeInputSegments(List<List<LatLng>> segments) {
  final valid = <List<LatLng>>[];
  for (final segment in segments) {
    final points = segment.where(isValidMapLatLng).toList(growable: false);
    if (points.isNotEmpty) {
      valid.add(points);
    }
  }
  return valid;
}

double _safeFiniteNonNegative(double value, double fallback) {
  if (!value.isFinite || value < 0.0) {
    return fallback;
  }
  return value;
}

void _appendDashedBridges({
  required List<Polyline> target,
  required List<List<LatLng>> visualSegments,
  required double coreWidth,
  required Color casingColor,
  required Color accentColor,
  required double maxDashedBridgeMeters,
}) {
  final dashedPattern = StrokePattern.dashed(segments: _kDashSegments);
  final bridgeCoreWidth = coreWidth * 0.72;
  for (var i = 0; i < visualSegments.length - 1; i++) {
    final prevEnd = visualSegments[i].last;
    final nextStart = visualSegments[i + 1].first;
    final gapMeters = _kRouteBridgeDistance.distance(prevEnd, nextStart);
    if (!gapMeters.isFinite ||
        gapMeters <= 0.5 ||
        gapMeters > maxDashedBridgeMeters) {
      continue;
    }
    final bridgePoints = <LatLng>[prevEnd, nextStart];
    target.add(
      Polyline(
        points: bridgePoints,
        strokeWidth: bridgeCoreWidth + 2.4,
        color: casingColor.withValues(alpha: 0.75),
        pattern: dashedPattern,
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
      ),
    );
    target.add(
      Polyline(
        points: bridgePoints,
        strokeWidth: bridgeCoreWidth,
        color: accentColor.withValues(alpha: 0.78),
        pattern: dashedPattern,
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
      ),
    );
  }
}

void _appendSolidSegment({
  required List<Polyline> target,
  required List<LatLng> segment,
  required bool alreadyPrepared,
  required bool lite,
  required double coreWidth,
  required Color haloColor,
  required Color casingColor,
  required List<Color> gradient,
}) {
  if (segment.length < 2) {
    return;
  }
  final renderPoints = alreadyPrepared ? segment : _smoothSegment(segment);
  if (!lite) {
    target.add(
      Polyline(
        points: renderPoints,
        strokeWidth: coreWidth + 8.5,
        color: haloColor,
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
      ),
    );
  }
  target.add(
    Polyline(
      points: renderPoints,
      strokeWidth: coreWidth + 3.2,
      color: casingColor,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
  );
  target.add(
    Polyline(
      points: renderPoints,
      strokeWidth: coreWidth,
      gradientColors: gradient,
      colorsStop: _kGradientStops,
      color: gradient.first,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
  );
  if (!lite) {
    final ridgeWidth = (coreWidth * 0.26).clamp(1.1, 1.6).toDouble();
    target.add(
      Polyline(
        points: renderPoints,
        strokeWidth: ridgeWidth,
        color: AetronLogoPaths.darkWordmarkColor.withValues(alpha: 0.45),
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
      ),
    );
  }
}

List<LatLng> _smoothSegment(List<LatLng> segment) {
  final curved = smoothCurveForDisplay(segment, iterations: 1);
  return curved.length >= 2 ? curved : segment;
}

List<Polyline> buildAetronRoutePolylines({
  required List<List<LatLng>> segments,
  required AppMapType mapType,
  required bool isDark,
  double coreWidth = 5.0,
  bool lite = false,
  double maxSeamlessGapMeters = 45.0,
  double maxDashedBridgeMeters = 2000.0,
  bool alreadyPrepared = false,
}) {
  final safeCoreWidth = coreWidth.isFinite && coreWidth > 0.0 ? coreWidth : 5.0;
  final safeSeamlessGap = _safeFiniteNonNegative(maxSeamlessGapMeters, 45.0);
  final safeDashedGap = _safeFiniteNonNegative(maxDashedBridgeMeters, 2000.0);
  final sanitized = _sanitizeInputSegments(segments);
  if (sanitized.isEmpty) {
    return const <Polyline>[];
  }
  final visualSegments = alreadyPrepared
      ? sanitized
            .where((segment) => segment.length >= 2)
            .toList(growable: false)
      : bridgeShortDisplayGaps(
          sanitized,
          maxSeamlessGapMeters: safeSeamlessGap,
        );
  if (visualSegments.isEmpty) {
    return const <Polyline>[];
  }

  final useLightCasing = !isDark || mapType == AppMapType.satellite;
  final casingColor = useLightCasing ? _kLightCasingColor : _kDarkCasingColor;
  final startColor = isDark
      ? AetronLogoPaths.lightAccentColor
      : _kLightRouteCoreStart;
  final haloColor = isDark
      ? AetronLogoPaths.darkAccentColor.withValues(alpha: 0.24)
      : _kLightRouteCoreStart.withValues(alpha: 0.18);
  final accentColor = isDark
      ? AetronLogoPaths.darkAccentColor
      : _kLightRouteCoreStart;
  final gradient = <Color>[
    startColor,
    _kRouteCoreMid,
    AetronLogoPaths.darkAccentColor,
  ];

  final polylines = <Polyline>[];
  _appendDashedBridges(
    target: polylines,
    visualSegments: visualSegments,
    coreWidth: safeCoreWidth,
    casingColor: casingColor,
    accentColor: accentColor,
    maxDashedBridgeMeters: safeDashedGap,
  );
  for (final segment in visualSegments) {
    _appendSolidSegment(
      target: polylines,
      segment: segment,
      alreadyPrepared: alreadyPrepared,
      lite: lite,
      coreWidth: safeCoreWidth,
      haloColor: haloColor,
      casingColor: casingColor,
      gradient: gradient,
    );
  }
  return polylines;
}
