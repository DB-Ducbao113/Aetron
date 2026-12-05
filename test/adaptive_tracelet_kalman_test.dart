import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/kalman/tracelet_position_kalman.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('Pinned Tracelet GPS Kalman baseline', () {
    test('reference F, Q, R and P0 produce exact two-fix gain', () {
      final kalman = TraceletPositionKalman();
      const origin = LatLng(37.7749, -122.4194);
      const next = LatLng(37.77495, -122.41935);
      expect(
        kalman.update(point: origin, accuracyMeters: 10, timestampMs: 1000000),
        origin,
      );
      final result = kalman.update(
        point: next,
        accuracyMeters: 10,
        timestampMs: 1001000,
      );
      // Upstream initial position/velocity variances 10²/100, acceleration sd
      // 3 m/s² and one second prediction: Pxx- = 100 + 100 + 9/4.
      final gain = (100 + 100 + 9 / 4) / (100 + 100 + 9 / 4 + 100);
      expect(result.latitude, closeTo(origin.latitude + 0.00005 * gain, 1e-11));
      expect(
        result.longitude,
        closeTo(origin.longitude + 0.00005 * gain, 1e-11),
      );
      expect(kalman.estimatedSpeedMs, greaterThan(0));
    });

    test('reference update is causal on repeated and backward timestamps', () {
      final kalman = TraceletPositionKalman();
      const initial = LatLng(10, 106);
      expect(
        kalman.update(point: initial, accuracyMeters: 3, timestampMs: 1000),
        initial,
      );
      for (final timestamp in [1000, 999]) {
        expect(
          kalman.update(
            point: const LatLng(10.1, 106.1),
            accuracyMeters: 3,
            timestampMs: timestamp,
          ),
          initial,
        );
      }
      final moved = kalman.update(
        point: const LatLng(10.00003, 106),
        accuracyMeters: 3,
        timestampMs: 2000,
      );
      expect(moved.latitude, inInclusiveRange(10, 10.00003));
      kalman.reset();
      expect(kalman.isInitialized, false);
      expect(
        kalman.update(
          point: const LatLng(11, 107),
          accuracyMeters: 3,
          timestampMs: 3000,
        ),
        const LatLng(11, 107),
      );
    });

    test('upstream measurement floor and invalid input contract', () {
      final first = TraceletPositionKalman();
      final floored = TraceletPositionKalman();
      for (final filter in [first, floored]) {
        filter.update(
          point: const LatLng(10, 106),
          accuracyMeters: 1,
          timestampMs: 0,
        );
      }
      final a = first.update(
        point: const LatLng(10.0001, 106.0001),
        accuracyMeters: 1,
        timestampMs: 1000,
      );
      final b = floored.update(
        point: const LatLng(10.0001, 106.0001),
        accuracyMeters: 0.1,
        timestampMs: 1000,
      );
      expect(a, b);
      expect(
        () => first.update(
          point: const LatLng(10, 106),
          accuracyMeters: double.nan,
          timestampMs: 2000,
        ),
        throwsArgumentError,
      );
      expect(
        () => first.update(
          point: LatLng(math.pi * 100, 106),
          accuracyMeters: 4,
          timestampMs: 2000,
        ),
        throwsArgumentError,
      );
    });

    test(
      'live Walking, Running and Cycling choose identical reference code',
      () {
        for (final activity in ['Walking', 'Running', 'Cycling']) {
          final service = GpsSmoothingService.forActivity(activity);
          expect(service.algorithmName, 'tracelet_cv_kalman_0f392370');
          final first = service.smoothAcceptedPoint(
            activityType: activity,
            acceptedPoint: const LatLng(10, 106),
            previousAcceptedPoint: null,
            previousSmoothedPoint: null,
            lastSmoothedRoutePoint: null,
            accuracyMeters: 4,
            speedMs: 3,
            timeDeltaSec: 0,
            gpsGapDurationSec: 0,
          );
          final second = service.smoothAcceptedPoint(
            activityType: activity,
            acceptedPoint: const LatLng(10.00004, 106),
            previousAcceptedPoint: const LatLng(10, 106),
            previousSmoothedPoint: first.smoothedPoint,
            lastSmoothedRoutePoint: first.smoothedPoint,
            accuracyMeters: 4,
            speedMs: 3,
            timeDeltaSec: 1,
            gpsGapDurationSec: 0,
          );
          expect(second.smoothedPoint.latitude, inInclusiveRange(10, 10.00004));
          final reanchor = service.smoothAcceptedPoint(
            activityType: activity,
            acceptedPoint: const LatLng(10.01, 106.01),
            previousAcceptedPoint: const LatLng(10.00004, 106),
            previousSmoothedPoint: second.smoothedPoint,
            lastSmoothedRoutePoint: second.smoothedPoint,
            accuracyMeters: 4,
            speedMs: 0,
            timeDeltaSec: 10,
            gpsGapDurationSec: 10,
            resetAnchor: true,
          );
          expect(reanchor.smoothedPoint, const LatLng(10.01, 106.01));
        }
      },
    );
  });
}
