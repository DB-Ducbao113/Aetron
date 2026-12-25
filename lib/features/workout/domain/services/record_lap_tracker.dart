import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';

/// Owns lap boundaries independently from GPS, steps, and UI state.
///
/// Distance is supplied by the canonical ledger. A multi-kilometre jump or
/// missing elapsed time is retained as an unallocated remainder, never guessed.
abstract interface class RecordLapProcessor {
  bool get hasUnallocatableLapJump;

  void reset();

  List<WorkoutLapSplit> capture({
    required double totalDistanceMeters,
    required int elapsedSec,
    required List<WorkoutLapSplit> existingSplits,
  });

  List<WorkoutLapSplit> finalize({
    required double totalDistanceMeters,
    required int captureElapsedSec,
    required int finalDurationSec,
    required List<WorkoutLapSplit> existingSplits,
  });
}

final class RecordLapTracker implements RecordLapProcessor {
  int _lastSplitElapsedSec = 0;
  double _lastSplitDistanceMeters = 0;
  int _nextLapIndex = 1;
  bool _hasUnallocatableLapJump = false;

  @override
  bool get hasUnallocatableLapJump => _hasUnallocatableLapJump;

  @override
  void reset() {
    _lastSplitElapsedSec = 0;
    _lastSplitDistanceMeters = 0;
    _nextLapIndex = 1;
    _hasUnallocatableLapJump = false;
  }

  @override
  List<WorkoutLapSplit> capture({
    required double totalDistanceMeters,
    required int elapsedSec,
    required List<WorkoutLapSplit> existingSplits,
  }) {
    if (_hasUnallocatableLapJump) return existingSplits;
    final nextBoundaryM = _nextLapIndex * 1000.0;
    if (totalDistanceMeters < nextBoundaryM) return existingSplits;

    final availableSec = elapsedSec - _lastSplitElapsedSec;
    final boundariesCrossed =
        ((totalDistanceMeters - _lastSplitDistanceMeters) / 1000.0).floor();
    if (boundariesCrossed >= 2 || availableSec <= 0) {
      _hasUnallocatableLapJump = true;
      return existingSplits;
    }
    final lapDistanceMeters = nextBoundaryM - _lastSplitDistanceMeters;
    final lapDistanceKm = lapDistanceMeters / 1000.0;
    final lapPace = lapDistanceKm > 0
        ? availableSec / 60.0 / lapDistanceKm
        : 0.0;
    final splits = [
      ...existingSplits,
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

  @override
  List<WorkoutLapSplit> finalize({
    required double totalDistanceMeters,
    required int captureElapsedSec,
    required int finalDurationSec,
    required List<WorkoutLapSplit> existingSplits,
  }) {
    var splits = capture(
      totalDistanceMeters: totalDistanceMeters,
      elapsedSec: captureElapsedSec,
      existingSplits: existingSplits,
    );
    if (_hasUnallocatableLapJump) return splits;
    final remainderMeters = totalDistanceMeters - _lastSplitDistanceMeters;
    final remainderSec = finalDurationSec - _lastSplitElapsedSec;
    if (remainderMeters <= 1e-6) return splits;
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
}
