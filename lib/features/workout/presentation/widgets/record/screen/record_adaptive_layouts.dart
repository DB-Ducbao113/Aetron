import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_control_orbs.dart';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_bottom_panel.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_integrated_pills.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_layout_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_map_layer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_top_floating_hud_slot.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class RecordLargeMetricsScrollView extends StatelessWidget {
  const RecordLargeMetricsScrollView({
    super.key,
    required this.config,
    required this.topPadding,
    required this.bottomPadding,
  });

  final RecordLayoutConfig config;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final horizontal = KineticTokens.horizontalPagePaddingOf(context);
    return KineticGlasslineScaffoldBody(
      showBottomScrim: false,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragEnd: (details) {
          final v = details.primaryVelocity;
          if (v != null && v.isFinite && v > 320.0) {
            config.onCollapseMetrics();
          }
        },
        child: LayoutBuilder(
          builder: (context, viewport) {
            final minHeight = math.max(
              0.0,
              viewport.maxHeight - topPadding - bottomPadding,
            );
            return SingleChildScrollView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                horizontal,
                topPadding,
                horizontal,
                bottomPadding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (config.hasActiveGuided) ...[
                      RecordIntegratedProgramPill(
                        step:
                            config.guidedProgram!.steps[config.guidedStepIndex],
                        stepIndex: config.guidedStepIndex,
                        totalSteps: config.guidedProgram!.steps.length,
                        stepRemainingSeconds: config.stepRemainingSeconds,
                        isVi: config.isVi,
                        onSkipStep: config.onSkipStep,
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (config.hasTarget) ...[
                      RecordIntegratedTargetPill(
                        target: config.workoutTarget!,
                        useMetricUnits: config.useMetricUnits,
                        currentLang: config.currentLang,
                      ),
                      const SizedBox(height: 10),
                    ],
                    RecordLargeMetricsLayer(
                      activityType: config.activityType,
                      useMetricUnits: config.useMetricUnits,
                      isVi: config.isVi,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class RecordCompactLayout extends StatelessWidget {
  const RecordCompactLayout({super.key, required this.config});

  final RecordLayoutConfig config;

  Widget _compose(
    BuildContext context,
    Widget map,
    Widget controls,
    Widget attribution,
  ) {
    final pad = MediaQuery.paddingOf(context);
    final viewPad = MediaQuery.viewPaddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final compactHeight = size.height.isFinite && size.height <= 700;
    final topLeft = viewPad.left > 6 ? viewPad.left + 8 : 14.0;
    final topRight = viewPad.right > 6 ? viewPad.right + 8 : 14.0;
    final bg = context.kinetic.background;
    Widget edgeScrim(Alignment begin, Alignment end, double opacity) =>
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: begin,
                end: end,
                colors: [
                  bg.withValues(alpha: opacity),
                  bg.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        );

    final mapSpace = LayoutBuilder(
      builder: (context, constraints) {
        final original = controls;
        final horizontal = constraints.maxHeight < 176;
        final fittedControls = original is MapControlOrbs
            ? SizedBox(
                width: horizontal ? (original.enableTilt ? 148 : 96) : 44,
                height: horizontal ? 44 : (original.enableTilt ? 148 : 96),
                child: MapControlOrbs(
                  headingDegrees: original.headingDegrees,
                  mapRotationDegrees: original.mapRotationDegrees,
                  onResetNorth: original.onResetNorth,
                  enableTilt: original.enableTilt,
                  is3D: original.is3D,
                  selectedType: original.selectedType,
                  isVi: original.isVi,
                  useHorizontalLayout: horizontal,
                  onToggle3D: original.onToggle3D,
                  onOpenStylePicker: original.onOpenStylePicker,
                ),
              )
            : original;
        return config.isLargeMetricsMode
            ? Column(
                children: [
                  Align(alignment: Alignment.topRight, child: fittedControls),
                  Expanded(
                    child: RecordLargeMetricsScrollView(
                      config: config,
                      topPadding: 0,
                      bottomPadding: 0,
                    ),
                  ),
                  Align(alignment: Alignment.bottomLeft, child: attribution),
                ],
              )
            : CustomMultiChildLayout(
                delegate: _MapOverlayLayout(),
                children: [
                  LayoutId(id: _MapOverlayPart.controls, child: fittedControls),
                  LayoutId(
                    id: _MapOverlayPart.attribution,
                    child: FittedBox(fit: BoxFit.scaleDown, child: attribution),
                  ),
                ],
              );
      },
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        map,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: pad.top + 64,
          child: edgeScrim(Alignment.topCenter, Alignment.bottomCenter, 0.48),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: pad.bottom + 64,
          child: edgeScrim(Alignment.bottomCenter, Alignment.topCenter, 0.42),
        ),
        if (!config.isPreparing)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(topLeft, pad.top + 8, topRight, 0),
                child: RecordTopBarLayer(
                  activityType: config.activityType,
                  isLargeMetricsMode: config.isLargeMetricsMode,
                  isVi: config.isVi,
                  onToggleMetricsMode: config.onToggleMetricsMode,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: EdgeInsets.only(
                  left: viewPad.left,
                  right: viewPad.right,
                ),
                child: RecordTopFloatingHudSlot(
                  activityType: config.activityType,
                  currentLang: config.currentLang,
                  useMetricUnits: config.useMetricUnits,
                  compactHeight: compactHeight,
                  showPersistentCards: !config.isLargeMetricsMode,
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
              ),
              if (kFieldBenchmarkMode)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: RecordFieldTrialLayer(isLocked: config.isLocked),
                ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    viewPad.left + KineticTokens.spaceSM,
                    4,
                    viewPad.right + KineticTokens.spaceMD,
                    0,
                  ),
                  child: mapSpace,
                ),
              ),
              RecordBottomPanel(
                activityType: config.activityType,
                useMetricUnits: config.useMetricUnits,
                currentLang: config.currentLang,
                isLargeMetricsMode: config.isLargeMetricsMode,
                isCompactHeight: compactHeight,
                isLocked: config.isLocked,
                hasTileError: config.hasTileError,
                onExpandMetrics: config.onExpandMetrics,
                onLocatePressed: config.onLocatePressed,
                onPauseResume: config.onPauseResume,
                onStop: config.onStop,
                onToggleLock: config.onToggleLock,
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (config.requireGps || !config.isLargeMetricsMode) {
      return RecordMapLayer(
        activityType: config.activityType,
        currentLang: config.currentLang,
        topControlOffset: 0,
        onTileErrorChanged: config.onTileErrorChanged,
        overlayBuilder: _compose,
      );
    }
    return _compose(
      context,
      const KineticGlasslineScaffoldBody(
        showBottomScrim: false,
        child: SizedBox.expand(),
      ),
      const SizedBox.shrink(),
      const SizedBox.shrink(),
    );
  }
}

enum _MapOverlayPart { controls, attribution }

class _MapOverlayLayout extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final controls = layoutChild(
      _MapOverlayPart.controls,
      BoxConstraints.loose(size),
    );
    positionChild(
      _MapOverlayPart.controls,
      Offset(size.width - controls.width, 0),
    );
    final attribution = layoutChild(
      _MapOverlayPart.attribution,
      BoxConstraints(
        maxWidth: math.max(0, size.width - controls.width - 8),
        maxHeight: size.height,
      ),
    );
    positionChild(
      _MapOverlayPart.attribution,
      Offset(0, size.height - attribution.height),
    );
  }

  @override
  bool shouldRelayout(_MapOverlayLayout oldDelegate) => false;
}
