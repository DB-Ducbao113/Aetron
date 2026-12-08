// Thesis verification harness. Run against the pinned application snapshot.
// Independent expected values are derived in field_math_reference.py.
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/extended_kalman_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/pratama_walking_step_length.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_running_step_length.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/temporal_environment_classifier.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';

const radius = 6378137.0;
const deg = 180 / math.pi;
const tolerance = 1e-8;
const origin = LatLng(0, 0);
LatLng point(double east, double north) =>
    LatLng(north / radius * deg, east / radius * deg);
double east(LatLng p) => p.longitude / deg * radius;
double north(LatLng p) => p.latitude / deg * radius;
void record(String label, Object? value) => print('THESIS $label: $value');

void main() {
  for (final (heading, e, n) in [(0.0, 0.0, 3.0), (90.0, 3.0, 0.0)]) {
    test('prediction heading $heading', () {
      final k = ExtendedKalmanFilter(processPosStd: .6,
          processSpeedStd: 1.2, processHeadingStd: .5,
          enableGnssCorrection: false, enableShadowMode: false);
      k.init(initialPoint: origin, initialSpeedMs: 2,
          initialHeadingDeg: heading, initialAccuracyMeters: 3);
      final result = k.predictOnly(timeDeltaSec: 1.5);
      expect(east(result.position), closeTo(e, tolerance));
      expect(north(result.position), closeTo(n, tolerance));
      expect(result.speedMs, 2);
      expect(result.headingDeg, closeTo(heading, tolerance));
      expect(result.isMeasurementApplied, isFalse);
      record('prediction_$heading', [east(result.position), north(result.position)]);
    });
  }
  test('position-only gain and Joseph covariance', () {
    final k = ExtendedKalmanFilter(processPosStd: .6,
        processSpeedStd: 1.2, processHeadingStd: .5,
        enableGnssCorrection: false, enableShadowMode: false);
    k.init(initialPoint: origin, initialSpeedMs: 0,
        initialHeadingDeg: 0, initialAccuracyMeters: 3);
    final result = k.update(measurementPoint: point(2,4),
        accuracyMeters: 2, timeDeltaSec: 1);
    // Predicted position variances 9.36 and 13.36; independent scalar update.
    const ke = 9.36 / 13.36, kn = 13.36 / 17.36;
    const posterior = (4 * ke + 4 * kn) / 2;
    expect(east(result.position), closeTo(2*ke, tolerance));
    expect(north(result.position), closeTo(4*kn, tolerance));
    expect(result.speedMs, closeTo(16/17.36, tolerance));
    expect(result.positionVariance, closeTo(posterior, tolerance));
    record('position_update', [east(result.position), north(result.position),
        result.speedMs, result.positionVariance]);
  });
  for (final (d, q, accepted, quality) in [
    (5.0, 1.0, true, GnssCorrectionQuality.nominal),
    (15.0, 9.0, true, GnssCorrectionQuality.inflatedVariance),
    (20.0, 16.0, false, GnssCorrectionQuality.multipathRejected),
  ]) {
    test('innovation gate $q', () {
      final result = AdaptiveGnssCorrectionEngine().correctMeasurement(
        measurementPoint: point(0,d), reportedAccuracyMeters: 3,
        timeDeltaSec: 1, reportedSpeedMs: 2, reportedHeadingDeg: 0,
        predictedPosition: origin, predictedHeadingDeg: 0,
        predictedPosVariance: 16, activityType: 'walking',
      );
      expect(result.mahalanobisDistanceSq, closeTo(q, tolerance));
      expect(result.isAccepted, accepted);
      expect(result.quality, quality);
      expect(result.effectiveAccuracyMeters,
          closeTo(q == 9 ? 3*math.sqrt(9/5.991) : 3, tolerance));
      record('innovation_$q', [result.mahalanobisDistanceSq, result.isAccepted,
          result.effectiveAccuracyMeters]);
    });
  }
  test('correlated innovation covariance', () {
    final result = AdaptiveGnssCorrectionEngine().correctMeasurement(
      measurementPoint: point(6,4), reportedAccuracyMeters: 3,
      timeDeltaSec: 1, reportedSpeedMs: 2, reportedHeadingDeg: 0,
      predictedPosition: origin, predictedHeadingDeg: 0,
      predictedPosVariance: 11.5, predictedPosVarianceEast: 7,
      predictedPosVarianceNorth: 16, predictedPosCovarianceEN: 5,
      activityType: 'walking',
    );
    expect(result.mahalanobisDistanceSq, closeTo(916/375, tolerance));
    record('correlated_nis', result.mahalanobisDistanceSq);
  });
  test('walking and running model values and unsupported inputs', () {
    for (final (category, expected) in [
      (PratamaWalkingCoefficient.male, 72.625),
      (PratamaWalkingCoefficient.female, 72.275),
    ]) {
      final result = PratamaWalkingStepLength.intervalMetres(
        nativeStepDelta: 100, heightCm: 175, coefficient: category,
        isWalking: true);
      expect(result, closeTo(expected, tolerance));
      record('walking_${category.name}', result);
    }
    final running = ResearchRunningStepLength.estimateMeters(
      activityType: 'running', heightCm: 175, cadenceSpm: 180);
    expect(running, closeTo(1.2737910063550016, tolerance));
    expect(ResearchRunningStepLength.estimateMeters(activityType: 'running',
        heightCm: 175, cadenceSpm: 142), isNull);
    record('running', running);
  });
  test('ten-epoch variance, classification and abstention', () {
    final classifier = TemporalEnvironmentClassifier(
      calibration: const TemporalEnvironmentCalibration(
        magneticVarianceThreshold: 5.586760182306787,
        gpsAccuracyThresholdMeters: 10, reference: 'pinned default'),
    );
    for (final (high, accuracy, expectedVariance, label) in [
      (44.0, 5.0, 40/9, TemporalEnvironmentLabel.outdoor),
      (48.0, 30.0, 160/9, TemporalEnvironmentLabel.indoor),
      (48.0, 5.0, 160/9, TemporalEnvironmentLabel.uncertain),
    ]) {
      classifier.reset();
      for (var i = 0; i < 10; i++) {
        final snapshot = IodSensorSnapshot(
          timestamp: DateTime.utc(2026).add(Duration(seconds: i)),
          hasImuData: true, magneticMagnitudeMean: i.isEven ? 40 : high,
          hasGpsFix: true, horizontalAccuracy: accuracy, gpsFixAgeSeconds: 0);
        final d = classifier.update(snapshot);
        if(i < 9) expect(d.label, TemporalEnvironmentLabel.uncertain);
      }
      expect(classifier.current.magneticTemporalVariance,
          closeTo(expectedVariance, tolerance));
      expect(classifier.current.label, label);
      record('environment_${label.name}',
        [classifier.current.magneticTemporalVariance, label.name]);
    }
  });
  test('GPS expiry and two-capture recovery', () {
    final arbiter = AdaptiveSourceArbiter(activityType: 'walking');
    final t0 = DateTime.utc(2026);
    DateTime at(int s) => t0.add(Duration(seconds: s));
    void gps(int s) => arbiter.observeGps(capturedAt: at(s),
        receivedAt: at(s), valid: true, strong: true);
    DistanceSource resolve(int s) => arbiter.resolve(now: at(s),
        environment: MeasurementEnvironment.outdoor,
        motionAvailable: true, active: true);
    gps(0);
    final a = resolve(0), b = resolve(6);
    gps(7); final c = resolve(7);
    gps(8); final d = resolve(8);
    expect([a,b,c,d], [DistanceSource.gps, DistanceSource.motion,
        DistanceSource.motion, DistanceSource.gps]);
    record('source_sequence', [a.name,b.name,c.name,d.name]);
  });
  test('exclusive interval ledger', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 1000000, gpsAvailable: true, motionAvailable: true);
    bool credit(DistanceSource source,int start,int end,double metres) =>
        ledger.credit(source,startUs:start,endUs:end,meters:metres,receivedAtUs:end);
    expect(credit(DistanceSource.gps,1000000,2000000,1.5),isTrue);
    expect(credit(DistanceSource.gps,1500000,2500000,1),isFalse);
    ledger.updateSources(atUs:2000000,gpsAvailable:false,motionAvailable:true);
    expect(credit(DistanceSource.motion,2000000,3000000,1),isTrue);
    expect(ledger.distanceMeters,2.5);
    record('ledger_total_m',ledger.distanceMeters);
  });
}
