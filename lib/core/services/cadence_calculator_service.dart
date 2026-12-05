import 'dart:collection';

/// Timestamped step sample for sliding-window cadence calculation.
class _StepTimestampEntry {
  final DateTime timestamp;
  final int cumulativeSteps;

  const _StepTimestampEntry({
    required this.timestamp,
    required this.cumulativeSteps,
  });
}

/// Service that computes instantaneous and average cadence according to
/// standard biomechanical definition (`steps/min = steps * 60 / duration_sec`).
///
/// Provenance (WP-10 audit):
/// - Formula `steps * 60 / dt` is a standard mathematical definition.
/// - [windowDuration] (6 s), [kMinWindowDurationSec] (1.5 s), and
///   [inactivityTimeout] (4 s) are measurement-affecting interim observation
///   window and timeout parameters (UNSOURCED — interim, Finding 10.02,
///   EVIDENCE_GAP) applied only when native hardware cadence is absent: they
///   directly alter the smoothing horizon, warm-up abstention vs rate
///   availability boundary, and zero-transition latency.
/// - Pure engineering publication/liveness rules live in
///   `StepTrackingService` (`kSensorStaleThreshold` 15 s, `_kEmitThrottleMs`
///   300 ms) alongside inactive diagnostic constant [kMaxCadenceSpm] (270.0 spm).
///   Average cadence uses the reported count and its matching duration.
class CadenceCalculatorService {
  /// Measurement-affecting interim trailing observation horizon (default 6 s; Finding 10.02).
  final Duration windowDuration;

  /// Measurement-affecting interim inactivity latency before reporting 0 spm (default 4 s; Finding 10.02).
  final Duration inactivityTimeout;

  /// Legacy diagnostic ceiling (270 spm) retained for benchmark reporting only;
  /// no longer used to clamp or zero-out instantaneous cadence.
  static const double kMaxCadenceSpm = 270.0;

  /// Measurement-affecting interim minimum span (seconds) separating warm-up
  /// unavailability (`null`) from finite fallback rate (Finding 10.02).
  static const double kMinWindowDurationSec = 1.5;

  final Queue<_StepTimestampEntry> _windowQueue = Queue<_StepTimestampEntry>();
  DateTime? _lastStepTime;
  int _lastActiveSteps = 0;

  CadenceCalculatorService({
    this.windowDuration = const Duration(seconds: 6),
    this.inactivityTimeout = const Duration(seconds: 4),
  });

  /// Resets all internal window and cadence state.
  void reset() {
    _windowQueue.clear();
    _lastStepTime = null;
    _lastActiveSteps = 0;
  }

  /// Evaluates real-time cadence given a new sample, returning `null` when
  /// instantaneous cadence is genuinely unavailable (e.g. warm-up window
  /// `< 1.5 s` or single-sample anchor) vs `0` when stationary zero cadence is
  /// observed (native `0.0` or inactivity timeout / zero step delta over `>= 1.5 s`).
  ///
  /// If [nativeCadenceStepsPerSec] is supplied by hardware (e.g. iOS CoreMotion),
  /// it is verified and converted to steps per minute (`spm = round(sps * 60)`).
  /// Otherwise, windowed interval calculation is applied:
  /// `Cadence (spm) = round((steps in window * 60) / (window duration in seconds))`.
  int? computeInstantCadenceOrNull({
    required int activeSteps,
    required DateTime timestamp,
    double? nativeCadenceStepsPerSec,
  }) {
    // 1. If native cadence is available, verify and prioritize it.
    final nativeSpm = sourceCadenceSpm(nativeCadenceStepsPerSec);
    if (nativeSpm != null) {
      _lastStepTime = timestamp;
      _lastActiveSteps = activeSteps;
      return nativeSpm;
    }

    // 2. Add current sample to window queue.
    _windowQueue.addLast(
      _StepTimestampEntry(
        timestamp: timestamp,
        cumulativeSteps: activeSteps,
      ),
    );

    // 3. Prune entries older than windowDuration while preserving at least
    // 2 samples so delayed OS step batches (> 6 s) retain a valid rate anchor.
    final cutoff = timestamp.subtract(windowDuration);
    while (_windowQueue.length > 2 && _windowQueue.first.timestamp.isBefore(cutoff)) {
      _windowQueue.removeFirst();
    }

    // Check if new steps occurred.
    if (activeSteps > _lastActiveSteps) {
      _lastStepTime = timestamp;
      _lastActiveSteps = activeSteps;
    } else if (_lastStepTime != null &&
        timestamp.difference(_lastStepTime!) > inactivityTimeout) {
      // Measured zero cadence after inactivity timeout: user has stopped moving.
      return 0;
    }

    if (_windowQueue.length < 2) {
      return null;
    }

    final oldest = _windowQueue.first;
    final newest = _windowQueue.last;

    final durationSec =
        newest.timestamp.difference(oldest.timestamp).inMilliseconds / 1000.0;
    final stepDelta = newest.cumulativeSteps - oldest.cumulativeSteps;

    if (durationSec < kMinWindowDurationSec) {
      // Warm-up span too brief for fallback rate: unavailable, not zero.
      return null;
    }
    if (stepDelta <= 0) {
      // Observed >= 1.5 s with zero new steps: measured zero.
      return 0;
    }

    return computeCountRateSpm(steps: stepDelta, durationSec: durationSec);
  }

  /// Legacy int-returning wrapper around [computeInstantCadenceOrNull] that
  /// maps unavailable (`null`) to `0` for non-nullable int callers.
  int computeInstantCadence({
    required int activeSteps,
    required DateTime timestamp,
    double? nativeCadenceStepsPerSec,
  }) {
    return computeInstantCadenceOrNull(
          activeSteps: activeSteps,
          timestamp: timestamp,
          nativeCadenceStepsPerSec: nativeCadenceStepsPerSec,
        ) ??
        0;
  }

  /// Converts a valid source cadence in steps per second to whole steps per minute.
  static int? sourceCadenceSpm(double? stepsPerSec) {
    if (stepsPerSec == null || stepsPerSec < 0) return null;
    final rate = stepsPerSec * 60.0;
    return rate.isFinite ? rate.round() : null;
  }

  /// Computes overall average cadence for the active moving duration.
  ///
  /// Average Cadence (spm) = (Active Steps * 60) / (Active Moving Duration in seconds).
  static int computeAverageCadence({
    required int activeSteps,
    required int activeMovingDurationSec,
  }) {
    return computeCountRateSpm(
          steps: activeSteps,
          durationSec: activeMovingDurationSec.toDouble(),
        ) ??
        0;
  }

  /// Computes interval cadence between two timestamps and step delta.
  static int computeIntervalCadence({
    required int stepDelta,
    required Duration intervalDuration,
  }) {
    return computeCountRateSpm(
          steps: stepDelta,
          durationSec:
              intervalDuration.inMicroseconds / Duration.microsecondsPerSecond,
        ) ??
        0;
  }

  /// Converts a count and its matching interval to whole steps per minute.
  static int? computeCountRateSpm({
    required int steps,
    required double durationSec,
  }) {
    if (steps < 0 || !durationSec.isFinite || durationSec <= 0) return null;
    final rate = steps * 60.0 / durationSec;
    return rate.isFinite ? rate.round() : null;
  }
}

