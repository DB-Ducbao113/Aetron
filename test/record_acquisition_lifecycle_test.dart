import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_acquisition_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';

class FakeLocation extends Fake implements LocationTrackingService {}

class FakeSteps extends Fake implements StepTrackingService {
  final List<String> events;
  FakeSteps(this.events);
  @override
  Future<void>? flushPendingWalkingSteps() {
    events.add('flush');
    return null;
  }
}

class FakeSensor extends Fake implements WorkoutSensorPort {
  final List<String> events;
  FakeSensor(this.events);
  @override
  Future<StreamSubscription<Position>> startGpsTracking({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  }) async {
    events.add('gps-start');
    return const Stream<Position>.empty().listen(
      onPosition,
      onError: onError,
      onDone: onDone,
    );
  }

  @override
  Future<void> stopGpsTracking({
    required LocationTrackingService locationService,
    required StreamSubscription<Position>? subscription,
  }) async {
    await subscription?.cancel();
    events.add('gps-stop');
  }

  @override
  void pauseStepTracking(StepTrackingService stepService) {
    events.add('step-pause');
  }

  @override
  void resumeStepTracking(StepTrackingService stepService) {
    events.add('step-resume');
  }
}

void main() {
  test(
    'acquisition preserves GPS before step pause and forwards resume and flush',
    () async {
      final events = <String>[];
      final steps = FakeSteps(events);
      final sensor = FakeSensor(events);
      final location = FakeLocation();
      final subscriptions = RecordSensorSubscriptions(sensor);
      final provider = Provider<RecordAcquisitionLifecycle>(
        (ref) => RiverpodRecordAcquisition(
          ref: ref,
          subscriptions: subscriptions,
          sensor: sensor,
          initialize: (_) async {},
          startGpsBackground: (_) async {},
          shutdown: () async {},
        ),
      );
      final container = ProviderContainer(
        overrides: [
          locationTrackingServiceProvider.overrideWithValue(location),
          stepTrackingServiceProvider.overrideWithValue(steps),
        ],
      );
      addTearDown(container.dispose);
      await subscriptions.startGps(
        locationService: location,
        activityType: 'Running',
        onPosition: (_) {},
      );
      final acquisition = container.read(provider);
      expect(acquisition.flushPendingWalkingSteps(), isNull);
      await acquisition.pauseSensors();
      acquisition.resumeSteps();
      expect(events, [
        'gps-start',
        'flush',
        'gps-stop',
        'step-pause',
        'step-resume',
      ]);
    },
  );
}
