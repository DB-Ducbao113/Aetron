import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/one_euro_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/selected_outdoor_filters.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/innovation_adaptive_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_filter_algorithm.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/kalman/tracelet_position_kalman.dart';
import 'package:latlong2/latlong.dart';

/// Historical filters for explicit comparison; not the selected EKF/P02 path.
class GpsReferenceComparators {
  final _walking = CaramaschiWalkingFilter();
  final _running = AdaptiveIirRunningSpeed();
  final _traceletCv = TraceletPositionKalman();
  late final _cartesian = InnovationAdaptiveKalmanFilter(
    enableIae: false,
    enableIgg3: false,
  );
  final _oneEuro = OneEuroGpsFilter(aetronOneEuroParameters);

  static final _origin = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  DateTime _oneEuroTime = _origin;
  DateTime _cartesianTime = _origin;
  int _traceletTimestampMs = 0;
  bool _oneEuroAnchored = false;

  double? get runningSpeed => _running.speed;

  void anchorRunningSpeed(double observation) => _running.anchor(observation);

  double? runningDistance({
    required GpsFilterAlgorithm algorithm,
    required bool resetAnchor,
    required double gpsGapDurationSec,
    required double speedMs,
    required double timeDeltaSec,
  }) =>
      algorithm == GpsFilterAlgorithm.adaptiveIirSpeed &&
          !resetAnchor &&
          gpsGapDurationSec == 0
      ? _running.update(speedMs, timeDeltaSec)
      : null;

  /// True means the comparator reset is complete; no EKF reset is needed.
  bool reset(GpsFilterAlgorithm algorithm) {
    _walking.reset();
    _running.reset();
    if (algorithm == GpsFilterAlgorithm.oneEuro) {
      _oneEuro.reset();
      _oneEuroTime = _origin;
      _oneEuroAnchored = false;
      return true;
    }
    if (algorithm == GpsFilterAlgorithm.traceletCv) {
      _traceletCv.reset();
      _traceletTimestampMs = 0;
      return true;
    }
    if (algorithm == GpsFilterAlgorithm.cartesianCv) {
      _cartesian.reset();
      _cartesianTime = _origin;
      return true;
    }
    return false;
  }

  void seedAnchor({
    required GpsFilterAlgorithm algorithm,
    required LatLng point,
    required double accuracyMeters,
    required double speedMs,
  }) {
    switch (algorithm) {
      case GpsFilterAlgorithm.caramaschi1d:
        _walking.update(point, accuracyMeters, 0);
      case GpsFilterAlgorithm.adaptiveIirSpeed:
      case GpsFilterAlgorithm.bicycleCausal:
        _running.anchor(speedMs);
      case GpsFilterAlgorithm.oneEuro:
        _oneEuro.update(point, _oneEuroTime);
        _oneEuroAnchored = true;
      case GpsFilterAlgorithm.traceletCv:
        _traceletCv.update(
          point: point,
          accuracyMeters: accuracyMeters,
          timestampMs: _traceletTimestampMs,
        );
      case GpsFilterAlgorithm.cartesianCv:
        _cartesian.update(
          point: point,
          timestamp: _cartesianTime,
          accuracyMeters: accuracyMeters,
        );
      case GpsFilterAlgorithm.ekf4State:
      case GpsFilterAlgorithm.fixedAlpha:
      case GpsFilterAlgorithm.acceptedGnss:
        break;
    }
  }

  ({LatLng point, bool isMeasurementApplied}) smooth({
    required GpsFilterAlgorithm algorithm,
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng? previousSmoothedPoint,
    required GpsConfidence confidence,
    required bool isStationary,
    required double acceptedDelta,
    required double accuracyMeters,
    required double speedMs,
    required double timeDeltaSec,
    required double gpsGapDurationSec,
    required bool resetAnchor,
    required bool researchMotion,
    required double stationaryFreezeMeters,
    required double gpsGapThresholdSec,
  }) {
    if (algorithm == GpsFilterAlgorithm.caramaschi1d) {
      if (resetAnchor ||
          previousSmoothedPoint == null ||
          gpsGapDurationSec > 0) {
        _walking.reset();
      }
      if (!_walking.isInitialized &&
          previousSmoothedPoint != null &&
          previousAcceptedPoint != null &&
          !resetAnchor &&
          gpsGapDurationSec == 0) {
        _walking.update(previousAcceptedPoint, accuracyMeters, 0);
      }
      return (
        point: _walking.update(acceptedPoint, accuracyMeters, timeDeltaSec),
        isMeasurementApplied: true,
      );
    }
    if (algorithm == GpsFilterAlgorithm.adaptiveIirSpeed ||
        algorithm == GpsFilterAlgorithm.bicycleCausal) {
      if (resetAnchor || gpsGapDurationSec > 0) _running.anchor(speedMs);
      return (point: acceptedPoint, isMeasurementApplied: true);
    }
    if (resetAnchor ||
        previousSmoothedPoint == null ||
        gpsGapDurationSec > gpsGapThresholdSec) {
      reset(algorithm);
      seedAnchor(
        algorithm: algorithm,
        point: acceptedPoint,
        accuracyMeters: accuracyMeters,
        speedMs: speedMs,
      );
      return (point: acceptedPoint, isMeasurementApplied: true);
    }
    if (algorithm == GpsFilterAlgorithm.oneEuro) {
      if (!timeDeltaSec.isFinite || timeDeltaSec <= 0) {
        return (point: previousSmoothedPoint, isMeasurementApplied: true);
      }
      if (!_oneEuroAnchored) {
        _oneEuro.update(
          previousAcceptedPoint ?? previousSmoothedPoint,
          _oneEuroTime,
        );
        _oneEuroAnchored = true;
      }
      _oneEuroTime = _oneEuroTime.add(
        Duration(microseconds: (timeDeltaSec * 1e6).round()),
      );
      return (
        point:
            _oneEuro.update(acceptedPoint, _oneEuroTime) ??
            previousSmoothedPoint,
        isMeasurementApplied: true,
      );
    }
    if (algorithm == GpsFilterAlgorithm.traceletCv) {
      _traceletTimestampMs += (timeDeltaSec * 1000).round();
      return (
        point: _traceletCv.update(
          point: acceptedPoint,
          accuracyMeters: accuracyMeters,
          timestampMs: _traceletTimestampMs,
        ),
        isMeasurementApplied: true,
      );
    }

    final freezeMarker = isStationary && acceptedDelta < stationaryFreezeMeters;
    if (freezeMarker && !researchMotion) {
      return (point: previousSmoothedPoint, isMeasurementApplied: true);
    }
    if (algorithm == GpsFilterAlgorithm.acceptedGnss) {
      return (
        point: freezeMarker ? previousSmoothedPoint : acceptedPoint,
        isMeasurementApplied: true,
      );
    }
    if (algorithm == GpsFilterAlgorithm.cartesianCv) {
      _cartesianTime = _cartesianTime.add(
        Duration(microseconds: (timeDeltaSec * 1e6).round()),
      );
      final estimate = _cartesian.update(
        point: acceptedPoint,
        timestamp: _cartesianTime,
        accuracyMeters: accuracyMeters,
      );
      return (
        point: freezeMarker ? previousSmoothedPoint : estimate.position,
        isMeasurementApplied: true,
      );
    }
    if (algorithm == GpsFilterAlgorithm.fixedAlpha) {
      return (
        point: _smoothFixedAlpha(
          acceptedPoint: acceptedPoint,
          previousAcceptedPoint: previousAcceptedPoint,
          previousSmoothedPoint: previousSmoothedPoint,
          confidence: confidence,
          acceptedDelta: acceptedDelta,
        ),
        isMeasurementApplied: true,
      );
    }
    throw StateError('EKF is not a research comparator');
  }

  LatLng _smoothFixedAlpha({
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng previousSmoothedPoint,
    required GpsConfidence confidence,
    required double acceptedDelta,
  }) {
    var alpha = switch (confidence) {
      GpsConfidence.high => 0.72,
      GpsConfidence.medium => 0.52,
      GpsConfidence.low => 0.34,
    };
    if (previousAcceptedPoint != null) {
      final a = _bearing(previousAcceptedPoint, acceptedPoint);
      final b = _bearing(previousSmoothedPoint, acceptedPoint);
      final delta = (a - b).abs();
      final turnDelta = delta > 180 ? 360 - delta : delta;
      if (turnDelta > 28.0 && acceptedDelta > 4.0) {
        alpha = math.max(alpha, 0.82);
      }
    }
    return LatLng(
      previousSmoothedPoint.latitude * (1 - alpha) +
          acceptedPoint.latitude * alpha,
      previousSmoothedPoint.longitude * (1 - alpha) +
          acceptedPoint.longitude * alpha,
    );
  }

  double _bearing(LatLng from, LatLng to) {
    final lat1 = from.latitude * math.pi / 180.0;
    final lat2 = to.latitude * math.pi / 180.0;
    final dLng = (to.longitude - from.longitude) * math.pi / 180.0;
    final y = math.sin(dLng) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    return (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
  }
}
