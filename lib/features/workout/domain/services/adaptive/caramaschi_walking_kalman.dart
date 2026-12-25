import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Causal pair of independent coordinate/velocity Kalman filters for outdoor
/// walking. Based on Caramaschi et al. (2024), Sensors 24(8):2632, section 3.3,
/// 1D Kalman: state [position, velocity], Q=[[36,12],[12,4]] and
/// R=(reported phone positional confidence interval)^2.
///
/// Aetron adaptations (NOT specified by the authors): WGS84-like local metre
/// projection with longitude unwrapping, an initial zero-velocity state with
/// P0=diag(accuracy^2, 4), and timestamp-dependent F=[[1,dt],[0,1]].
/// These must not be misrepresented as an original-author code port.
/// Source reference: https://doi.org/10.3390/s24082632 .
///
/// Caller owns validity gating, source epochs, long-gap resets, distance and
/// route-edge custody. The filter cannot create a distance contribution.
class CaramaschiWalkingKalman {
  static const double radiusMeters = 6378137.0;
  static const double _radians = math.pi / 180.0;
  _ScalarCoordinateVelocityFilter? _east, _north;
  LatLng? _origin;
  DateTime? _lastCapture;
  double? _lastLongitudeDegrees;

  void reset() {
    _east = _north = null;
    _origin = null;
    _lastCapture = null;
    _lastLongitudeDegrees = null;
  }

  LatLng? update({
    required LatLng position,
    required DateTime capturedAt,
    required double reportedAccuracyMeters,
  }) {
    if (!position.latitude.isFinite ||
        !position.longitude.isFinite ||
        position.latitude.abs() > 90 ||
        position.longitude.abs() > 180 ||
        !reportedAccuracyMeters.isFinite ||
        reportedAccuracyMeters <= 0 ||
        (_lastCapture != null && !capturedAt.isAfter(_lastCapture!))) {
      return null;
    }
    final observationVariance = reportedAccuracyMeters * reportedAccuracyMeters;
    if (!observationVariance.isFinite || observationVariance <= 0) {
      return null;
    }
    if (_origin == null ||
        math.cos(_origin!.latitude * _radians).abs() < 1e-8) {
      reset();
      _origin = position;
      _lastLongitudeDegrees = position.longitude;
      _lastCapture = capturedAt;
      _east = _ScalarCoordinateVelocityFilter(0, observationVariance);
      _north = _ScalarCoordinateVelocityFilter(0, observationVariance);
      return position;
    }

    final dt = capturedAt.difference(_lastCapture!).inMicroseconds / 1000000.0;
    if (!dt.isFinite || dt <= 0) return null;
    final origin = _origin!;
    final longitudeDifference =
        ((position.longitude - _lastLongitudeDegrees! + 540) % 360) - 180;
    final unwrapped = _lastLongitudeDegrees! + longitudeDifference;
    final lonDelta = unwrapped - origin.longitude;
    final latMeters =
        (position.latitude - origin.latitude) * _radians * radiusMeters;
    final lonMetres =
        lonDelta *
        _radians *
        radiusMeters *
        math.cos(origin.latitude * _radians);

    final variance = observationVariance;
    if (!variance.isFinite || !latMeters.isFinite || !lonMetres.isFinite) {
      return null;
    }
    final eastMetres = _east!.update(lonMetres, dt, variance);
    final northMetres = _north!.update(latMeters, dt, variance);
    if (!eastMetres.isFinite || !northMetres.isFinite) return null;

    _lastCapture = capturedAt;
    _lastLongitudeDegrees = unwrapped;
    final latitude = origin.latitude + northMetres / (radiusMeters * _radians);
    final longitude =
        origin.longitude +
        eastMetres /
            (radiusMeters * _radians * math.cos(origin.latitude * _radians));
    if (!latitude.isFinite || latitude.abs() > 90 || !longitude.isFinite) {
      return null;
    }
    // Rewrap the coordinate to the ordinary [-180,180] GPS representation.
    return LatLng(latitude, ((longitude + 180) % 360 + 360) % 360 - 180);
  }
}

class _ScalarCoordinateVelocityFilter {
  _ScalarCoordinateVelocityFilter(this.position, double positionVariance)
    : p00 = positionVariance;

  double position;
  double velocity = 0;
  double p00;
  double p01 = 0;
  double p11 = 4;

  double update(
    double observedPosition,
    double dt,
    double observationVariance,
  ) {
    // Process standard deviations 6 m and 2 m/s, as in the study's Eq. (8).
    const qPosition = 36.0, qCross = 12.0, qVelocity = 4.0;
    final predictedPosition = position + dt * velocity;
    final pp00 = p00 + 2 * dt * p01 + dt * dt * p11 + qPosition;
    final pp01 = p01 + dt * p11 + qCross;
    final pp11 = p11 + qVelocity;
    final innovationVariance = pp00 + observationVariance;
    final gainPosition = pp00 / innovationVariance;
    final gainVelocity = pp01 / innovationVariance;
    final residual = observedPosition - predictedPosition;
    position = predictedPosition + gainPosition * residual;
    velocity += gainVelocity * residual;
    p00 = (1 - gainPosition) * pp00;
    p01 = (1 - gainPosition) * pp01;
    p11 = pp11 - gainVelocity * pp01;
    return position;
  }
}
