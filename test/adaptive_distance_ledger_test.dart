import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'eligibility archive keeps individual positive GPS edges before coalescing',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      for (var i = 0; i < 3; i++) {
        expect(
          ledger.credit(
            DistanceSource.gps,
            startUs: i * 1000001,
            endUs: (i + 1) * 1000001,
            meters: 2,
            receivedAtUs: (i + 1) * 1000001,
          ),
          isTrue,
        );
      }
      final snapshot = ledger.snapshot(
        sessionId: 'synthetic-session',
        endUs: 3000003,
        elapsedActiveMs: 3000,
        steps: 6,
        caloriesKcal: 0,
      );
      expect(ledger.distanceMeters, 6);
      expect((snapshot['intervals'] as List).length, 1);
      final archive = snapshot['eligibility_gps_edges'] as Map;
      expect(archive['complete'], isTrue);
      final edges = archive['edges'] as List;
      expect(edges.length, 3);
      expect((edges.last as Map)['end_us'], 3000003);
      expect((edges[1] as Map)['start_us'], 1000001);
      expect((edges[1] as Map)['meters'], 2);
      expect(() => (edges[0] as Map)['meters'] = 100, throwsUnsupportedError);
    },
  );

  for (final activity in ['walking', 'running', 'cycling']) {
    test('$activity rejects excessive interval speed without clamping', () {
      final ledger = AdaptiveDistanceLedger(activityType: activity);
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 0,
          endUs: 1000000,
          meters: 100,
          receivedAtUs: 1000000,
        ),
        isFalse,
      );
      expect(ledger.distanceMeters, 0);
    });
  }

  test('handover is exclusive and cannot backfill an older native batch', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(
      atUs: 0,
      gpsAvailable: true,
      motionAvailable: true,
      environment: MeasurementEnvironment.uncertain,
    );
    expect(ledger.source, DistanceSource.gps);
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 0,
        endUs: 1000000,
        meters: 3,
        receivedAtUs: 1000000,
      ),
      isTrue,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 0,
        endUs: 1000000,
        meters: 3,
        receivedAtUs: 1000000,
      ),
      isFalse,
    );
    ledger.updateSources(
      atUs: 2000000,
      gpsAvailable: false,
      motionAvailable: true,
      environment: MeasurementEnvironment.outdoor,
    );
    expect(ledger.environment, MeasurementEnvironment.outdoor);
    expect(ledger.source, DistanceSource.motion);
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 1000000,
        endUs: 3000000,
        meters: 8,
        receivedAtUs: 3000000,
      ),
      isFalse,
    );
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 2000000,
        endUs: 4000000,
        meters: 2,
        receivedAtUs: 4000000,
      ),
      isTrue,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 3000000,
        endUs: 5000000,
        meters: 50,
        receivedAtUs: 5000000,
      ),
      isFalse,
    );
    expect(ledger.distanceMeters, 5);
  });

  test(
    'pause/resume and future intervals never connect old capture support',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'running');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      ledger.pause(1000000);
      ledger.resume(5000000);
      ledger.updateSources(
        atUs: 5000000,
        gpsAvailable: true,
        motionAvailable: false,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 1000000,
          endUs: 6000000,
          meters: 90,
          receivedAtUs: 6000000,
        ),
        isFalse,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 5000000,
          endUs: 6000000,
          meters: 4,
          receivedAtUs: 6000000,
        ),
        isTrue,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 6000000,
          endUs: 8000000,
          meters: 4,
          receivedAtUs: 7000000,
        ),
        isFalse,
      );
      expect(ledger.distanceMeters, 4);
    },
  );

  test(
    'Cycling has no pedestrian distance authority and weak GPS is not Indoor',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'cycling');
      ledger.updateSources(
        atUs: 0,
        gpsAvailable: false,
        motionAvailable: true,
        environment: MeasurementEnvironment.outdoor,
      );
      expect(ledger.source, DistanceSource.unavailable);
      expect(ledger.environment, MeasurementEnvironment.outdoor);
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 0,
          endUs: 1000000,
          meters: 10,
          receivedAtUs: 1000000,
        ),
        isFalse,
      );
    },
  );

  test('snapshot sums one compact ledger and freezes scalar arithmetic', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
    ledger.credit(
      DistanceSource.gps,
      startUs: 0,
      endUs: 1000000,
      meters: 3,
      receivedAtUs: 1000000,
    );
    ledger.credit(
      DistanceSource.gps,
      startUs: 1000000,
      endUs: 2000000,
      meters: 2,
      receivedAtUs: 2000000,
    );
    final snapshot = ledger.snapshot(
      sessionId: 'session-1',
      endUs: 10000000,
      elapsedActiveMs: 10000,
      steps: 4,
      caloriesKcal: 17,
    );
    expect(snapshot['distance_m'], 5);
    expect(snapshot['avg_speed_kmh'], 1.8);
    expect(snapshot['measured_ms'], 2000);
    expect(snapshot['distance_availability'], 'partial_estimate');
    expect((snapshot['intervals'] as List).length, 1);
    ledger.credit(
      DistanceSource.gps,
      startUs: 2000000,
      endUs: 3000000,
      meters: 2,
      receivedAtUs: 3000000,
    );
    expect(snapshot['distance_m'], 5);
    expect(ledger.distanceMeters, 7);
  });

  test('reversed control time and invalid amounts cannot mutate authority', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(
      atUs: 1000000,
      gpsAvailable: true,
      motionAvailable: false,
    );
    expect(
      ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true),
      isFalse,
    );
    expect(ledger.source, DistanceSource.gps);
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 1000000,
        endUs: 2000000,
        meters: double.nan,
        receivedAtUs: 2000000,
      ),
      isFalse,
    );
    expect(ledger.distanceMeters, 0);
  });
}
