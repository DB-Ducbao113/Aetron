import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_blocks.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class ProgramGuideHeader extends StatelessWidget {
  const ProgramGuideHeader({
    super.key,
    required this.title,
    required this.isVi,
  });

  final String title;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Row(
      children: [
        SizedBox.square(
          dimension: 42,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.glassInnerTint(
                context,
                colors.primary,
                opaqueFallback: colors.primaryTint,
              ),
            ),
            child: Center(
              child: BladeIcon(
                BladeIconName.run,
                color: colors.primary,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.headlineSmall.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ProgramGuideParamsBand extends StatelessWidget {
  const ProgramGuideParamsBand({
    super.key,
    required this.program,
    required this.isVi,
    required this.useMetric,
  });

  final StructuredRunningProgram program;
  final bool isVi;
  final bool useMetric;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const KineticHairline(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: _GuideParamCell(
                  label: isVi ? 'Nhịp độ mục tiêu' : 'Target pace',
                  value: formatProgramPace(program, useMetric: useMetric),
                ),
              ),
              const KineticHairline(axis: Axis.vertical, length: 26),
              Expanded(
                child: _GuideParamCell(
                  label: isVi ? 'Guồng chân' : 'Cadence',
                  value: program.cadence,
                ),
              ),
              const KineticHairline(axis: Axis.vertical, length: 26),
              Expanded(
                child: _GuideParamCell(
                  label: isVi ? 'Thời lượng' : 'Duration',
                  value: formatProgramMinutes(
                    program.totalDurationSeconds,
                    isVi: isVi,
                  ),
                ),
              ),
            ],
          ),
        ),
        const KineticHairline(),
      ],
    );
  }
}

class ProgramGuideFocusedReadout extends StatelessWidget {
  const ProgramGuideFocusedReadout({
    super.key,
    required this.step,
    required this.isVi,
    required this.useMetric,
  });

  final ProgramStep step;
  final bool isVi;
  final bool useMetric;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final style = ProgramPhasePalette.of(step.phaseType, isDark: colors.isDark);
    final title = isVi ? step.titleVi : step.titleEn;
    final dur = WorkoutFormatters.formatDurationFromSeconds(
      step.durationSeconds,
    );
    final pace = formatStepPaceRange(step, useMetric: useMetric);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.glassInnerTint(
            context,
            style.fgInk,
            opaqueFallback: style.tintFill,
          ),
          shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              ProgramPhaseSwatch(style: style),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '$title · $dur · $pace',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: style.fgInk,
                    fontFeatures: KineticTypography.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideParamCell extends StatelessWidget {
  const _GuideParamCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: KineticTypography.label.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
                fontFeatures: KineticTypography.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProgramPhaseLegend extends StatelessWidget {
  const ProgramPhaseLegend({
    super.key,
    required this.program,
    required this.isVi,
  });

  final StructuredRunningProgram program;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final types = uniqueProgramPhaseTypes(program.steps);
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final type in types)
          _LegendItem(
            style: ProgramPhasePalette.of(type, isDark: colors.isDark),
            isVi: isVi,
          ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.style, required this.isVi});

  final ProgramPhaseStyle style;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProgramPhaseSwatch(style: style),
        const SizedBox(width: 5),
        Text(
          style.label(isVi: isVi),
          style: KineticTypography.caption.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: style.fgInk,
          ),
        ),
      ],
    );
  }
}
