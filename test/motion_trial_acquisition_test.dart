import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/sensor/native_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/native_sensor_platform_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'original native reports survive validation and distance rebasing',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const control = MethodChannel('com.aetron.app/step_sensor');
      const events = MethodChannel('com.aetron.app/step_sensor_events');
      var listens = 0;
      messenger.setMockMethodCallHandler(
        control,
        (call) async => call.method == 'checkStatus'
            ? {'isAvailable': true, 'hasPermission': true}
            : true,
      );
      messenger.setMockMethodCallHandler(events, (call) async {
        if (call.method == 'listen') listens++;
        return null;
      });
      final adapter = NativeStepSensorAdapter();
      final reports = <Map<Object?, Object?>>[];
      final samples = <StepSensorSample>[];
      final a = adapter.nativeReportStream.listen((r) => reports.add(r.report));
      final b = adapter.sampleStream.listen(samples.add);
      try {
        await adapter.startStream();
        final start = DateTime.now()
            .subtract(const Duration(seconds: 3))
            .millisecondsSinceEpoch;
        for (final report in [
          {
            'rawSteps': 10,
            'distance': 5.0,
            'timestampMs': start,
            'source': 'iosCoreMotion',
          },
          {
            'rawSteps': 12,
            'distance': 6.4,
            'timestampMs': start + 1000,
            'source': 'iosCoreMotion',
          },
          {
            'rawSteps': 12,
            'distance': 999.0,
            'timestampMs': start + 1000,
            'source': 'iosCoreMotion',
          },
        ]) {
          await messenger.handlePlatformMessage(
            events.name,
            const StandardMethodCodec().encodeSuccessEnvelope(report),
            (_) {},
          );
        }
        await pumpEventQueue();
        expect(listens, 1);
        expect(reports.map((r) => r['distance']), [5.0, 6.4, 999.0]);
        expect(samples, hasLength(2));
        expect(samples[0].nativeDistanceMeters, 0);
        expect(samples[1].nativeDistanceMeters, closeTo(1.4, 1e-12));
        expect(() => reports.first['distance'] = 0, throwsUnsupportedError);
      } finally {
        await a.cancel();
        await b.cancel();
        await adapter.stopStream();
        adapter.dispose();
        await pumpEventQueue();
        messenger.setMockMethodCallHandler(control, null);
        messenger.setMockMethodCallHandler(events, null);
      }
    },
  );
  test('trial vectors reuse acquisition captures and subscriptions', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final listens = <String, int>{};
    for (final suffix in [
      'method',
      'user_accel',
      'gyroscope',
      'magnetometer',
      'barometer',
    ]) {
      final channel = MethodChannel(
        'dev.fluttercommunity.plus/sensors/$suffix',
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listen') {
          listens.update(suffix, (n) => n + 1, ifAbsent: () => 1);
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    final now = DateTime.utc(2026);
    final service = IodSensorAcquisitionService(
      now: () => now,
      nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: false),
    );
    final vectors =
        <
          ({
            MotionSensorKind kind,
            DateTime timestamp,
            double x,
            double y,
            double z,
          })
        >[];
    final magnitudes = <MotionSensorObservation>[];
    final a = service.motionVectorStream.listen(vectors.add);
    final b = service.motionStream.listen(magnitudes.add);
    service.startWorkoutMotion();
    await pumpEventQueue();
    for (final sensor in ['user_accel', 'gyroscope', 'magnetometer']) {
      await messenger.handlePlatformMessage(
        'dev.fluttercommunity.plus/sensors/$sensor',
        const StandardMethodCodec().encodeSuccessEnvelope([
          3.0,
          4.0,
          0.0,
          now.microsecondsSinceEpoch.toDouble(),
        ]),
        (_) {},
      );
    }
    await pumpEventQueue();
    expect(vectors, hasLength(3));
    expect(magnitudes, hasLength(3));
    for (var i = 0; i < 3; i++) {
      expect(vectors[i].x, 3);
      expect(vectors[i].y, 4);
      expect(vectors[i].timestamp.toUtc(), now);
      expect(magnitudes[i].timestamp, vectors[i].timestamp);
      expect(magnitudes[i].kind, vectors[i].kind);
      expect(magnitudes[i].magnitude, 5);
    }
    expect(listens['user_accel'], 1);
    expect(listens['gyroscope'], 1);
    expect(listens['magnetometer'], 1);
    await a.cancel();
    await b.cancel();
    service.dispose();
    await pumpEventQueue();
  });
}
