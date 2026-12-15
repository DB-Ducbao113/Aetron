import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final origin = DateTime.utc(2026);
  for (final mode in ['walking', 'running']) {
    for (final noisy in [false, true]) {
      test(
        '$mode admitted travel overrides indoor with no first-fix accuracy veto noisy=$noisy',
        () {
          final arbiter = AdaptiveSourceArbiter(activityType: mode);
          DistanceSource source = DistanceSource.unavailable;
          for (var second = 0; second <= 12; second++) {
            final time = origin.add(Duration(seconds: second));
            arbiter.observeGps(
              capturedAt: time,
              receivedAt: time,
              valid: true,
              strong: false,
              point: LatLng(second * 1.4 / 111195, 0),
              accuracyMeters: 18,
              speedMs: noisy && second.isOdd ? .1 : 1.4,
              speedAccuracyMs: .4,
            );
            source = arbiter.resolve(
              now: time,
              environment: MeasurementEnvironment.indoor,
              motionAvailable: true,
              active: true,
            );
          }
          expect(source, DistanceSource.gps);
          expect(
            arbiter.confirmsOutdoorTravel(
              origin.add(const Duration(seconds: 12)),
            ),
            isTrue,
          );
        },
      );
    }
  }
}
