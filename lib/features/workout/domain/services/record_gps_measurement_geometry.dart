import 'package:latlong2/latlong.dart';

/// Measurement history excludes supplementary display-only route points.
final class RecordGpsMeasurementGeometry {
  String? _session;
  bool _initialized = false;
  final _points = <LatLng>[];
  DateTime? _distanceCapture;
  DateTime? get distanceCapture => _distanceCapture;
  LatLng? _displayedPoint;
  LatLng? _lastSmoothedPoint;
  LatLng? get displayedPoint => _displayedPoint;
  LatLng? get lastSmoothedPoint => _lastSmoothedPoint;

  List<LatLng> forSession({
    required String? session,
    required List<LatLng> existingPoints,
    required LatLng? displayed,
    required LatLng? lastSmoothed,
    DateTime? capturedAt,
  }) {
    if (!_initialized || session != _session) {
      _initialized = true;
      _session = session;
      _points.clear();
      _points.addAll(
        existingPoints.skip(
          existingPoints.length > 2 ? existingPoints.length - 2 : 0,
        ),
      );
      _displayedPoint = displayed;
      _lastSmoothedPoint = lastSmoothed;
      _distanceCapture = capturedAt;
    }
    return _points;
  }

  void accept({
    required LatLng point,
    required LatLng displayed,
    required bool breakRoute,
    required bool appendSmoothed,
    DateTime? capturedAt,
    bool holdDistanceCapture = false,
  }) {
    if (breakRoute) _points.clear();
    _points.add(point);
    if (_points.length > 2) _points.removeAt(0);
    _displayedPoint = displayed;
    if (!holdDistanceCapture && capturedAt != null) {
      _distanceCapture = capturedAt;
    }
    if (_lastSmoothedPoint == null || breakRoute || appendSmoothed) {
      _lastSmoothedPoint = displayed;
    }
  }
}
