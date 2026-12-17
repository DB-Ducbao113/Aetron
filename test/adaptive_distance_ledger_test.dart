import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final firewall in [
    'pause',
    'credited-motion',
    'rejection',
    'kinematics',
  ]) {
    test('GPS back-anchoring preserves $firewall firewall', () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      if (firewall == 'pause') {
        ledger.pause(5400000);
        ledger.resume(5450000);
      }
      if (firewall == 'credited-motion') {
        ledger.updateSources(
          atUs: 0,
          gpsAvailable: false,
          motionAvailable: true,
        );
        expect(
          ledger.credit(
            DistanceSource.motion,
            startUs: 5300000,
            endUs: 5450000,
            meters: .1,
            receivedAtUs: 5450000,
          ),
          true,
        );
      }
      ledger.updateSources(
        atUs: 5472889,
        gpsAvailable: true,
        motionAvailable: false,
      );
      if (firewall == 'rejection') {
        ledger.rejectThrough(5500000, offered: DistanceSource.gps);
      }
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 5405777,
          endUs: 6405777,
          meters: firewall == 'kinematics' ? 100 : 1,
          receivedAtUs: 6472889,
        ),
        false,
      );
      final s = ledger.snapshot(
        sessionId: 'firewall',
        endUs: 7000000,
        elapsedActiveMs: 6950,
        manualPausedMs: firewall == 'pause' ? 50 : 0,
        steps: 0,
        caloriesKcal: 0,
      );
      expect((s['epochs'] as List).last['start_us'], 5472889);
      expect(ledger.distanceMeters, firewall == 'credited-motion' ? .1 : 0);
    });
  }

  test(
    'iPhone motion batch is contained in its epoch without adding metres',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(
        atUs: 911,
        gpsAvailable: true,
        motionAvailable: false,
      );
      ledger.updateSources(
        atUs: 2002049,
        gpsAvailable: false,
        motionAvailable: false,
      );
      ledger.updateSources(
        atUs: 5367179,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 5352972,
          endUs: 7908972,
          meters: 0,
          receivedAtUs: 7914888,
        ),
        isTrue,
      );
      ledger.updateSources(
        atUs: 8274287,
        gpsAvailable: true,
        motionAvailable: false,
      );
      final snapshot = ledger.snapshot(
        sessionId: '9e6d1fb0-7ca9-42cc-83f2-3904ccc7b2f5',
        endUs: 51446174,
        elapsedActiveMs: 51446,
        steps: 14,
        caloriesKcal: 0,
        caloriesAvailable: false,
      );
      final interval = (snapshot['intervals'] as List).single as Map;
      final epoch =
          (snapshot['epochs'] as List)[interval['epoch'] as int] as Map;
      expect(interval['start_us'], epoch['start_us']);
      expect(interval['start_us'], 5352972);
      expect(interval['end_us'], lessThanOrEqualTo(epoch['end_us'] as int));
      expect(interval['received_at_us'], 7914888);
      expect(snapshot['measured_ms'], 2556);
      expect(snapshot['supported_ms'], 2556);
      expect(snapshot['distance_m'], 0);
      expect(snapshot['steps'], 14);
      expect(snapshot['moving_time_sec'], 0);
      expect(snapshot['calories_available'], isFalse);
      expect(snapshot['distance_availability'], 'partial_estimate');
    },
  );

  test(
    'motion anchoring keeps native metres with only owned capture support',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(
        atUs: 2000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 1000000,
          endUs: 3000000,
          meters: 2,
          receivedAtUs: 3000000,
        ),
        isTrue,
      );
      expect(ledger.distanceMeters, 2);
      expect(ledger.measuredMilliseconds, 2000);
      expect(ledger.supportedMilliseconds, 2000);
      expect(ledger.maxValidatedSpeedMs, 1);
      final snapshot = ledger.snapshot(
        sessionId: 'native-gap',
        endUs: 3000000,
        elapsedActiveMs: 3000,
        steps: 4,
        caloriesKcal: 0,
      );
      final interval = (snapshot['intervals'] as List).single as Map;
      final epoch =
          (snapshot['epochs'] as List)[interval['epoch'] as int] as Map;
      expect(epoch['start_us'], interval['start_us']);
    },
  );

  for (final endUs in [999999]) {
    test('motion ending at $endUs cannot borrow a later epoch', () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(
        atUs: 1000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 0,
          endUs: endUs,
          meters: 0,
          receivedAtUs: 1000000,
        ),
        isFalse,
      );
      expect(ledger.measuredMilliseconds, 0);
      expect(ledger.supportedMilliseconds, 0);
    });
  }

  test(
    'anchored motion still enforces speed and consumes rejected capture',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(
        atUs: 1000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 0,
          endUs: 2000000,
          meters: 8,
          receivedAtUs: 2000000,
        ),
        isFalse,
      );
      expect(ledger.rejectedIntervals, 1);
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 1000000,
          endUs: 3000000,
          meters: 1,
          receivedAtUs: 3000000,
        ),
        isFalse,
      );
      expect(ledger.distanceMeters, 0);
    },
  );

  test(
    'native gap ownership removes empty epochs and remaps custody indices',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 0,
          endUs: 2000000,
          meters: 2,
          receivedAtUs: 2000000,
        ),
        isTrue,
      );
      ledger.updateSources(
        atUs: 3000000,
        gpsAvailable: false,
        motionAvailable: false,
      );
      ledger.updateSources(
        atUs: 4000000,
        gpsAvailable: true,
        motionAvailable: false,
      );
      ledger.updateSources(
        atUs: 5000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 2000000,
          endUs: 5000000,
          meters: 3,
          receivedAtUs: 5000000,
        ),
        isTrue,
      );
      final snapshot = ledger.snapshot(
        sessionId: 'exclusive-gap',
        endUs: 6000000,
        elapsedActiveMs: 6000,
        steps: 6,
        caloriesKcal: 0,
      );
      final epochs = (snapshot['epochs'] as List).cast<Map>();
      final intervals = (snapshot['intervals'] as List).cast<Map>();
      expect(intervals.map((i) => i['epoch']), [1, 2]);
      expect(epochs.length, 3);
      expect(epochs[1]['end_us'], 2000000);
      expect(epochs[2]['start_us'], 2000000);
      expect(epochs[2]['end_us'], 6000000);
      expect((snapshot['eligibility_gps_edges'] as Map)['edges'], [
        {
          'start_us': 0,
          'end_us': 2000000,
          'epoch': 1,
          'meters': 2.0,
          'supported': true,
        },
      ]);
      for (var i = 1; i < epochs.length; i++) {
        expect(epochs[i]['start_us'], epochs[i - 1]['end_us']);
      }
      for (final interval in intervals) {
        final epoch = epochs[interval['epoch'] as int];
        expect(interval['source'], epoch['source']);
        expect(interval['start_us'], greaterThanOrEqualTo(epoch['start_us']));
        expect(interval['end_us'], lessThanOrEqualTo(epoch['end_us']));
      }
      expect(ledger.distanceMeters, 5);
      expect(ledger.measuredMilliseconds, 5000);
    },
  );

  test(
    'anchoring never rescues overlap, rejected capture, or a pause crossing',
    () {
      final overlap = AdaptiveDistanceLedger(activityType: 'walking');
      overlap.updateSources(
        atUs: 0,
        gpsAvailable: true,
        motionAvailable: false,
      );
      overlap.credit(
        DistanceSource.gps,
        startUs: 0,
        endUs: 1000000,
        meters: 1,
        receivedAtUs: 1000000,
      );
      overlap.updateSources(
        atUs: 2000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      final rejected = AdaptiveDistanceLedger(activityType: 'walking');
      rejected.updateSources(
        atUs: 0,
        gpsAvailable: false,
        motionAvailable: true,
      );
      rejected.rejectThrough(1000000);
      rejected.updateSources(
        atUs: 1500000,
        gpsAvailable: false,
        motionAvailable: false,
      );
      rejected.updateSources(
        atUs: 2000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      final paused = AdaptiveDistanceLedger(activityType: 'walking');
      paused.pause(1000000);
      paused.resume(2000000);
      paused.updateSources(
        atUs: 2000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      for (final ledger in [overlap, rejected, paused]) {
        expect(
          ledger.credit(
            DistanceSource.motion,
            startUs: 500000,
            endUs: 3000000,
            meters: 1,
            receivedAtUs: 3000000,
          ),
          isFalse,
        );
      }
      expect(overlap.distanceMeters, 1);
      expect(rejected.distanceMeters, 0);
      expect(paused.distanceMeters, 0);
    },
  );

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

  test('handover credits only non-overlapping native gaps', () {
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
        meters: 2,
        receivedAtUs: 3000000,
      ),
      isTrue,
    );
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 2000000,
        endUs: 4000000,
        meters: 2,
        receivedAtUs: 4000000,
      ),
      isFalse,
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
