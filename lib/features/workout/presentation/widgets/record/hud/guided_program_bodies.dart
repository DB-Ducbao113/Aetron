import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/guided_program_compact_body.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

export 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/guided_program_compact_body.dart'
    show GuidedProgramCompactBody, GuidedProgramStepData;

class GuidedProgramStandardBody extends StatelessWidget {
  const GuidedProgramStandardBody({
    super.key,
    required this.data,
    required this.onSkipStep,
  });

  final GuidedProgramStepData data;
  final VoidCallback onSkipStep;

  Widget _buildTag(KineticColors colors, TargetPlatform platform) {
    final phase = data.phaseStyle;
    final sideColor = data.highContrast
        ? colors.borderControl
        : phase.stripBorder.withValues(alpha: 0.45);
    final tagStyle = KineticTypography.caption.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: phase.tintFill,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
          side: BorderSide(
            color: sideColor,
            width: data.highContrast ? 1.2 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BladeIcon(phase.icon, size: 13, color: phase.fgInk),
            const SizedBox(width: 5),
            Flexible(
              child: buildTabularMixedText(
                data.stepTag,
                baseStyle: tagStyle,
                platform: platform,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPacePill(KineticColors colors) {
    final feedback = data.feedback;
    final sideColor = data.highContrast
        ? colors.borderControl
        : feedback.accentColor.withValues(alpha: 0.42);
    final fillAlpha = colors.isDark ? 0.22 : 0.12;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: feedback.accentColor.withValues(alpha: fillAlpha),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
          side: BorderSide(
            color: sideColor,
            width: data.highContrast ? 1.2 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BladeIcon(feedback.icon, size: 12, color: feedback.accentColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                feedback.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    KineticColors colors,
    TargetPlatform platform, {
    required bool reflow,
  }) {
    final tag = _buildTag(colors, platform);
    final title = Text(
      data.stepTitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: KineticTypography.bodyMedium.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
    );
    final skip = data.hasNext
        ? buildGuidedSkipButton(
            colors: colors,
            isVi: data.isVi,
            onSkipStep: onSkipStep,
          )
        : null;
    if (reflow) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [tag, title, ?skip],
      );
    }
    return Row(
      children: [
        Flexible(child: tag),
        const SizedBox(width: 8),
        Expanded(child: title),
        ?skip,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final targetPrefix = data.isVi ? 'Mục tiêu' : 'Target';
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final reflow = textScale >= 1.35 || constraints.maxWidth < 290;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(colors, platform, reflow: reflow),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      data.clock,
                      style: KineticTypography.tabular(
                        KineticTypography.metricMedium.copyWith(
                          fontSize: 28,
                          color: data.clockColor,
                          height: 1.0,
                        ),
                        platform: platform,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$targetPrefix: ${data.step.targetPaceDisplay}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.caption.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(children: [Flexible(child: _buildPacePill(colors))]),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            KineticProgressTrack(
              progress: data.progress,
              height: 4.5,
              fillColor: data.phaseStyle.fgInk,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                BladeIcon(
                  BladeIconName.info,
                  size: 12,
                  color: colors.textMutedOnGlass,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    data.stepTip,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11.5,
                      color: colors.textMutedOnGlass,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
