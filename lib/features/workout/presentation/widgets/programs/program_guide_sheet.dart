import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/program_interactive_timeline.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_guide_sections.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_interval_strip.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showRunningProgramGuideSheet(
  BuildContext context,
  StructuredRunningProgram program,
) {
  return showKineticGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ProgramGuideSheetHost(program: program),
  );
}

class _ProgramGuideSheetHost extends ConsumerStatefulWidget {
  const _ProgramGuideSheetHost({required this.program});

  final StructuredRunningProgram program;

  @override
  ConsumerState<_ProgramGuideSheetHost> createState() =>
      _ProgramGuideSheetHostState();
}

class _ProgramGuideSheetHostState
    extends ConsumerState<_ProgramGuideSheetHost> {
  final ScrollController _scrollController = ScrollController();
  int? _focusedStepIndex;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _startProgram() {
    final navigator = Navigator.of(context);
    final route = buildProgramAdaptiveRoute<void>(
      context,
      (_) => RecordScreen(
        activityType: 'running',
        requireGps: true,
        guidedProgram: widget.program,
      ),
    );
    navigator.pop();
    navigator.push(route);
  }

  void _selectStep(int index) {
    if (index >= 0 && index < widget.program.steps.length) {
      setState(() => _focusedStepIndex = index);
    }
  }

  ProgramStep? get _focusedStep {
    final index = _focusedStepIndex;
    if (index == null || index < 0 || index >= widget.program.steps.length) {
      return null;
    }
    return widget.program.steps[index];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final useMetric = ref.watch(
      metricUnitsPreferenceProvider.select((value) => value.value ?? true),
    );
    final isVi = currentLang == AppLanguage.vi;
    final title = AppTranslations.get(widget.program.titleKey, currentLang);
    final metrics = KineticAdaptiveLayout.of(context);
    final isDuoRightAnchor =
        metrics.isSplitHorizontal &&
        (metrics.hasHinge ||
            metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer);
    final ctaLabel = stripProgramTrailingArrow(
      AppTranslations.get('start_program', currentLang),
    );
    final disclaimer = isVi
        ? 'Vùng nhịp tim mang tính tham khảo chung; điều chỉnh theo cảm nhận hô hấp nếu không có cảm biến.'
        : 'Heart-rate zones are general references; adjust by breathing effort without a sensor.';
    final gpsNote = isVi ? 'Yêu cầu GPS ngoài trời' : 'Outdoor GPS required';
    final focusedStep = _focusedStep;

    final sheet = KineticGlassBottomSheet(
      floating: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      maxHeightFactor: 0.88,
      showHandle: true,
      showCloseButton: true,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ProgramGuideHeader(title: title, isVi: isVi),
                  const SizedBox(height: 12),
                  ProgramGuideParamsBand(
                    program: widget.program,
                    isVi: isVi,
                    useMetric: useMetric,
                  ),
                  const SizedBox(height: 6),
                  ProgramIntervalStrip(
                    program: widget.program,
                    isVi: isVi,
                    barHeight: 20,
                    selectedIndex: _focusedStepIndex,
                    onStepSelected: _selectStep,
                  ),
                  ProgramPhaseLegend(program: widget.program, isVi: isVi),
                  if (focusedStep != null)
                    ProgramGuideFocusedReadout(
                      step: focusedStep,
                      isVi: isVi,
                      useMetric: useMetric,
                    ),
                  const SizedBox(height: 12),
                  Semantics(
                    header: true,
                    child: Text(
                      isVi ? 'Tiến trình các hiệp chạy' : 'Interval breakdown',
                      style: KineticTypography.label.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ProgramInteractiveTimeline(
                    program: widget.program,
                    currentLang: currentLang,
                    useMetric: useMetric,
                    highlightedStepIndex: _focusedStepIndex,
                    onStepFocused: _selectStep,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    disclaimer,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11.5,
                      color: colors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BladeIcon(
                BladeIconName.gps,
                size: 13,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  gpsNote,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          KineticButton(
            label: ctaLabel,
            icon: BladeIcon.iconDataFor(BladeIconName.play),
            preferNativeGlass: false,
            height: 50,
            onPressed: _startProgram,
          ),
        ],
      ),
    );
    if (!isDuoRightAnchor) {
      return sheet;
    }
    final paneWidth = math.min(
      metrics.secondaryPaneExtent,
      KineticTokens.sheetMaxWidthDuoPane,
    );
    return Align(
      alignment: Alignment.bottomRight,
      heightFactor: 1.0,
      child: SizedBox(width: paneWidth, child: sheet),
    );
  }
}
