import 'dart:async';

import 'package:fitness_exercise_application/core/services/sensor/composite_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Stop releases the one native stream if Walking handover awaits startup',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const methods = MethodChannel('com.aetron.app/step_sensor');
      const events = MethodChannel('com.aetron.app/step_sensor_events');
      final pendingNative = Completer<bool>();
      var starts = 0;
      var stops = 0;
      messenger.setMockMethodCallHandler(methods, (call) async {
        if (call.method == 'checkStatus') {
          return {
            'isAvailable': true,
            'hasPermission': true,
            'isDistanceAvailable': true,
          };
        }
        if (call.method == 'startTracking') {
          starts++;
          return pendingNative.future;
        }
        if (call.method == 'stopTracking') stops++;
        return true;
      });
      messenger.setMockMethodCallHandler(events, (_) async => null);
      final raw = StreamController<AccelerometerEvent>.broadcast();
      final fallback = CompositeStepSensorAdapter();
      final research = ResearchWalkingStepSensorAdapter(
        fallback: fallback,
        rawStream: () => raw.stream,
      );
      final samples = <StepSensorSample>[];
      final subscription = research.sampleStream.listen(samples.add);
      try {
        final start = research.startStream();
        await pumpEventQueue();
        raw.add(AccelerometerEvent(0, 9.81, 0, DateTime.now().toUtc()));
        await start;
        expect(starts, 1);
        raw.addError(StateError('synthetic raw failure'));
        raw.addError(StateError('second synthetic raw failure'));
        final rawDone = raw.close();
        await pumpEventQueue();
        var completed = false;
        final stop = research.stopStream().whenComplete(() => completed = true);
        await pumpEventQueue();
        expect(completed, isFalse);
        final sampleCount = samples.length;
        pendingNative.complete(true);
        await stop;
        await rawDone;
        await pumpEventQueue();
        expect(starts, 1);
        expect(stops, 1);
        expect(samples.length, sampleCount);
      } finally {
        if (!pendingNative.isCompleted) pendingNative.complete(true);
        await research.stopStream();
        await subscription.cancel();
        await raw.close();
        research.dispose();
        fallback.dispose();
        messenger.setMockMethodCallHandler(methods, null);
        messenger.setMockMethodCallHandler(events, null);
      }
    },
  );
}
