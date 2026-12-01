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
      accounting.changeLane('step_fallback', time(200), elapsedActiveUs: 0);
      accounting.changeLane(null, time(1600), elapsedActiveUs: 1400000);
      accounting.changeLane(
        'step_fallback',
        time(2700),
        elapsedActiveUs: 1400000,
      );
      accounting.changeLane('gps', time(3600), elapsedActiveUs: 2300000);
      accounting.recordGpsAnchor(
        time(3600),
        time(3600),
        elapsedActiveUs: 2300000,
      );
      accounting.recordGpsAnchor(
        time(4300),
        time(4300),
        elapsedActiveUs: 3000000,
        distanceMeters: 1.4,
        canSupportMotion: true,
      );
      accounting.addGpsMovementTick(time(4300), elapsedActiveUs: 3000000);

      // The sensor covered 0–5 s, with 2.3 s of owned step time and one
      // 0.7 s observed GPS edge supported by a tick. Pause and the GPS period cannot be backfilled.
      accounting.addOakInterval(
        interval(0, 5000),
        time(5700),
        elapsedActiveUs: 4400000,
      );
      expect(accounting.movingSeconds, 3);
      accounting.addOakInterval(
        interval(0, 5000),
        time(5800),
        elapsedActiveUs: 4500000,
      );
      expect(accounting.movingSeconds, 3);
    },
  );

  test('future, empty and unowned observation intervals earn no time', () {
    final accounting = WorkoutMotionAccounting();
    accounting.addOakInterval(
      interval(0, 1000),
      time(1000),
      elapsedActiveUs: 0,
    );
    accounting.changeLane('step_fallback', time(1000), elapsedActiveUs: 0);
    accounting.addOakInterval(
      interval(1000, 6000),
      time(3000),
      elapsedActiveUs: 2000000,
    );
    accounting.addOakInterval(
      interval(2000, 2000),
      time(3000),
      elapsedActiveUs: 2000000,
    );
    expect(accounting.movingSeconds, 0);

    accounting.addOakInterval(
      interval(1000, 2000),
      time(3000),
      elapsedActiveUs: 2000000,
    );
    accounting.reset();
    accounting.addOakInterval(
      interval(1000, 2000),
      time(3000),
      elapsedActiveUs: 2000000,
    );
    expect(accounting.movingSeconds, 0);
  });
}
