part of 'record_providers.dart';

extension _RecordLap on WorkoutSessionNotifier {
  bool _isMoving(double speedKmh, String activityType) {
    return _trackingEngine.isMoving(speedKmh, activityType);
  }

  List<WorkoutLapSplit> _captureLapSplits(double totalDistanceMeters) {
    var splits = _processingState.lapSplits;
    if (_hasUnallocatableLapJump) return splits;
    final nextBoundaryM = _nextLapIndex * 1000.0;
    if (totalDistanceMeters < nextBoundaryM) return splits;

    final elapsedSec = _stopwatch.elapsed.inSeconds;
    final availableSec = elapsedSec - _lastSplitElapsedSec;
    final boundariesCrossed =
        ((totalDistanceMeters - _lastSplitDistanceMeters) / 1000.0).floor();

    // Multi-km jump in a single accepted event or zero elapsed duration:
    // never fabricate 1-second minimums or invent unmeasured boundary times.
    if (boundariesCrossed >= 2 || availableSec <= 0) {
      _hasUnallocatableLapJump = true;
      return splits;
    }

    final lapDistanceMeters = nextBoundaryM - _lastSplitDistanceMeters;
    final lapDistanceKm = lapDistanceMeters / 1000.0;
    final lapPace = lapDistanceKm > 0
        ? availableSec / 60.0 / lapDistanceKm
        : 0.0;

    splits = [
      ...splits,
      WorkoutLapSplit(
        index: _nextLapIndex,
        distanceKm: lapDistanceKm,
        durationSeconds: availableSec,
        paceMinPerKm: lapPace,
      ),
    ];
    _lastSplitElapsedSec = elapsedSec;
    _lastSplitDistanceMeters = nextBoundaryM;
    _nextLapIndex += 1;
    return splits;
  }

  List<WorkoutLapSplit> _finalizeLapSplits({
    required double totalDistanceMeters,
    required int finalDurationSec,
  }) {
    var splits = _captureLapSplits(totalDistanceMeters);
    if (_hasUnallocatableLapJump) return splits;

    final remainderMeters = totalDistanceMeters - _lastSplitDistanceMeters;
    final remainderSec = finalDurationSec - _lastSplitElapsedSec;
    // Exact km boundary (or zero distance): never emit a zero-length duplicate lap.
    if (remainderMeters <= 1e-6) return splits;
    // Never fabricate a 1s minimum or emit >1km partial split; keep unallocated explicitly.
    if (remainderSec <= 0 || remainderMeters > 1000.0 + 1e-6) return splits;

    final remainderKm = remainderMeters / 1000.0;
    splits = [
      ...splits,
      WorkoutLapSplit(
        index: _nextLapIndex,
        distanceKm: remainderKm,
        durationSeconds: remainderSec,
        paceMinPerKm: remainderSec / 60.0 / remainderKm,
      ),
    ];
    _lastSplitElapsedSec = finalDurationSec;
    _lastSplitDistanceMeters = totalDistanceMeters;
    _nextLapIndex += 1;
    return splits;
  }

  // Crash-recovery checkpointing (H4)
  // Summary writes do not make raw GPS/step records atomic or flush the
  // coordinator's outstanding async writes. A process kill or disk error
  // can lose the most recent summary and any raw samples not yet durable.
}
