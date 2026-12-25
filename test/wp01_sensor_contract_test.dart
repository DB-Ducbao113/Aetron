import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/xu_running_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/native_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/native_sensor_platform_channel.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'helpers/benchmark/uliss_replay.dart';
import 'helpers/iod/ciod_dataset_adapter.dart';

const _codec = StandardMethodCodec();

void _deliver(String channel, Object payload) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        channel,
        _codec.encodeSuccessEnvelope(payload),
        null,
      );
}

class _BarometerAvailability extends NativeSensorPlatformChannel {
  final Map<String, bool> availability;
  _BarometerAvailability(this.availability) : super(isAndroidOverride: false);
  @override
  Future<Map<String, bool>> checkAvailability() async => availability;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final availability in [
    {'hasBarometer': false},
    {'hasBarometer': true, 'canReadBarometer': false},
    {'hasBarometer': true, 'canReadBarometer': true},
  ]) {
    testWidgets('barometer availability $availability and stopped startup', (
      tester,
    ) async {
      final canRead =
          availability['hasBarometer'] == true &&
          availability['canReadBarometer'] == true;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const methods = MethodChannel('dev.fluttercommunity.plus/sensors/method');
      messenger.setMockMethodCallHandler(methods, (_) async => null);
      for (final channel in ['user_accel', 'magnetometer', 'gyroscope']) {
        messenger.setMockMethodCallHandler(
          MethodChannel('dev.fluttercommunity.plus/sensors/$channel'),
          (_) async => null,
        );
      }
      var barometerListens = 0;
      const barometer = MethodChannel(
        'dev.fluttercommunity.plus/sensors/barometer',
      );
      messenger.setMockMethodCallHandler(barometer, (call) async {
        if (call.method == 'listen') {
          barometerListens++;
          if (!canRead) {
            throw PlatformException(
              code: 'UNAVAILABLE',
              message: 'Barometer unavailable',
            );
          }
        }
        return null;
      });
      final service = IodSensorAcquisitionService(
        nativeChannel: _BarometerAvailability(availability),
      );
      final epochs = <IodSensorSnapshot>[];
      final subscription = service.snapshotStream.listen(epochs.add);
      try {
        service.start();
        service.stop();
        await tester.pump();
        expect(
          barometerListens,
          0,
          reason: 'Stopped acquisition cannot subscribe after the probe',
        );
        service.start();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(barometerListens, canRead ? 1 : 0);
        expect(epochs.single.hasBarometer, false);
        expect(epochs.single.pressureHpa, isNull);
        expect(tester.takeException(), isNull);
      } finally {
        service.stop();
        service.dispose();
        unawaited(subscription.cancel());
        await tester.pump();
        messenger.setMockMethodCallHandler(methods, null);
        for (final channel in [
          'user_accel',
          'magnetometer',
          'gyroscope',
          'barometer',
        ]) {
          messenger.setMockMethodCallHandler(
            MethodChannel('dev.fluttercommunity.plus/sensors/$channel'),
            null,
          );
        }
      }
    });
  }

  test('iOS probes actual barometer hardware availability', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    const channel = MethodChannel('com.aetron.app/sensors_check');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var probes = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      probes++;
      expect(call.method, 'checkSensorAvailability');
      return {
        'hasLightSensor': false,
        'hasGnssStatus': false,
        'hasBarometer': false,
        'canReadBarometer': false,
      };
    });
    try {
      final available = await NativeSensorPlatformChannel().checkAvailability();
      expect(probes, 1);
      expect(available['hasBarometer'], false);
      expect(available['canReadBarometer'], false);
    } finally {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  test('Core Location bridge units, signed accuracy and UTC milliseconds', () {
    final position = Position.fromMap({
      'latitude': 10.8,
      'longitude': 106.7,
      'timestamp': 1796083200123.75,
      'accuracy': -1.0,
      'altitude': 15.0,
      'altitude_accuracy': 2.0,
      'heading': 123.0,
      'heading_accuracy': 5.0,
      'speed': 0.0,
      'speed_accuracy': 0.4,
    });
    expect(position.latitude, 10.8);
    expect(position.longitude, 106.7);
    expect(position.timestamp.isUtc, isTrue);
    expect(position.timestamp.millisecondsSinceEpoch, 1796083200123);
    expect(position.accuracy, -1);
    expect(position.altitude, 15);
    expect(position.altitudeAccuracy, 2);
    expect(position.heading, 123);
    expect(position.headingAccuracy, 5);
    expect(position.speed, 0);
    expect(position.speedAccuracy, 0.4);

    final omitted = Position.fromMap({
      'latitude': 10.8,
      'longitude': 106.7,
      'timestamp': 1796083200123,
    });
    // The Dart bridge defaults these fields to zero. A zero alone is
    // insufficient evidence of motion state, course, or valid altitude.
    expect(omitted.speedAccuracy, 0);
    expect(omitted.headingAccuracy, 0);
    expect(omitted.altitudeAccuracy, 0);
  });

  test(
    'CMPedometer Dart channel retains delayed time and optional cadence',
    () async {
      const methods = MethodChannel('com.aetron.app/step_sensor');
      const eventName = 'com.aetron.app/step_sensor_events';
      const events = MethodChannel(eventName);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <String>[];
      final subscriptions = <String>[];
      final adapter = NativeStepSensorAdapter();
      final samples = <StepSensorSample>[];
      final listener = adapter.sampleStream.listen(samples.add);
      messenger.setMockMethodCallHandler(methods, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'checkStatus' => {
            'isAvailable': true,
            'hasPermission': true,
            'isCadenceAvailable': true,
            'isHistoricalQueryAvailable': true,
          },
          'queryHistoricalSteps' => {
            'steps': 7,
            'startMs': (call.arguments as Map)['startMs'],
            'endMs': (call.arguments as Map)['endMs'],
          },
          _ => null,
        };
      });
      messenger.setMockMethodCallHandler(events, (call) async {
        subscriptions.add(call.method);
        return null;
      });

      const timestampMs = 1700000000123;
      final origin = DateTime.fromMillisecondsSinceEpoch(
        timestampMs,
        isUtc: true,
      );
      try {
        final start = adapter.startStream();
        await Future<void>.delayed(Duration.zero);
        await start;
        for (final packet in [
          {'rawSteps': 35, 'timestampMs': timestampMs, 'nativeCadenceSps': 0},
          {'rawSteps': 41, 'timestampMs': timestampMs + 8000},
        ]) {
          _deliver(eventName, {...packet, 'source': 'iosCoreMotion'});
        }
        await Future<void>.delayed(Duration.zero);
        expect(samples.map((sample) => sample.rawSteps), [35, 41]);
        expect(
          samples.map((sample) => sample.source),
          List.filled(2, StepSensorSource.iosCoreMotion),
        );
        expect(samples.first.timestamp, origin);
        expect(samples.first.receivedTimestamp!.isAfter(origin), isTrue);
        expect(
          samples.last.timestamp.difference(origin),
          const Duration(seconds: 8),
        );
        expect(samples.map((sample) => sample.nativeCadenceStepsPerSec), [
          0.0,
          null,
        ]);

        final end = origin.add(const Duration(seconds: 9));
        final query = adapter.queryHistoricalSteps(origin, end);
        await Future<void>.delayed(Duration.zero);
        final history = (await query)!;
        expect(history.start, origin);
        expect(history.end, end);
        expect(history.steps, 7);

        final stop = adapter.stopStream();
        await Future<void>.delayed(Duration.zero);
        await stop;
        _deliver(eventName, {
          'rawSteps': 42,
          'timestampMs': timestampMs + 9000,
        });
        await Future<void>.delayed(Duration.zero);
        expect(samples, hasLength(2));
        expect(calls, [
          'checkStatus',
          'startTracking',
          'queryHistoricalSteps',
          'stopTracking',
        ]);
        expect(subscriptions, ['listen', 'cancel']);
      } finally {
        await listener.cancel();
        adapter.dispose();
        await Future<void>.delayed(Duration.zero);
        messenger.setMockMethodCallHandler(methods, null);
        messenger.setMockMethodCallHandler(events, null);
      }
    },
  );

  testWidgets('IOD platform input buckets and stop/restart isolate epochs', (
    tester,
  ) async {
    const services = <String, String>{
      'user_accel': 'setUserAccelerometerSamplingPeriod',
      'magnetometer': 'setMagnetometerSamplingPeriod',
      'gyroscope': 'setGyroscopeSamplingPeriod',
      'barometer': 'setBarometerSamplingPeriod',
    };
    const method = MethodChannel('dev.fluttercommunity.plus/sensors/method');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final intervals = <String, Object?>{};
    messenger.setMockMethodCallHandler(method, (call) async {
      intervals[call.method] = call.arguments;
      return null;
    });
    for (final channel in services.keys) {
      messenger.setMockMethodCallHandler(
        MethodChannel('dev.fluttercommunity.plus/sensors/$channel'),
        (_) async => null,
      );
    }
    final acquisition = IodSensorAcquisitionService(
      nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: false),
    );
    final rawMotion = <MotionSensorObservation>[];
    final motionListener = acquisition.motionStream.listen(rawMotion.add);
    final epochs = <IodSensorSnapshot>[];
    final listener = acquisition.snapshotStream.listen(epochs.add);
    void packet(String channel, List<double> values) =>
        _deliver('dev.fluttercommunity.plus/sensors/$channel', values);

    try {
      acquisition.start();
      await tester.pump();
      expect(intervals, {for (final method in services.values) method: 200000});
      // Event time and arrival bucket intentionally differ.
      packet('user_accel', [3, 4, 0, 1700000000000000]);
      packet('user_accel', [0, 0, 0, 1700000200000000]);
      packet('magnetometer', [0, 0, 40, 1700000000000000]);
      packet('gyroscope', [2, 0, 0, 1700000000000000]);
      packet('barometer', [1013.25, 1700000000000000]);
      packet('barometer', [0, 1700000001000000]);
      acquisition.addStepDelta(3);
      acquisition.addStepDelta(-1);
      await tester.pump(const Duration(milliseconds: 999));
      expect(epochs, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      final first = epochs.single;
      expect(rawMotion.first.timestamp.microsecondsSinceEpoch, 1700000000000000);
      expect(rawMotion.first.magnitude, 5);
      expect(first.accelMagnitudeMean, closeTo(2.5, 1e-12));
      expect(first.accelVariance, closeTo(12.5, 1e-12));
      expect(first.magneticMagnitudeMean, 40);
      expect(first.magneticVariance, isNull);
      expect(first.gyroMagnitudeMean, 2);
      expect(first.pressureHpa, 1013.25);
      expect(first.stepDelta, 3);
      expect(first.hasGnssStatus, isFalse);
      expect(first.hasLightSensor, isFalse);
      expect(first.hasWifiScan, isFalse);
      expect(first.hasBleScan, isFalse);

      await tester.pump(const Duration(seconds: 1));
      expect(epochs.last.hasImuData, isFalse);
      expect(epochs.last.pressureHpa, 1013.25);
      expect(epochs.last.stepDelta, 0);
      acquisition.stop();
      await tester.pump(const Duration(seconds: 1));
      expect(epochs, hasLength(2));
      acquisition.start();
      await tester.pump(const Duration(seconds: 1));
      expect(epochs, hasLength(3));
      expect(epochs.last.hasBarometer, isFalse);
      acquisition.stop();
      await tester.pump();
      acquisition.startWorkoutMotion();
      await tester.pump();
      expect(intervals['setUserAccelerometerSamplingPeriod'], 50000);
      expect(intervals['setGyroscopeSamplingPeriod'], 50000);
      expect(intervals['setMagnetometerSamplingPeriod'], 200000);

    } finally {
      acquisition.dispose();
      unawaited(listener.cancel());
      unawaited(motionListener.cancel());
      await tester.pump();
      messenger.setMockMethodCallHandler(method, null);
      for (final channel in services.keys) {
        messenger.setMockMethodCallHandler(
          MethodChannel('dev.fluttercommunity.plus/sensors/$channel'),
          null,
        );
      }
    }
  });

  test('Oak and Xu grids agree on piecewise-linear oversampling', () {
    int oak({required bool insertSamples}) {
      final detector = ForestOakStepDetector();
      var count = 0;
      const period = 100000;
      double signal(int i) => 9.81 + 3 * math.sin(2 * math.pi * i / 5);
      for (var i = 0; i <= 110; i++) {
        final sample = signal(i);
        count += detector.addSample(i * period, 0, 0, sample);
        if (insertSamples) {
          count += detector.addSample(
            i * period + 30000,
            0,
            0,
            sample + 0.3 * (signal(i + 1) - sample),
          );
        }
      }
      return count;
    }

    List<int> xu({required bool insertSamples}) {
      final detector = XuRunningStepDetector();
      final events = <int>[];
      const period = 20000;
      double signal(int i) => 9.81 + 4 * math.sin(2 * math.pi * (i + 2) / 20);
      for (var i = 0; i <= 500; i++) {
        final sample = signal(i);
        events.addAll(detector.addSample(i * period, 0, 0, sample));
        if (insertSamples) {
          events.addAll(
            detector.addSample(
              i * period + 7000,
              0,
              0,
              sample + 0.35 * (signal(i + 1) - sample),
            ),
          );
        }
      }
      return events;
    }

    final oakReference = oak(insertSamples: false);
    expect(oakReference, greaterThan(0));
    expect(oak(insertSamples: true), oakReference);
    final xuReference = xu(insertSamples: false);
    expect(xuReference, isNotEmpty);
    expect(xu(insertSamples: true), xuReference);
    expect(xuReference.every((time) => time % 20000 == 0), isTrue);
  });

  test(
    'ULISS parser converts seconds/nanoseconds at microsecond resolution',
    () {
      final folder = Directory.systemTemp.createTempSync('wp01-uliss-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final file = File('${folder.path}/acceleration.txt');
      file.writeAsStringSync(
        'sec ns x y z\n12 1234 1 -2 9.81\n12 1999 0 0 0\n',
      );
      expect(readUlissAcceleration(file), [
        (12000001, 1.0, -2.0, 9.81),
        (12000002, 0.0, 0.0, 0.0),
      ]);
      file.writeAsStringSync('12 1000 NaN 0 0\n');
      expect(() => readUlissAcceleration(file), throwsFormatException);
    },
  );

  test(
    'CIOD groups recordings and keeps IO labels out of feature snapshots',
    () async {
      final folder = Directory.systemTemp.createTempSync('wp01-ciod-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final file = File('${folder.path}/ciod.csv');
      final flippedFile = File('${folder.path}/relabeled.csv');
      const header =
          'RSRP,RSRQ,Light,Mag,Acc,Sound,Proximity,Daytime,New_Recording,IO\n';
      const rows = ['-80,-5,0,40,0,12,4,1,1', ',,,42,,15,,0,0', ',,,48,,,,0,1'];
      file.writeAsStringSync(
        header +
            rows.indexed
                .map((row) => '${row.$2},${row.$1.isEven ? 1 : 0}')
                .join('\n'),
      );
      flippedFile.writeAsStringSync(
        header +
            rows.indexed
                .map((row) => '${row.$2},${row.$1.isEven ? 0 : 1}')
                .join('\n'),
      );

      final samples = await CiodDatasetAdapter.parseCsvFile(file: file);
      final flipped = await CiodDatasetAdapter.parseCsvFile(file: flippedFile);
      expect(samples.map((sample) => sample.sequenceIndex), [0, 1, 0]);
      expect(samples.map((sample) => sample.sessionId), [
        'CIOD_session_1',
        'CIOD_session_1',
        'CIOD_session_2',
      ]);
      expect(samples.first.groundTruth, IndoorOutdoorState.indoor);
      expect(flipped.first.groundTruth, IndoorOutdoorState.outdoor);
      expect(samples.first.snapshot.ambientLux, 0);
      expect(samples[1].snapshot.ambientLux, isNull);
      expect(samples.first.snapshot.accelMagnitudeMean, 0);
      expect(samples[1].snapshot.accelMagnitudeMean, isNull);
      expect(
        samples.map((sample) => sample.snapshot.toJson()),
        flipped.map((sample) => sample.snapshot.toJson()),
      );
      expect(samples.every((sample) => !sample.snapshot.hasGnssStatus), isTrue);
    },
  );
}
