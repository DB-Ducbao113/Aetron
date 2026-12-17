import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'gps_startup_service_lifecycle_regression_test.dart' as harness;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Pause before recording subscriber claims handed source cancels acquisition',
    () async {
      final original = GeolocatorPlatform.instance;
      final geo = harness.Geo();
      GeolocatorPlatform.instance = geo;
      final location = harness.Location();
      final subscriptions = RecordSensorSubscriptions(
        const WorkoutSensorController(),
      );
      try {
        final lock = location.acquireStartupLock(activityType: 'Walking');
        await harness.drain();
        geo.events.add(harness.fix());
        await harness.drain();
        location.takeStartupLock(activityType: 'Walking');
        await lock;
        // Same ownership state as Start -> asynchronous environment/cache -> immediate Pause.
        subscriptions.claimStartupGps(location);
        await subscriptions.stopGps(location);
        await harness.drain();
        expect(
          geo.cancels,
          1,
          reason:
              'Pause must stop the native preflight source before recording adopts it',
        );
      } finally {
        subscriptions.dispose();
        location.stopTracking();
        await harness.drain();
        await geo.events.close();
        GeolocatorPlatform.instance = original;
      }
    },
  );
}
