import 'package:fitness_exercise_application/core/services/sensor/composite_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/native_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/pedometer_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const methods = MethodChannel('com.aetron.app/step_sensor');
  const events = MethodChannel('com.aetron.app/step_sensor_events');

  test(
    'background step startup never re-prompts after motion was declined',
    () async {
      const permissions = MethodChannel(
        'flutter.baseflow.com/permissions/methods',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(permissions, (call) async {
        calls.add(call.method);
        return call.method == 'requestPermissions' ? <int, int>{19: 0} : 0;
      });
      final adapter = _PermissionRequired();
      final service = StepTrackingService(adapter: adapter);
      addTearDown(() async {
        service.dispose();
        messenger.setMockMethodCallHandler(permissions, null);
      });
      await expectLater(
        service.startTracking(activityType: 'running'),
        throwsException,
      );
      expect(calls, ['checkPermissionStatus']);
      expect(adapter.isStreaming, isFalse);
      expect(service.isTracking, isFalse);
    },
  );

  test('a native stream error switches once to the OS plugin', () async {
    final native = _NativeStub();
    final plugin = _PluginStub();
    final adapter = CompositeStepSensorAdapter(
      nativeAdapter: native,
      fallbackAdapter: plugin,
    );
    final published = <StepSensorSource>[];
    final subscription = adapter.sampleStream.listen(
      (s) => published.add(s.source),
    );
    addTearDown(() async {
      await subscription.cancel();
      await adapter.stopStream();
      adapter.dispose();
    });
    await adapter.startStream();
    expect(native.sensor.isStreaming, isTrue);
    expect(plugin.sensor.isStreaming, isFalse);
    native.sensor.emitSample(
      rawSteps: 100,
      source: StepSensorSource.iosCoreMotion,
    );
    await Future<void>.delayed(Duration.zero);

    native.sensor.emitError(StateError('native stream failure'));
    native.sensor.emitError(StateError('duplicate error'));
    await Future<void>.delayed(Duration.zero);
    expect(native.sensor.isStreaming, isFalse);
    expect(plugin.starts, 1);
    plugin.sensor.emitSample(
      rawSteps: 1000,
      source: StepSensorSource.pedometerPlugin,
    );
    await Future<void>.delayed(Duration.zero);
    expect(published, [
      StepSensorSource.iosCoreMotion,
      StepSensorSource.pedometerPlugin,
    ]);

    await adapter.stopStream();
    expect(plugin.sensor.isStreaming, isFalse);

    await adapter.startStream();
    native.sensor.emitError(StateError('native disconnected at stop'));
    await adapter.stopStream();
    expect(native.sensor.isStreaming, isFalse);
    expect(plugin.starts, 1);
  });

  for (final grant in [true, false]) {
    test(
      'native first-use permission ($grant) controls sensor start',
      () async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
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
            throwsA(
              predicate(
                (Object error) =>
                    error.toString().contains('activity_permission_denied'),
              ),
            ),
          );
          expect(calls, ['checkStatus', 'requestPermission']);
        }
      },
    );
  }
}

mixin _Stub on StepSensorAdapter {
  final sensor = MockStepSensorAdapter();
  int starts = 0;

  @override
  Stream<StepSensorSample> get sampleStream => sensor.sampleStream;

  @override
  Future<StepSensorStatus> checkStatus() => sensor.checkStatus();

  @override
  Future<void> startStream() {
    starts++;
    return sensor.startStream();
  }

  @override
  Future<void> stopStream() => sensor.stopStream();

  @override
  void dispose() => sensor.dispose();
}

class _NativeStub extends NativeStepSensorAdapter with _Stub {}

class _PluginStub extends PedometerStepSensorAdapter with _Stub {}

class _PermissionRequired extends MockStepSensorAdapter {
  @override
  bool get requiresSystemPermissions => true;
}
