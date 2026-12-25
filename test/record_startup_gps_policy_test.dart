import 'package:fitness_exercise_application/features/workout/domain/services/record_startup_gps_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  const policy = RecordStartupGpsPolicy();
  const engine = WorkoutTrackingEngine();
  final started = DateTime.utc(2026, 12, 11, 8);
  Position fix(DateTime time, {double accuracy = 5}) => Position(
    latitude: 10,
    longitude: 106,
    timestamp: time,
    accuracy: accuracy,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 1,
    speedAccuracy: 1,
  );

  Position? admit(Position? candidate) => policy.admit(
    candidate: candidate,
    startedAt: started,
    activityType: 'Running',
    usesSpeedDistance: false,
    trackingEngine: engine,
  );

  test('fresh startup evidence preserves actual fix', () {
    final observed = fix(started.subtract(const Duration(seconds: 2)));
    expect(admit(observed), same(observed));
    expect(admit(null), isNull);
  });

  test('rejects future capture and expired pre-start capture', () {
    expect(admit(fix(started.add(const Duration(milliseconds: 1001)))), isNull);
    expect(admit(fix(started.subtract(const Duration(seconds: 11)))), isNull);
  });

  test('the exact 1s future and 10s age limits remain inclusive', () {
    expect(admit(fix(started.add(const Duration(seconds: 1)))), isNotNull);
    expect(
      admit(fix(started.subtract(const Duration(seconds: 10)))),
      isNotNull,
    );
  });
}
