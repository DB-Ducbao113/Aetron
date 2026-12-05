import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

/// Caramaschi (2024), §3.3 Eq.8, one coordinate and its velocity.
/// A=[1 dt;0 1], H=[1 0], Q=[36 12;12 4], R=accuracy².
/// Initial velocity zero and P0=diag(R,4) are explicit Aetron adaptations.
class CaramaschiAxis {
  CaramaschiAxis(double initialPosition, double accuracy)
    : position = initialPosition,
      _pp = accuracy * accuracy;

  double position;
  double velocity = 0;
  double _pp, _pv = 0, _vv = 4;

  double update(double measurement, double accuracy, double dt) {
    if (!measurement.isFinite ||
        !accuracy.isFinite ||
        accuracy <= 0 ||
        !dt.isFinite ||
        dt <= 0) {
      throw ArgumentError('Finite position, positive accuracy and dt required');
    }
    final pp = _pp + 2 * dt * _pv + dt * dt * _vv + 36;
    final pv = _pv + dt * _vv + 12;
    final vv = _vv + 4;
    final r = accuracy * accuracy;
    final kPosition = pp / (pp + r);
    final kVelocity = pv / (pp + r);
    final predicted = position + dt * velocity;
    final innovation = measurement - predicted;
    position = predicted + kPosition * innovation;
    velocity += kVelocity * innovation;
    _pp = (1 - kPosition) * pp;
    _pv = (1 - kPosition) * pv;
    _vv = vv - kVelocity * pv;
    return position;
  }
}

/// Two independent metre axes; causal latest observation at >=1 s intervals.
/// No retrospective 1 Hz interpolation or observation is invented in a gap.
class CaramaschiWalkingFilter {
  static const radius = 6378137.0;
  LatLng? _origin, _last;
  CaramaschiAxis? _east, _north;
  double _pendingSeconds = 0;
  bool get isInitialized => _origin != null;

  void reset() {
    _origin = _last = null;
    _east = _north = null;
    _pendingSeconds = 0;
  }

  LatLng update(LatLng point, double accuracy, double dt) {
    if (_origin == null || _origin!.latitude.abs() >= 89.999) {
      reset();
      _origin = _last = point;
      _east = CaramaschiAxis(0, accuracy);
      _north = CaramaschiAxis(0, accuracy);
      return point;
    }
    if (!dt.isFinite || dt <= 0) return _last!;
    _pendingSeconds += dt;
    if (_pendingSeconds < 1) return _last!;
    final origin = _origin!;
    final cosine = math.cos(origin.latitude * math.pi / 180);
    final longitudeDelta =
        (point.longitude - origin.longitude + 540) % 360 - 180;
    final east = _east!.update(
      longitudeDelta * math.pi / 180 * radius * cosine,
      accuracy,
      _pendingSeconds,
    );
    final north = _north!.update(
      (point.latitude - origin.latitude) * math.pi / 180 * radius,
      accuracy,
      _pendingSeconds,
    );
    _pendingSeconds = 0;
    return _last = LatLng(
      origin.latitude + north / radius * 180 / math.pi,
      (origin.longitude + east / (radius * cosine) * 180 / math.pi + 540) %
              360 -
          180,
    );
  }
}

/// Sensors 2023 §5–6 inspired speed filter: two second-order IIR stages.
/// The paper omits numeric coefficients. Aetron uses Butterworth biquads
/// with a 10 s cutoff period (0.1 Hz), bilinear coefficients from actual dt.
/// A >=3 km/h change resets both stages; no synthetic accelerometer or
/// satellite count is claimed. This is an adaptation, not paper reproduction.
class AdaptiveIirRunningSpeed {
  final _first = _SpeedBiquad(), _second = _SpeedBiquad();
  double? _previous;
  double? speed;

  void reset() {
    _previous = speed = null;
    _first.reset();
    _second.reset();
  }

  void anchor(double observation) {
    reset();
    if (!observation.isFinite || observation < 0) return;
    _first.seed(observation);
    _second.seed(observation);
    _previous = speed = observation;
  }

  double? update(double observation, double dt) {
    if (!observation.isFinite || observation < 0 || !dt.isFinite || dt <= 0) {
      reset();
      return null;
    }
    final previous = _previous;
    if (previous == null) {
      anchor(observation);
      return null;
    }
    if ((observation - previous).abs() >= 3 / 3.6) {
      _first.seed(observation);
      _second.seed(observation);
      speed = observation;
    } else {
      speed = math.max(0, _second.update(_first.update(observation, dt), dt));
    }
    _previous = observation;
    // Backward rectangle on the observed interval is a documented causal
    // distance adaptation. It never credits a missing-speed or gap interval.
    return speed! * dt;
  }
}

class _SpeedBiquad {
  double? _x1, _x2, _y1, _y2;
  void reset() {
    _x1 = _x2 = _y1 = _y2 = null;
  }

  void seed(double x) {
    _x1 = _x2 = _y1 = _y2 = x;
  }

  double update(double x, double dt) {
    if (_x1 == null) seed(x);
    // Keep cutoff below Nyquist on irregular observed intervals.
    final k = math.tan(math.pi * math.min(0.1, 0.4 / dt) * dt);
    final norm = 1 / (1 + math.sqrt2 * k + k * k);
    final b0 = k * k * norm;
    final a1 = 2 * (k * k - 1) * norm;
    final a2 = (1 - math.sqrt2 * k + k * k) * norm;
    final y = b0 * x + 2 * b0 * _x1! + b0 * _x2! - a1 * _y1! - a2 * _y2!;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}
