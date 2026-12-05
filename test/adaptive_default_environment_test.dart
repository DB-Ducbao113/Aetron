import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final origin = DateTime.utc(2026, 12, 5, 12);
  IodSensorSnapshot sample(
    int second, {
    bool inside = false,
    bool gps = true,
  }) => IodSensorSnapshot(
    timestamp: origin.add(Duration(seconds: second)),
    hasImuData: true,
    magneticMagnitudeMean: inside ? (second.isEven ? 40 : 60) : 50,
    hasGpsFix: gps,
    horizontalAccuracy: gps ? (inside ? 50 : 5) : null,
    gpsFixAgeSeconds: gps ? 0 : null,
  );
  test(
    'default classifier resolves both environments with actual common channels',
    () {
      final outdoor = RuleBasedEnvironmentClassifier();
      final indoor = RuleBasedEnvironmentClassifier();
      for (var i = 0; i < 9; i++) {
        expect(
          outdoor.classify(sample(i)).environment,
          TrackingEnvironment.detecting,
        );
        expect(
          indoor.classify(sample(i, inside: true)).environment,
          TrackingEnvironment.detecting,
        );
      }
      expect(
        outdoor.classify(sample(9)).environment,
        TrackingEnvironment.outdoor,
      );
      expect(
        indoor.classify(sample(9, inside: true)).environment,
        TrackingEnvironment.indoor,
      );
    },
  );
  test(
    'default Record controller receives configuration without provider overrides',
    () async {
      final controller = WorkoutEnvironmentController();
      final events = <ClassifierEvent>[];
      await controller.start(activityType: 'Walking', onEvent: events.add);
      for (var i = 0; i < 10; i++) {
        controller.addSensorSnapshot(sample(i), now: sample(i).timestamp);
        await Future<void>.delayed(Duration.zero);
      }
      expect(events.last.environment, TrackingEnvironment.outdoor);
      await controller.stop();
    },
  );
  test('missing GPS and conflict still abstain with installed defaults', () {
    final c = RuleBasedEnvironmentClassifier();
    for (var i = 0; i < 10; i++) {
      expect(
        c.classify(sample(i, gps: false)).environment,
        TrackingEnvironment.detecting,
      );
    }
    final conflict = RuleBasedEnvironmentClassifier();
    for (var i = 0; i < 10; i++) {
      final s = sample(i, inside: true);
      expect(
        conflict
            .classify(
              IodSensorSnapshot(
                timestamp: s.timestamp,
                hasImuData: true,
                magneticMagnitudeMean: s.magneticMagnitudeMean,
                hasGpsFix: true,
                horizontalAccuracy: 5,
                gpsFixAgeSeconds: 0,
              ),
            )
            .environment,
        TrackingEnvironment.detecting,
      );
    }
  });
}
