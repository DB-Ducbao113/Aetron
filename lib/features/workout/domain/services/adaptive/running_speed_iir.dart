import 'dart:math' as math;

/// Aetron-adapted causal, first-order IIR filter for measured Running GNSS
/// speed. This is an engineering adaptation, not a claim that the coefficients
/// were published or fitted on independent Running distance ground truth.
///
/// y(t) = y(t-1) + alpha(t) * (v(t) - y(t-1))
/// alpha(t) = dt / (tau(t) + dt)
/// tau(t) = 1.5 s * clamp(horizontal_accuracy_m / 10 m, 1, 4).
///
/// It smooths *speed only*. Neither y nor its integral may add route metres:
/// the canonical GPS ledger remains solely responsible for distance.
/// The current bounded time constants require physical validation before any
/// claim of fitness-domain speed accuracy.
class RunningSpeedIir {
  DateTime? _lastCapture;
  double? _filteredMetersPerSecond;

  void reset() {
    _lastCapture = null;
    _filteredMetersPerSecond = null;
  }

  double? update({
    required double speedMetersPerSecond,
    required double horizontalAccuracyMeters,
    required DateTime capturedAt,
  }) {
    if (!speedMetersPerSecond.isFinite ||
        speedMetersPerSecond < 0 ||
        !horizontalAccuracyMeters.isFinite ||
        horizontalAccuracyMeters <= 0 ||
        (_lastCapture != null && !capturedAt.isAfter(_lastCapture!))) {
      return null;
    }
    if (_lastCapture == null) {
      _lastCapture = capturedAt;
      _filteredMetersPerSecond = speedMetersPerSecond;
      return speedMetersPerSecond;
    }
    final dt = capturedAt.difference(_lastCapture!).inMicroseconds / 1e6;
    if (!dt.isFinite || dt <= 0) return null;
    final qualityMultiplier = math.max(
      1.0,
      math.min(4.0, horizontalAccuracyMeters / 10.0),
    );
    final tauSeconds = 1.5 * qualityMultiplier;
    final alpha = dt / (tauSeconds + dt);
    final filtered =
        _filteredMetersPerSecond! +
        alpha * (speedMetersPerSecond - _filteredMetersPerSecond!);
    if (!filtered.isFinite) return null;
    _lastCapture = capturedAt;
    _filteredMetersPerSecond = filtered;
    return filtered;
  }
}
