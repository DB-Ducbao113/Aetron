import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_mode.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_credit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

final _origin = DateTime.utc(2026);
DateTime _at(int second) => _origin.add(Duration(seconds: second));

class _Harness {
  _Harness([String activity = 'walking'])
    : arbiter = AdaptiveSourceArbiter(activityType: activity);
  final AdaptiveSourceArbiter arbiter;

  DistanceSource resolve(int second, {bool active = true}) => arbiter.resolve(
    now: _at(second),
    environment: MeasurementEnvironment.indoor,
    motionAvailable: true,
    active: active,
  );

  DistanceSource fix(
    int second, {
    double? north,
    double east = 0,
    double accuracy = 14,
    double speed = 1.4,
    double uncertainty = .8,
    bool valid = true,
    int? receipt,
  }) {
    arbiter.observeGps(
      capturedAt: _at(second),
      receivedAt: _at(receipt ?? second),
      valid: valid,
      strong: accuracy <= 16,
      point: LatLng((north ?? second * 1.4) / 111195, east / 111195),
      accuracyMeters: accuracy,
      speedMs: speed,
      speedAccuracyMs: uncertainty,
      stationaryImprecise: speed <= .3 && accuracy >= 10,
    );
    return resolve(receipt ?? second);
  }
}

void main() {
  test('stationary conflict immediately releases a proven travel lock', () {
    final h = _Harness();
    for (var second = 0; second <= 5; second++) {
      h.fix(second);
    }
    expect(h.fix(6, speed: 0), DistanceSource.motion);
  });

  test('uncertain speed cannot renew a lock indefinitely', () {
    final h = _Harness();
    for (var second = 0; second <= 5; second++) {
      h.fix(second);
    }
    for (var second = 6; second <= 10; second++) {
      expect(h.fix(second, uncertainty: 2), DistanceSource.gps);
    }
    expect(h.fix(11, uncertainty: 2), DistanceSource.motion);
  });

  test('brief rejected or uncertain fixes preserve a proven travel lock', () {
    for (final rejected in [true, false]) {
      final h = _Harness();
      for (var second = 0; second <= 5; second++) {
        h.fix(second);
      }
      expect(h.resolve(5), DistanceSource.gps);
      for (var second = 6; second <= 9; second++) {
        expect(
          h.fix(second, valid: !rejected, uncertainty: rejected ? .8 : 1.5),
          DistanceSource.gps,
        );
      }
      expect(h.fix(10), DistanceSource.gps);
      expect(h.fix(11), DistanceSource.gps);
    }
  });

  for (final activity in ['walking', 'running']) {
    test(
      '$activity fresh admitted travel overcomes an indoor label after dwell',
      () {
        final h = _Harness(activity);
        expect(h.resolve(0), DistanceSource.motion);
        for (var second = 1; second <= 5; second++) {
          expect(h.fix(second), DistanceSource.motion);
        }
        expect(h.fix(6), DistanceSource.gps);
        expect(h.fix(7, north: 8.4, east: 1.4), DistanceSource.gps);
        expect(h.fix(8, north: 8.4, east: 2.8), DistanceSource.gps);
        expect(h.fix(9, north: 7, east: 2.8), DistanceSource.gps);
      },
    );
  }

  test(
    'accuracy alone, stationary jitter and uncertain speed preserve motion',
    () {
      for (final scenario in [
        'stationary',
        'uncertain',
        'missing',
        'poor',
        'fast',
      ]) {
        final h = _Harness();
        for (var second = 0; second <= 20; second++) {
          expect(
            h.fix(
              second,
              north: scenario == 'stationary' ? (second.isEven ? 0 : .1) : null,
              speed: scenario == 'fast'
                  ? 8
                  : scenario == 'stationary'
                  ? 0
                  : 1.4,
              uncertainty: scenario == 'uncertain'
                  ? 2
                  : scenario == 'missing'
                  ? 0
                  : .8,
              accuracy: scenario == 'poor' ? 30 : 3,
            ),
            DistanceSource.motion,
            reason: scenario,
          );
        }
      }
    },
  );

  test('treadmill coordinates cannot establish geographic travel', () {
    final h = _Harness();
    for (var second = 0; second <= 20; second++) {
      expect(h.fix(second, north: 0), DistanceSource.motion);
    }
  });

  test(
    'initial proof needs dwell; established strong GPS recovers in two fixes',
    () {
      final h = _Harness();
      for (var second = 0; second <= 4; second++) {
        h.fix(second);
      }
      expect(h.fix(5, valid: false), DistanceSource.motion);
      for (var second = 6; second <= 10; second++) {
        expect(h.fix(second), DistanceSource.motion);
      }
      expect(h.fix(11), DistanceSource.gps);
      expect(h.fix(12, valid: false), DistanceSource.gps);
      expect(h.resolve(17), DistanceSource.motion);
      expect(h.fix(18), DistanceSource.motion);
      expect(h.fix(19), DistanceSource.gps);
    },
  );

  test('stale, future and duplicate deliveries never satisfy dwell', () {
    final h = _Harness();
    expect(h.fix(0), DistanceSource.motion);
    expect(h.fix(5, receipt: 0), DistanceSource.motion);
    expect(h.fix(1, receipt: 10), DistanceSource.motion);
    for (var i = 0; i < 10; i++) {
      expect(h.fix(0), DistanceSource.motion);
    }
    expect(h.fix(11), DistanceSource.motion);
    expect(h.fix(12), DistanceSource.motion);
  });

  test('pause and reset discard travel evidence', () {
    final h = _Harness();
    for (var second = 0; second <= 5; second++) {
      h.fix(second);
    }
    expect(h.resolve(6, active: false), DistanceSource.unavailable);
    expect(h.fix(7), DistanceSource.motion);
    for (var second = 8; second <= 12; second++) {
      h.fix(second);
    }
    expect(h.resolve(12), DistanceSource.gps);
    h.arbiter.reset();
    expect(h.fix(13), DistanceSource.motion);
  });

  test(
    'recovery keeps the ledger exclusive and gives no fallback gap credit',
    () {
      final h = _Harness();
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      for (var second = 1; second <= 5; second++) {
        final source = h.fix(second);
        ledger.updateSources(
          atUs: second * 1000000,
          gpsAvailable: source == DistanceSource.gps,
          motionAvailable: true,
        );
      }
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 0,
          endUs: 5000000,
          meters: 7,
          receivedAtUs: 5000000,
        ),
        isTrue,
      );
      expect(h.fix(6), DistanceSource.gps);
      ledger.updateSources(
        atUs: 6000000,
        gpsAvailable: true,
        motionAvailable: true,
      );
      final anchor = const DefaultRecordGpsCredit().credit(
        request: RecordGpsCreditRequest(
          position: Position(
            latitude: 0,
            longitude: 0,
            timestamp: _at(6),
            accuracy: 3,
            altitude: 0,
            altitudeAccuracy: 1,
            heading: 0,
            headingAccuracy: 1,
            speed: 1.4,
            speedAccuracy: .8,
          ),
          proposedMeters: 1.4,
          breakRoute: true,
          gpsGapDurationSec: 0,
          speedDistanceMeters: null,
          recoveringFromSteps: true,
          precedingStationaryFix: null,
          lastAcceptedCapture: _at(1),
          rawGapDurationSec: 0,
          activityType: 'walking',
          algorithm: GpsSmoothingMode.ekf4State,
          usesSelectedDistance: true,
          startedAt: _origin,
          receivedAt: _at(6),
        ),
        ledger: ledger,
      );
      expect(anchor.distanceMeters, 0);
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 5000000,
          endUs: 7000000,
          meters: 2.8,
          receivedAtUs: 7000000,
        ),
        isFalse,
      );
      expect(ledger.distanceMeters, 7);
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 6000000,
          endUs: 7000000,
          meters: 1.4,
          receivedAtUs: 7000000,
        ),
        isTrue,
      );
      expect(ledger.distanceMeters, closeTo(8.4, 1e-9));
    },
  );
}
