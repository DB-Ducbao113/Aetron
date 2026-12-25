import 'dart:async';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_camera_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_canvas_view.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_route_cache.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_style_picker_sheet.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart' show Brightness, Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

export 'map/map_route_polyline_layer.dart'
    show AetronRoutePolylineLayer, routePolylineMayBeVisible;
export 'map/map_route_polylines.dart' show buildAetronRoutePolylines;
export 'map/map_style_picker_sheet.dart' show showAetronMapStylePicker;
export 'map/map_tile_layers.dart' show buildAetronMapTileLayers;
export 'map/map_type_provider.dart'
    show
        AetronMapTypeBuilder,
        AppMapType,
        AppMapTypeNotifier,
        appMapTypeProvider,
        hasAetronProviderScope,
        kAetronMapTypePrefKey;

class TrackingMapWidget extends StatefulWidget {
  const TrackingMapWidget({
    super.key,
    required this.routePoints,
    this.routeSegments = const <List<LatLng>>[],
    required this.activityType,
    this.initialPosition,
    this.currentLocation,
    this.gpsGapMarker,
    this.gpsGapSegments = const <GpsGapSegment>[],
    this.isGpsSignalWeak = false,
    this.headingDegrees,
    this.mapController,
    this.onMapRotationChanged,
    this.followUser = true,
    this.recenterRequestId = 0,
    this.showRoute = true,
    this.onUserGesturePan,
    this.onTileErrorChanged,
    this.avatarImage,
    this.initials = 'A',
    this.currentLang = AppLanguage.vi,
    this.overlayBuilder,
    this.topControlOffset = 72,
    this.bottomAttributionOffset = 0.0,
    this.showControls = true,
    this.enableTilt = true,
    this.showMapTiles = true,
  });

  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final String activityType;
  final LatLng? initialPosition;
  final LatLng? currentLocation;
  // Legacy caller metadata; gap locations never become map markers.
  final LatLng? gpsGapMarker;
  final List<GpsGapSegment> gpsGapSegments;
  final bool isGpsSignalWeak;
  final double? headingDegrees;
  final MapController? mapController;
  final ValueChanged<double>? onMapRotationChanged;
  final bool followUser;
  final int recenterRequestId;
  final bool showRoute;
  final VoidCallback? onUserGesturePan;
  final ValueChanged<bool>? onTileErrorChanged;
  final ImageProvider? avatarImage;
  final String initials;
  final AppLanguage currentLang;
  final TrackingMapOverlayBuilder? overlayBuilder;
  final double topControlOffset;
  final double bottomAttributionOffset;
  final bool showControls;
  final bool enableTilt;
  final bool showMapTiles;

  @override
  State<TrackingMapWidget> createState() => _TrackingMapWidgetState();
}

class _TrackingMapWidgetState extends State<TrackingMapWidget>
    with SingleTickerProviderStateMixin {
  late final MapController _mapController;
  late final TrackingMapTiltController _tilt;
  final MapRouteCache _routeCache = MapRouteCache();
  final TrackingMapCameraCoordinator _camera = TrackingMapCameraCoordinator();

  bool _checkedLocalPrefs = false;
  bool _hasExplicitSelection = false;
  bool _hasTileError = false;
  bool _isSplitHorizontal = false;
  AppMapType _fallbackMapType = AppMapType.satellite;
  int? _zoomBucket;
  double _mapRotationDegrees = 0;

  double _recommendedZoom() => _camera.recommendedZoom(
    activityType: widget.activityType,
    routePoints: widget.routePoints,
    isGpsSignalWeak: widget.isGpsSignalWeak,
  );

  @override
  void initState() {
    super.initState();
    _mapController = widget.mapController ?? MapController();
    _tilt = TrackingMapTiltController(
      vsync: this,
      initiallyEnabled: widget.enableTilt,
    );
    _syncDisplayRoute();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isSplitHorizontal = KineticAdaptiveLayout.of(context).isSplitHorizontal;
    _tilt.syncReduceMotion(NativeLiquidGlass.reduceMotionOf(context));
    if (!_checkedLocalPrefs) {
      _checkedLocalPrefs = true;
      if (!hasAetronProviderScope(context)) {
        unawaited(_loadSavedPreferences());
      }
    }
  }

  Future<void> _loadSavedPreferences() async {
    final saved = await readSavedAetronMapType();
    if (saved != null && mounted && !_hasExplicitSelection) {
      setState(() => _fallbackMapType = saved);
    }
  }

  @override
  void dispose() {
    if (widget.mapController == null) _mapController.dispose();
    _tilt.dispose();
    super.dispose();
  }

  void _toggle3DMode() {
    HapticFeedback.mediumImpact();
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    setState(() => _tilt.toggle(reduceMotion: reduceMotion));
  }

  void _openMapStylePicker(AppMapType activeMapType) {
    unawaited(
      showAetronMapStylePicker(
        context: context,
        currentType: activeMapType,
        currentLang: widget.currentLang,
        onFallbackSelect: (type) {
          _hasExplicitSelection = true;
          if (mounted) {
            setState(() => _fallbackMapType = type);
          }
          unawaited(persistAetronMapType(type));
        },
      ),
    );
  }

  void _handleTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    if (kDebugMode) {
      debugPrint('Map tile load error: ${error.runtimeType}');
    }
    if (_hasTileError) {
      return;
    }
    _hasTileError = true;
    widget.onTileErrorChanged?.call(true);
  }

  void _handleMapReady() {
    if (!mounted) {
      return;
    }
    _camera.handleMapReady(
      controller: _mapController,
      target: _camera.validTarget(
        widget.currentLocation,
        widget.initialPosition,
      ),
      recommended: _recommendedZoom(),
      isSplitHorizontal: _isSplitHorizontal,
    );
  }

  void _syncDisplayRoute() {
    _routeCache.refreshIfChanged(
      showRoute: widget.showRoute,
      rawPoints: widget.routePoints,
      rawSegments: widget.routeSegments,
      activityType: widget.activityType,
      zoomBucket: _zoomBucket ?? _recommendedZoom().round(),
    );
  }

  @override
  void didUpdateWidget(TrackingMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncDisplayRoute();
    _camera.syncOnUpdate(
      controller: _mapController,
      currentLocation: widget.currentLocation,
      initialPosition: widget.initialPosition,
      oldCurrentLocation: oldWidget.currentLocation,
      oldInitialPosition: oldWidget.initialPosition,
      recenterRequested:
          widget.recenterRequestId != oldWidget.recenterRequestId,
      followUser: widget.followUser,
      signalChanged: widget.isGpsSignalWeak != oldWidget.isGpsSignalWeak,
      recommended: _recommendedZoom(),
      isSplitHorizontal: _isSplitHorizontal,
    );
  }

  void _handlePositionChanged(MapCamera camera, bool hasGesture) {
    if (!mounted) {
      return;
    }
    final nextBucket = _camera.handlePositionUpdate(
      camera: camera,
      hasGesture: hasGesture,
      recommendedZoom: _recommendedZoom(),
      currentBucket: _zoomBucket,
    );
    final rotation = camera.rotation;
    final rotationChanged =
        rotation.isFinite && rotation != _mapRotationDegrees;
    if (nextBucket != null || rotationChanged) {
      setState(() {
        if (rotationChanged) _mapRotationDegrees = rotation;
        if (nextBucket != null) {
          _zoomBucket = nextBucket;
          _syncDisplayRoute();
        }
      });
    }
    if (rotationChanged) widget.onMapRotationChanged?.call(rotation);
    if (hasGesture) {
      widget.onUserGesturePan?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final initialZoom = _recommendedZoom();
    final initialCenter = _camera.resolveInitialCenter(
      currentLocation: widget.currentLocation,
      initialPosition: widget.initialPosition,
      displayRoute: _routeCache.displayRoute,
      initialZoom: initialZoom,
      isSplitHorizontal: _isSplitHorizontal,
    );
    final useLite =
        widget.routePoints.length > (kDebugLocationMode ? 250 : 700);
    final markerPos = _camera.validTarget(
      widget.currentLocation,
      widget.initialPosition,
    );
    return AetronMapTypeBuilder(
      fallbackType: _fallbackMapType,
      builder: (context, activeMapType) {
        return TrackingMapCanvasView(
          overlayBuilder: widget.overlayBuilder,
          mapController: _mapController,
          mapRotationDegrees: _mapRotationDegrees,
          onResetNorth: () => _mapController.rotate(0),
          backgroundColor: colors.surface2,
          initialCenter: initialCenter,
          initialZoom: initialZoom,
          activeMapType: activeMapType,
          isDark: isDark,
          isVi: widget.currentLang == AppLanguage.vi,
          is3D: _tilt.is3DMode,
          showControls: widget.showControls,
          topControlOffset: widget.topControlOffset,
          bottomAttributionOffset: widget.bottomAttributionOffset,
          showMapTiles: widget.showMapTiles,
          showRoute: widget.showRoute,
          enableTilt: widget.enableTilt,
          tiltAnimation: _tilt.animation,
          displayRoute: _routeCache.displayRoute,
          routePoints: widget.routePoints,
          routeSegments: widget.routeSegments,
          activityType: widget.activityType,
          useLitePolyline: useLite,
          headingDegrees:
              widget.headingDegrees?.isFinite == true &&
                  widget.headingDegrees! >= 0
              ? widget.headingDegrees! % 360
              : null,
          markerPosition: markerPos,
          avatarImage: widget.avatarImage,
          initials: widget.initials,
          onPositionChanged: _handlePositionChanged,
          onMapReady: _handleMapReady,
          onTileError: _handleTileError,
          onToggle3D: _toggle3DMode,
          onOpenStylePicker: () => _openMapStylePicker(activeMapType),
        );
      },
    );
  }
}
