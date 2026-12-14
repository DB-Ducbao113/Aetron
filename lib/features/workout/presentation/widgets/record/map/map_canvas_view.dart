import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_anchor_markers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_route_polyline_layer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_camera_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_control_orbs.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_markers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_geo_math.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_tile_layers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

const double _kMaxTiltScaleBoost = 0.18;

class TrackingMapCanvasView extends StatelessWidget {
  const TrackingMapCanvasView({
    super.key,
    required this.mapController,
    required this.backgroundColor,
    required this.initialCenter,
    required this.initialZoom,
    required this.activeMapType,
    required this.isDark,
    required this.isVi,
    required this.is3D,
    required this.showControls,
    required this.topControlOffset,
    this.bottomAttributionOffset = 0.0,
    required this.showMapTiles,
    required this.showRoute,
    required this.enableTilt,
    required this.tiltAnimation,
    required this.displayRoute,
    required this.displaySegments,
    required this.routePoints,
    required this.routeSegments,
    required this.activityType,
    required this.useLitePolyline,
    this.headingDegrees,
    required this.markerPosition,
    required this.gpsGapMarker,
    required this.avatarImage,
    required this.initials,
    required this.onPositionChanged,
    required this.onMapReady,
    required this.onTileError,
    required this.onToggle3D,
    required this.onOpenStylePicker,
  });

  final MapController mapController;
  final Color backgroundColor;
  final LatLng initialCenter;
  final double initialZoom;
  final AppMapType activeMapType;
  final bool isDark;
  final bool isVi;
  final bool is3D;
  final bool showControls;
  final double topControlOffset;
  final double bottomAttributionOffset;
  final bool showMapTiles;
  final bool showRoute;
  final bool enableTilt;
  final Animation<double> tiltAnimation;
  final List<LatLng> displayRoute;
  final List<List<LatLng>> displaySegments;
  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final String activityType;
  final bool useLitePolyline;
  final double? headingDegrees;
  final LatLng? markerPosition;
  final LatLng? gpsGapMarker;
  final ImageProvider? avatarImage;
  final String initials;
  final PositionCallback onPositionChanged;
  final VoidCallback onMapReady;
  final ErrorTileCallBack onTileError;
  final VoidCallback onToggle3D;
  final VoidCallback onOpenStylePicker;

  List<Marker> _buildMarkers() {
    final gapMarker = gpsGapMarker;
    final userPos = markerPosition;
    return <Marker>[
      if (showRoute)
        for (final segment in displaySegments)
          if (segment.length == 1)
            Marker(
              point: segment.single,
              width: 14,
              height: 14,
              alignment: Alignment.center,
              child: MapRouteObservationMarker(isVi: isVi),
            ),
      if (showRoute && displayRoute.length > 1)
        Marker(
          point: displayRoute.first,
          width: 24,
          height: 24,
          alignment: Alignment.center,
          child: MapStartAnchorMarker(isVi: isVi),
        ),
      if (showRoute && gapMarker != null && isValidMapLatLng(gapMarker))
        Marker(
          point: gapMarker,
          width: 24,
          height: 24,
          alignment: Alignment.center,
          child: MapGpsGapAnchorMarker(isVi: isVi),
        ),
      if (userPos != null)
        Marker(
          point: userPos,
          width: 48,
          height: 56,
          alignment: Alignment.bottomCenter,
          child: RepaintBoundary(
            child: MapUserAvatarMarker(
              avatarImage: avatarImage,
              initials: initials,
              headingDegrees: headingDegrees,
              tiltAnimation: enableTilt ? tiltAnimation : null,
              isVi: isVi,
            ),
          ),
        ),
    ];
  }

  Widget _buildTiltedMap() {
    final mapView = RepaintBoundary(
      child: FlutterMap(
        mapController: mapController,
        options: MapOptions(
          backgroundColor: backgroundColor,
          initialCenter: initialCenter,
          initialZoom: initialZoom,
          minZoom: kAetronMinMapZoom,
          maxZoom: kAetronMaxMapZoom,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
          onPositionChanged: onPositionChanged,
          onMapReady: onMapReady,
        ),
        children: <Widget>[
          if (showMapTiles)
            ...buildAetronMapTileLayers(
              activeMapType,
              isDark: isDark,
              errorTileCallback: onTileError,
            ),
          if (showRoute)
            RepaintBoundary(
              child: AetronRoutePolylineLayer(
                routePoints: routePoints,
                routeSegments: routeSegments,
                activityType: activityType,
                mapType: activeMapType,
                isDark: isDark,
                coreWidth: useLitePolyline ? 4.4 : 5.4,
                lite: useLitePolyline,
              ),
            ),
          MarkerLayer(markers: _buildMarkers()),
        ],
      ),
    );
    return ClipRect(
      child: AnimatedBuilder(
        animation: tiltAnimation,
        builder: (context, child) {
          final raw = tiltAnimation.value;
          final clamped = raw.isFinite
              ? raw.clamp(0.0, kAetronMaxTiltRadians).toDouble()
              : 0.0;
          final tilt = enableTilt ? clamped : 0.0;
          final ratio = (tilt / kAetronMaxTiltRadians)
              .clamp(0.0, 1.0)
              .toDouble();
          final scale = 1.0 + ratio * _kMaxTiltScaleBoost;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateX(tilt)
              ..scaleByDouble(scale, scale, 1.0, 1.0),
            child: child,
          );
        },
        child: mapView,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = topControlOffset.isFinite
        ? topControlOffset.clamp(0.0, 480.0).toDouble()
        : 72.0;
    final viewPad = MediaQuery.viewPaddingOf(context);
    final rawLeftPad = viewPad.left;
    final rawRightPad = viewPad.right;
    final safeLeft =
        KineticTokens.spaceSM + (rawLeftPad.isFinite ? rawLeftPad : 0.0);
    final safeRight =
        KineticTokens.spaceMD + (rawRightPad.isFinite ? rawRightPad : 0.0);
    final safeBottom =
        KineticTokens.spaceXS +
        (bottomAttributionOffset.isFinite
            ? bottomAttributionOffset.clamp(0.0, 480.0).toDouble()
            : 0.0);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final mapLayer = _buildTiltedMap();

    return LayoutBuilder(
      builder: (context, constraints) {
        final remaining = constraints.maxHeight.isFinite
            ? constraints.maxHeight - safeTop
            : 400.0;
        final horizontalOrbs =
            remaining < 200.0 || (textScale.isFinite && textScale >= 1.35);
        return Stack(
          children: <Widget>[
            mapLayer,
            if (showMapTiles)
              Positioned(
                left: safeLeft,
                bottom: safeBottom,
                child: MapAttributionBadge(isVi: isVi),
              ),
            if (showControls)
              Positioned(
                top: safeTop,
                right: safeRight,
                child: MapControlOrbs(
                  headingDegrees: headingDegrees,
                  enableTilt: enableTilt,
                  is3D: is3D,
                  selectedType: activeMapType,
                  isVi: isVi,
                  useHorizontalLayout: horizontalOrbs,
                  onToggle3D: onToggle3D,
                  onOpenStylePicker: onOpenStylePicker,
                ),
              ),
          ],
        );
      },
    );
  }
}
