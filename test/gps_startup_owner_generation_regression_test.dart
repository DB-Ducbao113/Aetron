import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'gps_startup_service_lifecycle_regression_test.dart' as harness;

class Location extends LocationTrackingService {
  int checks = 0;
  final oldPermission = Completer<void>();
  @override
  Future<void> ensurePermissionsOrThrow() async {
    if (checks++ == 0) await oldPermission.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'old pending recording start cannot stop a newly claimed startup source',
    () async {
      final original = GeolocatorPlatform.instance;
      final geo = harness.Geo();
      GeolocatorPlatform.instance = geo;
      final location = Location();
      final old = RecordSensorSubscriptions(const WorkoutSensorController());
      final next = RecordSensorSubscriptions(const WorkoutSensorController());
      try {
        final starting = old.startGps(
          locationService: location,
          activityType: 'Walking',
          onPosition: (_) {},
        );
        await harness.drain();
        old.dispose();
        final acquiring = location.acquireStartupLock(activityType: 'Walking');
        await harness.drain();
        geo.events.add(harness.fix());
        await harness.drain();
        location.takeStartupLock(activityType: 'Walking');
        await acquiring;
        next.claimStartupGps(location);
        location.oldPermission.complete();
        await starting;
        await harness.drain();
        expect(
          geo.cancels,
          0,
          reason:
              'Old generation cleanup must not cancel the newer acquisition token',
        );
        expect(location.startupLockToken, isNotNull);
      } finally {
        old.dispose();
        next.dispose();
        location.stopTracking();
        await harness.drain();
        await geo.events.close();
        GeolocatorPlatform.instance = original;
      }
    },
  );
}
