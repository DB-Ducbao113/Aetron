import 'dart:async';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_geo_math.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

const LatLng kAetronDefaultMapCenter = LatLng(10.7769, 106.7009);
const double kAetronMinMapZoom = 4.0;
const double kAetronMaxMapZoom = 22.0;
const double kAetronMaxTiltRadians = 0.44;
const double _kFallbackTrackingZoom = 17.8;
const double _kDefaultVerticalOffsetPx = 72.0;
const Duration _kTiltDuration = Duration(milliseconds: 400);

class TrackingMapTiltController {
  TrackingMapTiltController({
    required TickerProvider vsync,
    required bool initiallyEnabled,
  }) : is3DMode = initiallyEnabled,
       _controller = AnimationController(
         vsync: vsync,
         duration: _kTiltDuration,
       ) {
    animation = _tiltTween.animate(_controller);
    if (is3DMode) {
      _controller.value = 1.0;
    }
  }

  static final Animatable<double> _tiltTween = Tween<double>(
    begin: 0.0,
    end: kAetronMaxTiltRadians,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  final AnimationController _controller;
  late final Animation<double> animation;
  bool is3DMode;

  void syncReduceMotion(bool reduceMotion) {
    _controller.duration = reduceMotion ? Duration.zero : _kTiltDuration;
    if (reduceMotion && _controller.isAnimating) {
      _controller.value = is3DMode ? 1.0 : 0.0;
    }
  }

  void toggle({required bool reduceMotion}) {
    is3DMode = !is3DMode;
    if (reduceMotion) {
      _controller.value = is3DMode ? 1.0 : 0.0;
      return;
    }
    unawaited(is3DMode ? _controller.forward() : _controller.reverse());
  }

  void dispose() {
    _controller.dispose();
  }
}

class TrackingMapCameraCoordinator {
  DateTime? _lastCameraMove;
  bool _initialCameraSet = false;
  bool _userAdjustedZoom = false;

  static Duration get _cameraThrottle => kDebugLocationMode
      ? const Duration(milliseconds: 120)
      : const Duration(milliseconds: 160);

  double _verticalOffset(bool isSplitHorizontal) =>
      isSplitHorizontal ? 0.0 : _kDefaultVerticalOffsetPx;

  double _sanitizeZoom(
    double zoom, [
    double fallback = _kFallbackTrackingZoom,
  ]) => resolveSafeMapZoom(
    zoom,
    minZoom: kAetronMinMapZoom,
    maxZoom: kAetronMaxMapZoom,
    fallback: fallback,
  );

  double _readSafeZoom(MapController controller, double safeRecommended) {
    try {
      return _sanitizeZoom(controller.camera.zoom, safeRecommended);
    } on StateError {
      return safeRecommended;
    }
  }

  bool _tryMove(
    MapController controller,
    LatLng target,
    double zoom,
    bool isSplitHorizontal,
  ) {
    final safeZoom = _sanitizeZoom(zoom);
    final camTarget = computeVisualCameraTarget(
      target,
      safeZoom,
      verticalOffsetPx: _verticalOffset(isSplitHorizontal),
      fallbackCenter: kAetronDefaultMapCenter,
    );
    try {
      controller.move(camTarget, safeZoom);
      return true;
    } on StateError {
      return false;
    }
  }

  LatLng? validTarget(LatLng? current, LatLng? initial) {
    if (isValidMapLatLng(current)) {
      return current;
    }
    if (isValidMapLatLng(initial)) {
      return initial;
    }
    return null;
  }

  double recommendedZoom({
    required String activityType,
    required List<LatLng> routePoints,
    required bool isGpsSignalWeak,
  }) {
    final normalized = activityType.toLowerCase();
    final isWalking = normalized == 'walking';
    final isCycling = normalized == 'cycling';
    final isCompactSpan = isCompactMapRouteSpan(routePoints);
    if (isGpsSignalWeak || (isWalking && isCompactSpan)) {
      return 19.4;
    }
    if (isWalking) {
      return 18.6;
    }
    if (isCycling) {
      return 16.6;
    }
    return isCompactSpan ? 18.4 : _kFallbackTrackingZoom;
  }

  LatLng resolveInitialCenter({
    required LatLng? currentLocation,
    required LatLng? initialPosition,
    required List<LatLng> displayRoute,
    required double initialZoom,
    required bool isSplitHorizontal,
  }) {
    final target = validTarget(currentLocation, initialPosition);
    final rawCenter = target ?? _routeFallback(displayRoute);
    return computeVisualCameraTarget(
      rawCenter,
      _sanitizeZoom(initialZoom),
      verticalOffsetPx: _verticalOffset(isSplitHorizontal),
      fallbackCenter: kAetronDefaultMapCenter,
    );
  }

  LatLng _routeFallback(List<LatLng> displayRoute) {
    if (displayRoute.isNotEmpty) {
      return displayRoute.last;
    }
    return kAetronDefaultMapCenter;
  }

  int? handlePositionUpdate({
    required MapCamera camera,
    required bool hasGesture,
    required double recommendedZoom,
    required int? currentBucket,
  }) {
    final rawZoom = camera.zoom;
    if (!rawZoom.isFinite) {
      return null;
    }
    final safeRecommended = _sanitizeZoom(recommendedZoom);
    if (hasGesture && (rawZoom - safeRecommended).abs() > 0.25) {
      _userAdjustedZoom = true;
    }
    final nextBucket = rawZoom.round();
    return nextBucket != currentBucket ? nextBucket : null;
  }

  void handleMapReady({
    required MapController controller,
    required LatLng? target,
    required double recommended,
    required bool isSplitHorizontal,
  }) {
    if (_initialCameraSet || target == null) {
      return;
    }
    recenter(
      controller: controller,
      target: target,
      recommended: recommended,
      isSplitHorizontal: isSplitHorizontal,
      force: true,
    );
  }

  void syncOnUpdate({
    required MapController controller,
    required LatLng? currentLocation,
    required LatLng? initialPosition,
    required LatLng? oldCurrentLocation,
    required LatLng? oldInitialPosition,
    required bool recenterRequested,
    required bool followUser,
    required bool signalChanged,
    required double recommended,
    required bool isSplitHorizontal,
  }) {
    final target = validTarget(currentLocation, initialPosition);
    final prevTarget = validTarget(oldCurrentLocation, oldInitialPosition);
    final safeRecommended = _sanitizeZoom(recommended);
    if ((!_initialCameraSet && target != null) || recenterRequested) {
      if (recenterRequested) {
        _userAdjustedZoom = false;
      }
      recenter(
        controller: controller,
        target: target,
        recommended: safeRecommended,
        isSplitHorizontal: isSplitHorizontal,
        force: true,
      );
      return;
    }
    if (!followUser ||
        target == null ||
        (target == prevTarget && !signalChanged)) {
      return;
    }
    final now = DateTime.now();
    final last = _lastCameraMove;
    if (!signalChanged &&
        last != null &&
        now.difference(last) < _cameraThrottle) {
      return;
    }
    final currentZoom = _readSafeZoom(controller, safeRecommended);
    final blended = currentZoom + (safeRecommended - currentZoom) * 0.35;
    final desiredZoom = _userAdjustedZoom
        ? currentZoom
        : _sanitizeZoom(blended, safeRecommended);
    if (_tryMove(controller, target, desiredZoom, isSplitHorizontal)) {
      _lastCameraMove = now;
      _initialCameraSet = true;
    }
  }

  void recenter({
    required MapController controller,
    required LatLng? target,
    required double recommended,
    required bool isSplitHorizontal,
    bool force = false,
  }) {
    if (target == null) {
      return;
    }
    final now = DateTime.now();
    final last = _lastCameraMove;
    if (!force && last != null && now.difference(last) < _cameraThrottle) {
      return;
    }
    final safeRecommended = _sanitizeZoom(recommended);
    final currentZoom = _readSafeZoom(controller, safeRecommended);
    final zoom = (!_userAdjustedZoom || currentZoom < 14.0)
        ? safeRecommended
        : currentZoom;
    if (_tryMove(controller, target, zoom, isSplitHorizontal)) {
      _lastCameraMove = now;
      _initialCameraSet = true;
    }
  }
}
