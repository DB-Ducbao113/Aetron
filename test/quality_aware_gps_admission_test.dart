import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final origin = DateTime.utc(2024);
  Position fix({double speed = 2, double accuracy = 1, double longitude = 0}) =>
      Position(
        timestamp: origin.add(const Duration(seconds: 4)),
        latitude: 0,
        longitude: longitude,
        accuracy: accuracy,
        speed: speed,
        heading: 0,
        altitude: 0,
        speedAccuracy: 1,
        headingAccuracy: 0,
        altitudeAccuracy: 0,
      );
  const tracker = WorkoutTrackingEngine();
  TrackingGpsDecision evaluate(
    String activity,
    Position p,
    List<LatLng> route,
  ) => tracker.evaluateGpsUpdate(
    position: p,
    activityType: activity,
    routePoints: route,
    currentLatLng: route.isEmpty ? null : route.last,
    distanceAnchorPoint: route.isEmpty ? null : route.last,
    lastAcceptedPositionTime: route.isEmpty ? null : origin,
    rawGpsGapDurationSec: 4,
    shouldResetAnchorOnResume: false,
  );

  for (final activity in ['Walking', 'Running']) {
    test('$activity first seed enforces inherited hard-speed limit', () {
      expect(
        evaluate(activity, fix(speed: 80), []).type,
        TrackingGpsDecisionType.seedRoute,
      );
      final invalid = evaluate(activity, fix(speed: 80.001), []);
      expect(invalid.type, TrackingGpsDecisionType.skip);
      expect(invalid.reason, GpsRejectReason.gpsSpeedHardSpike);
    });
  }
  test('precise plausible Walking U-turn reaches the selected filter', () {
    final decision = evaluate('Walking', fix(longitude: 0), [
      const LatLng(0, 0),
      const LatLng(0, .000072),
    ]);
    expect(decision.type, TrackingGpsDecisionType.acceptRoute);
    expect(decision.shouldAddDistance, isTrue);
  });
  test(
    'uncertain short reversal stays rejected; Cycling isolation stays intact',
    () {
      final route = [const LatLng(0, 0), const LatLng(0, .000072)];
      expect(
        evaluate('Walking', fix(longitude: 0, accuracy: 10), route).type,
        TrackingGpsDecisionType.skip,
      );
      expect(
        evaluate('Cycling', fix(longitude: 0), route).type,
        TrackingGpsDecisionType.skip,
      );
      expect(
        evaluate('Cycling', fix(speed: 25.001), []).type,
        TrackingGpsDecisionType.skip,
      );
      expect(
        evaluate('Running', fix(longitude: 0), route).type,
        TrackingGpsDecisionType.acceptRoute,
      );
    },
  );
}
