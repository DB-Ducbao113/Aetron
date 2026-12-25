import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/guided_program_compact_body.dart'
    show guidedPaceRange;
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/workout_target_formatter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecordIntegratedProgramPill extends StatelessWidget {
  const RecordIntegratedProgramPill({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.totalSteps,
    required this.stepRemainingSeconds,
    required this.isVi,
    this.onSkipStep,
  });

  final ProgramStep step;
  final int stepIndex;
  final int totalSteps;
  final int stepRemainingSeconds;
  final bool isVi;
  final VoidCallback? onSkipStep;

  Widget _buildClockChip(
    KineticColors colors,
    TargetPlatform platform,
    bool highContrast,
  ) {
    final clock = WorkoutFormatters.formatElapsedClock(
      safeNonNegativeInt(stepRemainingSeconds),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface1,
        borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
        border: Border.all(
          color: highContrast ? colors.borderControl : colors.borderSubtle,
          width: highContrast ? 1.2 : 0.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          clock,
          style: KineticTypography.tabular(
            KineticTypography.label.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
            platform: platform,
          ),
        ),
      ),
    );
  }

  Widget _buildSkipChip(KineticColors colors) => Semantics(
    button: true,
    label: isVi ? 'Bỏ qua hiệp hiện tại' : 'Skip current step',
    excludeSemantics: true,
    onTap: onSkipStep,
    child: KineticPressable(
      onTap: onSkipStep,
      haptic: true,
      minWidth: KineticTokens.minTouchTarget,
      minHeight: KineticTokens.minTouchTarget,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: Center(
        child: BladeIcon(BladeIconName.chevR, size: 18, color: colors.primary),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final phaseStyle = ProgramPhasePalette.of(
      step.phaseType,
      isDark: colors.isDark,
    );
    final stepPrefix = isVi ? 'Hiệp' : 'Step';
    final stepTitle = isVi ? step.titleVi : step.titleEn;
    final hasNext = onSkipStep != null && stepIndex < totalSteps - 1;
    final verticalPad = hasNext ? 2.0 : 8.0;
    final endPad = hasNext ? 4.0 : 12.0;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: phaseStyle.tintFill,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
          side: BorderSide(
            color: highContrast
                ? colors.borderControl
                : phaseStyle.stripBorder.withValues(alpha: 0.42),
            width: highContrast ? 1.4 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, verticalPad, endPad, verticalPad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                BladeIcon(phaseStyle.icon, size: 16, color: phaseStyle.fgInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$stepPrefix ${stepIndex + 1}/$totalSteps · $stepTitle',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.label.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildClockChip(colors, platform, highContrast),
                if (hasNext) _buildSkipChip(colors),
              ],
            ),
            if (step.targetPaceMinSecKm != null ||
                step.targetPaceMaxSecKm != null)
              guidedPaceRange(
                context,
                step,
                (pace) => Text(
                  '${isVi ? 'Mục tiêu' : 'Target'}: $pace',
                  style: KineticTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            const SizedBox(height: 6),
            KineticProgressTrack(
              progress: step.durationSeconds > 0
                  ? (1 - stepRemainingSeconds / step.durationSeconds).clamp(
                      0.0,
                      1.0,
                    )
                  : 0,
              height: 4,
              fillColor: phaseStyle.fgInk,
            ),
          ],
        ),
      ),
    );
  }
}

class RecordIntegratedTargetPill extends ConsumerWidget {
  const RecordIntegratedTargetPill({
    super.key,
    required this.target,
    required this.useMetricUnits,
    required this.currentLang,
  });

  final WorkoutTarget target;
  final bool useMetricUnits;
  final AppLanguage currentLang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slice = ref.watch(
      workoutSessionProvider.select(
        (s) => (
          s.distanceMeters,
          s.durationSeconds,
          s.liveCaloriesAvailable == false ? null : s.caloriesBurned,
          s.recordingSource,
          s.liveCaloriesLessThanOne,
        ),
      ),
    );
    final isVi = currentLang == AppLanguage.vi;
    final formatted = formatWorkoutTargetProgress(
      target: target,
      distanceMeters: slice.$1,
      durationSeconds: slice.$2,
      calories: slice.$3,
      caloriesLessThanOne: slice.$5,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
      distanceSource: slice.$4,
    );
    if (formatted == null) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final accent = formatted.isDone
        ? resolveRecordSuccessInk(colors, highContrast: highContrast)
        : colors.primary;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: accent.withValues(alpha: colors.isDark ? 0.18 : 0.10),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
          side: BorderSide(
            color: highContrast
                ? colors.borderControl
                : accent.withValues(alpha: 0.36),
            width: highContrast ? 1.4 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useWrap = textScale >= 1.35 || constraints.maxWidth < 300;
            final left = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BladeIcon(
                  formatted.isDone ? BladeIconName.medal : BladeIconName.target,
                  size: 16,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: buildTabularMixedText(
                    formatted.targetLabel,
                    baseStyle: KineticTypography.label.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                    platform: platform,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            );
            final right = buildTabularMixedText(
              '${formatted.remainingLabel} · ${formatted.percentLabel}',
              baseStyle: KineticTypography.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
              platform: platform,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            );
            if (useWrap) {
              return Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                children: [left, right],
              );
            }
            return Row(
              children: [
                Expanded(flex: 3, child: left),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    widthFactor: 1.0,
                    child: right,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
