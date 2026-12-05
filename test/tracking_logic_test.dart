import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('StrideLength', () {
    test('uncalibrated running has no universal step length', () {
      final male = computeStrideLength(
        activityType: 'Running',
        heightCm: 175,
        gender: 'male',
      );
      final female = computeStrideLength(
        activityType: 'Running',
        heightCm: 175,
        gender: 'female',
      );

      expect(male, 0);
      expect(female, male);
    });

    test('walking without measured height has unavailable step length', () {
      final male = computeStrideLength(activityType: 'Walking', gender: 'male');
      final female = computeStrideLength(
        activityType: 'Walking',
        gender: 'female',
      );

      expect(male, 0);
      expect(female, male);
    });
  });

  group('EnvironmentClassifier', () {
    Position makePosition({
      required double latitude,
      required double longitude,
      required DateTime timestamp,
      double accuracy = 10,
      double speed = 0,
    }) {
      return Position(
        latitude: latitude,
        longitude: longitude,
        timestamp: timestamp,
        accuracy: accuracy,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: speed,
        speedAccuracy: 0,
      );
    }

    test(
      'weak outdoor GPS with active steps remains uncertain and cannot switch distance source',
      () async {
        final classifier = EnvironmentClassifier(activityType: 'walking');
        addTearDown(classifier.dispose);

        final now = DateTime.now();
        final eventFuture = classifier.stateStream.first.timeout(
          const Duration(seconds: 2),
        );

        classifier.addPosition(
          makePosition(
            latitude: 10.0,
            longitude: 106.0,
            timestamp: now,
            accuracy: 55,
            speed: 0.05,
          ),
        );
        classifier.addPosition(
          makePosition(
            latitude: 10.000001,
            longitude: 106.000001,
            timestamp: now.add(const Duration(seconds: 1)),
            accuracy: 55,
            speed: 0.05,
          ),
        );
        classifier.addStepDelta(5);
        classifier.addPosition(
          makePosition(
            latitude: 10.000002,
            longitude: 106.000002,
            timestamp: now.add(const Duration(seconds: 2)),
            accuracy: 55,
            speed: 0.05,
          ),
        );
        classifier.addStepDelta(4);
        classifier.addPosition(
          makePosition(
            latitude: 10.000003,
            longitude: 106.000003,
            timestamp: now.add(const Duration(seconds: 3)),
            accuracy: 55,
            speed: 0.05,
          ),
        );

        final event = await eventFuture;
        expect(event.environment, TrackingEnvironment.detecting);
        expect(event.fallbackSuggested, isFalse);
        expect(event.confidence, 0);
      },
    );
  });

  group('Adaptive deterministic rule-based environment classifier', () {
    final at = DateTime.utc(2026, 12, 5, 12);

    test('daylight without independent corroboration remains uncertain', () {
      final result = RuleBasedEnvironmentClassifier().classify(
        IodSensorSnapshot(
          timestamp: at,
          hasLightSensor: true,
          ambientLux: 2500,
          hasGpsFix: true,
          horizontalAccuracy: 78,
        ),
      );
      expect(result.environment, TrackingEnvironment.detecting);
      expect(
        result.reason,
        'uncalibrated_or_insufficient_independent_evidence',
      );
      expect(result.fallbackSuggested, isFalse);
    });

    test(
      'missing light on iOS, GPS loss, and steps cannot infer indoor',
      () async {
        final classifier = EnvironmentClassifier(activityType: 'walking');
        addTearDown(classifier.dispose);
        final events = <ClassifierEvent>[];
        final sub = classifier.stateStream.listen(events.add);
        addTearDown(sub.cancel);

        classifier.addSensorSnapshot(
          IodSensorSnapshot(
            timestamp: at,
            hasImuData: true,
            magneticVariance: 28,
            hasGpsFix: false,
            gpsFixAgeSeconds: 80,
          ),
          now: at,
        );
        classifier.addStepDelta(45, now: at.add(const Duration(seconds: 10)));
        await Future<void>.delayed(Duration.zero);
        expect(events, isNotEmpty);
        expect(
          events.every((e) => e.environment == TrackingEnvironment.detecting),
          isTrue,
        );
        expect(events.every((e) => !e.fallbackSuggested), isTrue);
      },
    );

    test('daylight below 2000 and darkness at night do not prove indoor', () {
      final rules = RuleBasedEnvironmentClassifier();
      for (final sample in [
        IodSensorSnapshot(timestamp: at, hasLightSensor: true, ambientLux: 250),
        IodSensorSnapshot(
          timestamp: at,
          hasLightSensor: true,
          ambientLux: 0,
          isNightTime: true,
        ),
        IodSensorSnapshot(
          timestamp: at,
          hasLightSensor: true,
          ambientLux: 2200,
          hasProximitySensor: true,
          proximityCm: 0,
        ),
      ]) {
        expect(
          rules.classify(sample).environment,
          TrackingEnvironment.detecting,
        );
      }
    });

    test(
      'calibrated cross-platform magnetic plus GPS independently resolves outdoor',
      () {
        final rules = RuleBasedEnvironmentClassifier(
          calibration: const EnvironmentRuleCalibration(
            reference: 'development-trace-only/device-A',
            outdoorMaxGpsAccuracyMeters: 8,
            outdoorMaxMagneticVariance: 4,
          ),
        );
        expect(
          rules
              .classify(
                IodSensorSnapshot(
                  timestamp: at,
                  hasImuData: true,
                  magneticVariance: 2,
                  hasGpsFix: true,
                  horizontalAccuracy: 5,
                ),
              )
              .environment,
          TrackingEnvironment.outdoor,
        );
        expect(
          rules
              .classify(
                IodSensorSnapshot(
                  timestamp: at,
                  hasImuData: true,
                  magneticVariance: 2,
                  hasGpsFix: true,
                  horizontalAccuracy: 55,
                ),
              )
              .environment,
          TrackingEnvironment.detecting,
        );
      },
    );

    test('calibrated indoor requires multiple corroborating measurements', () {
      final rules = RuleBasedEnvironmentClassifier(
        calibration: const EnvironmentRuleCalibration(
          reference: 'development-trace-only/device-B',
          indoorMinMagneticVariance: 18,
          indoorMinAbsPressureChange10sHpa: 0.8,
          indoorMinGpsFixAgeSeconds: 15,
        ),
      );
      final ios = IodSensorSnapshot(
        timestamp: at,
        hasImuData: true,
        magneticVariance: 27,
        hasBarometer: true,
        pressureDelta10sHpa: 1.3,
        lastValidPressureReceivedAt: at,
        gpsFixAgeSeconds: 17,
      );
      expect(rules.classify(ios).environment, TrackingEnvironment.indoor);
      expect(
        rules
            .classify(
              IodSensorSnapshot(
                timestamp: at,
                hasImuData: true,
                magneticVariance: 27,
                hasBarometer: true,
                pressureDelta10sHpa: 1.3,
                lastValidPressureReceivedAt: at,
                gpsFixAgeSeconds: 1,
              ),
            )
            .environment,
        TrackingEnvironment.detecting,
      );
    });

    test('conflicting and invalid measurements remain uncertain', () {
      final rules = RuleBasedEnvironmentClassifier(
        calibration: const EnvironmentRuleCalibration(
          reference: 'development-trace-only/device-C',
          indoorMinMagneticVariance: 18,
          outdoorMaxMagneticVariance: 4,
        ),
      );
      for (final sample in [
        IodSensorSnapshot(
          timestamp: at,
          hasLightSensor: true,
          ambientLux: 3000,
          hasImuData: true,
          magneticVariance: 25,
        ),
        IodSensorSnapshot(
          timestamp: at,
          hasLightSensor: true,
          ambientLux: double.nan,
        ),
      ]) {
        expect(
          rules.classify(sample).environment,
          TrackingEnvironment.detecting,
        );
      }
    });

    test(
      'snapshot freshness, duplicate and out-of-order input are guarded',
      () async {
        final classifier = EnvironmentClassifier(
          activityType: 'running',
          calibration: const EnvironmentRuleCalibration(
            reference: 'synthetic software test',
            outdoorMaxGpsAccuracyMeters: 10,
            outdoorMaxMagneticVariance: 2,
          ),
        );
        addTearDown(classifier.dispose);
        final events = <ClassifierEvent>[];
        final sub = classifier.stateStream.listen(events.add);
        addTearDown(sub.cancel);
        final bright = IodSensorSnapshot(
          timestamp: at,
          hasImuData: true,
          magneticVariance: 1,
          hasGpsFix: true,
          horizontalAccuracy: 5,
          hasLightSensor: true,
          ambientLux: 6000,
        );
        classifier.addSensorSnapshot(bright, now: at);
        classifier.addSensorSnapshot(bright, now: at);
        classifier.addSensorSnapshot(
          IodSensorSnapshot(
            timestamp: at.add(const Duration(seconds: 1)),
            hasImuData: true,
            magneticVariance: 1,
            hasGpsFix: true,
            horizontalAccuracy: 5,
            hasLightSensor: true,
            ambientLux: 6000,
          ),
          now: at.add(const Duration(seconds: 5)),
        );
        await Future<void>.delayed(Duration.zero);
        expect(events.length, 2);
        expect(events.first.environment, TrackingEnvironment.outdoor);
        expect(events.last.environment, TrackingEnvironment.detecting);
      },
    );

    test('invalid calibration is rejected', () {
      expect(
        () => RuleBasedEnvironmentClassifier(
          calibration: const EnvironmentRuleCalibration(
            reference: '',
            outdoorMaxGpsAccuracyMeters: 8,
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => RuleBasedEnvironmentClassifier(
          calibration: const EnvironmentRuleCalibration(
            reference: 'bad-development-config',
            outdoorMaxGpsAccuracyMeters: double.nan,
          ),
        ),
        throwsArgumentError,
      );
    });

    test(
      'development-only fit derives device-specific bounds without defaults',
      () {
        EnvironmentDevelopmentObservation row(
          String device,
          TrackingEnvironment truth,
          double magneticVariance,
          double gpsAccuracy,
          double pressureChange,
          int gpsFixAge,
        ) => EnvironmentDevelopmentObservation(
          deviceKey: device,
          groundTruth: truth,
          snapshot: IodSensorSnapshot(
            timestamp: at,
            hasImuData: true,
            magneticVariance: magneticVariance,
            hasGpsFix: gpsFixAge < 5,
            horizontalAccuracy: gpsFixAge < 5 ? gpsAccuracy : null,
            hasBarometer: true,
            pressureDelta10sHpa: pressureChange,
            lastValidPressureReceivedAt: at,
            gpsFixAgeSeconds: gpsFixAge,
          ),
        );

        final development = [
          row('iPhone-dev', TrackingEnvironment.indoor, 23, 43, 1.1, 18),
          row('iPhone-dev', TrackingEnvironment.indoor, 21, 38, 0.9, 16),
          // Indoor windows can retain a fresh GPS fix: use these observations
          // as genuine negatives when fitting the outdoor-accuracy bound.
          row('iPhone-dev', TrackingEnvironment.indoor, 24, 40, 1.0, 1),
          row('iPhone-dev', TrackingEnvironment.indoor, 25, 35, 1.0, 2),
          row('iPhone-dev', TrackingEnvironment.outdoor, 2, 5, 0.1, 1),
          row('iPhone-dev', TrackingEnvironment.outdoor, 3, 7, 0.2, 2),
          row('android-other', TrackingEnvironment.outdoor, 999, 999, 999, 999),
        ];

        final fit = EnvironmentRuleDevelopmentCalibrator.fit(
          reference: 'DEV-ROSTER/heldout-excluded',
          deviceKey: 'iPhone-dev',
          maximumDevelopmentFalsePositiveRate: 0,
          development: development,
        );
        expect(fit.status, 'development_fit_only_requires_heldout_validation');
        expect(fit.indoorCount, 4);
        expect(fit.outdoorCount, 2);
        expect(fit.excludedDifferentDevice, 1);
        final calibration = fit.calibration!;
        expect(calibration.indoorMinMagneticVariance, 21);
        expect(calibration.outdoorMaxMagneticVariance, 3);
        expect(calibration.outdoorMaxGpsAccuracyMeters, 7);
        expect(calibration.indoorMinAbsPressureChange10sHpa, 0.9);
        expect(calibration.indoorMinGpsFixAgeSeconds, 16);

        final rules = RuleBasedEnvironmentClassifier(
          calibration: calibration,
          deviceKey: 'iPhone-dev',
        );
        expect(
          rules.classify(development.first.snapshot).environment,
          TrackingEnvironment.indoor,
        );
        expect(
          rules.classify(development[4].snapshot).environment,
          TrackingEnvironment.outdoor,
        );
        expect(
          () => RuleBasedEnvironmentClassifier(
            calibration: calibration,
            deviceKey: 'android-other',
          ),
          throwsArgumentError,
        );
      },
    );

    test('unseparated and one-label development data remain uncalibrated', () {
      EnvironmentDevelopmentObservation row(
        TrackingEnvironment state,
        double variance,
      ) => EnvironmentDevelopmentObservation(
        deviceKey: 'dev',
        groundTruth: state,
        snapshot: IodSensorSnapshot(
          timestamp: at,
          hasImuData: true,
          magneticVariance: variance,
        ),
      );
      final oneLabel = EnvironmentRuleDevelopmentCalibrator.fit(
        reference: 'DEV',
        deviceKey: 'dev',
        maximumDevelopmentFalsePositiveRate: 0,
        development: [row(TrackingEnvironment.outdoor, 3)],
      );
      expect(oneLabel.calibration, isNull);
      expect(oneLabel.status, contains('uncalibrated'));

      final overlap = EnvironmentRuleDevelopmentCalibrator.fit(
        reference: 'DEV',
        deviceKey: 'dev',
        maximumDevelopmentFalsePositiveRate: 0,
        development: [
          row(TrackingEnvironment.indoor, 3),
          row(TrackingEnvironment.indoor, 5),
          row(TrackingEnvironment.outdoor, 2),
          row(TrackingEnvironment.outdoor, 8),
        ],
      );
      expect(overlap.calibration, isNull);
      expect(overlap.status, 'uncalibrated_no_multi_cue_separation');
      expect(
        () => EnvironmentRuleDevelopmentCalibrator.fit(
          reference: 'DEV',
          deviceKey: 'dev',
          maximumDevelopmentFalsePositiveRate: double.nan,
          development: [],
        ),
        throwsArgumentError,
      );
    });

    test('zero magnetic variance is a valid observed DEV boundary', () {
      EnvironmentDevelopmentObservation row(
        TrackingEnvironment truth,
        double variance,
        double gpsAccuracy,
      ) => EnvironmentDevelopmentObservation(
        deviceKey: 'device-zero',
        groundTruth: truth,
        snapshot: IodSensorSnapshot(
          timestamp: at,
          hasImuData: true,
          magneticVariance: variance,
          hasGpsFix: true,
          horizontalAccuracy: gpsAccuracy,
        ),
      );
      final rows = [
        row(TrackingEnvironment.outdoor, 0, 3),
        row(TrackingEnvironment.outdoor, 0, 4),
        row(TrackingEnvironment.indoor, 5, 40),
        row(TrackingEnvironment.indoor, 6, 50),
      ];
      final fit = EnvironmentRuleDevelopmentCalibrator.fit(
        reference: 'paired-measured-DEV',
        deviceKey: 'device-zero',
        maximumDevelopmentFalsePositiveRate: 0,
        development: rows,
      );
      expect(fit.calibration, isNotNull);
      expect(fit.calibration!.outdoorMaxMagneticVariance, 0);
      expect(
        RuleBasedEnvironmentClassifier(
          calibration: fit.calibration,
          deviceKey: 'device-zero',
        ).classify(rows.first.snapshot).environment,
        TrackingEnvironment.outdoor,
      );
    });

    test(
      'corroboration prevents light-only false positives during DEV fit',
      () {
        EnvironmentDevelopmentObservation row(
          TrackingEnvironment truth, {
          double? mag,
          required double gps,
          bool bright = false,
        }) => EnvironmentDevelopmentObservation(
          deviceKey: 'device-composite',
          groundTruth: truth,
          snapshot: IodSensorSnapshot(
            timestamp: at,
            hasImuData: mag != null,
            magneticVariance: mag,
            hasGpsFix: true,
            horizontalAccuracy: gps,
            hasLightSensor: bright,
            ambientLux: bright ? 4000 : null,
          ),
        );
        final fit = EnvironmentRuleDevelopmentCalibrator.fit(
          reference: 'paired-composite-DEV',
          deviceKey: 'device-composite',
          maximumDevelopmentFalsePositiveRate: 0,
          development: [
            row(TrackingEnvironment.outdoor, mag: 0, gps: 4),
            row(TrackingEnvironment.outdoor, mag: 1, gps: 5),
            row(TrackingEnvironment.indoor, mag: 20, gps: 40),
            row(TrackingEnvironment.indoor, mag: 25, gps: 45),
            row(TrackingEnvironment.indoor, mag: 30, gps: 50),
            row(TrackingEnvironment.indoor, gps: 55, bright: true),
          ],
        );
        expect(fit.calibration, isNotNull);
        final verdict =
            RuleBasedEnvironmentClassifier(
              calibration: fit.calibration,
              deviceKey: 'device-composite',
            ).classify(
              row(TrackingEnvironment.indoor, gps: 55, bright: true).snapshot,
            );
        expect(verdict.environment, TrackingEnvironment.detecting);
      },
    );

    test('stale pressure cannot establish Indoor and fresh pressure can', () {
      final rules = RuleBasedEnvironmentClassifier(
        calibration: const EnvironmentRuleCalibration(
          reference: 'paired-pressure-DEV',
          indoorMinMagneticVariance: 10,
          indoorMinAbsPressureChange10sHpa: 0.8,
          indoorMinGpsFixAgeSeconds: 15,
        ),
      );
      IodSensorSnapshot measured(DateTime received) => IodSensorSnapshot(
        timestamp: at.add(const Duration(seconds: 4)),
        hasImuData: true,
        magneticVariance: 20,
        hasBarometer: true,
        pressureDelta10sHpa: 1.2,
        lastValidPressureReceivedAt: received,
        gpsFixAgeSeconds: 20,
      );
      expect(
        rules.classify(measured(at)).environment,
        TrackingEnvironment.detecting,
      );
      expect(
        rules
            .classify(measured(at.add(const Duration(seconds: 3))))
            .environment,
        TrackingEnvironment.indoor,
      );
    });

    test(
      'older stale packets are ignored and a silent heartbeat expires label',
      () async {
        final classifier = EnvironmentClassifier(
          activityType: 'walking',
          calibration: const EnvironmentRuleCalibration(
            reference: 'synthetic software test',
            outdoorMaxGpsAccuracyMeters: 10,
            outdoorMaxMagneticVariance: 2,
          ),
        );
        addTearDown(classifier.dispose);
        final received = <ClassifierEvent>[];
        final subscription = classifier.stateStream.listen(received.add);
        addTearDown(subscription.cancel);
        IodSensorSnapshot bright(DateTime timestamp) => IodSensorSnapshot(
          timestamp: timestamp,
          hasImuData: true,
          magneticVariance: 1,
          hasGpsFix: true,
          horizontalAccuracy: 5,
          hasLightSensor: true,
          ambientLux: 3000,
        );
        classifier.addSensorSnapshot(bright(at), now: at);
        await Future<void>.delayed(Duration.zero);
        expect(classifier.currentState, TrackingEnvironment.outdoor);
        classifier.addSensorSnapshot(
          bright(at.subtract(const Duration(seconds: 1))),
          now: at.add(const Duration(seconds: 10)),
        );
        await Future<void>.delayed(Duration.zero);
        expect(classifier.currentState, TrackingEnvironment.outdoor);
        expect(received.length, 1);
        classifier.heartbeat(at.add(const Duration(seconds: 3)));
        await Future<void>.delayed(Duration.zero);
        expect(classifier.currentState, TrackingEnvironment.detecting);
        expect(received.last.reason, 'no_fresh_environment_snapshot');
        classifier.heartbeat(at.add(const Duration(seconds: 4)));
        await Future<void>.delayed(Duration.zero);
        expect(received.length, 2);
      },
    );
  });

  group('WorkoutTrackingEngine live route breaks', () {
    Position makePosition({
      required double latitude,
      required double longitude,
      required DateTime timestamp,
      double accuracy = 10,
      double speed = 0,
    }) {
      return Position(
        latitude: latitude,
        longitude: longitude,
        timestamp: timestamp,
        accuracy: accuracy,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: speed,
        speedAccuracy: 0,
      );
    }

    test('breaks display route and skips distance for weak walking jump', () {
      const engine = WorkoutTrackingEngine();
      final startedAt = DateTime(2026, 5, 8, 8);
      const start = LatLng(10.00000, 106.00000);
      const recoveryJump = LatLng(10.00028, 106.00000);

      final decision = engine.evaluateGpsUpdate(
        position: makePosition(
          latitude: recoveryJump.latitude,
          longitude: recoveryJump.longitude,
          timestamp: startedAt.add(const Duration(seconds: 3)),
          accuracy: 42,
        ),
        activityType: 'walking',
        routePoints: const [start],
        currentLatLng: start,
        distanceAnchorPoint: start,
        lastAcceptedPositionTime: startedAt,
        shouldResetAnchorOnResume: false,
      );

      expect(decision.type, TrackingGpsDecisionType.acceptRoute);
      expect(decision.previewPoint, recoveryJump);
      expect(decision.shouldBreakRouteForDisplay, isTrue);
      expect(decision.shouldAddDistance, isFalse);
      expect(decision.segmentMeters, 0);
    });

    test('continues drawing normally after a recovery segment is seeded', () {
      const engine = WorkoutTrackingEngine();
      final startedAt = DateTime(2026, 5, 8, 8);
      const start = LatLng(10.00000, 106.00000);
      const recoveryJump = LatLng(10.00028, 106.00000);
      const stableNext = LatLng(10.00032, 106.00000);

      final decision = engine.evaluateGpsUpdate(
        position: makePosition(
          latitude: stableNext.latitude,
          longitude: stableNext.longitude,
          timestamp: startedAt.add(const Duration(seconds: 5)),
          accuracy: 8,
          speed: 1.2,
        ),
        activityType: 'walking',
        routePoints: const [start, recoveryJump],
        currentLatLng: recoveryJump,
        distanceAnchorPoint: recoveryJump,
        lastAcceptedPositionTime: startedAt.add(const Duration(seconds: 3)),
        shouldResetAnchorOnResume: false,
      );

      expect(decision.type, TrackingGpsDecisionType.acceptRoute);
      expect(decision.shouldBreakRouteForDisplay, isFalse);
      expect(decision.shouldAddDistance, isTrue);
      expect(decision.segmentMeters, greaterThan(0));
    });
  });
}
