import 'dart:async';

import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:geolocator/geolocator.dart';

/// Hardware acquisition boundary; replacements must preserve subscription
/// cancellation and the capture timestamps supplied by the platform.
abstract interface class WorkoutSensorPort {
  Future<Position?> getLastKnownPosition(
    LocationTrackingService locationService,
  );

  Future<StreamSubscription<Position>> startGpsTracking({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  });

  Future<void> stopGpsTracking({
    required LocationTrackingService locationService,
    required StreamSubscription<Position>? subscription,
  });

  Future<StreamSubscription<int>> startStepTracking({
    required StepTrackingService stepService,
    required void Function(int sessionSteps) onStep,
  });

  Future<StreamSubscription<WorkoutStepUpdate>> startWorkoutStepTracking({
    required StepTrackingService stepService,
    required void Function(WorkoutStepUpdate update) onStepUpdate,
    String? activityType,
  });

  void pauseStepTracking(StepTrackingService stepService);
  void resumeStepTracking(StepTrackingService stepService);
  Future<void> stopStepTracking({
    required StepTrackingService stepService,
    required StreamSubscription<dynamic>? subscription,
  });
}

class WorkoutSensorController implements WorkoutSensorPort {
  const WorkoutSensorController();

  @override
  Future<Position?> getLastKnownPosition(
    LocationTrackingService locationService,
  ) {
    return locationService.getLastKnownPosition();
  }

  @override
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

  @override
  Future<void> stopGpsTracking({
    required LocationTrackingService locationService,
    required StreamSubscription<Position>? subscription,
  }) async {
    locationService.stopTracking();
    await subscription?.cancel();
  }

  @override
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

  @override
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

  @override
  void pauseStepTracking(StepTrackingService stepService) {
    stepService.pauseTracking();
  }

  @override
  void resumeStepTracking(StepTrackingService stepService) {
    stepService.resumeTracking();
  }

  @override
  Future<void> stopStepTracking({
    required StepTrackingService stepService,
    required StreamSubscription<dynamic>? subscription,
  }) async {
    stepService.stopTracking();
    await subscription?.cancel();
  }
}
