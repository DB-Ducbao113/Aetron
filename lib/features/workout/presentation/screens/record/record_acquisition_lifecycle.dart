import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_starter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

abstract interface class RecordAcquisitionLifecycle {
  Future<void> start(WorkoutSessionStartPlan plan);
  Future<void>? flushPendingWalkingSteps();
  Future<void> pauseSensors();
  void resumeSteps();
  Future<void> startGps(String activityType);
  void startMotionSession(
    String sessionId,
    void Function(MotionSensorObservation) onMotion,
  );
  void observePosition(Position position);
  Future<void> stopSensors();
  void stopMotionSession();
}

final class RiverpodRecordAcquisition implements RecordAcquisitionLifecycle {
  const RiverpodRecordAcquisition({
    required this.ref,
    required this.subscriptions,
    required this.sensor,
    required this.initialize,
    required this.startGpsBackground,
    required this.shutdown,
  });
  final Ref ref;
  final RecordSensorSubscriptions subscriptions;
  final WorkoutSensorPort sensor;
  final Future<void> Function(WorkoutSessionStartPlan) initialize;
  final Future<void> Function(String) startGpsBackground;
  final Future<void> Function() shutdown;
  @override
  Future<void> start(WorkoutSessionStartPlan plan) => initialize(plan);
  @override
  Future<void>? flushPendingWalkingSteps() =>
      ref.read(stepTrackingServiceProvider).flushPendingWalkingSteps();
  @override
  Future<void> pauseSensors() async {
    await subscriptions.stopGps(ref.read(locationTrackingServiceProvider));
    sensor.pauseStepTracking(ref.read(stepTrackingServiceProvider));
  }

  @override
  void resumeSteps() =>
      sensor.resumeStepTracking(ref.read(stepTrackingServiceProvider));
  @override
  Future<void> startGps(String activityType) =>
      startGpsBackground(activityType);
  @override
  void startMotionSession(
    String sessionId,
    void Function(MotionSensorObservation) onMotion,
  ) {
    subscriptions.listenToMotion(
      ref.read(iodAcquisitionServiceProvider).motionStream,
      onMotion,
    );
    ref
        .read(iodControllerProvider.notifier)
        .startSession(sessionId, ruleBasedWorkout: true);
  }

  @override
  void observePosition(Position position) =>
      ref.read(iodControllerProvider.notifier).onPositionUpdate(position);
  @override
  Future<void> stopSensors() => shutdown();
  @override
  void stopMotionSession() =>
      ref.read(iodControllerProvider.notifier).stopSession();
}
