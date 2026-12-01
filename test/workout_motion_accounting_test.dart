import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final origin = DateTime.utc(2026);
  DateTime time(int ms) => origin.add(Duration(milliseconds: ms));
  StepMotionInterval interval(int startMs, int endMs) =>
      (start: time(startMs), end: time(endMs));

  test(
    'late evidence covers only owned intervals across pause and GPS handoff',
    () {
      final accounting = WorkoutMotionAccounting();
      accounting.changeLane('step_fallback', time(200));
      accounting.changeLane(null, time(1600));
      accounting.changeLane('step_fallback', time(2700));
      accounting.changeLane('gps', time(3600));
      accounting.addMovingTick(time(4300));

      // The sensor covered 0–5 s, with 2.3 s of owned step time and one
      // GPS tick clipped to 0.7 s. Pause and the GPS period cannot be backfilled.
      accounting.addOakInterval(interval(0, 5000), time(5700));
      expect(accounting.movingSeconds, 3);
      accounting.addOakInterval(interval(0, 5000), time(5800));
      expect(accounting.movingSeconds, 3);
    },
  );

  test('future, empty and unowned observation intervals earn no time', () {
    final accounting = WorkoutMotionAccounting();
    accounting.addOakInterval(interval(0, 1000), time(1000));
    accounting.changeLane('step_fallback', time(1000));
    accounting.addOakInterval(interval(1000, 6000), time(3000));
    accounting.addOakInterval(interval(2000, 2000), time(3000));
    expect(accounting.movingSeconds, 0);

    accounting.addOakInterval(interval(1000, 2000), time(3000));
    accounting.reset();
    accounting.addOakInterval(interval(1000, 2000), time(3000));
    expect(accounting.movingSeconds, 0);
  });
}
