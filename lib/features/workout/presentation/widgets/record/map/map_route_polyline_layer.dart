import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_route_polylines.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class AetronRoutePolylineLayer extends StatefulWidget {
  const AetronRoutePolylineLayer({
    super.key,
    required this.routePoints,
    required this.routeSegments,
    required this.activityType,
    required this.mapType,
    required this.isDark,
    required this.coreWidth,
    this.lite = false,
  });

  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final String activityType;
  final AppMapType mapType;
  final bool isDark;
  final double coreWidth;
  final bool lite;

  @override
  State<AetronRoutePolylineLayer> createState() =>
      _AetronRoutePolylineLayerState();
}

class _AetronRoutePolylineLayerState extends State<AetronRoutePolylineLayer> {
  final _geometry = RouteDisplayGeometryCache();
  List<List<LatLng>>? _lastSegments;
  (AppMapType, bool, double, bool)? _lastStyle;
  List<Polyline> _polylines = const [];
  List<LatLngBounds> _polylineBounds = const [];

  @override
  Widget build(BuildContext context) {
    // Use the upper edge of the zoom bucket so tessellation never lags zoom.
    final camera = MapCamera.of(context);
    final zoom = camera.zoom.ceilToDouble();
    final segments = _geometry.update(
      routePoints: widget.routePoints,
      routeSegments: widget.routeSegments,
      activityType: widget.activityType,
      zoom: zoom,
    );
    final style = (
      widget.mapType,
      widget.isDark,
      widget.coreWidth,
      widget.lite,
    );
    if (!identical(_lastSegments, segments) || _lastStyle != style) {
      _lastSegments = segments;
      _lastStyle = style;
      _polylines = buildAetronRoutePolylines(
        segments: segments,
        mapType: widget.mapType,
        isDark: widget.isDark,
        coreWidth: widget.coreWidth,
        lite: widget.lite,
      );
      _polylineBounds = _polylines
          .map((line) => LatLngBounds.fromPoints(line.points))
          .toList(growable: false);
    }
    final viewport = camera.visibleBounds;
    return PolylineLayer(
      simplificationTolerance: 0,
      polylines: [
        for (var i = 0; i < _polylines.length; i++)
          if (routePolylineMayBeVisible(_polylineBounds[i], viewport))
            _polylines[i],
      ],
    );
  }
}

/// Conservative whole-stroke culling. Flutter Map 7 skips its internal
/// culling for gradient polylines. Keep crossing lines and a generous stroke
/// margin; do not crop geometry or guess across the antimeridian.
@visibleForTesting
bool routePolylineMayBeVisible(LatLngBounds line, LatLngBounds viewport) {
  final latMargin = (viewport.north - viewport.south) * 0.2;
  final lngMargin = (viewport.east - viewport.west) * 0.2;
  if (viewport.east - viewport.west > 180 ||
      line.east - line.west > 180 ||
      viewport.west - lngMargin < -180 ||
      viewport.east + lngMargin > 180) {
    return true;
  }
  return line.north >= viewport.south - latMargin &&
      line.south <= viewport.north + latMargin &&
      line.east >= viewport.west - lngMargin &&
      line.west <= viewport.east + lngMargin;
}
