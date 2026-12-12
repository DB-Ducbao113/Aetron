import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_orb.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class ProgramTimelineStepNode extends StatelessWidget {
  const ProgramTimelineStepNode({
    super.key,
    required this.step,
    required this.isLast,
    required this.isVi,
    required this.useMetric,
    required this.isHighlighted,
    this.compact = false,
    this.onTap,
  });

  final ProgramStep step;
  final bool isLast;
  final bool isVi;
  final bool useMetric;
  final bool isHighlighted;
  final bool compact;
  final VoidCallback? onTap;

  Widget _buildCardContent(
    BuildContext context,
    KineticColors colors,
    ProgramPhaseStyle style,
    String title,
    String tip,
  ) {
    final durationText = WorkoutFormatters.formatDurationFromSeconds(
      step.durationSeconds,
    );
    final pacePrefix = isVi ? 'Nhịp độ' : 'Pace';
    final paceText = formatStepPaceRange(step, useMetric: useMetric);
    final tintFill = colors.glassInnerTint(
      context,
      style.fgInk,
      opaqueFallback: style.tintFill,
    );
    final subtleFill = colors.glassInnerSurface(context, subtle: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ProgramPhaseSwatch(style: style, width: 10, height: 10),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.label.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            DecoratedBox(
              decoration: ShapeDecoration(
                color: tintFill,
                shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  durationText,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: style.fgInk,
                    fontFeatures: KineticTypography.tabularFigures,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            _StepMetaPill(
              icon: BladeIconName.clock,
              label: '$pacePrefix: $paceText',
              ink: style.fgInk,
              fill: tintFill,
            ),
            _StepMetaPill(
              icon: BladeIconName.heart,
              label: step.targetHrZone,
              ink: colors.textSecondary,
              fill: subtleFill,
            ),
          ],
        ),
        if (tip.isNotEmpty) ...[
          const SizedBox(height: 7),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: BladeIcon(
                  BladeIconName.info,
                  size: 13,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  tip,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 12,
                    color: colors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Color _resolveBorderColor(
    BuildContext context,
    KineticColors colors,
    ProgramPhaseStyle style,
    bool highContrast,
  ) {
    if (isHighlighted) {
      return style.fgInk;
    }
    return highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final style = ProgramPhasePalette.of(step.phaseType, isDark: colors.isDark);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final title = isVi ? step.titleVi : step.titleEn;
    final tip = isVi ? step.tipVi : step.tipEn;
    final borderColor = _resolveBorderColor(
      context,
      colors,
      style,
      highContrast,
    );
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    final cardColor = insideGlass
        ? colors.glassInnerSurface(context, subtle: true)
        : colors.surface2;
    final card = DecoratedBox(
      decoration: ShapeDecoration(
        color: cardColor,
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusMD,
          side: BorderSide(
            color: borderColor,
            width: isHighlighted || highContrast ? 1.5 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 10 : 12),
        child: _buildCardContent(context, colors, style, title, tip),
      ),
    );
    final interactiveCard = onTap == null
        ? card
        : Semantics(
            button: true,
            selected: isHighlighted,
            onTap: onTap,
            child: KineticPressable(
              onTap: onTap,
              haptic: true,
              pressedOpacity: 0.84,
              borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
              child: card,
            ),
          );
    return CustomPaint(
      painter: isLast
          ? null
          : ProgramTimelineConnectorPainter(
              color: colors.glassInnerBorder(context, strong: true),
            ),
      child: Padding(
        padding: EdgeInsets.only(bottom: isLast ? 0 : (compact ? 8 : 10)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProgramTimelineOrb(
              style: style,
              child: BladeIcon(style.icon, color: style.fgInk, size: 15),
            ),
            const SizedBox(width: 12),
            Expanded(child: interactiveCard),
          ],
        ),
      ),
    );
  }
}

class _StepMetaPill extends StatelessWidget {
  const _StepMetaPill({
    required this.icon,
    required this.label,
    required this.ink,
    required this.fill,
  });

  final BladeIconName icon;
  final String label;
  final Color ink;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BladeIcon(icon, size: 11.5, color: ink),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: ink,
                  fontFeatures: KineticTypography.tabularFigures,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
