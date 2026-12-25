import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_integrated_pills.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_layout_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_tabletop_top_deck.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef _TabletopSlice = (
  double,
  int,
  int,
  double,
  int?,
  int,
  int,
  String?,
  bool,
);

String _formatTabletopPaceOrSpeed({
  required double speedKmh,
  required bool isCycling,
  required bool useMetricUnits,
}) {
  final safeSpeed = safeNonNegativeFinite(speedKmh);
  if (!isCycling) {
    return WorkoutFormatters.formatPaceFromSpeedKmh(
      safeSpeed,
      useMetric: useMetricUnits,
    );
  }
  final convertedSpeed = useMetricUnits
      ? safeSpeed
      : safeNonNegativeFinite(WorkoutFormatters.kmhToMph(safeSpeed));
  final unit = WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits);
  return '${convertedSpeed.toStringAsFixed(1)} $unit';
}

class RecordTabletopLayout extends ConsumerWidget {
  const RecordTabletopLayout({super.key, required this.config});

  final RecordLayoutConfig config;

  List<Widget> _buildStatCards({
    required _TabletopSlice slice,
    required bool isCycling,
    required bool highContrast,
  }) {
    final moving = WorkoutFormatters.formatElapsedClock(
      safeNonNegativeInt(slice.$3),
    );
    final calText = slice.$5 == null
        ? '—'
        : '${formatLiveCalories(slice.$5, lessThanOne: slice.$9)} kcal';
    return [
      RecordTabletopStatCard(
        label: config.isVi ? 'Calo' : 'Calories',
        value: calText,
        highContrast: highContrast,
      ),
      RecordTabletopStatCard(
        label: config.isVi ? 'Di chuyển' : 'Moving',
        value: moving,
        highContrast: highContrast,
      ),
      if (!isCycling)
        RecordTabletopStatCard(
          label: config.isVi ? 'Bước chân' : 'Steps',
          value: '${safeNonNegativeInt(slice.$6)}',
          highContrast: highContrast,
        ),
      if (!isCycling && slice.$7 > 0)
        RecordTabletopStatCard(
          label: config.isVi ? 'Guồng chân' : 'Cadence',
          value: '${safeNonNegativeInt(slice.$7)} spm',
          highContrast: highContrast,
        ),
    ];
  }

  Widget _buildBottomDeck({
    required _TabletopSlice slice,
    required bool isCycling,
    required bool highContrast,
  }) {
    final cards = _buildStatCards(
      slice: slice,
      isCycling: isCycling,
      highContrast: highContrast,
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (kFieldBenchmarkMode && !config.isPreparing)
                      RecordFieldTrialLayer(isLocked: config.isLocked),
                    Wrap(spacing: 10, runSpacing: 10, children: cards),
                    if (config.hasActiveGuided) ...[
                      const SizedBox(height: 10),
                      RecordIntegratedProgramPill(
                        step:
                            config.guidedProgram!.steps[config.guidedStepIndex],
                        stepIndex: config.guidedStepIndex,
                        totalSteps: config.guidedProgram!.steps.length,
                        stepRemainingSeconds: config.stepRemainingSeconds,
                        isVi: config.isVi,
                        onSkipStep: config.onSkipStep,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            RecordControlDockLayer(
              isLocked: config.isLocked,
              isVi: config.isVi,
              controlHeight: 64,
              onPauseResume: config.onPauseResume,
              onStop: config.onStop,
              onToggleLock: config.onToggleLock,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final slice = ref.watch(
      workoutSessionProvider.select(
        (s) => (
          s.distanceMeters,
          s.durationSeconds,
          s.movingTimeSeconds,
          s.speedKmh,
          s.liveCaloriesAvailable == false ? null : s.caloriesBurned,
          s.stepCount,
          s.currentCadenceSpm,
          s.recordingSource,
          s.liveCaloriesLessThanOne,
        ),
      ),
    );
    final isCycling = ActivityVisualSpec.isCyclingType(config.activityType);
    final distance = formatLiveDistance(
      distanceMeters: slice.$1,
      useMetricUnits: config.useMetricUnits,
      distanceSource: slice.$8,
      isVi: config.isVi,
    );
    final elapsed = WorkoutFormatters.formatElapsedClock(
      safeNonNegativeInt(slice.$2),
    );
    final paceOrSpeed = _formatTabletopPaceOrSpeed(
      speedKmh: slice.$4,
      isCycling: isCycling,
      useMetricUnits: config.useMetricUnits,
    );
    return ColoredBox(
      color: colors.background,
      child: KineticAdaptiveSplitPane(
        primary: RecordTabletopTopDeck(
          config: config,
          distance: distance,
          elapsed: elapsed,
          paceOrSpeed: paceOrSpeed,
        ),
        secondary: _buildBottomDeck(
          slice: slice,
          isCycling: isCycling,
          highContrast: highContrast,
        ),
      ),
    );
  }
}
