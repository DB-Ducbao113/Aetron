import '../entities/structured_running_program.dart';

class GuidedRunSnapshot {
  const GuidedRunSnapshot(this.program, this.index, this.elapsedUs);
  final StructuredRunningProgram program;
  final int index;
  final int elapsedUs;
  bool get completed => index >= program.steps.length;
  int get elapsedSeconds => elapsedUs ~/ Duration.microsecondsPerSecond;
}

/// Prescribed intent on active time; completed spans retain late capture intent.
class GuidedRunProgress {
  GuidedRunProgress(this.program);
  final StructuredRunningProgram program;
  final _spans = <({int start, int end, bool walking})>[];
  int _index = 0;
  int _startUs = 0;
  int _activeUs = 0;

  GuidedRunSnapshot get snapshot => GuidedRunSnapshot(
    program,
    _index,
    _index < program.steps.length ? _activeUs - _startUs : 0,
  );

  void advance(int activeUs) {
    if (activeUs < _activeUs) return;
    _activeUs = activeUs;
    while (_index < program.steps.length) {
      final duration = program.steps[_index].durationSeconds;
      final end =
          _startUs +
          (duration > 0 ? duration : 0) * Duration.microsecondsPerSecond;
      if (end > activeUs) break;
      _close(end);
    }
  }

  void skip(int activeUs) {
    advance(activeUs);
    if (_index < program.steps.length) _close(_activeUs);
  }

  void _close(int end) {
    if (end > _startUs) {
      _spans.add((
        start: _startUs,
        end: end,
        walking: program.steps[_index].isWalking,
      ));
    }
    _index++;
    _startUs = end;
  }

  /// Null withholds a model for indivisible counts crossing different intents.
  bool? walkingDuring(int startUs, int endUs) {
    if (startUs < 0 || endUs <= startUs || endUs > _activeUs) return null;
    bool? intent;
    var covered = startUs;
    for (final span in [
      ..._spans,
      (
        start: _startUs,
        end: _activeUs,
        walking:
            _index < program.steps.length && program.steps[_index].isWalking,
      ),
    ]) {
      if (span.end <= covered || span.start >= endUs) continue;
      if (span.start > covered || (intent != null && intent != span.walking)) {
        return null;
      }
      intent = span.walking;
      covered = span.end < endUs ? span.end : endUs;
      if (covered == endUs) return intent;
    }
    return null;
  }
}
