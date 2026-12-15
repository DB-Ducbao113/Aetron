import 'package:latlong2/latlong.dart';

import '../trajectory_preprocessing/kinematic_limits.dart';

/// Source evidence only; admitted travel never grants retrospective metres.
final class AdmittedGpsTravelEvidence {
  AdmittedGpsTravelEvidence({required String activityType})
    : _limits = KinematicLimits.forActivity(activityType);

  // Existing stationary/unresolved-edge speed boundary in WorkoutTrackingEngine.
  static const _stationarySpeedMs = .3;
  static const _distance = Distance(roundResult: false);
  final KinematicLimits _limits;
  DateTime? _since;
  LatLng? _origin;
  double _progressMeters = 0;

  DateTime? _lastCapture;
  LatLng? _lastPoint;
  bool sustained = false;
  bool currentMovingFix = false;
  bool get building => _since != null;

  bool confirmedAt(DateTime now, Duration dwell) {
    final last = _lastCapture;
    return sustained &&
        last != null &&
        !now.isBefore(last) &&
        now.difference(last) <= dwell;
  }

  void reset() {
    _since = _lastCapture = null;
    _origin = null;
    _progressMeters = 0;
    _lastPoint = null;
    sustained = false;
    currentMovingFix = false;
  }

  void observe({
    required DateTime capturedAt,
    required Duration dwell,
    required bool valid,
    required LatLng? point,
    required double? accuracyMeters,
    required double? speedMs,
    required double? speedAccuracyMs,
  }) {
    currentMovingFix = false;
    final previous = _lastCapture;
    if (previous != null && capturedAt.difference(previous) > dwell) reset();
    // Rejections cannot refresh evidence; a brief interruption need not erase
    // an established lock before its existing freshness budget expires.
    if (!valid) {
      if (!sustained) reset();
      return;
    }
    if (point == null ||
        !point.latitude.isFinite ||
        !point.longitude.isFinite ||
        point.latitude.abs() > 90 ||
        point.longitude.abs() > 180 ||
        accuracyMeters == null ||
        !accuracyMeters.isFinite ||
        accuracyMeters <= 0 ||
        accuracyMeters > _limits.maxAccuracyMeters ||
        speedMs == null ||
        !speedMs.isFinite ||
        speedMs > _limits.maxSpeedMs ||
        speedAccuracyMs == null ||
        !speedAccuracyMs.isFinite ||
        speedAccuracyMs <= 0) {
      reset();
      return;
    }
    // Only compare reliable fixes. An ambiguous speed cannot refresh
    // evidence or destroy progress across a brief interruption.
    if (speedMs <= _stationarySpeedMs || speedMs <= speedAccuracyMs) return;
    final previousCapture = _lastCapture;
    final previousPoint = _lastPoint;
    if (previousCapture != null && previousPoint != null) {
      final elapsed = capturedAt.difference(previousCapture);
      final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      final geometricSpeed = seconds > 0
          ? _distance.as(LengthUnit.Meter, previousPoint, point) / seconds
          : double.infinity;
      if (elapsed > dwell ||
          geometricSpeed <= _stationarySpeedMs ||
          geometricSpeed > _limits.maxSpeedMs) {
        reset();
        return;
      }
    }
    _lastCapture = capturedAt;
    _lastPoint = point;
    currentMovingFix = previousCapture != null && previousPoint != null;
    _since ??= capturedAt;
    _origin ??= point;
    final progress = _distance.as(LengthUnit.Meter, _origin!, point);
    if (progress > _progressMeters) _progressMeters = progress;
    final span = capturedAt.difference(_since!);
    if (span < dwell) return;

    // A turn can return near its anchor; retain the largest admitted
    // displacement within this dwell, never summed jitter.
    final seconds = span.inMicroseconds / Duration.microsecondsPerSecond;
    sustained = _progressMeters > _stationarySpeedMs * seconds;
    // Renew progress over each dwell; an old journey cannot license new drift.
    _since = capturedAt;
    _origin = point;
    _progressMeters = 0;
  }
}
