import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_program_completed_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

@immutable
class GuidedStepProgressUpdate {
  const GuidedStepProgressUpdate({
    required this.stepIndex,
    required this.stepElapsedSeconds,
    required this.completed,
    required this.advanced,
  });

  final int stepIndex;
  final int stepElapsedSeconds;
  final bool completed;
  final bool advanced;
}

bool canAdvanceGuidedStep({
  required StructuredRunningProgram? program,
  required bool isCompleted,
  required RecordingState status,
  RecordingState? previousStatus,
  required bool isPreparing,
}) =>
    program != null &&
    !isCompleted &&
    (status == RecordingState.active ||
        (status == RecordingState.paused &&
            previousStatus == RecordingState.active)) &&
    !isPreparing;

GuidedStepProgressUpdate computeGuidedStepAdvance({
  required StructuredRunningProgram program,
  required int currentStepIndex,
  required int currentElapsedSeconds,
  required int deltaSeconds,
}) {
  var elapsed = currentElapsedSeconds + deltaSeconds;
  var stepIndex = currentStepIndex;
  var completed = false;
  var advanced = false;
  while (stepIndex < program.steps.length) {
    final stepDur = program.steps[stepIndex].durationSeconds;
    if (stepDur <= 0 || elapsed < stepDur) {
      break;
    }
    if (stepIndex < program.steps.length - 1) {
      elapsed -= stepDur;
      stepIndex++;
      advanced = true;
    } else {
      elapsed = stepDur;
      completed = true;
      break;
    }
  }
  return GuidedStepProgressUpdate(
    stepIndex: stepIndex,
    stepElapsedSeconds: elapsed,
    completed: completed,
    advanced: advanced,
  );
}

GuidedStepProgressUpdate computeSkipGuidedStep(
  StructuredRunningProgram program,
  int currentStepIndex,
) {
  final hasNext = currentStepIndex < program.steps.length - 1;
  return GuidedStepProgressUpdate(
    stepIndex: hasNext ? currentStepIndex + 1 : currentStepIndex,
    stepElapsedSeconds: 0,
    completed: !hasNext,
    advanced: hasNext,
  );
}

void emitGuidedStepFeedback({
  required BuildContext context,
  required AppLanguage lang,
  required StructuredRunningProgram program,
  required GuidedStepProgressUpdate update,
  required VoidCallback onFinishPressed,
}) {
  final isVi = lang == AppLanguage.vi;
  if (update.completed) {
    HapticFeedback.mediumImpact();
    showRecordProgramCompletedSheet(
      context,
      programTitle: AppTranslations.get(program.titleKey, lang),
      isVi: isVi,
      onFinishPressed: onFinishPressed,
    );
    return;
  }
  if (update.advanced && update.stepIndex < program.steps.length) {
    HapticFeedback.heavyImpact();
    final step = program.steps[update.stepIndex];
    final label = isVi ? step.titleVi : step.titleEn;
    final prefix = isVi ? 'Chuyển hiệp' : 'Next step';
    announceRecordPolite(context, '$prefix: $label');
  }
}
