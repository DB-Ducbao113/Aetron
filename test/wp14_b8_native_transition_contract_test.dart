import 'dart:async';

import 'package:fitness_exercise_application/core/services/sensor/composite_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

class _HostComposite extends CompositeStepSensorAdapter {
  @override
  bool get requiresSystemPermissions => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final failures in [1, 2]) {
    test(
      'Walking keeps native distance continuous after $failures raw failures',
      () async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const methods = MethodChannel('com.aetron.app/step_sensor');
        const events = MethodChannel('com.aetron.app/step_sensor_events');
        var nativeStarts = 0;
        var nativeStops = 0;
        messenger.setMockMethodCallHandler(methods, (call) async {
          if (call.method == 'checkStatus') {
            return {
              'isAvailable': true,
              'hasPermission': true,
              'isDistanceAvailable': true,
            };
          }
          if (call.method == 'startTracking') nativeStarts++;
          if (call.method == 'stopTracking') nativeStops++;
          return true;
        });
        messenger.setMockMethodCallHandler(events, (_) async => null);
        final raw = StreamController<AccelerometerEvent>.broadcast(sync: true);
        final fallback = _HostComposite();
        final research = ResearchWalkingStepSensorAdapter(
          fallback: fallback,
          rawStream: () => raw.stream,
        );
        final service = StepTrackingService(
          adapter: fallback,
          researchAdapter: research,
        );
        final updates = <WorkoutStepUpdate>[];
        final sub = service.updateStream.listen(updates.add);
        final origin = DateTime.now().toUtc().subtract(
          const Duration(seconds: 20),
        );

        void sendNative(int second, int steps, double meters) {
          messenger.handlePlatformMessage(
            events.name,
            const StandardMethodCodec().encodeSuccessEnvelope({
              'timestampMs': origin
                  .add(Duration(seconds: second))
                  .millisecondsSinceEpoch,
              'rawSteps': steps,
              'distance': meters,
              'source': 'iosCoreMotion',
            }),
            null,
          );
        }

        try {
          final ready = service.startTracking(
            activityType: 'Walking',
            useResearchImu: true,
          );
          await pumpEventQueue();
          raw.add(AccelerometerEvent(0, 9.81, 0, origin));
          await ready;
          await pumpEventQueue();
          expect(nativeStarts, 1);

          sendNative(1, 100, 100);
          sendNative(2, 110, 110);
          await pumpEventQueue();
          expect(updates.last.source, StepSensorSource.forestOak);
          expect(updates.last.nativeDistanceDeltaMeters, 10.0);
          final priorStops = nativeStops;

          for (var i = 0; i < failures; i++) {
            raw.addError(StateError('synthetic accelerometer failure'));
          }
          await pumpEventQueue();
          sendNative(3, 111, 111);
          sendNative(4, 112, 112);
          sendNative(5, 122, 122);
          await pumpEventQueue();

          final native = updates
              .where((event) => event.source == StepSensorSource.iosCoreMotion)
              .toList();
          expect(native.map((event) => event.activeSessionSteps), [0, 1, 11]);
          expect(
            [
              nativeStarts,
              nativeStops - priorStops,
              ...native.map((event) => event.nativeDistanceDeltaMeters),
            ],
            [1, 0, 1.0, 1.0, 10.0],
          );
        } finally {
          service.stopTracking();
          await pumpEventQueue();
          await sub.cancel();
          await raw.close();
          service.dispose();
          messenger.setMockMethodCallHandler(methods, null);
          messenger.setMockMethodCallHandler(events, null);
        }
      },
    );
  }
}
