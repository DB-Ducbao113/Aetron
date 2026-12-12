import 'dart:math' as math;

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_bottom_panel.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_integrated_pills.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_layout_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_map_layer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_top_floating_hud_slot.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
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

class RecordCompactLayout extends StatefulWidget {
  const RecordCompactLayout({super.key, required this.config});

  final RecordLayoutConfig config;

  @override
  State<RecordCompactLayout> createState() => _RecordCompactLayoutState();
}

class _RecordCompactLayoutState extends State<RecordCompactLayout> {
  final GlobalKey _topBarKey = GlobalKey();
  double _topBarHeight = 0;

  RecordLayoutConfig get config => widget.config;

  void _measureTopBar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final height = _topBarKey.currentContext?.size?.height;
      if (height != null && height != _topBarHeight) {
        setState(() => _topBarHeight = height);
      }
    });
  }

  double _resolveMapControlOffset(double padTop, bool isCompactHeight) {
    final slotTop = math.max(padTop + 60.0, padTop + 8.0 + _topBarHeight + 8.0);
    if (config.activeToastSplit != null) {
      return slotTop + 82.0;
    }
    if (config.hasActiveGuided) {
      return slotTop + (isCompactHeight ? 92.0 : 126.0);
    }
    if (config.hasTarget) {
      return slotTop + 66.0;
    }
    return slotTop + 4.0;
  }

  Widget _buildEdgeScrim({
    required Alignment begin,
    required Alignment end,
    required Color baseColor,
    required double alpha,
  }) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: begin,
          end: end,
          colors: [
            baseColor.withValues(alpha: alpha),
            baseColor.withValues(alpha: 0.0),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bg = context.kinetic.background;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final viewPad = MediaQuery.viewPaddingOf(context);
    final isCompactHeight = size.height.isFinite && size.height <= 700.0;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final safeBottomMargin = math.max(10.0, viewPad.bottom);
    final dockReserve =
        KineticTokens.liveMotionControlMin + safeBottomMargin + 46.0;
    final hasLeftUtility =
        config.hasTileError ||
        kFieldBenchmarkMode ||
        kIodGroundTruthControlsEnabled;
    final attributionOffset =
        safeBottomMargin +
        (isCompactHeight ? 156.0 : 254.0) +
        (hasLeftUtility ? 50.0 : 0.0);
    final showMapBackdrop = config.requireGps || !config.isLargeMetricsMode;
    final topLeft = viewPad.left > 6 ? viewPad.left + 8.0 : 14.0;
    final topRight = viewPad.right > 6 ? viewPad.right + 8.0 : 14.0;
    final switchDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 140);
    _measureTopBar();
    final measuredTop = pad.top + 8.0 + _topBarHeight + 8.0;
    final largeTopPad = math.max(
      config.activeToastSplit != null ? 148.0 : 62.0,
      measuredTop,
    );

    return Stack(
      children: [
        Positioned.fill(
          child: showMapBackdrop
              ? RecordMapLayer(
                  activityType: config.activityType,
                  currentLang: config.currentLang,
                  topControlOffset: _resolveMapControlOffset(
                    pad.top,
                    isCompactHeight,
                  ),
                  bottomAttributionOffset: attributionOffset,
                  onTileErrorChanged: config.onTileErrorChanged,
                )
              : const KineticGlasslineScaffoldBody(
                  showBottomScrim: false,
                  child: SizedBox.expand(),
                ),
        ),
        if (showMapBackdrop)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: pad.top + 64.0,
            child: _buildEdgeScrim(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              baseColor: bg,
              alpha: 0.48,
            ),
          ),
        if (showMapBackdrop)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 64.0 + pad.bottom,
            child: _buildEdgeScrim(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              baseColor: bg,
              alpha: 0.42,
            ),
          ),
        if (!config.isPreparing)
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: switchDuration,
              child: config.isLargeMetricsMode
                  ? RecordLargeMetricsScrollView(
                      key: const ValueKey<String>('record-large-metrics'),
                      config: config,
                      topPadding: largeTopPad,
                      bottomPadding: dockReserve,
                    )
                  : const SizedBox.shrink(
                      key: ValueKey<String>('record-map-only'),
                    ),
            ),
          ),
        if (!config.isPreparing)
          Positioned(
            top: pad.top + 8.0,
            left: topLeft,
            right: topRight,
            child: RecordTopBarLayer(
              key: _topBarKey,
              activityType: config.activityType,
              isLargeMetricsMode: config.isLargeMetricsMode,
              isVi: config.isVi,
              onToggleMetricsMode: config.onToggleMetricsMode,
            ),
          ),
        if (!config.isPreparing)
          Positioned(
            top: math.max(pad.top + 60.0, measuredTop),
            left: viewPad.left,
            right: viewPad.right,
            child: RecordTopFloatingHudSlot(
              activityType: config.activityType,
              currentLang: config.currentLang,
              useMetricUnits: config.useMetricUnits,
              compactHeight: isCompactHeight,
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
        if (!config.isPreparing)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: RecordBottomPanel(
              activityType: config.activityType,
              useMetricUnits: config.useMetricUnits,
              currentLang: config.currentLang,
              isLargeMetricsMode: config.isLargeMetricsMode,
              isCompactHeight: isCompactHeight,
              isLocked: config.isLocked,
              hasTileError: config.hasTileError,
              onExpandMetrics: config.onExpandMetrics,
              onLocatePressed: config.onLocatePressed,
              onPauseResume: config.onPauseResume,
              onStop: config.onStop,
              onToggleLock: config.onToggleLock,
            ),
          ),
      ],
    );
  }
}
