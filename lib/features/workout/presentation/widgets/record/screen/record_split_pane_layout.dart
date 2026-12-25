import 'dart:math' as math;

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_bottom_panel.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_layout_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_map_layer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_top_floating_hud_slot.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class RecordSplitPaneLayout extends StatelessWidget {
  const RecordSplitPaneLayout({super.key, required this.config});

  final RecordLayoutConfig config;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final hasLeftUtility =
        config.hasTileError ||
        kFieldBenchmarkMode ||
        kIodGroundTruthControlsEnabled;
    final attributionOffset = pad.bottom + (hasLeftUtility ? 62.0 : 22.0);
    final leftPane = Stack(
      children: [
        Positioned.fill(
          child: RecordMapLayer(
            activityType: config.activityType,
            currentLang: config.currentLang,
            topControlOffset: pad.top + 64.0,
            bottomAttributionOffset: attributionOffset,
            onTileErrorChanged: config.onTileErrorChanged,
          ),
        ),
        if (!config.isPreparing)
          Positioned(
            top: pad.top + 8.0,
            left: 14,
            right: 12,
            child: RecordTopBarLayer(
              activityType: config.activityType,
              isLargeMetricsMode: false,
              isVi: config.isVi,
              showMetricsToggle: false,
              onToggleMetricsMode: config.onToggleMetricsMode,
            ),
          ),
        if (!config.isPreparing)
          Positioned(
            left: 0,
            right: 0,
            bottom: pad.bottom + 12.0,
            child: RecordMapUtilityRow(
              isVi: config.isVi,
              hasTileError: config.hasTileError,
              onLocatePressed: config.onLocatePressed,
            ),
          ),
      ],
    );

    final rightPane = KineticGlasslineScaffoldBody(
      showBottomScrim: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            RecordTopFloatingHudSlot(
              activityType: config.activityType,
              currentLang: config.currentLang,
              useMetricUnits: config.useMetricUnits,
              compactHeight: true,
              showPersistentCards: true,
              hasTileError:
                  config.hasTileError &&
                  (kFieldBenchmarkMode || kIodGroundTruthControlsEnabled),
              activeToastSplit: config.activeToastSplit,
              activeToastPrevSplit: config.activeToastPrevSplit,
              onDismissToast: config.onDismissToast,
              guidedProgram: config.guidedProgram,
              guidedStepIndex: config.guidedStepIndex,
              stepElapsedSeconds: config.stepElapsedSeconds,
              isGuidedProgramCompleted: config.isGuidedProgramCompleted,
              onSkipStep: config.onSkipStep,
              workoutTarget: config.workoutTarget,
            ),
            if (kFieldBenchmarkMode && !config.isPreparing)
              RecordFieldTrialLayer(isLocked: config.isLocked),
            Expanded(
              child: LayoutBuilder(
                builder: (context, viewport) {
                  final minHeight = math.max(0.0, viewport.maxHeight - 24.0);
                  return SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: minHeight),
                      child: RecordLargeMetricsLayer(
                        activityType: config.activityType,
                        useMetricUnits: config.useMetricUnits,
                        isVi: config.isVi,
                      ),
                    ),
                  );
                },
              ),
            ),
            RecordControlDockLayer(
              isLocked: config.isLocked,
              isVi: config.isVi,
              onPauseResume: config.onPauseResume,
              onStop: config.onStop,
              onToggleLock: config.onToggleLock,
            ),
          ],
        ),
      ),
    );

    return KineticAdaptiveSplitPane(
      primary: leftPane,
      secondary: rightPane,
      spacing: KineticTokens.spaceMD,
    );
  }
}
