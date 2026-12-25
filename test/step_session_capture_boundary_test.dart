import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final source in [
    StepSensorSource.androidStepCounter,
    StepSensorSource.iosCoreMotion,
  ]) {
    for (final stale in [false, true]) {
      test(
        '$source new session rejects pre-start count and distance, stale=$stale',
        () async {
          final origin = DateTime.utc(2026, 11, 30);
          var now = origin.add(const Duration(seconds: 6));
          final adapter = MockStepSensorAdapter();
          final service = StepTrackingService(adapter: adapter, now: () => now);
          addTearDown(service.dispose);
          final updates = <WorkoutStepUpdate>[];
          final sub = service.updateStream.listen(updates.add);
          addTearDown(sub.cancel);
          await service.startTracking();
          void emit(int raw, int capturedSeconds, {double? distance}) {
            final capture = origin.add(Duration(seconds: capturedSeconds));
            adapter.emitSample(
              rawSteps: raw,
              timestamp: capture,
              capturedAt: capture,
              receivedTimestamp: now,
              nativeDistanceMeters: distance,
              source: source,
            );
          }

          if (stale) {
            now = origin.add(const Duration(milliseconds: 6100));
            emit(
              100,
              0,
              distance: source == StepSensorSource.iosCoreMotion ? 0 : null,
            );
            await pumpEventQueue();
            expect(service.currentActiveSteps, 0);
            expect(updates, isEmpty);
          }
          final sessionSteps = source == StepSensorSource.iosCoreMotion;
          now = origin.add(const Duration(seconds: 11));
          emit(
            sessionSteps ? 10 : 110,
            11,
            distance: source == StepSensorSource.iosCoreMotion ? 5 : null,
          );
          await pumpEventQueue();
          expect(service.currentActiveSteps, sessionSteps ? 10 : 0);
          expect(updates.last.activeSessionSteps, sessionSteps ? 10 : 0);
          expect(
            updates.last.nativeDistanceDeltaMeters,
            sessionSteps ? 5 : null,
          );
          now = origin.add(const Duration(seconds: 20));
          emit(
            sessionSteps ? 16 : 116,
            16,
            distance: source == StepSensorSource.iosCoreMotion ? 8 : null,
          );
          await pumpEventQueue();
          expect(
            service.currentActiveSteps,
            sessionSteps ? 16 : 6,
            reason: 'a delayed post-start capture remains valid',
          );
          if (source == StepSensorSource.iosCoreMotion) {
            expect(updates.last.nativeDistanceDeltaMeters, 3);
          }
        },
      );
    }
  }
  test(
    'native start-millisecond baseline, counter reset and paused capture retain existing behavior',
    () async {
      final origin = DateTime.utc(2026, 11, 30, 0, 0, 6);
      var now = origin.add(const Duration(microseconds: 500));
      final adapter = MockStepSensorAdapter();
      final service = StepTrackingService(adapter: adapter, now: () => now);
      addTearDown(service.dispose);
      await service.startTracking();
      Future<void> emit(int value, DateTime capture) async {
        adapter.emitSample(
          rawSteps: value,
          timestamp: capture,
          capturedAt: capture,
          receivedTimestamp: now,
          source: StepSensorSource.androidStepCounter,
        );
        await pumpEventQueue();
      }

      await emit(100, origin);
      now = origin.add(const Duration(seconds: 2));
      await emit(104, now);
      expect(service.currentActiveSteps, 4);
      now = origin.add(const Duration(seconds: 4));
      await emit(1, now);
      expect(service.currentActiveSteps, 4);
      now = origin.add(const Duration(seconds: 6));
      await emit(4, now);
      expect(service.currentActiveSteps, 7);
      service.pauseTracking(now);
      final pausedCapture = origin.add(const Duration(seconds: 7));
      now = origin.add(const Duration(seconds: 9));
      service.resumeTracking(now);
      await emit(9, pausedCapture);
      expect(service.currentActiveSteps, 7);
      now = origin.add(const Duration(seconds: 12));
      await emit(11, now);
      expect(service.currentActiveSteps, 9);
    },
  );
}
