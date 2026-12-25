import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/guided_pace_feedback.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

Widget guidedPaceRange(
  BuildContext context,
  ProgramStep step,
  Widget Function(String) builder,
) {
  try {
    ProviderScope.containerOf(context, listen: false);
  } catch (_) {
    return builder(formatStepPaceRange(step, useMetric: true));
  }
  return Consumer(
    builder: (context, ref, _) {
      final metric =
          ref.watch(metricUnitsPreferenceProvider).valueOrNull ?? true;
      return builder(formatStepPaceRange(step, useMetric: metric));
    },
  );
}

class GuidedProgramStepData {
  const GuidedProgramStepData({
    required this.step,
    required this.phaseStyle,
    required this.feedback,
    required this.stepTag,
    required this.stepTitle,
    required this.stepTip,
    required this.clock,
    required this.clockColor,
    required this.progress,
    required this.hasNext,
    required this.isVi,
    required this.highContrast,
  });

  final ProgramStep step;
  final ProgramPhaseStyle phaseStyle;
  final GuidedPaceFeedback feedback;
  final String stepTag;
  final String stepTitle;
  final String stepTip;
  final String clock;
  final Color clockColor;
  final double progress;
  final bool hasNext;
  final bool isVi;
  final bool highContrast;
}

Widget buildGuidedSkipButton({
  required KineticColors colors,
  required bool isVi,
  required VoidCallback onSkipStep,
}) {
  final label = isVi ? 'Bỏ qua' : 'Skip';
  final semantic = isVi ? 'Bỏ qua hiệp hiện tại' : 'Skip current step';
  final fgColor = colors.isDark ? colors.primary : colors.splitFastest;
  return Semantics(
    button: true,
    label: semantic,
    excludeSemantics: true,
    onTap: onSkipStep,
    child: KineticPressable(
      onTap: onSkipStep,
      haptic: true,
      pressedOpacity: 0.70,
      minWidth: KineticTokens.minTouchTarget,
      minHeight: KineticTokens.minTouchTarget,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: KineticTypography.label.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fgColor,
            ),
          ),
          const SizedBox(width: 2),
          BladeIcon(BladeIconName.chevR, size: 15, color: fgColor),
        ],
      ),
    ),
  );
}

Future<void> showGuidedStepTipSheet(
  BuildContext context, {
  required GuidedProgramStepData data,
}) => showKineticGlassSheet<void>(
  context: context,
  builder: (sheetCtx) {
    final colors = sheetCtx.kinetic;
    final targetLabel = data.isVi ? 'Mục tiêu' : 'Target';
    return alignToRightPaneIfSplit(
      sheetCtx,
      KineticGlassBottomSheet(
        floating: true,
        highLegibility: true,
        borderRadius: KineticTokens.radiusPartialSheet,
        showCloseButton: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  data.stepTitle,
                  style: KineticTypography.headlineSmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              guidedPaceRange(
                sheetCtx,
                data.step,
                (pace) => Text(
                  '$targetLabel: $pace',
                  style: KineticTypography.label.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                data.stepTip,
                style: KineticTypography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  },
);

class GuidedProgramCompactBody extends StatefulWidget {
  const GuidedProgramCompactBody({
    super.key,
    required this.data,
    required this.onSkipStep,
  });

  final GuidedProgramStepData data;
  final VoidCallback onSkipStep;

  @override
  State<GuidedProgramCompactBody> createState() =>
      _GuidedProgramCompactBodyState();
}

class _GuidedProgramCompactBodyState extends State<GuidedProgramCompactBody> {
  bool _isTipOpen = false;

  Future<void> _openTip() async {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (_isTipOpen || !isCurrent) {
      return;
    }
    _isTipOpen = true;
    try {
      await showGuidedStepTipSheet(context, data: widget.data);
    } finally {
      _isTipOpen = false;
    }
  }

  Widget _buildHeader(
    KineticColors colors,
    TargetPlatform platform, {
    required bool reflow,
  }) {
    final data = widget.data;
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BladeIcon(data.phaseStyle.icon, size: 14, color: data.phaseStyle.fgInk),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '${data.stepTag} · ${data.stepTitle}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.label.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
      ],
    );
    final clock = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        data.clock,
        style: KineticTypography.tabular(
          KineticTypography.label.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: data.clockColor,
          ),
          platform: platform,
        ),
      ),
    );
    final skip = data.hasNext
        ? buildGuidedSkipButton(
            colors: colors,
            isVi: data.isVi,
            onSkipStep: widget.onSkipStep,
          )
        : null;
    if (reflow) {
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [title, clock, ?skip],
      );
    }
    return Row(
      children: [
        Expanded(child: title),
        const SizedBox(width: 6),
        Flexible(child: clock),
        ?skip,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final data = widget.data;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return KineticPressable(
      onTap: () => guardRecordAsync(_openTip(), 'GuidedStepTip'),
      haptic: true,
      pressedOpacity: 0.86,
      minHeight: KineticTokens.minTouchTarget,
      borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final reflow = textScale >= 1.35 || constraints.maxWidth < 290;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(colors, platform, reflow: reflow),
              if (data.step.targetPaceMinSecKm != null ||
                  data.step.targetPaceMaxSecKm != null) ...[
                guidedPaceRange(
                  context,
                  data.step,
                  (pace) => Text(
                    '${data.isVi ? 'Mục tiêu' : 'Target'}: $pace',
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: KineticProgressTrack(
                      progress: data.progress,
                      height: 4.0,
                      fillColor: data.phaseStyle.fgInk,
                    ),
                  ),
                  const SizedBox(width: 8),
                  BladeIcon(
                    data.feedback.icon,
                    size: 12,
                    color: data.feedback.accentColor,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      data.feedback.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.caption.copyWith(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
