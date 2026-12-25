import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:flutter/widgets.dart';

@immutable
class RecordLayoutConfig {
  const RecordLayoutConfig({
    required this.activityType,
    this.requireGps = true,
    required this.currentLang,
    required this.useMetricUnits,
    required this.isPreparing,
    required this.isLargeMetricsMode,
    required this.isLocked,
    required this.hasTileError,
    required this.activeToastSplit,
    required this.activeToastPrevSplit,
    required this.guidedProgram,
    required this.guidedStepIndex,
    required this.stepElapsedSeconds,
    required this.isGuidedProgramCompleted,
    required this.workoutTarget,
    required this.onToggleMetricsMode,
    required this.onExpandMetrics,
    required this.onCollapseMetrics,
    required this.onLocatePressed,
    required this.onTileErrorChanged,
    required this.onDismissToast,
    required this.onSkipStep,
    required this.onPauseResume,
    required this.onStop,
    required this.onToggleLock,
  });

  final String activityType;
  final bool requireGps;
  final AppLanguage currentLang;
  final bool useMetricUnits;
  final bool isPreparing;
  final bool isLargeMetricsMode;
  final bool isLocked;
  final bool hasTileError;
  final WorkoutLapSplit? activeToastSplit;
  final WorkoutLapSplit? activeToastPrevSplit;
  final StructuredRunningProgram? guidedProgram;
  final int guidedStepIndex;
  final int stepElapsedSeconds;
  final bool isGuidedProgramCompleted;
  final WorkoutTarget? workoutTarget;
  final VoidCallback onToggleMetricsMode;
  final VoidCallback onExpandMetrics;
  final VoidCallback onCollapseMetrics;
  final VoidCallback onLocatePressed;
  final ValueChanged<bool> onTileErrorChanged;
  final VoidCallback onDismissToast;
  final VoidCallback onSkipStep;
  final ValueChanged<RecordingState> onPauseResume;
  final VoidCallback onStop;
  final VoidCallback onToggleLock;

  bool get isVi => currentLang == AppLanguage.vi;

  bool get hasActiveGuided =>
      guidedProgram != null &&
      !isGuidedProgramCompleted &&
      guidedStepIndex >= 0 &&
      guidedStepIndex < guidedProgram!.steps.length;

  bool get hasTarget =>
      workoutTarget != null && workoutTarget!.type != WorkoutTargetType.none;

  int get stepRemainingSeconds {
    if (!hasActiveGuided) {
      return 0;
    }
    final duration = safeNonNegativeInt(
      guidedProgram!.steps[guidedStepIndex].durationSeconds,
    );
    return safeNonNegativeInt(
      duration - safeNonNegativeInt(stepElapsedSeconds),
    );
  }
}
