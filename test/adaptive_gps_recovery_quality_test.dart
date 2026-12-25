import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';

void main() {
  test('recovery cannot admit a low-quality GPS fix', () {
    final t = DateTime.utc(2024);
    final d = const WorkoutTrackingEngine().evaluateGpsUpdate(
      position: Position(
        timestamp: t.add(const Duration(seconds: 2)),
        latitude: 0,
        longitude: 0.00001,
        accuracy: 100,
        speed: 1,
        heading: 0,
        altitude: 0,
        speedAccuracy: 0,
        headingAccuracy: 0,
        altitudeAccuracy: 0,
      ),
      activityType: 'walking',
      routePoints: [const LatLng(0, 0)],
      currentLatLng: const LatLng(0, 0),
      distanceAnchorPoint: const LatLng(0, 0),
      lastAcceptedPositionTime: t,
      rawGpsGapDurationSec: 1,
      shouldResetAnchorOnResume: true,
    );
    expect(d.type, TrackingGpsDecisionType.skip);
  });
}
