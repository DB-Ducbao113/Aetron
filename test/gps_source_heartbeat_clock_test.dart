import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final activity in ['cycling', 'running', 'walking']) {
    test(
      '$activity unchanged source heartbeat cannot invalidate a capture receipt',
      () {
        final ledger = AdaptiveDistanceLedger(activityType: activity);
        ledger.updateSources(
          atUs: 0,
          gpsAvailable: true,
          motionAvailable: false,
        );
        // Presentation publishes on the monotonic session clock. Capture receipt
        // uses UTC wall time; a 1ms skew is not an ownership change or an outage.
        expect(
          ledger.updateSources(
            atUs: 2001000,
            gpsAvailable: true,
            motionAvailable: false,
          ),
          false,
        );
        expect(
          ledger.credit(
            DistanceSource.gps,
            startUs: 1000000,
            endUs: 1900000,
            meters: 2,
            receivedAtUs: 2000000,
            continuousCapture: true,
          ),
          true,
        );
        expect(ledger.distanceMeters, 2);
        final snap = ledger.snapshot(
          sessionId: 'heartbeat-$activity',
          endUs: 2500000,
          elapsedActiveMs: 2500,
          manualPausedMs: 0,
          movingTimeSec: 1,
          steps: 0,
          caloriesKcal: 0,
          caloriesAvailable: false,
        );
        expect(snap['distance_m'], 2.0);
      },
    );
  }
  test('unchanged motion heartbeat cannot invalidate a motion receipt', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
    expect(
      ledger.updateSources(
        atUs: 2001000,
        gpsAvailable: false,
        motionAvailable: true,
      ),
      false,
    );
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 1000000,
        endUs: 1900000,
        meters: 1.5,
        receivedAtUs: 2000000,
      ),
      true,
    );
    expect(ledger.distanceMeters, 1.5);
  });
  test('actual source and pause controls still reject older receipts', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(
      atUs: 2001000,
      gpsAvailable: true,
      motionAvailable: false,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 1000000,
        endUs: 1900000,
        meters: 2,
        receivedAtUs: 2000000,
      ),
      false,
    );
    ledger.pause(3000000);
    ledger.resume(4000000);
    ledger.updateSources(
      atUs: 4000000,
      gpsAvailable: true,
      motionAvailable: false,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 2900000,
        endUs: 4100000,
        meters: 2,
        receivedAtUs: 4200000,
      ),
      false,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 4100000,
        endUs: 4200000,
        meters: .2,
        receivedAtUs: 4300000,
      ),
      true,
    );
  });
}
