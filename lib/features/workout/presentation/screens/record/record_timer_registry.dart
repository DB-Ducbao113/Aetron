import 'dart:async';

enum RecordTimerKind {
  uiTicker,
  indoorWatchdog,
  calories,
  pauseAutoStop,
  gpsHealth,
  checkpoint,
}

/// Sole owner of recording timers. Lifecycle transitions can cancel all
/// active timers while preserving the pause countdown where required.
final class RecordTimerRegistry {
  final Map<RecordTimerKind, Timer> _timers = {};

  bool isActive(RecordTimerKind kind) => _timers[kind]?.isActive ?? false;

  void start(
    RecordTimerKind kind,
    Duration interval,
    void Function(Timer timer) callback,
  ) {
    cancel(kind);
    _timers[kind] = Timer.periodic(interval, callback);
  }

  void cancel(RecordTimerKind kind) => _timers.remove(kind)?.cancel();

  void cancelRecordingTimers() {
    for (final kind in RecordTimerKind.values) {
      if (kind != RecordTimerKind.pauseAutoStop) cancel(kind);
    }
  }

  void cancelAll() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }
}
