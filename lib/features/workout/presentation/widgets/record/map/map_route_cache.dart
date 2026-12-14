import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_geo_math.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_route_polylines.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class MapRouteCache {
  final _geometry = RouteDisplayGeometryCache();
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
    final measured = measurementDisplaySegments(
      routePoints: validPoints,
      routeSegments: validSegments,
    );
    _displaySegments = _geometry.update(
      routePoints: const [],
      routeSegments: measured,
      activityType: activityType,
      zoom: zoomBucket.toDouble(),
    );
    _displayRoute = _displaySegments
        .expand((segment) => segment)
        .toList(growable: false);
  }

  void _clear() {
    _displayRoute = const <LatLng>[];
    _displaySegments = const <List<LatLng>>[];
    _cachedPolylines = const <Polyline>[];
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
}
