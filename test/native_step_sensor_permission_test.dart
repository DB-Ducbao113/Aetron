import 'package:fitness_exercise_application/core/services/sensor/native_step_sensor_adapter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const methods = MethodChannel('com.aetron.app/step_sensor');
  const events = MethodChannel('com.aetron.app/step_sensor_events');

  for (final grant in [true, false]) {
    test('native first-use permission ($grant) controls sensor start', () async {
      final messenger = TestDefaultBinaryMessengerBinding
          .instance
          .defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(methods, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'checkStatus' => {'isAvailable': true, 'hasPermission': false},
          'requestPermission' => grant,
          'startTracking' || 'stopTracking' => true,
          _ => throw MissingPluginException(call.method),
        };
      });
      messenger.setMockMethodCallHandler(events, (_) async => null);
      final adapter = NativeStepSensorAdapter();
      addTearDown(() async {
        await adapter.stopStream();
        adapter.dispose();
        messenger.setMockMethodCallHandler(methods, null);
        messenger.setMockMethodCallHandler(events, null);
      });

      if (grant) {
        await adapter.startStream();
        expect(calls, ['checkStatus', 'requestPermission', 'startTracking']);
      } else {
        await expectLater(
          adapter.startStream(),
          throwsA(predicate((Object error) =>
              error.toString().contains('activity_permission_denied'))),
        );
        expect(calls, ['checkStatus', 'requestPermission']);
      }
    });
  }
}
