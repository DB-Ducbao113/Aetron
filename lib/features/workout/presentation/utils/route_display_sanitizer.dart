import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

const Distance _distance = Distance(
  roundResult: false,
  calculator: Haversine(),
);

/// Display policy, in metres, inherited from the previous implementation.
/// This is a geometry budget, not a GNSS accuracy claim.
double routeDisplayDeviationMeters(String activityType) =>
    switch (activityType.toLowerCase()) {
      'walking' => 1.4,
      'cycling' => 2.4,
      _ => 1.8,
    };

/// Prefer explicit segment boundaries over the legacy flat representation.
List<List<LatLng>> measurementDisplaySegments({
  required List<LatLng> routePoints,
  required List<List<LatLng>> routeSegments,
}) {
  final input = routeSegments.isNotEmpty ? routeSegments : [routePoints];
  final result = <List<LatLng>>[];
  for (final segment in input) {
    final valid = segment.every(_validCoordinate)
        ? segment
        : segment.where(_validCoordinate).toList(growable: false);
    if (valid.isNotEmpty) result.add(valid);
  }
  return result;
}

bool _validCoordinate(LatLng point) =>
    point.latitude.isFinite &&
    point.longitude.isFinite &&
    point.latitude.abs() <= 90 &&
    point.longitude.abs() <= 180;

/// Display only. Never use these joins for distance or stored segments.
List<List<LatLng>> continuousRouteLines(
  List<List<LatLng>> segments, {
  double maxBridgeMeters = 2000,
}) {
  final limit = maxBridgeMeters.isFinite && maxBridgeMeters >= 0
      ? maxBridgeMeters
      : 2000.0;
  const bridgeDistance = Distance(roundResult: false);
  final lines = <List<LatLng>>[];
  var line = <LatLng>[];
  for (final segment in segments) {
    for (final point in segment) {
      if (!_validCoordinate(point)) continue;
      if (line.isNotEmpty) {
        if (line.last == point) continue;
        final gap = bridgeDistance.distance(line.last, point);
        if (!gap.isFinite || gap > limit) {
          if (line.length > 1) lines.add(line);
          line = <LatLng>[];
        }
      }
      line.add(point);
    }
  }
  if (line.length > 1) lines.add(line);
  return lines;
}

List<LatLng> sanitizeRouteForDisplay(
  List<LatLng> points, {
  required String activityType,
  bool applyCurveSmoothing = true,
  double zoom = 18,
}) => applyCurveSmoothing
    ? smoothCurveForDisplay(
        points,
        maxDeviationMeters: routeDisplayDeviationMeters(activityType),
        zoom: zoom,
      )
    : List<LatLng>.of(points);

List<LatLng> refineRouteForSavedDisplay(
  List<LatLng> points, {
  required String activityType,
  bool applyCurveSmoothing = true,
  double zoom = 18,
}) => sanitizeRouteForDisplay(
  points,
  activityType: activityType,
  applyCurveSmoothing: applyCurveSmoothing,
  zoom: zoom,
);

List<List<LatLng>> refineRouteSegmentsForSavedDisplay({
  required List<LatLng> routePoints,
  required List<List<LatLng>> routeSegments,
  required String activityType,
  double zoom = 18,
}) =>
    measurementDisplaySegments(
          routePoints: routePoints,
          routeSegments: routeSegments,
        )
        .map(
          (segment) => sanitizeRouteForDisplay(
            segment,
            activityType: activityType,
            zoom: zoom,
          ),
        )
        .toList();

/// Local quadratic corner rounding, related to Chaikin's quadratic spline.
/// Each replacement lies inside the triangle of the original corner and two
/// points on its adjacent edges. Cut lengths are <= the budget and <= 1/4 of
/// each edge, so adjacent replacements cannot overlap along a shared edge.
/// No coordinate-only spike classifier, no cumulative smoothing. Hard turns
/// (including 90 degrees and reversals) retain their measured vertex.
/// Zoom changes only tessellation; small curves below a quarter logical pixel
/// retain the original vertex. At high zoom the curve is sampled more finely.
/// [iterations] is retained for compatibility; a nonpositive value disables
/// rounding. A positive value always performs exactly one local construction.
List<LatLng> smoothCurveForDisplay(
  List<LatLng> points, {
  int iterations = 2,
  double maxDeviationMeters = 2.4,
  double zoom = 18,
}) {
  if (points.length < 3 || iterations <= 0 || maxDeviationMeters <= 0) {
    return List<LatLng>.of(points);
  }
  return [
    points.first,
    for (var i = 1; i < points.length - 1; i++)
      ..._corner(
        points[i - 1],
        points[i],
        points[i + 1],
        maxDeviationMeters,
        zoom,
      ),
    points.last,
  ];
}

List<LatLng> _corner(LatLng a, LatLng b, LatLng c, double budget, double zoom) {
  // Local affine coordinates are safe for short GPS edges away from poles
  // and the antimeridian. Leave unusual geometry unchanged.
  if (b.latitude.abs() > 80 ||
      (a.longitude - b.longitude).abs() > 180 ||
      (c.longitude - b.longitude).abs() > 180) {
    return [b];
  }
  final left = _distance.distance(a, b);
  final right = _distance.distance(b, c);
  if (!left.isFinite ||
      !right.isFinite ||
      left < 0.01 ||
      right < 0.01 ||
      left > 1000 ||
      right > 1000) {
    return [b];
  }
  final scale = math.cos(b.latitude * math.pi / 180);
  final ux = (b.longitude - a.longitude) * scale;
  final uy = b.latitude - a.latitude;
  final vx = (c.longitude - b.longitude) * scale;
  final vy = c.latitude - b.latitude;
  final turn = math.atan2((ux * vy - uy * vx).abs(), ux * vx + uy * vy).abs();
  // Presentation policy: leave near-straight and strong corners alone. A
  // coordinate-only input cannot establish whether a strong turn is a spike.
  if (turn < 3 * math.pi / 180 || turn >= 75 * math.pi / 180) return [b];
  final cut = math.min(budget, math.min(left, right) * 0.25);
  final start = _lerp(b, a, cut / left);
  final end = _lerp(b, c, cut / right);
  final metresPerPixel = 156543.033928 * scale / math.pow(2, zoom.clamp(0, 22));
  // For a quadratic, the midpoint deviation from its chord is
  // |start - 2*corner + end| / 4 = cut * sin(turn/2) / 2.
  // Subdividing into n equal parameter intervals reduces this by n².
  // Use twice that value as a conservative bound when omitting the curve.
  final sagitta = cut * math.sin(turn / 2) / 2;
  final pixelBudget = metresPerPixel * 0.25;
  if (sagitta * 2 <= pixelBudget) return [b];
  final steps = math.sqrt(sagitta / pixelBudget).ceil().clamp(2, 16);
  return [
    start,
    for (var j = 1; j < steps; j++)
      _lerp(_lerp(start, b, j / steps), _lerp(b, end, j / steps), j / steps),
    end,
  ];
}

LatLng _lerp(LatLng a, LatLng b, double t) => LatLng(
  a.latitude + (b.latitude - a.latitude) * t,
  a.longitude + (b.longitude - a.longitude) * t,
);

/// Cache local corner chunks: appending one GPS vertex only changes the
/// previous endpoint and the new endpoint. Earlier chunks remain identical.
/// Flattening for Flutter Map is still linear, but no old curve is recomputed.
class RouteDisplayGeometryCache {
  final List<_SegmentGeometry> _segments = [];
  String? _activity;
  double? _zoom;
  List<List<LatLng>> _output = const [];

  List<List<LatLng>> update({
    required List<LatLng> routePoints,
    required List<List<LatLng>> routeSegments,
    required String activityType,
    required double zoom,
  }) {
    if (_activity != activityType || _zoom != zoom) {
      _segments.clear();
      _output = const [];
      _activity = activityType;
      _zoom = zoom;
    }
    final input = measurementDisplaySegments(
      routePoints: routePoints,
      routeSegments: routeSegments,
    );
    while (_segments.length > input.length) {
      _segments.removeLast();
    }
    final output = <List<LatLng>>[];
    for (var i = 0; i < input.length; i++) {
      if (i == _segments.length) _segments.add(_SegmentGeometry());
      output.add(
        _segments[i].update(
          input[i],
          routeDisplayDeviationMeters(activityType),
          zoom,
        ),
      );
    }
    if (_output.length == output.length &&
        List.generate(
          output.length,
          (i) => identical(output[i], _output[i]),
        ).every((same) => same)) {
      return _output;
    }
    _output = List<List<LatLng>>.unmodifiable(output);
    return _output;
  }
}

class _SegmentGeometry {
  List<LatLng> _input = const [];
  List<LatLng> _output = const [];
  final List<List<LatLng>> _chunks = [];

  List<LatLng> update(List<LatLng> input, double budget, double zoom) {
    var common = 0;
    while (common < input.length &&
        common < _input.length &&
        input[common] == _input[common]) {
      common++;
    }
    if (common == input.length && common == _input.length) return _output;
    final from = math.max(0, common - 1);
    _chunks.removeRange(from, _chunks.length);
    for (var i = from; i < input.length; i++) {
      _chunks.add(
        i == 0 || i == input.length - 1
            ? [input[i]]
            : _corner(input[i - 1], input[i], input[i + 1], budget, zoom),
      );
    }
    _input = List<LatLng>.of(input);
    _output = List<LatLng>.unmodifiable(_chunks.expand((chunk) => chunk));
    return _output;
  }
}
