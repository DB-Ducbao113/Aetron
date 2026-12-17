import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/native_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'native distance preserves missing values and ignores stale packets',
    () async {
      const methods = MethodChannel('com.aetron.app/step_sensor');
      const events = MethodChannel('com.aetron.app/step_sensor_events');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        methods,
        (call) async => call.method == 'checkStatus'
            ? {
                'isAvailable': true,
                'hasPermission': true,
                'isDistanceAvailable': true,
              }
            : null,
      );
      messenger.setMockMethodCallHandler(events, (_) async => null);
      final adapter = NativeStepSensorAdapter();
      final samples = <StepSensorSample>[];
      final sub = adapter.sampleStream.listen(samples.add);
      final t0 = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;
      void send(int second, int steps, Object? distance) {
        messenger.handlePlatformMessage(
          events.name,
          const StandardMethodCodec().encodeSuccessEnvelope({
            'rawSteps': steps,
            'timestampMs': t0 + second * 1000,
            'distance': distance,
            'source': 'iosCoreMotion',
          }),
          null,
        );
      }

      try {
        expect((await adapter.checkStatus()).isDistanceAvailable, isTrue);
        await adapter.startStream();
        await pumpEventQueue();
        send(0, 100, 50.0);
        send(2, 105, 54.5);
        send(2, 103, 900.0); // Same-time conflict is not a restart.
        send(1, 103, 900.0); // A late packet must not poison distance state.
        send(3, 106, null);
        send(4, 107, double.nan);
        send(5, 108, -1.0);
        send(6, 109, 'invalid');
        send(7, 110, 53.0); // Regressing distance is unavailable.
        send(8, 111, 60.25);
        send(9, 1, 1.0); // Ordered hardware counter restart.
        send(10, 3, 3.0);
        await pumpEventQueue();
        expect(samples.map((s) => s.nativeDistanceMeters), [
          0.0,
          4.5,
          null,
          null,
          null,
          null,
          null,
          10.25,
          0.0,
          2.0,
        ]);
        await adapter.stopStream();
        await adapter.startStream();
        await pumpEventQueue();
        send(20, 200, 2.0);
        send(22, 204, 5.2);
        await pumpEventQueue();
        expect(samples[samples.length - 2].nativeDistanceMeters, 0);
        expect(samples.last.nativeDistanceMeters, closeTo(3.2, 1e-12));
      } finally {
        await sub.cancel();
        await adapter.stopStream();
        adapter.dispose();
        await pumpEventQueue();
        messenger.setMockMethodCallHandler(methods, null);
        messenger.setMockMethodCallHandler(events, null);
      }
    },
  );

  test(
    'native batches keep steps and distance without deriving gait from packet spacing',
    () async {
      final adapter = MockStepSensorAdapter();
      final t0 = DateTime.now().subtract(const Duration(minutes: 2));
      final service = StepTrackingService(adapter: adapter, now: () => t0);
      final updates = <WorkoutStepUpdate>[];
      final sub = service.updateStream.listen(updates.add);

      void send(int second, int steps, double? distance) => adapter.emitSample(
        // iOS reports a session cumulative count, not a boot cumulative count.
        rawSteps: steps - 100,
        timestamp: t0.add(Duration(seconds: second)),
        capturedAt: t0.add(Duration(seconds: second)),
        nativeDistanceMeters: distance,
        source: StepSensorSource.iosCoreMotion,
      );
      try {
        await service.startTracking(activityType: 'Running');
        send(0, 100, 0);
        send(1, 120, 20); // Valid cumulative batch; no 270 spm packet clamp.
        await pumpEventQueue();
        expect(updates.last.activeSessionSteps, 20);
        expect(updates.last.nativeDistanceDeltaMeters, 20);
        expect(updates.last.nativeDistanceStartedAt, t0);
        service.pauseTracking(t0.add(const Duration(seconds: 2)));
        send(3, 125, 25);
        await pumpEventQueue();
        service.resumeTracking(t0.add(const Duration(seconds: 4)));
        send(5, 130, 30);
        await pumpEventQueue();
        expect(updates.last.activeSessionSteps, 25);
        expect(updates.last.nativeDistanceDeltaMeters, isNull);
        send(6, 130, 31.5); // Native distance may update without new steps.
        await pumpEventQueue();
        expect(updates.last.deltaSteps, 0);
        expect(updates.last.nativeDistanceDeltaMeters, 1.5);
        expect(
          updates.last.nativeDistanceStartedAt,
          t0.add(const Duration(seconds: 5)),
        );
        send(7, 131, null);
        send(8, 132, 35.0);
        await pumpEventQueue();
        // Missing distance breaks the measurement interval, so its recovery
        // establishes a baseline instead of backfilling unobserved support.
        expect(updates.last.nativeDistanceDeltaMeters, isNull);
        send(9, 133, 36.0);
        await pumpEventQueue();
        expect(updates.last.nativeDistanceDeltaMeters, 1);
        send(10, 133, 36.0);
        await pumpEventQueue();
        expect(updates.last.nativeDistanceDeltaMeters, 0);
        expect(
          updates.last.nativeDistanceStartedAt,
          t0.add(const Duration(seconds: 9)),
        );
      } finally {
        await sub.cancel();
        service.dispose();
        await pumpEventQueue();
      }
    },
  );

  test(
    'counter restart cannot collide with the uninitialized sentinel',
    () async {
      final adapter = MockStepSensorAdapter();
      final t0 = DateTime.now().subtract(const Duration(minutes: 1));
      final service = StepTrackingService(adapter: adapter, now: () => t0);

      try {
        await service.startTracking(activityType: 'Walking');
        for (final (second, steps) in [
          (0, 100),
          (10, 120),
          (11, 19),
          (12, 20),
        ]) {
          adapter.emitSample(
            rawSteps: steps,
            timestamp: t0.add(Duration(seconds: second)),
            capturedAt: t0.add(Duration(seconds: second)),
            source: StepSensorSource.androidStepCounter,
          );
          await pumpEventQueue();
        }
        expect(service.currentActiveSteps, 21);
      } finally {
        service.dispose();
        await pumpEventQueue();
      }
    },
  );

  test(
    'pause without sensor delivery requires a fresh native distance anchor',
    () async {
      final adapter = MockStepSensorAdapter();
      final service = StepTrackingService(adapter: adapter);
      final updates = <WorkoutStepUpdate>[];
      final sub = service.updateStream.listen(updates.add);
      final t0 = DateTime.now().subtract(const Duration(minutes: 1));
      try {
        await service.startTracking(activityType: 'Running');
        adapter.emitSample(
          rawSteps: 100,
          timestamp: t0,
          nativeDistanceMeters: 0,
          source: StepSensorSource.iosCoreMotion,
        );
        await pumpEventQueue();
        service.pauseTracking(t0.add(const Duration(seconds: 1)));
        service.resumeTracking(t0.add(const Duration(seconds: 5)));
        adapter.emitSample(
          rawSteps: 110,
          timestamp: t0.add(const Duration(seconds: 6)),
          nativeDistanceMeters: 10,
          source: StepSensorSource.iosCoreMotion,
        );
        await pumpEventQueue();
        expect(updates.last.nativeDistanceDeltaMeters, isNull);
      } finally {
        await sub.cancel();
        service.dispose();
        await pumpEventQueue();
      }
    },
  );
  test(
    'delayed captures from paused interval cannot reanchor resumed distance',
    () async {
      final adapter = MockStepSensorAdapter();
      final t0 = DateTime.now().subtract(const Duration(minutes: 2));
      final service = StepTrackingService(adapter: adapter, now: () => t0);
      final updates = <WorkoutStepUpdate>[];
      final sub = service.updateStream.listen(updates.add);

      void send(int second, int steps, double distance) => adapter.emitSample(
        rawSteps: steps - 100,
        timestamp: t0.add(Duration(seconds: second)),
        capturedAt: t0.add(Duration(seconds: second)),
        nativeDistanceMeters: distance,
        source: StepSensorSource.iosCoreMotion,
      );
      try {
        await service.startTracking(activityType: 'Running');
        send(0, 100, 0);
        send(1, 102, 2);
        await pumpEventQueue();
        service.pauseTracking(t0.add(const Duration(seconds: 2)));
        service.resumeTracking(t0.add(const Duration(seconds: 10)));
        send(4, 104, 4);
        send(6, 106, 6);
        await pumpEventQueue();
        expect(
          updates.last.nativeDistanceDeltaMeters,
          isNull,
          reason:
              'Both report captures belong to the paused epoch although received after resume',
        );
        send(11, 112, 12);
        await pumpEventQueue();
        expect(
          updates.last.nativeDistanceDeltaMeters,
          isNull,
          reason:
              'First capture after resume must establish the active distance anchor',
        );
        send(12, 114, 14);
        await pumpEventQueue();
        expect(updates.last.nativeDistanceDeltaMeters, 2);
      } finally {
        await sub.cancel();
        service.dispose();
        await pumpEventQueue();
      }
    },
  );
}
