import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final origin = DateTime.utc(2026);
  for (final activity in ['walking', 'running']) {
    test(
      '$activity shares outage, repeated recovery and environment policy',
      () {
        final arbiter = AdaptiveSourceArbiter(activityType: activity);
        DistanceSource at(
          int second,
          MeasurementEnvironment env, {
          bool motion = true,
        }) => arbiter.resolve(
          now: origin.add(Duration(seconds: second)),
          environment: env,
          motionAvailable: motion,
          active: true,
        );
        void gps(int second, {bool valid = true, bool strong = true}) =>
            arbiter.observeGps(
              capturedAt: origin.add(Duration(seconds: second)),
              receivedAt: origin.add(Duration(seconds: second)),
              valid: valid,
              strong: strong,
            );
        expect(at(0, MeasurementEnvironment.uncertain), DistanceSource.motion);
        gps(1);
        expect(at(1, MeasurementEnvironment.uncertain), DistanceSource.motion);
        gps(2);
        expect(at(2, MeasurementEnvironment.uncertain), DistanceSource.gps);
        expect(at(8, MeasurementEnvironment.outdoor), DistanceSource.motion);
        gps(9, valid: false);
        expect(at(9, MeasurementEnvironment.indoor), DistanceSource.motion);
        gps(10);
        gps(11);
        expect(at(11, MeasurementEnvironment.indoor), DistanceSource.motion);
        gps(12, strong: false);
        expect(at(12, MeasurementEnvironment.indoor), DistanceSource.motion);
        expect(
          at(13, MeasurementEnvironment.uncertain, motion: false),
          DistanceSource.unavailable,
        );
        gps(14);
        gps(15);
        expect(at(15, MeasurementEnvironment.uncertain), DistanceSource.gps);
        expect(
          at(21, MeasurementEnvironment.uncertain, motion: false),
          DistanceSource.unavailable,
        );
        expect(
          arbiter.resolve(
            now: origin.add(const Duration(seconds: 22)),
            environment: MeasurementEnvironment.outdoor,
            motionAvailable: true,
            active: false,
          ),
          DistanceSource.unavailable,
        );
      },
    );
  }
  test(
    'cycling cannot acquire fallback and stale/future fixes cannot recover GPS',
    () {
      final c = AdaptiveSourceArbiter(activityType: 'cycling');
      c.observeGps(
        capturedAt: origin.add(const Duration(seconds: 1)),
        receivedAt: origin,
        valid: true,
        strong: true,
      );
      expect(
        c.resolve(
          now: origin,
          environment: MeasurementEnvironment.indoor,
          motionAvailable: true,
          active: true,
        ),
        DistanceSource.unavailable,
      );
      c.observeGps(
        capturedAt: origin,
        receivedAt: origin,
        valid: true,
        strong: true,
      );
      expect(
        c.resolve(
          now: origin,
          environment: MeasurementEnvironment.indoor,
          motionAvailable: true,
          active: true,
        ),
        DistanceSource.gps,
      );
      expect(
        c.resolve(
          now: origin.add(const Duration(seconds: 6)),
          environment: MeasurementEnvironment.indoor,
          motionAvailable: true,
          active: true,
        ),
        DistanceSource.unavailable,
      );
    },
  );
}
