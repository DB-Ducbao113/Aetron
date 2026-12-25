import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/temporal_environment_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final origin = DateTime.utc(2026, 12, 5);
  const config = TemporalEnvironmentCalibration(
    magneticVarianceThreshold: 100,
    gpsAccuracyThresholdMeters: 10,
    reference: 'synthetic-contract-only',
  );
  IodSensorSnapshot sample(
    int second, {
    double? mag = 50,
    double? accuracy = 5,
    int? age = 0,
  }) => IodSensorSnapshot(
    timestamp: origin.add(Duration(seconds: second)),
    hasImuData: mag != null,
    magneticMagnitudeMean: mag,
    hasGpsFix: accuracy != null,
    horizontalAccuracy: accuracy,
    gpsFixAgeSeconds: age,
  );
  test(
    'ten-epoch sample variance and quality jointly identify both classes',
    () {
      final c = TemporalEnvironmentClassifier(calibration: config);
      for (var i = 0; i < 9; i++) {
        expect(c.update(sample(i)).label, TemporalEnvironmentLabel.uncertain);
      }
      expect(c.update(sample(9)).label, TemporalEnvironmentLabel.outdoor);
      c.reset();
      TemporalEnvironmentDecision? decision;
      for (var i = 0; i < 10; i++) {
        decision = c.update(sample(i, mag: i.isEven ? 40 : 60, accuracy: 50));
      }
      expect(decision!.magneticTemporalVariance, closeTo(1000 / 9, 1e-10));
      expect(decision.label, TemporalEnvironmentLabel.indoor);
    },
  );
  test('weak or missing GPS alone, and conflicting cues, always abstain', () {
    for (final (mag, accuracy, age) in [
      (50.0, 50.0, 0),
      (null, 50.0, 0),
      (50.0, null, null),
    ]) {
      final c = TemporalEnvironmentClassifier(calibration: config);
      for (var i = 0; i < 10; i++) {
        c.update(sample(i, mag: mag, accuracy: accuracy, age: age));
      }
      expect(c.current.label, TemporalEnvironmentLabel.uncertain);
    }
    final c = TemporalEnvironmentClassifier(calibration: config);
    for (var i = 0; i < 10; i++) {
      c.update(sample(i, mag: i.isEven ? 40 : 60, accuracy: 5));
    }
    expect(c.current.label, TemporalEnvironmentLabel.uncertain);
  });
  test('an observed outage needs independent magnetic variation', () {
    final c = TemporalEnvironmentClassifier(calibration: config);
    for (var i = 0; i < 10; i++) {
      c.update(sample(i, mag: i.isEven ? 40 : 60, accuracy: null, age: 6));
    }
    expect(c.current.label, TemporalEnvironmentLabel.indoor);
  });
  test(
    'duplicate, gap, missing and future samples cannot complete a window',
    () {
      final c = TemporalEnvironmentClassifier(calibration: config);
      for (var i = 0; i < 9; i++) {
        c.update(sample(i));
      }
      expect(c.update(sample(8)).label, TemporalEnvironmentLabel.uncertain);
      expect(c.update(sample(10)).label, TemporalEnvironmentLabel.uncertain);
      expect(
        c.update(sample(11, mag: null)).label,
        TemporalEnvironmentLabel.uncertain,
      );
      for (var i = 12; i < 21; i++) {
        c.update(sample(i));
      }
      expect(
        c
            .update(
              sample(21),
              receivedAt: origin.add(const Duration(seconds: 20)),
            )
            .label,
        TemporalEnvironmentLabel.uncertain,
      );
      expect(c.update(sample(21)).label, TemporalEnvironmentLabel.outdoor);
    },
  );
  test('missing calibration never installs an empirical threshold', () {
    final c = TemporalEnvironmentClassifier();
    for (var i = 0; i < 10; i++) {
      c.update(sample(i, mag: i.isEven ? 40 : 60, accuracy: 50));
    }
    expect(c.current.label, TemporalEnvironmentLabel.uncertain);
    expect(
      () => TemporalEnvironmentClassifier(
        calibration: const TemporalEnvironmentCalibration(
          magneticVarianceThreshold: -1,
          gpsAccuracyThresholdMeters: 5,
          reference: 'x',
        ),
      ),
      throwsArgumentError,
    );
  });
  test(
    'fast snapshots cannot masquerade as ten1Hz epochs and zero GPS accuracy is invalid',
    () {
      final fast = TemporalEnvironmentClassifier(calibration: config);
      for (var i = 0; i < 10; i++) {
        fast.update(
          IodSensorSnapshot(
            timestamp: origin.add(Duration(milliseconds: i * 100)),
            hasImuData: true,
            magneticMagnitudeMean: 50,
            hasGpsFix: true,
            horizontalAccuracy: 5,
            gpsFixAgeSeconds: 0,
          ),
        );
      }
      expect(fast.current.label, TemporalEnvironmentLabel.uncertain);
      final zero = TemporalEnvironmentClassifier(calibration: config);
      for (var i = 0; i < 10; i++) {
        zero.update(sample(i, accuracy: 0));
      }
      expect(zero.current.label, TemporalEnvironmentLabel.uncertain);
    },
  );
}
