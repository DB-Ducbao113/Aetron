import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final origin = DateTime.utc(2026);
  DateTime at(int s) => origin.add(Duration(seconds: s));
  WorkoutStepUpdate batch(int s, int steps, {int? start, double? metres}) =>
      WorkoutStepUpdate(
        totalSessionSteps: steps,
        activeSessionSteps: steps,
        deltaSteps: 0,
        currentCadenceSpm: 120,
        avgCadenceSpm: 120,
        timestamp: at(s),
        capturedAt: at(s),
        isPaused: false,
        source: StepSensorSource.iosCoreMotion,
        nativeDistanceStartedAt: start == null ? null : at(start),
        nativeDistanceDeltaMeters: metres,
      );
  test('native custody survives active GPS handover but not Resume', () {
    final authority = NativeStepDistanceAuthority();
    authority.changeLane('gps', at(0));
    authority.accept(
      batch(0, 0),
      lane: 'gps',
      activityType: 'walking',
      active: true,
      receivedAt: at(0),
    );
    authority.accept(
      batch(10, 20, start: 5, metres: 7),
      lane: 'gps',
      activityType: 'walking',
      active: true,
      receivedAt: at(10),
    );
    expect(
      authority.accept(
        batch(15, 30, start: 10, metres: 7),
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: at(15),
      ),
      7,
    );
    expect(authority.acceptedStart, at(10));
    authority.resume(at(25));
    expect(
      authority.accept(
        batch(27, 40, start: 23, metres: 7),
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: at(27),
      ),
      isNull,
    );
  });
  test('whole unmeasured gap is exclusive and cannot consume positive GPS', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 0,
        endUs: 10000000,
        meters: 14,
        receivedAtUs: 10000000,
        continuousCapture: true,
      ),
      isTrue,
    );
    expect(
      ledger.canCreditMotionGap(
        startUs: 5000000,
        endUs: 15000000,
        receivedAtUs: 15000000,
      ),
      isFalse,
    );
    expect(
      ledger.canCreditMotionGap(
        startUs: 10000000,
        endUs: 15000000,
        receivedAtUs: 15000000,
      ),
      isTrue,
    );
    ledger.updateSources(
      atUs: 15000000,
      gpsAvailable: false,
      motionAvailable: true,
    );
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 10000000,
        endUs: 15000000,
        meters: 7,
        receivedAtUs: 15000000,
      ),
      isTrue,
    );
    ledger.updateSources(
      atUs: 15000000,
      gpsAvailable: true,
      motionAvailable: true,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 10000000,
        endUs: 16000000,
        meters: 8.4,
        receivedAtUs: 16000000,
        continuousCapture: true,
      ),
      isFalse,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 16000000,
        endUs: 17000000,
        meters: 1.4,
        receivedAtUs: 17000000,
        continuousCapture: true,
      ),
      isTrue,
    );
    expect(ledger.distanceMeters, closeTo(22.4, 1e-8));
  });
  test('confirmed zero-GPS measurement and pause remain custody barriers', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 0,
        endUs: 5000000,
        meters: 0,
        receivedAtUs: 5000000,
        continuousCapture: true,
      ),
      isTrue,
    );
    expect(
      ledger.canCreditMotionGap(
        startUs: 0,
        endUs: 5000000,
        receivedAtUs: 5000000,
      ),
      isFalse,
    );
    ledger.pause(10000000);
    ledger.resume(15000000);
    ledger.updateSources(
      atUs: 15000000,
      gpsAvailable: true,
      motionAvailable: true,
    );
    expect(
      ledger.canCreditMotionGap(
        startUs: 12000000,
        endUs: 17000000,
        receivedAtUs: 17000000,
      ),
      isFalse,
    );
    expect(
      ledger.canCreditMotionGap(
        startUs: 15000000,
        endUs: 18000000,
        receivedAtUs: 17000000,
      ),
      isFalse,
    );
  });
  test('cycling never accepts a motion gap', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'cycling');
    ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
    expect(
      ledger.canCreditMotionGap(
        startUs: 0,
        endUs: 5000000,
        receivedAtUs: 5000000,
      ),
      isFalse,
    );
  });
  test(
    'delayed native receipt claims its validated capture gap atomically',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 0,
          endUs: 10000000,
          meters: 14,
          receivedAtUs: 10000000,
          continuousCapture: true,
        ),
        isTrue,
      );
      expect(
        ledger.creditMotionGap(
          startUs: 10000000,
          endUs: 15000000,
          meters: 7,
          receivedAtUs: 15100000,
        ),
        isTrue,
      );
      expect(ledger.source, DistanceSource.gps);
      expect(ledger.distanceMeters, 21);
      expect(
        ledger.creditMotionGap(
          startUs: 10000000,
          endUs: 15000000,
          meters: 7,
          receivedAtUs: 15200000,
        ),
        isFalse,
      );
      expect(ledger.distanceMeters, 21);
    },
  );
  test(
    'successive gap captures export compact source epochs with valid custody',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 0,
          endUs: 10000000,
          meters: 14,
          receivedAtUs: 10000000,
          continuousCapture: true,
        ),
        isTrue,
      );
      expect(
        ledger.creditMotionGap(
          startUs: 10000000,
          endUs: 15000000,
          meters: 7,
          receivedAtUs: 15100000,
        ),
        isTrue,
      );
      expect(
        ledger.creditMotionGap(
          startUs: 15000000,
          endUs: 20000000,
          meters: 7,
          receivedAtUs: 20100000,
        ),
        isTrue,
      );
      final saved = ledger.snapshot(
        sessionId: 'synthetic',
        endUs: 21000000,
        elapsedActiveMs: 21000,
        steps: 40,
        caloriesKcal: 0,
      );
      final epochs = saved['epochs'] as List;
      for (var i = 1; i < epochs.length - 1; i++) {
        expect(epochs[i]['end_us'], greaterThan(epochs[i]['start_us']));
      }
      for (final interval in saved['intervals'] as List) {
        final epoch = epochs[interval['epoch']];
        expect(interval['source'], epoch['source']);
        expect(interval['start_us'], greaterThanOrEqualTo(epoch['start_us']));
        expect(interval['end_us'], lessThanOrEqualTo(epoch['end_us']));
      }
      expect(saved['distance_m'], 28);
    },
  );
}
