import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/android_step_distance_calibration.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_lap_tracker.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evaluator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_credit.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_preflight.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_remote_session_sync.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_distance_state_reducer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';

/// Replaceable Record dependencies; keep the production registration separate
/// from the notifier's state ownership and runtime composition.
// Providers

final androidRunningCalibrationProvider =
    Provider<
      ({
        AndroidStepLengthCalibration profile,
        String deviceKey,
        String participantKey,
        String placementKey,
      })?
    >((ref) => null);

final workoutRecordingClockProvider =
    Provider<({DateTime Function() now, Stopwatch Function() stopwatch})>(
      (ref) => (now: DateTime.now, stopwatch: Stopwatch.new),
    );

final recordLapProcessorFactoryProvider =
    Provider<RecordLapProcessor Function()>((ref) => RecordLapTracker.new);

final recordCalorieCalculatorProvider = Provider<RecordCalorieCalculator>(
  (ref) => const StandardRecordCalorieCalculator(),
);

final recordGpsObservationPolicyProvider = Provider<RecordGpsObservationPolicy>(
  (ref) => const DefaultRecordGpsObservationPolicy(),
);

final recordGpsEvaluatorProvider = Provider<RecordGpsEvaluationPort>(
  (ref) => const DefaultRecordGpsEvaluator(),
);
final recordGpsCreditProvider = Provider<RecordGpsCreditPort>(
  (ref) => const DefaultRecordGpsCredit(),
);

final recordStepObservationPolicyProvider =
    Provider<RecordStepObservationPolicy>(
      (ref) => const DefaultRecordStepObservationPolicy(),
    );

final recordStepPreflightProvider = Provider<RecordStepPreflightPort>(
  (ref) => const DefaultRecordStepPreflight(),
);

final recordSessionLifecycleProvider = Provider<WorkoutSessionLifecyclePort>(
  (ref) => const WorkoutSessionLifecycle(),
);
final recordSessionFinalizerProvider = Provider<WorkoutSessionFinalizer>(
  (ref) => const WorkoutSessionFinalizer(),
);
final recordSensorControllerProvider = Provider<WorkoutSensorPort>(
  (ref) => const WorkoutSensorController(),
);
final recordRemoteSessionSyncProvider = Provider<RecordRemoteSessionSync>(
  (ref) => const DefaultRecordRemoteSessionSync(),
);

final recordCheckpointStoreProvider = Provider<RecordCheckpointStore>(
  (ref) => const LocalRecordCheckpointStore(),
);
final recordDistanceStateReducerProvider = Provider<RecordDistanceStateReducer>(
  (ref) => const StandardRecordDistanceStateReducer(),
);
final recordEnvironmentControllerFactoryProvider =
    Provider<WorkoutEnvironmentController Function()>(
      (ref) => WorkoutEnvironmentController.new,
    );

// One production factory; replay tests may select an existing comparator.
final gpsSmoothingFactoryProvider =
    Provider<RecordGpsFilterPort Function(String)>(
      (ref) => GpsSmoothingService.forActivity,
    );

// Opt-in only: field/replay callers supply an explicit uncalibrated policy.
// Null keeps the 759781f9 production behavior until device validation exists.
final experimentalMotionPolicyProvider = Provider<ExperimentalMotionPolicy?>(
  (ref) => null,
);
