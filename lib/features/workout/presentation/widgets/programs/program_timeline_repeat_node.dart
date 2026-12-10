import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_blocks.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_orb.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_step_node.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class ProgramTimelineRepeatNode extends StatelessWidget {
  const ProgramTimelineRepeatNode({
    super.key,
    required this.group,
    required this.isLast,
    required this.isVi,
    required this.useMetric,
    required this.isExpanded,
    required this.highlightedStepIndex,
    required this.onToggle,
    required this.onStepFocused,
  });

  final RepeatGroupTimelineBlock group;
  final bool isLast;
  final bool isVi;
  final bool useMetric;
  final bool isExpanded;
  final int? highlightedStepIndex;
  final VoidCallback onToggle;
  final ValueChanged<int>? onStepFocused;

  Color _resolveBorderColor(
    BuildContext context,
    KineticColors colors,
    ProgramPhaseStyle leadStyle, {
    required bool active,
    required bool highContrast,
    required bool insideGlass,
  }) {
    if (active) {
      return leadStyle.fgInk;
    }
    if (highContrast) {
      return colors.borderControl;
    }
    return insideGlass ? colors.glassInnerBorder(context) : colors.borderStrong;
  }

  Widget _buildHeaderTile({
    required BuildContext context,
    required KineticColors colors,
    required ProgramPhaseStyle leadStyle,
    required bool highContrast,
    required bool insideGlass,
    required String summary,
    required String totalDur,
    required String actionText,
    required Duration duration,
  }) {
    final active = group.containsIndex(highlightedStepIndex);
    final borderColor = _resolveBorderColor(
      context,
      colors,
      leadStyle,
      active: active,
      highContrast: highContrast,
      insideGlass: insideGlass,
    );
    final cardColor = insideGlass
        ? colors.glassInnerSurface(context)
        : colors.surface2;
    final baseBorderWidth = insideGlass ? 0.5 : 1.0;
    final borderWidth = active || highContrast ? 1.5 : baseBorderWidth;
    return Semantics(
      button: true,
      expanded: isExpanded,
      label: '$summary, $totalDur. $actionText',
      excludeSemantics: true,
      onTap: onToggle,
      child: KineticPressable(
        onTap: onToggle,
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        pressedOpacity: 0.78,
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: cardColor,
            shape: KineticTokens.squircleBorder(
              KineticTokens.radiusMD,
              side: BorderSide(color: borderColor, width: borderWidth),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.label.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                          fontFeatures: KineticTypography.tabularFigures,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$totalDur · $actionText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.caption.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: leadStyle.fgInk,
                          fontFeatures: KineticTypography.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: isExpanded ? 0.25 : 0.0,
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: BladeIcon(
                    BladeIconName.chevR,
                    size: 16,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpandedSteps() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        children: [
          for (var i = 0; i < group.steps.length; i++)
            ProgramTimelineStepNode(
              step: group.steps[i],
              isLast: i == group.steps.length - 1,
              isVi: isVi,
              useMetric: useMetric,
              compact: true,
              isHighlighted: highlightedStepIndex == group.startIndex + i,
              onTap: onStepFocused == null
                  ? null
                  : () => onStepFocused!(group.startIndex + i),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final leadStyle = ProgramPhasePalette.of(
      group.patternSteps.first.phaseType,
      isDark: colors.isDark,
    );
    final summary = group.summaryLabel(isVi: isVi);
    final totalDur = WorkoutFormatters.formatDurationFromSeconds(
      group.totalDurationSeconds,
    );
    final actionText = isExpanded
        ? (isVi ? 'Thu gọn ${group.stepCount} hiệp' : 'Collapse steps')
        : (isVi
              ? 'Xem đủ ${group.stepCount} hiệp'
              : 'Show ${group.stepCount} steps');
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    final duration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : KineticTokens.animNormal;

    return CustomPaint(
      painter: isLast
          ? null
          : ProgramTimelineConnectorPainter(
              color: colors.glassInnerBorder(context, strong: true),
            ),
      child: Padding(
        padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProgramTimelineOrb(
              style: leadStyle,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${group.repeatCount}×',
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: leadStyle.fgInk,
                      fontFeatures: KineticTypography.tabularFigures,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderTile(
                    context: context,
                    colors: colors,
                    leadStyle: leadStyle,
                    highContrast: highContrast,
                    insideGlass: insideGlass,
                    summary: summary,
                    totalDur: totalDur,
                    actionText: actionText,
                    duration: duration,
                  ),
                  AnimatedCrossFade(
                    duration: duration,
                    crossFadeState: isExpanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: const SizedBox.shrink(),
                    secondChild: _buildExpandedSteps(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
