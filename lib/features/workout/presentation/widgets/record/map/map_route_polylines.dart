import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_geo_math.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

const Distance _kRouteBridgeDistance = Distance(roundResult: false);
const Color _kLightRouteCoreStart = Color(0xFF0057D8);
const Color _kRouteCoreMid = Color(0xFF2A85FF);
const Color _kLightCasingColor = Color(0xF5FFFFFF);
const Color _kDarkCasingColor = Color(0xDD0C1420);
const List<double> _kGradientStops = <double>[0.0, 0.55, 1.0];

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

List<List<LatLng>> _continuousDisplaySegments(
  List<List<LatLng>> segments,
  double maxBridgeMeters,
) {
  final runs = <List<LatLng>>[];
  var run = <LatLng>[];
  for (final segment in segments) {
    for (final point in segment) {
      if (run.isNotEmpty) {
        if (point == run.last) continue;
        final gapMeters = _kRouteBridgeDistance.distance(run.last, point);
        if (!gapMeters.isFinite || gapMeters > maxBridgeMeters) {
          if (run.length > 1) runs.add(run);
          run = <LatLng>[];
        }
      }
      run.add(point);
    }
  }
  if (run.length > 1) runs.add(run);
  return runs;
}

void _appendSolidSegment({
  required List<Polyline> target,
  required List<LatLng> segment,
  required bool lite,
  required double coreWidth,
  required Color haloColor,
  required Color casingColor,
  required List<Color> gradient,
}) {
  if (segment.length < 2) {
    return;
  }
  final renderPoints = segment;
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

List<Polyline> buildAetronRoutePolylines({
  required List<List<LatLng>> segments,
  required AppMapType mapType,
  required bool isDark,
  double coreWidth = 5.0,
  bool lite = false,
  double maxBridgeMeters = 2000.0,
}) {
  final safeCoreWidth = coreWidth.isFinite && coreWidth > 0.0 ? coreWidth : 5.0;
  final safeBridgeGap = _safeFiniteNonNegative(maxBridgeMeters, 2000.0);
  final sanitized = _sanitizeInputSegments(segments);
  if (sanitized.isEmpty) {
    return const <Polyline>[];
  }
  // Display-only joins; measurement segments and recorded metrics stay intact.
  // Keep the existing 2 km gap budget and reject teleports in legacy flat routes.
  final visualSegments = _continuousDisplaySegments(sanitized, safeBridgeGap);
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
  final gradient = <Color>[
    startColor,
    _kRouteCoreMid,
    AetronLogoPaths.darkAccentColor,
  ];

  final polylines = <Polyline>[];
  for (final segment in visualSegments) {
    _appendSolidSegment(
      target: polylines,
      segment: segment,
      lite: lite,
      coreWidth: safeCoreWidth,
      haloColor: haloColor,
      casingColor: casingColor,
      gradient: gradient,
    );
  }
  return polylines;
}
