import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/android_step_distance_calibration.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final started = DateTime.utc(2026, 12, 5, 9);
  DateTime at(int second) => started.add(Duration(seconds: second));
  const acceptance = AndroidStepCalibrationAcceptance(
    maxNativeCountRelativeError: 0,
    maxValidationDistanceRelativeError: 0.05,
  );

  // Synthetic *unit inputs* only. These trials are not real field evidence
  // and the generated profile is not registered with the application.
  AndroidStepCalibrationTrial measured({
    required String id,
    required String group,
    required double meters,
    required int manual,
    required int android,
    AndroidStepGait gait = AndroidStepGait.walking,
    String device = 'dev-phone-A',
    String placement = 'hand',
  }) => AndroidStepCalibrationTrial(
    trialId: id,
    groupId: group,
    evidenceId: 'synthetic-unit-$id',
    deviceKey: device,
    participantKey: 'participant-P',
    placementKey: placement,
    gait: gait,
    distanceReference: AndroidDistanceReference.measuringWheel,
    stepReference: AndroidStepCountReference.manualCount,
    referenceDistanceMeters: meters,
    referenceSteps: manual,
    androidCounterSteps: android,
  );

  AndroidStepCalibrationFit fit({
    AndroidStepGait gait = AndroidStepGait.walking,
    List<AndroidStepCalibrationTrial>? development,
    List<AndroidStepCalibrationTrial>? validation,
    AndroidStepCalibrationAcceptance policy = acceptance,
    String device = 'dev-phone-A',
  }) => AndroidStepLengthDevelopmentCalibrator.fit(
    evidenceRevision: 'synthetic-unit-only',
    gait: gait,
    deviceKey: device,
    participantKey: 'participant-P',
    placementKey: 'hand',
    preregisteredAcceptance: policy,
    development:
        development ??
        [
          measured(
            id: 'walk-dev',
            group: 'g-dev',
            meters: 80,
            manual: 100,
            android: 100,
          ),
        ],
    validation:
        validation ??
        [
          measured(
            id: 'walk-val',
            group: 'g-val',
            meters: 64,
            manual: 80,
            android: 80,
          ),
        ],
  );

  group('Android measured step-length calibration (DEV-only)', () {
    test(
      'walking measured ratio and disjoint validation produce a guarded profile',
      () {
        final result = fit();
        expect(result.isEligible, isTrue);
        final profile = result.calibration!;
        expect(profile.metersPerStep, closeTo(0.8, 1e-12));
        expect(profile.developmentTrialIds, ['walk-dev']);
        expect(profile.validationTrialIds, ['walk-val']);
        expect(profile.maxObservedValidationRelativeError, closeTo(0, 1e-12));
        expect(
          profile.appliesTo(
            gait: AndroidStepGait.running,
            deviceKey: 'dev-phone-A',
            participantKey: 'participant-P',
            placementKey: 'hand',
          ),
          isFalse,
        );
        expect(
          profile.appliesTo(
            gait: AndroidStepGait.walking,
            deviceKey: 'dev-phone-A',
            participantKey: 'participant-P',
            placementKey: 'pocket',
          ),
          isFalse,
        );
      },
    );

    test('Running requires its own independent mode-specific measurements', () {
      expect(fit(gait: AndroidStepGait.running).calibration, isNull);
      final result = fit(
        gait: AndroidStepGait.running,
        development: [
          measured(
            id: 'run-dev',
            group: 'run-dev-group',
            meters: 120,
            manual: 100,
            android: 100,
            gait: AndroidStepGait.running,
          ),
        ],
        validation: [
          measured(
            id: 'run-val',
            group: 'run-val-group',
            meters: 60,
            manual: 50,
            android: 50,
            gait: AndroidStepGait.running,
          ),
        ],
      );
      expect(result.calibration, isNotNull);
      expect(result.calibration!.metersPerStep, closeTo(1.2, 1e-12));
    });

    test(
      'Running calibrates metres per native count, with manual count validation',
      () {
        final result = fit(
          gait: AndroidStepGait.running,
          policy: const AndroidStepCalibrationAcceptance(
            maxNativeCountRelativeError: 0.1,
            maxValidationDistanceRelativeError: 1e-12,
          ),
          development: [
            measured(
              id: 'native-dev',
              group: 'native-dev',
              meters: 120,
              manual: 100,
              android: 110,
              gait: AndroidStepGait.running,
            ),
          ],
          validation: [
            measured(
              id: 'native-val',
              group: 'native-val',
              meters: 60,
              manual: 50,
              android: 55,
              gait: AndroidStepGait.running,
            ),
          ],
        );
        expect(result.isEligible, isTrue);
        expect(result.calibration!.metersPerStep, closeTo(120 / 110, 1e-12));
        expect(
          result.calibration!.maxObservedValidationRelativeError,
          closeTo(0, 1e-12),
        );
      },
    );

    test('no input or overlapping custody never activates a profile', () {
      expect(fit(development: []).calibration, isNull);
      expect(fit(validation: []).calibration, isNull);
      expect(
        fit(
          validation: [
            measured(
              id: 'another',
              group: 'g-dev',
              meters: 64,
              manual: 80,
              android: 80,
            ),
          ],
        ).status,
        'development_validation_custody_overlap',
      );
      expect(
        fit(
          development: [
            measured(
              id: 'walk-dev',
              group: 'g-dev',
              meters: 80,
              manual: 100,
              android: 100,
              placement: 'pocket',
            ),
          ],
        ).calibration,
        isNull,
      );
    });

    test(
      'native step error and measured distance validation are separate gates',
      () {
        expect(
          fit(
            validation: [
              measured(
                id: 'bad-step',
                group: 'val',
                meters: 64,
                manual: 80,
                android: 100,
              ),
            ],
          ).status,
          'android_step_count_failed_reference_validation',
        );
        expect(
          fit(
            validation: [
              measured(
                id: 'bad-distance',
                group: 'val',
                meters: 100,
                manual: 80,
                android: 80,
              ),
            ],
          ).status,
          'measured_validation_distance_error_exceeded',
        );
        expect(
          fit(
            policy: const AndroidStepCalibrationAcceptance(
              maxNativeCountRelativeError: double.nan,
              maxValidationDistanceRelativeError: 0.05,
            ),
          ).calibration,
          isNull,
        );
      },
    );
  });

  group('Causal Android count epochs', () {
    test(
      'without independently calibrated profile every interval is unknown',
      () {
        final authority = AndroidCalibratedStepDistanceAuthority(null);
        expect(
          authority.observe(
            sessionId: 'session',
            sourceEpoch: 'motion-1',
            sourceEpochStart: started,
            gait: AndroidStepGait.walking,
            deviceKey: 'dev-phone-A',
            participantKey: 'participant-P',
            placementKey: 'hand',
            motionAuthoritative: true,
            sensorSource: StepSensorSource.androidStepCounter,
            capturedAt: at(1),
            receivedAt: at(2),
            cumulativeSteps: 100,
          ),
          isNull,
        );
      },
    );

    test('measured intervals enter only their exclusive motion epoch', () {
      final profile = fit().calibration!;
      final authority = AndroidCalibratedStepDistanceAuthority(profile);
      AndroidMeasuredStepInterval? packet(
        int second,
        int raw, {
        String epoch = 'motion-1',
        int epochStart = 0,
        bool allowed = true,
        StepSensorSource source = StepSensorSource.androidStepCounter,
        String placement = 'hand',
      }) => authority.observe(
        sessionId: 'session',
        sourceEpoch: epoch,
        sourceEpochStart: at(epochStart),
        gait: AndroidStepGait.walking,
        deviceKey: 'dev-phone-A',
        participantKey: 'participant-P',
        placementKey: placement,
        motionAuthoritative: allowed,
        sensorSource: source,
        capturedAt: at(second),
        receivedAt: at(second).add(const Duration(milliseconds: 100)),
        cumulativeSteps: raw,
      );

      expect(packet(1, 100), isNull); // First capture anchors only.
      final first = packet(2, 105)!;
      expect(first.steps, 5);
      expect(first.distanceMeters, closeTo(4.0, 1e-12));
      expect(first.start, at(1));
      expect(first.end, at(2));
      expect(first.evidenceRevision, 'synthetic-unit-only');
      expect(packet(2, 105), isNull); // Duplicate.
      expect(packet(1, 107), isNull); // Out-of-order ignored.
      expect(packet(3, 90), isNull); // Hardware counter reset, anchor only.
      expect(packet(4, 94)!.distanceMeters, closeTo(3.2, 1e-12));
      expect(packet(5, 95, epoch: 'motion-2', epochStart: 5), isNull);
      expect(
        packet(6, 100, epoch: 'motion-2', epochStart: 5)!.distanceMeters,
        closeTo(4, 1e-12),
      );
      expect(
        packet(7, 103, epoch: 'motion-2', epochStart: 5, allowed: false),
        isNull,
      );
      expect(packet(8, 106, epoch: 'motion-2', epochStart: 5), isNull);
      expect(
        packet(9, 110, epoch: 'motion-2', epochStart: 5)!.distanceMeters,
        closeTo(3.2, 1e-12),
      );
      expect(
        packet(10, 115, epoch: 'motion-2', epochStart: 5, placement: 'pocket'),
        isNull,
      );
      expect(packet(11, 120, epoch: 'motion-2', epochStart: 5), isNull);
      expect(
        packet(12, 125, epoch: 'motion-2', epochStart: 5)!.distanceMeters,
        closeTo(4, 1e-12),
      );
      expect(
        packet(
          13,
          130,
          epoch: 'motion-2',
          epochStart: 5,
          source: StepSensorSource.iosCoreMotion,
        ),
        isNull,
      );

      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      expect(
        ledger.updateSources(
          atUs: 0,
          gpsAvailable: false,
          motionAvailable: true,
        ),
        isTrue,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: first.start.difference(started).inMicroseconds,
          endUs: first.end.difference(started).inMicroseconds,
          receivedAtUs: first.receivedAt.difference(started).inMicroseconds,
          meters: first.distanceMeters,
        ),
        isFalse, // 4 m/s exceeds trajectory preprocessing Walking limits.
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: first.start.difference(started).inMicroseconds,
          endUs: first.end.difference(started).inMicroseconds,
          receivedAtUs: first.receivedAt.difference(started).inMicroseconds,
          meters: first.distanceMeters,
        ),
        isFalse,
      );
      expect(ledger.distanceMeters, 0);
      expect(
        ledger.updateSources(
          atUs: 2500000,
          gpsAvailable: true,
          motionAvailable: true,
        ),
        isTrue,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 2500000,
          endUs: 3000000,
          receivedAtUs: 3100000,
          meters: 2,
        ),
        isFalse,
      );
    });
  });
}
