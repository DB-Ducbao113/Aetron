import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Faithful Dart translation of Tracelet's causal four-state GPS Kalman filter.
///
/// Upstream: https://github.com/Ikolvi/Tracelet/blob/
/// 0f39237096d7528a09a75f20a54e1983d6dd8a07/
/// sdk/rust-core/core/src/algorithms/kalman.rs (Apache-2.0).
///
/// State is [east, north, eastVelocity, northVelocity] in metres and m/s.
/// P0(position) = accuracy^2, P0(velocity) = 100, Q acceleration sd = 3 m/s²,
/// R = max(accuracy, 1)^2. Constants, projection and covariance update preserve
/// the referenced implementation. The generic Kalman equations originate with
/// Kalman (1960), DOI 10.1115/1.3662552; the upstream noise configuration is
/// a software reference, not a peer-reviewed GPS-accuracy result.
class TraceletPositionKalman {
  static const double processNoise = 3.0;
  static const double metersPerDegree = 111320.0;

  List<double> _p = List<double>.filled(16, 0);
  double _x = 0;
  double _y = 0;
  double _vx = 0;
  double _vy = 0;
  double _originLatitude = 0;
  double _originLongitude = 0;
  double _metersPerDegreeLongitude = metersPerDegree;
  int _lastTimestampMs = 0;
  bool _initialized = false;

  bool get isInitialized => _initialized;
  double get estimatedSpeedMs => math.sqrt(_vx * _vx + _vy * _vy);

  void reset() {
    _initialized = false;
    _lastTimestampMs = 0;
    _x = _y = _vx = _vy = 0;
    _p = List<double>.filled(16, 0);
  }

  /// Only validated, finite location fixes with positive accuracy may enter.
  /// Repeated or out-of-order timestamps hold the current estimate.
  LatLng update({
    required LatLng point,
    required double accuracyMeters,
    required int timestampMs,
  }) {
    if (!point.latitude.isFinite ||
        !point.longitude.isFinite ||
        point.latitude.abs() > 90 ||
        point.longitude.abs() > 180 ||
        !accuracyMeters.isFinite ||
        accuracyMeters <= 0) {
      throw ArgumentError('GPS fix and horizontal accuracy must be valid');
    }

    final accuracy = math.max(accuracyMeters, 1.0);
    if (!_initialized) {
      _originLatitude = point.latitude;
      _originLongitude = point.longitude;
      _metersPerDegreeLongitude =
          metersPerDegree * math.cos(point.latitude * math.pi / 180.0);
      _lastTimestampMs = timestampMs;
      _initialized = true;
      _p[0] = accuracy * accuracy;
      _p[5] = accuracy * accuracy;
      _p[10] = 100.0;
      _p[15] = 100.0;
      return point;
    }

    final dt = (timestampMs - _lastTimestampMs) / 1000.0;
    if (dt <= 0) return _toLatLng();
    _lastTimestampMs = timestampMs;

    _predict(dt);
    _update(
      (point.longitude - _originLongitude) * _metersPerDegreeLongitude,
      (point.latitude - _originLatitude) * metersPerDegree,
      accuracy,
    );
    return _toLatLng();
  }

  void _predict(double dt) {
    _x += _vx * dt;
    _y += _vy * dt;

    final q = processNoise * processNoise;
    final dt2 = dt * dt;
    final dt3 = dt2 * dt / 2.0;
    final dt4 = dt2 * dt2 / 4.0;
    final t = List<double>.from(_p);

    _p[0] = t[0] + dt * (t[2] + t[8]) + dt2 * t[10] + q * dt4;
    _p[1] = t[1] + dt * (t[3] + t[9]) + dt2 * t[11];
    _p[2] = t[2] + dt * t[10] + q * dt3;
    _p[3] = t[3] + dt * t[11];
    _p[4] = t[4] + dt * (t[6] + t[12]) + dt2 * t[14];
    _p[5] = t[5] + dt * (t[7] + t[13]) + dt2 * t[15] + q * dt4;
    _p[6] = t[6] + dt * t[14];
    _p[7] = t[7] + dt * t[15] + q * dt3;
    _p[8] = t[8] + dt * t[10] + q * dt3;
    _p[9] = t[9] + dt * t[11];
    _p[10] = t[10] + q * dt2;
    _p[11] = t[11];
    _p[12] = t[12] + dt * t[14];
    _p[13] = t[13] + dt * t[15] + q * dt3;
    _p[14] = t[14];
    _p[15] = t[15] + q * dt2;
  }

  void _update(double mx, double my, double accuracy) {
    final r = accuracy * accuracy;
    final dx = mx - _x;
    final dy = my - _y;
    final s00 = _p[0] + r;
    final s01 = _p[1];
    final s10 = _p[4];
    final s11 = _p[5] + r;
    final det = s00 * s11 - s01 * s10;
    if (det == 0) return;

    final si00 = s11 / det;
    final si01 = -s01 / det;
    final si10 = -s10 / det;
    final si11 = s00 / det;
    final k00 = _p[0] * si00 + _p[1] * si10;
    final k01 = _p[0] * si01 + _p[1] * si11;
    final k10 = _p[4] * si00 + _p[5] * si10;
    final k11 = _p[4] * si01 + _p[5] * si11;
    final k20 = _p[8] * si00 + _p[9] * si10;
    final k21 = _p[8] * si01 + _p[9] * si11;
    final k30 = _p[12] * si00 + _p[13] * si10;
    final k31 = _p[12] * si01 + _p[13] * si11;

    _x += k00 * dx + k01 * dy;
    _y += k10 * dx + k11 * dy;
    _vx += k20 * dx + k21 * dy;
    _vy += k30 * dx + k31 * dy;

    final t = List<double>.from(_p);
    _p[0] = t[0] - k00 * t[0] - k01 * t[4];
    _p[1] = t[1] - k00 * t[1] - k01 * t[5];
    _p[2] = t[2] - k00 * t[2] - k01 * t[6];
    _p[3] = t[3] - k00 * t[3] - k01 * t[7];
    _p[4] = t[4] - k10 * t[0] - k11 * t[4];
    _p[5] = t[5] - k10 * t[1] - k11 * t[5];
    _p[6] = t[6] - k10 * t[2] - k11 * t[6];
    _p[7] = t[7] - k10 * t[3] - k11 * t[7];
    _p[8] = t[8] - k20 * t[0] - k21 * t[4];
    _p[9] = t[9] - k20 * t[1] - k21 * t[5];
    _p[10] = t[10] - k20 * t[2] - k21 * t[6];
    _p[11] = t[11] - k20 * t[3] - k21 * t[7];
    _p[12] = t[12] - k30 * t[0] - k31 * t[4];
    _p[13] = t[13] - k30 * t[1] - k31 * t[5];
    _p[14] = t[14] - k30 * t[2] - k31 * t[6];
    _p[15] = t[15] - k30 * t[3] - k31 * t[7];
  }

  LatLng _toLatLng() => LatLng(
    _originLatitude + _y / metersPerDegree,
    _originLongitude + _x / _metersPerDegreeLongitude,
  );
}
