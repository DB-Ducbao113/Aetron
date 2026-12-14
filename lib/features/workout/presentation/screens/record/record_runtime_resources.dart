import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_pipeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evidence.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_oak_activity_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_epoch.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timer_registry.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_lap_tracker.dart';

/// Ordered shutdown: freeze clocks first, then cancel source subscriptions
/// before tearing down the classifier. No session save or remote mutation.
final class RecordRuntimeResources {
  const RecordRuntimeResources();

  Future<void> shutdown({
    required Stopwatch elapsed,
    required Stopwatch paused,
    required RecordTimerRegistry timers,
    required RecordSensorSubscriptions subscriptions,
    required LocationTrackingService locationService,
    required StepTrackingService stepService,
    required WorkoutEnvironmentController environmentController,
  }) async {
    elapsed.stop();
    paused.stop();
    timers.cancelRecordingTimers();
    await Future.wait([
      subscriptions.stopGps(locationService),
      subscriptions.stopSteps(stepService),
      environmentController.stop(),
    ]);
  }

  /// Clear all previous recording observations and derived cache state.
  /// Session IDs, persistence queues and current user belong to the notifier.
  void resetEvidence({
    required RecordGpsTimeline gpsTimeline,
    required RecordGpsEvidence gpsEvidence,
    required GpsPipeline gpsPipeline,
    required RecordSpeedWindow speedWindow,
    required WorkoutMotionAccounting motionAccounting,
    required GpsRawSignalContinuity rawContinuity,
    required RecordOakActivityTimeline oakTimeline,
    required StepMotionGate stepMotionGate,
    required NativeStepDistanceAuthority nativeDistanceAuthority,
    required Map<String, double> motionDistanceSources,
    required RecordStepEpoch stepEpoch,
    required RecordMotionTimeline motionTimeline,
    required WorkoutRecordingCoordinator coordinator,
    required RecordLapProcessor lapTracker,
    required RecordGpsFilterPort gpsFilter,
  }) {
    gpsTimeline.reset();
    gpsEvidence.reset();
    gpsPipeline.reset();
    speedWindow.clear();
    motionAccounting.clearStationaryAnchor();
    rawContinuity.reset();
    oakTimeline.clear();
    motionAccounting.reset();
    stepMotionGate.reset();
    nativeDistanceAuthority.reset();
    motionDistanceSources.clear();
    stepEpoch.reset();
    motionTimeline.reset();
    coordinator.reset();
    lapTracker.reset();
    gpsFilter.reset();
  }
}
