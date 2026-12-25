import 'dart:async';

import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:geolocator/geolocator.dart';

class WorkoutSensorController {
  const WorkoutSensorController();

  Future<Position?> getLastKnownPosition(
    LocationTrackingService locationService,
  ) {
    return locationService.getLastKnownPosition();
  }

  Future<StreamSubscription<Position>> startGpsTracking({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  }) async {
    // Subscribe before starting the source: its broadcast controller does not
    // replay fixes emitted while startTracking is completing.
    final subscription = locationService.positionStream.listen(
      onPosition,
      onError: onError,
      onDone: onDone,
      cancelOnError: false,
    );
    try {
      await locationService.startTracking(activityType);
      return subscription;
    } catch (_) {
      await subscription.cancel();
      rethrow;
    }
  }

  Future<void> stopGpsTracking({
    required LocationTrackingService locationService,
    required StreamSubscription<Position>? subscription,
  }) async {
    locationService.stopTracking();
    await subscription?.cancel();
  }

  Future<StreamSubscription<int>> startStepTracking({
    required StepTrackingService stepService,
    required void Function(int sessionSteps) onStep,
  }) async {
    final subscription = stepService.stepStream.listen(onStep);
    try {
      await stepService.startTracking();
      return subscription;
    } catch (_) {
      await subscription.cancel();
      rethrow;
    }
  }

  Future<StreamSubscription<WorkoutStepUpdate>> startWorkoutStepTracking({
    required StepTrackingService stepService,
    required void Function(WorkoutStepUpdate update) onStepUpdate,
    String? activityType,
  }) async {
    final activity = activityType?.toLowerCase();
    final subscription = stepService.updateStream.listen(onStepUpdate);
    try {
      await stepService.startTracking(activityType: activity);
      return subscription;
    } catch (_) {
      await subscription.cancel();
      rethrow;
    }
  }

  void pauseStepTracking(StepTrackingService stepService) {
    stepService.pauseTracking();
  }

  void resumeStepTracking(StepTrackingService stepService) {
    stepService.resumeTracking();
  }

  Future<void> stopStepTracking({
    required StepTrackingService stepService,
    required StreamSubscription<dynamic>? subscription,
  }) async {
    stepService.stopTracking();
    await subscription?.cancel();
  }
}
