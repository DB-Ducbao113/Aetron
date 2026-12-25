import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/guided_pace_feedback.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/guided_program_bodies.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class GuidedProgramHud extends StatelessWidget {
  const GuidedProgramHud({
    super.key,
    required this.program,
    required this.currentStepIndex,
    required this.stepRemainingSeconds,
    required this.stepElapsedSeconds,
    required this.currentPaceMinSecKm,
    required this.currentLang,
    required this.onSkipStep,
    this.compact = false,
  });

  final StructuredRunningProgram program;
  final int currentStepIndex;
  final int stepRemainingSeconds;
  final int stepElapsedSeconds;
  final double currentPaceMinSecKm;
  final AppLanguage currentLang;
  final VoidCallback onSkipStep;
  final bool compact;

  GuidedProgramStepData _buildStepData(
    KineticColors colors, {
    required bool highContrast,
  }) {
    final step = program.steps[currentStepIndex];
    final totalSteps = program.steps.length;
    final isVi = currentLang == AppLanguage.vi;
    final prefix = isVi ? 'Hiệp' : 'Step';
    final safeRemaining = safeNonNegativeInt(stepRemainingSeconds);
    final clockColor = safeRemaining <= 5
        ? resolveRecordDangerInk(colors, highContrast: highContrast)
        : colors.textPrimary;
    final phaseStyle = ProgramPhasePalette.of(
      step.phaseType,
      isDark: colors.isDark,
    );
    return GuidedProgramStepData(
      step: step,
      phaseStyle: phaseStyle,
      feedback: evaluateGuidedPace(
        step: step,
        currentPaceSecKm: currentPaceMinSecKm,
        isVi: isVi,
        colors: colors,
        highContrast: highContrast,
      ),
      stepTag: '$prefix ${currentStepIndex + 1}/$totalSteps',
      stepTitle: isVi ? step.titleVi : step.titleEn,
      stepTip: isVi ? step.tipVi : step.tipEn,
      clock: WorkoutFormatters.formatElapsedClock(safeRemaining),
      clockColor: clockColor,
      progress: safeUnitProgress(stepElapsedSeconds, step.durationSeconds),
      hasNext: currentStepIndex < totalSteps - 1,
      isVi: isVi,
      highContrast: highContrast,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (currentStepIndex < 0 || currentStepIndex >= program.steps.length) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final data = _buildStepData(colors, highContrast: highContrast);
    final fill = resolveMapGlassFill(
      colors,
      opaque: opaque,
      lightAlpha: 0.93,
      darkAlpha: 0.88,
    );
    final border = resolveMapGlassBorder(
      colors,
      highContrast: highContrast,
      accent: data.phaseStyle.stripBorder,
    );
    final radius = compact ? KineticTokens.radiusXL : KineticTokens.radiusHero;
    final padding = compact
        ? const EdgeInsets.fromLTRB(14, 4, 12, 8)
        : const EdgeInsets.fromLTRB(14, 8, 12, 10);
    final body = compact
        ? GuidedProgramCompactBody(data: data, onSkipStep: onSkipStep)
        : GuidedProgramStandardBody(data: data, onSkipStep: onSkipStep);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: buildRecordMapSurface(
        radius: radius,
        backgroundColor: fill,
        borderColor: border,
        highContrast: highContrast,
        opaque: opaque,
        shadows: opaque ? null : KineticTokens.shadowPanel(Colors.black),
        padding: padding,
        child: body,
      ),
    );
  }
}
