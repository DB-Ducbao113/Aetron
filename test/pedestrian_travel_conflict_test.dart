import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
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
  test(
    'confirmed travel does not overwrite the sensor hint or survive pause',
    () {
      final state = WorkoutSessionState(
        status: RecordingState.active,
        activityType: 'Walking',
        trackingMode: 'outdoor',
        environmentHint: 'indoor',
      ).copyWith(gpsTravelConfirmed: true);
      expect(state.environmentHint, 'outdoor');
      expect(state.copyWith(stepCount: 5).sensorEnvironmentHint, 'indoor');
      expect(
        state.copyWith(recordingSource: 'step_fallback').environmentHint,
        'indoor',
      );
      final paused = state.copyWith(status: RecordingState.paused);
      expect(
        paused.copyWith(status: RecordingState.active).environmentHint,
        'indoor',
      );
    },
  );

  test('cycling does not project a pedestrian environment', () {
    final h = _Harness('cycling');
    for (int i = 0; i <= 8; i++) {
      expect(h.fix(i), DistanceSource.gps);
      expect(h.arbiter.confirmsOutdoorTravel(_at(i)), isFalse);
    }
  });

  for (final activity in ['walking', 'running']) {
    test('$activity expires travel when post-lock fixes only oscillate', () {
      final h = _Harness(activity);
      for (var i = 0; i <= 5; i++) {
        h.fix(i);
      }
      expect(h.arbiter.confirmsOutdoorTravel(_at(5)), isTrue);
      for (var i = 6; i <= 40; i++) {
        h.fix(i, north: i.isEven ? 8.1 : 7);
        if (i >= 11) {
          expect(
            h.arbiter.confirmsOutdoorTravel(_at(i)),
            isFalse,
            reason: 'fresh oscillation cannot renew geographic progress at $i',
          );
        }
      }
    });
    test(
      '$activity does not discard a credible turn returning near its anchor',
      () {
        final h = _Harness(activity);
        for (var i = 0; i <= 5; i++) {
          h.fix(i);
        }
        for (var i = 6; i <= 10; i++) {
          final north = switch (i) {
            6 => 8.4,
            7 => 9.8,
            8 => 8.4,
            9 => 7.0,
            _ => 8.4,
          };
          h.fix(i, north: north, uncertainty: i == 8 || i == 9 ? 2 : .8);
        }
        expect(h.arbiter.confirmsOutdoorTravel(_at(10)), isTrue);
      },
    );
    test('$activity retains credible mixed uncertainty through turns', () {
      final h = _Harness(activity);
      for (var i = 0; i <= 24; i++) {
        h.fix(
          i,
          north: i <= 8
              ? i * 1.1
              : i <= 16
              ? 8.8
              : (24 - i) * 1.1,
          east: i <= 8
              ? 0
              : i <= 16
              ? (i - 8) * 1.1
              : 8.8,
          speed: i.isEven ? 1.1 : .9,
          uncertainty: 1,
        );
        expect(
          h.arbiter.confirmsOutdoorTravel(_at(i)),
          i >= 6,
          reason: 'credible progress across turn at $i',
        );
      }
    });
    test(
      '$activity stale, duplicate and uncertain fixes cannot extend the scene',
      () {
        final h = _Harness(activity);
        for (int i = 0; i <= 5; i++) {
          h.fix(i);
        }
        expect(h.arbiter.confirmsOutdoorTravel(_at(5)), isTrue);
        h.fix(5, receipt: 9);
        h.fix(6, uncertainty: 2);
        h.fix(7, receipt: 13);
        h.fix(16, receipt: 12);
        expect(h.arbiter.confirmsOutdoorTravel(_at(11)), isFalse);
        h.fix(14);
        expect(h.arbiter.confirmsOutdoorTravel(_at(14)), isFalse);
        h.resolve(15, active: false);
        expect(h.arbiter.confirmsOutdoorTravel(_at(15)), isFalse);
      },
    );
    test('$activity can recover across intermittent speed uncertainty', () {
      final h = _Harness(activity);
      for (int i = 0; i < 12; i++) {
        final lane = h.fix(
          i,
          north: i * 1.1,
          speed: i.isEven ? 1.1 : 0.9,
          uncertainty: 1,
        );
        expect(h.arbiter.confirmsOutdoorTravel(_at(i)), i >= 6);
        expect(
          lane,
          i < 6 ? DistanceSource.motion : DistanceSource.gps,
          reason: 'at $i',
        );
      }
    });
    test(
      '$activity cannot infer travel from oscillation or a single reliable speed',
      () {
        final jitter = _Harness(activity);
        final weak = _Harness(activity);
        for (int i = 0; i < 18; i++) {
          expect(
            jitter.fix(i, north: i.isEven ? 0 : 1.1),
            DistanceSource.motion,
          );
          expect(jitter.arbiter.confirmsOutdoorTravel(_at(i)), isFalse);
          expect(
            weak.fix(i, uncertainty: i == 3 ? 0.5 : 2),
            DistanceSource.motion,
          );
        }
      },
    );
  }
}
