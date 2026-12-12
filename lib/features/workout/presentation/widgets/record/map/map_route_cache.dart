import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_geo_math.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_route_polylines.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class MapRouteCache {
  bool _initialized = false;
  bool _lastShowRoute = true;
  String _lastActivityType = '';
  int _lastZoomBucket = 0;
  List<LatLng> _lastRawPoints = const <LatLng>[];
  List<List<LatLng>> _lastRawSegments = const <List<LatLng>>[];

  List<LatLng> _displayRoute = const <LatLng>[];
  List<List<LatLng>> _displaySegments = const <List<LatLng>>[];
  List<Polyline> _cachedPolylines = const <Polyline>[];
  (int, AppMapType, bool, bool)? _polylineKey;
  int _revision = 0;

  List<LatLng> get displayRoute => _displayRoute;
  List<List<LatLng>> get displaySegments => _displaySegments;

  bool refreshIfChanged({
    required bool showRoute,
    required List<LatLng> rawPoints,
    required List<List<LatLng>> rawSegments,
    required String activityType,
    required int zoomBucket,
  }) {
    final validPoints = cloneValidMapLatLngs(rawPoints);
    final validSegments = _cloneValidSegments(rawSegments);
    if (!_hasSnapshotChanged(
      showRoute: showRoute,
      activityType: activityType,
      zoomBucket: zoomBucket,
      validPoints: validPoints,
      validSegments: validSegments,
    )) {
      return false;
    }
    _initialized = true;
    _lastShowRoute = showRoute;
    _lastActivityType = activityType;
    _lastZoomBucket = zoomBucket;
    _lastRawPoints = validPoints;
    _lastRawSegments = validSegments;
    _rebuild(
      validPoints: validPoints,
      validSegments: validSegments,
      activityType: activityType,
      zoomBucket: zoomBucket,
    );
    return true;
  }

  bool _hasSnapshotChanged({
    required bool showRoute,
    required String activityType,
    required int zoomBucket,
    required List<LatLng> validPoints,
    required List<List<LatLng>> validSegments,
  }) {
    if (!_initialized ||
        showRoute != _lastShowRoute ||
        activityType != _lastActivityType ||
        zoomBucket != _lastZoomBucket) {
      return true;
    }
    return !areMapPointListsEqual(_lastRawPoints, validPoints) ||
        !areMapSegmentListsEqual(_lastRawSegments, validSegments);
  }

  List<List<LatLng>> _cloneValidSegments(List<List<LatLng>> rawSegments) {
    final cloned = <List<LatLng>>[];
    for (final segment in rawSegments) {
      final valid = cloneValidMapLatLngs(segment);
      if (valid.isNotEmpty) {
        cloned.add(valid);
      }
    }
    return List<List<LatLng>>.unmodifiable(cloned);
  }

  void _rebuild({
    required List<LatLng> validPoints,
    required List<List<LatLng>> validSegments,
    required String activityType,
    required int zoomBucket,
  }) {
    _revision++;
    _polylineKey = null;
    if (validSegments.isEmpty && validPoints.isEmpty) {
      _clear();
      return;
    }
    final tolerance = _simplificationTolerance(zoomBucket);
    if (validSegments.isNotEmpty) {
      _applySegments(validSegments, validPoints, tolerance, activityType);
      return;
    }
    _applySingleRoute(validPoints, tolerance, activityType);
  }

  void _clear() {
    _displayRoute = const <LatLng>[];
    _displaySegments = const <List<LatLng>>[];
    _cachedPolylines = const <Polyline>[];
  }

  void _applySegments(
    List<List<LatLng>> validSegments,
    List<LatLng> validPoints,
    double tolerance,
    String activityType,
  ) {
    final bridged = bridgeShortDisplayGaps(
      validSegments,
      maxSeamlessGapMeters: 45.0,
    );
    final prepared = <List<LatLng>>[];
    for (final segment in bridged) {
      if (segment.length < 2) {
        continue;
      }
      final curved = _prepareSegment(segment, tolerance, activityType);
      if (curved.length >= 2) {
        prepared.add(curved);
      }
    }
    _displaySegments = prepared;
    if (prepared.isNotEmpty) {
      _displayRoute = prepared
          .expand((segment) => segment)
          .toList(growable: false);
      return;
    }
    _displayRoute = validPoints.isNotEmpty
        ? _prepareSegment(validPoints, tolerance, activityType)
        : validSegments.expand((segment) => segment).toList(growable: false);
  }

  void _applySingleRoute(
    List<LatLng> validPoints,
    double tolerance,
    String activityType,
  ) {
    final prepared = _prepareSegment(validPoints, tolerance, activityType);
    _displayRoute = prepared;
    _displaySegments = prepared.isNotEmpty
        ? <List<LatLng>>[prepared]
        : const <List<LatLng>>[];
  }

  List<Polyline> resolvePolylines({
    required AppMapType mapType,
    required bool isDark,
    required bool useLitePolyline,
  }) {
    final segments = _resolveRenderSegments();
    if (segments.isEmpty) {
      return const <Polyline>[];
    }
    final key = (_revision, mapType, isDark, useLitePolyline);
    if (_polylineKey == key) {
      return _cachedPolylines;
    }
    _polylineKey = key;
    _cachedPolylines = buildAetronRoutePolylines(
      segments: segments,
      mapType: mapType,
      isDark: isDark,
      coreWidth: useLitePolyline ? 4.4 : 5.4,
      lite: useLitePolyline,
      alreadyPrepared: true,
    );
    return _cachedPolylines;
  }

  List<List<LatLng>> _resolveRenderSegments() {
    if (_displaySegments.isNotEmpty) {
      return _displaySegments;
    }
    if (_displayRoute.isNotEmpty) {
      return <List<LatLng>>[_displayRoute];
    }
    return const <List<LatLng>>[];
  }

  List<LatLng> _prepareSegment(
    List<LatLng> segment,
    double tolerance,
    String activityType,
  ) {
    final simplified = _simplifyPoints(segment, tolerance);
    final sanitized = sanitizeRouteForDisplay(
      simplified,
      activityType: activityType,
      applyCurveSmoothing: true,
    );
    return sanitized.length >= 2 ? sanitized : simplified;
  }

  double _simplificationTolerance(int zoom) {
    if (zoom >= 18) return 0.000006;
    if (zoom >= 16) return 0.000015;
    if (zoom >= 14) return 0.000035;
    return 0.00008;
  }

  List<LatLng> _simplifyPoints(List<LatLng> points, double tolerance) {
    if (points.length <= 2) {
      return points;
    }
    final sqTolerance = tolerance * tolerance;
    final result = <LatLng>[points.first];
    _douglasPeucker(points, 0, points.length - 1, sqTolerance, result);
    result.add(points.last);
    return result;
  }

  void _douglasPeucker(
    List<LatLng> points,
    int first,
    int last,
    double sqTolerance,
    List<LatLng> result,
  ) {
    var maxSqDist = 0.0;
    var index = first;
    final p1 = points[first];
    final p2 = points[last];
    for (var i = first + 1; i < last; i++) {
      final sqDist = _pointToSegmentDistanceSq(points[i], p1, p2);
      if (sqDist.isFinite && sqDist > maxSqDist) {
        maxSqDist = sqDist;
        index = i;
      }
    }
    if (maxSqDist <= sqTolerance) {
      return;
    }
    if (index - first > 1) {
      _douglasPeucker(points, first, index, sqTolerance, result);
    }
    result.add(points[index]);
    if (last - index > 1) {
      _douglasPeucker(points, index, last, sqTolerance, result);
    }
  }

  double _pointToSegmentDistanceSq(LatLng p, LatLng p1, LatLng p2) {
    final dx = p2.longitude - p1.longitude;
    final dy = p2.latitude - p1.latitude;
    final lenSq = dx * dx + dy * dy;
    if (!lenSq.isFinite || lenSq <= 0.0) {
      final px = p.longitude - p1.longitude;
      final py = p.latitude - p1.latitude;
      return px * px + py * py;
    }
    final rawT =
        ((p.longitude - p1.longitude) * dx + (p.latitude - p1.latitude) * dy) /
        lenSq;
    final t = rawT.isFinite ? rawT.clamp(0.0, 1.0).toDouble() : 0.0;
    final px = p.longitude - (p1.longitude + t * dx);
    final py = p.latitude - (p1.latitude + t * dy);
    return px * px + py * py;
  }
}
