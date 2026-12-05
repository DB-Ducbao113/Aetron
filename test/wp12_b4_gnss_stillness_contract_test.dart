import 'package:fitness_exercise_application/features/workout/domain/services/gnss_stillness_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  const service = GnssStillnessService();
  final origin = LatLng(0, 0);

  test('missing previous fix or GNSS outage gives unavailable evidence', () {
    for (final previous in [null, origin]) {
      final result = service.evaluate(
        activityType: 'walking',
        acceptedPoint: origin,
        previousAcceptedPoint: previous,
        speedMs: 0,
        timeDeltaSec: 1,
        gpsGapDurationSec: previous == null ? 0 : 1,
      );
      expect(result, GnssStillnessEvidence.unavailable);
      expect(result.isStationary, isFalse);
    }
  });

  test(
    'existing speed/radius policy is independent of display configuration',
    () {
      for (final activity in ['walking', 'running', 'cycling']) {
        expect(
          service.evaluate(
            activityType: activity,
            acceptedPoint: origin,
            previousAcceptedPoint: origin,
            speedMs: 0,
            timeDeltaSec: 1,
            gpsGapDurationSec: 0,
          ),
          GnssStillnessEvidence.stationary,
        );
        expect(
          service.evaluate(
            activityType: activity,
            acceptedPoint: origin,
            previousAcceptedPoint: origin,
            speedMs: 2,
            timeDeltaSec: 1,
            gpsGapDurationSec: 0,
          ),
          GnssStillnessEvidence.nonStationary,
        );
      }
    },
  );

  test('missing scalar speed needs supported coordinate/time evidence', () {
    expect(
      service.evaluate(
        activityType: 'walking',
        acceptedPoint: origin,
        previousAcceptedPoint: origin,
        speedMs: null,
        timeDeltaSec: 0,
        gpsGapDurationSec: 0,
      ),
      GnssStillnessEvidence.unavailable,
    );
    expect(
      service.evaluate(
        activityType: 'walking',
        acceptedPoint: origin,
        previousAcceptedPoint: origin,
        speedMs: null,
        timeDeltaSec: 1,
        gpsGapDurationSec: 0,
      ),
      GnssStillnessEvidence.stationary,
    );
  });

  test(
    'interim radius and 0.8 m/s boundaries retain their pinned semantics',
    () {
      const distance = Distance(roundResult: false);
      for (final (activity, radius) in [
        ('walking', 2.2),
        ('running', 2.6),
        ('cycling', 3.5),
      ]) {
        for (final difference in [-0.1, 0.1]) {
          final point = distance.offset(origin, radius + difference, 90);
          expect(
            service
                .evaluate(
                  activityType: activity,
                  acceptedPoint: point,
                  previousAcceptedPoint: origin,
                  speedMs: 0.8,
                  timeDeltaSec: 1,
                  gpsGapDurationSec: 0,
                )
                .isStationary,
            difference < 0,
          );
        }
        expect(
          service
              .evaluate(
                activityType: activity,
                acceptedPoint: origin,
                previousAcceptedPoint: origin,
                speedMs: 0.8001,
                timeDeltaSec: 1,
                gpsGapDurationSec: 0,
              )
              .isStationary,
          isFalse,
        );
      }
    },
  );
}
