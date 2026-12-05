import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/ios_multisensor_iod_classifier.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/iod_composite_classifier.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/native_sensor_platform_channel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  final start = DateTime.utc(2026, 12, 5);

  test('Apple ambiguity policy preserves the existing Android zero pair', () {
    final service = IodSensorAcquisitionService(
      nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: true),
      now: () => start,
    );
    addTearDown(service.dispose);
    service.updatePosition(
      Position.fromMap({
        'latitude': 1.0,
        'longitude': 1.0,
        'accuracy': 50.0,
        'timestamp': start.millisecondsSinceEpoch,
      }),
    );
    expect(service.snapshotNow().speed, 0);
  });

  test(
    'Apple bridge omission stays unavailable through acquisition and live IOD',
    () {
      double? posterior(Map<String, double> fields, double? expectedSpeed) {
        var now = start;
        final service = IodSensorAcquisitionService(
          nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: false),
          now: () => now,
        );
        addTearDown(service.dispose);
        final live = IodCompositeClassifier.liveMobile();
        double? result;
        for (var second = 0; second < 6; second++) {
          now = start.add(Duration(seconds: second));
          service.updatePosition(
            Position.fromMap({
              'latitude': 1.0,
              'longitude': 1.0,
              'accuracy': 50.0,
              'timestamp': now.millisecondsSinceEpoch,
              ...fields,
            }),
          );
          final snapshot = service.snapshotNow();
          expect(snapshot.speed, expectedSpeed);
          final withFixtureImu = IodSensorSnapshot.fromJson({
            ...snapshot.toJson(),
            'has_imu_data': true,
            'accel_magnitude_mean': 2.0,
            'magnetic_magnitude_mean': 44.0,
            'step_delta': 1,
          });
          result = live.predict(withFixtureImu).deepIodOutdoorProbability;
        }
        expect(result, isNotNull);
        return result;
      }

      final missing = posterior({}, null);
      expect(posterior({'speed': 0, 'speed_accuracy': 0}, null), missing);
      expect(posterior({'speed': 1, 'speed_accuracy': 0}, 1), missing);
      expect(posterior({'speed': 0, 'speed_accuracy': 1}, 0), isNot(missing));
    },
  );

  IodSensorSnapshot gps(double? speed) => IodSensorSnapshot(
    timestamp: start,
    hasGpsFix: true,
    horizontalAccuracy: 50,
    speed: speed,
    stepDelta: 1,
  );

  test('unavailable or invalid native speed cannot become a measured zero', () {
    final reference = IosMultiSensorIodClassifier().classify(gps(1));
    for (final speed in [null, -1.0, double.nan, double.infinity]) {
      final actual = IosMultiSensorIodClassifier().classify(gps(speed));
      expect(
        actual.deepIodOutdoorProbability,
        reference.deepIodOutdoorProbability,
      );
    }
    final measuredZero = IosMultiSensorIodClassifier().classify(gps(0));
    expect(
      measuredZero.deepIodOutdoorProbability,
      isNot(reference.deepIodOutdoorProbability),
    );
  });

  test('invalid pressure or delta cannot fabricate a floor transition', () {
    for (final (pressure, delta) in [
      (0.0, 1.0),
      (-1.0, 1.0),
      (double.nan, 1.0),
      (double.infinity, 1.0),
      (1013.0, double.infinity),
      (1013.0, double.nan),
    ]) {
      final result = IosMultiSensorIodClassifier().classify(
        IodSensorSnapshot(
          timestamp: start,
          hasBarometer: true,
          pressureHpa: pressure,
          pressureDelta10sHpa: delta,
        ),
      );
      expect(result.state, IndoorOutdoorState.unknown);
      expect(result.deepIodOutdoorProbability, isNull);
    }
  });

  for (final mode in IosIodEvaluationMode.values) {
    test(
      '$mode ignores duplicate/reversed epochs without changing next output',
      () {
        final control = IosMultiSensorIodClassifier(mode: mode);
        final actual = IosMultiSensorIodClassifier(mode: mode);
        IodSensorSnapshot frame(int second) => IodSensorSnapshot(
          timestamp: start.add(Duration(seconds: second)),
          hasImuData: true,
          magneticMagnitudeMean: 44 + second / 10,
          accelMagnitudeMean: 2,
          hasGpsFix: true,
          horizontalAccuracy: 8,
          speed: 2,
          hasDaytimeContext: true,
        );
        for (var second = 0; second < 8; second++) {
          control.classify(frame(second));
          actual.classify(frame(second));
        }
        for (final second in [7, 6]) {
          expect(
            actual.classify(frame(second)).state,
            IndoorOutdoorState.unknown,
          );
          expect(actual.bufferedEpochs, 8);
        }
        final expected = control.classify(frame(8)).deepIodOutdoorProbability;
        expect(expected, isNotNull);
        expect(actual.classify(frame(8)).deepIodOutdoorProbability, expected);
      },
    );
  }
}
