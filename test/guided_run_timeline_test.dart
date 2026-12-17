import 'package:fitness_exercise_application/features/workout/domain/services/guided_run_timeline.dart';
import 'package:fitness_exercise_application/features/workout/presentation/constants/running_programs_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const second = Duration.microsecondsPerSecond;

  test('an entirely skipped run does not split a walking interval', () {
    final t = GuidedRunTimeline(kRunningProgramsCatalog.first);
    expect(t.skip(0, 10 * second), isTrue);
    expect(t.skip(1, 10 * second), isTrue);
    expect(t.gaitFor(5 * second, 15 * second), GuidedGait.walk);
  });

  test('all four programs distinguish planned walking from easy jogging', () {
    final walking = {
      'c25k_warmup',
      'c25k_cooldown',
      'easy_cooldown',
      for (var i = 1; i <= 8; i++) 'c25k_walk_$i',
      for (var i = 1; i <= 6; i++) 'speed_walk_$i',
    };
    final allSteps = kRunningProgramsCatalog.expand((p) => p.steps);
    expect(allSteps, hasLength(38));
    expect(
      allSteps.where((s) => s.isWalking).map((s) => s.id),
      unorderedEquals(walking),
    );
    for (final program in kRunningProgramsCatalog) {
      final timeline = GuidedRunTimeline(program);
      var start = 0;
      for (final step in program.steps) {
        final end = start + step.durationSeconds * second;
        expect(
          timeline.gaitFor(start, end),
          walking.contains(step.id) ? GuidedGait.walk : GuidedGait.run,
          reason: step.id,
        );
        start = end;
      }
      expect(timeline.gaitFor(start, start + second), GuidedGait.run);
    }
  });

  test(
    'end-exclusive intervals, skip history and completion stay distinct',
    () {
      final t = GuidedRunTimeline(kRunningProgramsCatalog.first);
      expect(t.gaitFor(299 * second, 300 * second), GuidedGait.walk);
      expect(t.gaitFor(300 * second, 301 * second), GuidedGait.run);
      expect(t.gaitFor(359 * second, 361 * second), GuidedGait.mixed);
      expect(t.gaitFor(360 * second, 450 * second), GuidedGait.walk);
      t.skip(0, 20 * second);
      expect(t.gaitFor(15 * second, 20 * second), GuidedGait.walk);
      expect(t.gaitFor(20 * second, 80 * second), GuidedGait.run);
      expect(t.gaitFor(79 * second, 81 * second), GuidedGait.mixed);
      expect(t.gaitFor(80 * second, 81 * second), GuidedGait.walk);
      t.skip(2, 81 * second);
      expect(t.gaitFor(80 * second, 81 * second), GuidedGait.walk);
      expect(t.gaitFor(81 * second, 82 * second), GuidedGait.run);
      t.skip(2, 90 * second);
      expect(t.gaitFor(81 * second, 82 * second), GuidedGait.run);
    },
  );
}
