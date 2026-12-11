import 'dart:math' as math;

/// Owns cumulative native/legacy step counter baselines within one session.
/// This class never grants distance or moving-time credit.
final class RecordStepEpoch {
  int _lastSessionSteps = 0;
  int _lastObservedActiveSteps = 0;
  int _pausedStepsOffset = 0;

  int get lastObservedActiveSteps => _lastObservedActiveSteps;

  void reset() {
    _lastSessionSteps = 0;
    _lastObservedActiveSteps = 0;
    _pausedStepsOffset = 0;
  }

  /// Keep cumulative steps accrued while paused out of the active baseline.
  void observeLegacyPaused(int totalSteps) {
    if (_lastSessionSteps > 0 && totalSteps > _lastSessionSteps) {
      _pausedStepsOffset += totalSteps - _lastSessionSteps;
    }
    _lastSessionSteps = totalSteps;
  }

  ({int activeSteps, int deltaSteps}) legacyActiveUpdate(int totalSteps) {
    if (_lastSessionSteps == 0) _lastSessionSteps = totalSteps;
    final active = math.max(0, totalSteps - _pausedStepsOffset);
    return (
      activeSteps: active,
      deltaSteps: math.max(0, active - _lastObservedActiveSteps),
    );
  }

  void observeNativeWhilePaused(int activeSteps) {
    _lastObservedActiveSteps = activeSteps;
  }

  /// Consume delayed pre-resume totals without counting them as new steps.
  void consumeHistoricalNative(int activeSteps) {
    _lastObservedActiveSteps = math.max(_lastObservedActiveSteps, activeSteps);
  }

  /// Admit the already validated cumulative source publication.
  int acceptNative({
    required int totalSessionSteps,
    required int activeSessionSteps,
  }) {
    final delta = activeSessionSteps - _lastObservedActiveSteps;
    _lastObservedActiveSteps = activeSessionSteps;
    _lastSessionSteps = totalSessionSteps;
    return delta;
  }
}
