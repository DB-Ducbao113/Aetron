import 'adaptive_distance_ledger.dart';

/// Shared Walking/Running source policy. Labels are evidence, never credits.
/// Capture ownership and metre accumulation remain exclusively in the ledger.
class AdaptiveSourceArbiter {
  AdaptiveSourceArbiter({required String activityType})
    : _cycling = activityType.toLowerCase() == 'cycling';

  // Existing acquisition/raw-continuity contract, not a paper threshold.
  static const gpsFreshness = Duration(seconds: 5);
  final bool _cycling;
  DateTime? _lastObservation;
  DateTime? _lastValid;
  bool _valid = false;
  bool _strong = false;
  int _recoveryFixes = 0;
  bool _hasUsedGps = false;
  DistanceSource _source = DistanceSource.unavailable;

  void reset() {
    _lastObservation = _lastValid = null;
    _valid = _strong = false;
    _recoveryFixes = 0;
    _hasUsedGps = false;
    _source = DistanceSource.unavailable;
  }

  void observeGps({
    required DateTime capturedAt,
    required DateTime receivedAt,
    required bool valid,
    required bool strong,
  }) {
    if (capturedAt.isAfter(receivedAt) ||
        receivedAt.difference(capturedAt) > gpsFreshness ||
        (_lastObservation != null && !capturedAt.isAfter(_lastObservation!))) {
      return;
    }
    final continuous =
        _lastValid != null &&
        capturedAt.difference(_lastValid!) <= gpsFreshness;
    _lastObservation = capturedAt;
    _valid = valid;
    _strong = strong && valid;
    if (!valid) {
      _recoveryFixes = 0;
    } else {
      _recoveryFixes = continuous ? _recoveryFixes + 1 : 1;
      _lastValid = capturedAt;
    }
  }

  DistanceSource resolve({
    required DateTime now,
    required MeasurementEnvironment environment,
    required bool motionAvailable,
    required bool active,
  }) {
    if (!active) {
      reset();
      return DistanceSource.unavailable;
    }
    final last = _lastValid;
    final fresh =
        last != null &&
        !now.isBefore(last) &&
        now.difference(last) <= gpsFreshness;
    // Indoor evidence tightens quality to the existing first-fix accuracy
    // gate (supplied as strong). A strong valid fix remains usable indoors.
    final quality =
        _valid &&
        (environment != MeasurementEnvironment.indoor || _strong || _cycling);
    // Losing usable support invalidates the recovery generation. A later
    // label change cannot recycle old captures to reopen GPS ownership.
    if (!fresh || !quality) _recoveryFixes = 0;
    // Two consecutive admitted captures re-establish pedestrian GPS after
    // an interruption. Cycling remains direct GPS-only processing.
    final recovered =
        _cycling ||
        (!_hasUsedGps && _source == DistanceSource.unavailable) ||
        _source == DistanceSource.gps ||
        _recoveryFixes >= 2;
    _source = fresh && quality && recovered
        ? DistanceSource.gps
        : !_cycling && motionAvailable
        ? DistanceSource.motion
        : DistanceSource.unavailable;
    if (_source == DistanceSource.gps) _hasUsedGps = true;
    return _source;
  }
}
