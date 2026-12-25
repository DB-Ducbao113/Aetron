import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';

enum GuidedGait { walk, run, mixed }

typedef GuidedRunProgress = ({int index, int elapsedSeconds, bool completed});

/// A session's active-time schedule. A skip shortens only the current step,
/// so delayed pedometer observations can still resolve their original gait.
final class GuidedRunTimeline {
  GuidedRunTimeline(this.program) {
    var end = 0;
    for (final step in program.steps) {
      if (step.durationSeconds <= 0) {
        _ends.clear();
        return;
      }
      end += step.durationSeconds * Duration.microsecondsPerSecond;
      _ends.add(end);
    }
  }

  final StructuredRunningProgram program;
  final _ends = <int>[];

  int _indexAt(int activeUs) {
    final index = _ends.indexWhere((end) => activeUs < end);
    return index < 0 ? _ends.length : index;
  }

  GuidedGait _gait(int index) =>
      index < _ends.length && program.steps[index].isWalking
      ? GuidedGait.walk
      : GuidedGait.run;

  GuidedGait gaitFor(int startUs, int endUs) {
    if (endUs <= startUs || startUs < 0) return GuidedGait.mixed;
    final first = _indexAt(startUs);
    final gait = _gait(first);
    // A count interval ending exactly on a switch belongs to the prior step.
    for (var i = first; i < _ends.length && _ends[i] < endUs; i++) {
      // A skipped step has no capture time of its own.
      if (i + 1 < _ends.length && _ends[i + 1] == _ends[i]) continue;
      if (_gait(i + 1) != gait) return GuidedGait.mixed;
    }
    return gait;
  }

  GuidedRunProgress progressAt(int activeUs) {
    final index = _indexAt(activeUs);
    if (index == _ends.length) {
      return (
        index: index == 0 ? 0 : index - 1,
        elapsedSeconds: index == 0 ? 0 : program.steps.last.durationSeconds,
        completed: true,
      );
    }
    final start = index == 0 ? 0 : _ends[index - 1];
    return (
      index: index,
      elapsedSeconds: (activeUs - start) ~/ Duration.microsecondsPerSecond,
      completed: false,
    );
  }

  bool skip(int index, int activeUs) {
    if (activeUs < 0 ||
        index < 0 ||
        index >= _ends.length ||
        index != _indexAt(activeUs)) {
      return false;
    }
    final skipped = _ends[index] - activeUs;
    for (var i = index; i < _ends.length; i++) {
      _ends[i] -= skipped;
    }
    return true;
  }
}
