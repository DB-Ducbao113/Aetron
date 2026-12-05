import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/caramaschi_walking_kalman.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final epoch = DateTime.utc(2026, 12, 5, 12);
  const metresPerDegree = CaramaschiWalkingKalman.radiusMeters * math.pi / 180;

  test('first point is an anchor, never inferred travel', () {
    final filter = CaramaschiWalkingKalman();
    expect(
      filter.update(
        position: const LatLng(10, 106),
        capturedAt: epoch,
        reportedAccuracyMeters: 3,
      ),
      const LatLng(10, 106),
    );
  });

  test('independent axes implement reported Q and accuracy-squared R', () {
    final filter = CaramaschiWalkingKalman();
    filter.update(
      position: const LatLng(0, 0),
      capturedAt: epoch,
      reportedAccuracyMeters: 1,
    );
    final result = filter.update(
      position: LatLng(10 / metresPerDegree, 0),
      capturedAt: epoch.add(const Duration(seconds: 1)),
      reportedAccuracyMeters: 1,
    )!;
    // With F=[[1,1],[0,1]], P0 diag(1,4) and Q=[[36,12],[12,4]],
    // predicted P00=41 and Kalman position gain=41/(41+1).
    expect(result.latitude * metresPerDegree, closeTo(10 * 41 / 42, 1e-8));
    expect(result.longitude, closeTo(0, 1e-12));
  });

  test('greater phone uncertainty reduces gain without crossing an axis', () {
    LatLng? observe(double reportedAccuracy) {
      final f = CaramaschiWalkingKalman();
      f.update(
        position: const LatLng(0, 0),
        capturedAt: epoch,
        reportedAccuracyMeters: 1,
      );
      return f.update(
        position: LatLng(10 / metresPerDegree, 0),
        capturedAt: epoch.add(const Duration(seconds: 1)),
        reportedAccuracyMeters: reportedAccuracy,
      );
    }

    expect(observe(1)!.latitude, greaterThan(observe(10)!.latitude));
    expect(observe(10)!.longitude, closeTo(0, 1e-12));
  });

  test(
    'irregular capture interval changes prediction and duplicate never mutates state',
    () {
      final f = CaramaschiWalkingKalman();
      f.update(
        position: const LatLng(0, 0),
        capturedAt: epoch,
        reportedAccuracyMeters: 1,
      );
      final next = f.update(
        position: LatLng(10 / metresPerDegree, 0),
        capturedAt: epoch.add(const Duration(seconds: 2)),
        reportedAccuracyMeters: 1,
      )!;
      expect(
        f.update(
          position: const LatLng(50, 0),
          capturedAt: epoch.add(const Duration(seconds: 2)),
          reportedAccuracyMeters: 1,
        ),
        isNull,
      );
      expect(
        f.update(
          position: const LatLng(50, 0),
          capturedAt: epoch,
          reportedAccuracyMeters: 1,
        ),
        isNull,
      );
      final later = f.update(
        position: LatLng(20 / metresPerDegree, 0),
        capturedAt: epoch.add(const Duration(seconds: 3)),
        reportedAccuracyMeters: 1,
      )!;
      expect(later.latitude, greaterThan(next.latitude));
    },
  );

  test('invalid accuracy, coordinates and time do not create state', () {
    final f = CaramaschiWalkingKalman();
    for (final accuracy in [double.nan, double.infinity, 1e200, 0.0, -1.0]) {
      expect(
        f.update(
          position: const LatLng(0, 0),
          capturedAt: epoch,
          reportedAccuracyMeters: accuracy,
        ),
        isNull,
      );
    }
    expect(
      f.update(
        position: const LatLng(91, 0),
        capturedAt: epoch,
        reportedAccuracyMeters: 2,
      ),
      isNull,
    );
    expect(
      f.update(
        position: const LatLng(0, 0),
        capturedAt: epoch,
        reportedAccuracyMeters: 2,
      ),
      const LatLng(0, 0),
    );
  });

  test('dateline unwrapping follows short arc and reset reanchors', () {
    final f = CaramaschiWalkingKalman();
    f.update(
      position: const LatLng(0, 179.999),
      capturedAt: epoch,
      reportedAccuracyMeters: 1,
    );
    final next = f.update(
      position: const LatLng(0, -179.999),
      capturedAt: epoch.add(const Duration(seconds: 1)),
      reportedAccuracyMeters: 1,
    )!;
    expect(next.longitude.abs(), greaterThan(179.9));
    f.reset();
    expect(
      f.update(
        position: const LatLng(12, 120),
        capturedAt: epoch,
        reportedAccuracyMeters: 1,
      ),
      const LatLng(12, 120),
    );
  });
}
