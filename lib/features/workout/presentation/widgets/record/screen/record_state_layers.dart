import 'package:fitness_exercise_application/features/iod/domain/models/ground_truth_label.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/field_trial_controls.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_control_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_metrics_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/locate_button.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecordTopBarLayer extends ConsumerWidget {
  const RecordTopBarLayer({
    super.key,
    required this.activityType,
    required this.isLargeMetricsMode,
    required this.isVi,
    required this.onToggleMetricsMode,
    this.showMetricsToggle = true,
  });

  final String activityType;
  final bool isLargeMetricsMode;
  final bool isVi;
  final VoidCallback onToggleMetricsMode;
  final bool showMetricsToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slice = ref.watch(
      workoutSessionProvider.select(
        (s) => (
          s.recordingSource,
          s.isGpsSignalWeak,
          s.status,
          s.pausedAutoStopRemainingSeconds,
          s.environmentHint,
        ),
      ),
    );
    return KineticLiveTopBar(
      activityType: activityType,
      isOutdoor: slice.$1 == 'gps',
      distanceSource: slice.$1,
      isGpsWeak: slice.$2,
      isPaused: slice.$3 == RecordingState.paused,
      pausedCountdownSeconds: slice.$4,
      environmentHint: slice.$5,
      isLargeMetricsMode: isLargeMetricsMode,
      isVi: isVi,
      showMetricsToggle: showMetricsToggle,
      onToggleMetricsMode: onToggleMetricsMode,
    );
  }
}

class RecordLargeMetricsLayer extends ConsumerWidget {
  const RecordLargeMetricsLayer({
    super.key,
    required this.activityType,
    required this.useMetricUnits,
    required this.isVi,
  });

  final String activityType;
  final bool useMetricUnits;
  final bool isVi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slice = ref.watch(
      workoutSessionProvider.select(
        (s) => (
          s.distanceMeters,
          s.durationSeconds,
          s.movingTimeSeconds,
          s.speedKmh,
          s.avgSpeedKmh,
          s.liveCaloriesAvailable == false ? null : s.caloriesBurned,
          s.stepCount,
          s.currentCadenceSpm,
          s.recordingSource,
          s.liveCaloriesLessThanOne,
        ),
      ),
    );
    return KineticLiveMetricsHud(
      distanceMeters: slice.$1,
      durationSeconds: slice.$2,
      movingTimeSeconds: slice.$3,
      speedKmh: slice.$4,
      avgSpeedKmh: slice.$5,
      calories: slice.$6,
      caloriesLessThanOne: slice.$10,
      stepCount: slice.$7,
      cadenceSpm: slice.$8,
      distanceSource: slice.$9,
      activityType: activityType,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
      isLargeMetricsMode: true,
    );
  }
}

class RecordMiniMetricsLayer extends ConsumerWidget {
  const RecordMiniMetricsLayer({
    super.key,
    required this.activityType,
    required this.useMetricUnits,
    required this.currentLang,
    required this.compact,
    required this.onExpand,
  });

  final String activityType;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final bool compact;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slice = ref.watch(
      workoutSessionProvider.select(
        (s) => (
          s.distanceMeters,
          s.durationSeconds,
          s.speedKmh,
          s.avgSpeedKmh,
          s.liveCaloriesAvailable == false ? null : s.caloriesBurned,
          s.recordingSource,
          s.isGpsSignalWeak,
          s.liveCaloriesLessThanOne,
        ),
      ),
    );
    final isVi = currentLang == AppLanguage.vi;
    final colors = context.kinetic;
    final statusText = WorkoutFormatters.formatActivityType(
      activityType,
      currentLang,
    );
    final gpsLabel = recordDistanceSourceLabel(
      source: slice.$6,
      isGpsWeak: slice.$7,
      isVi: isVi,
    );
    return KineticMiniMetricsCard(
      distanceMeters: slice.$1,
      durationSeconds: slice.$2,
      speedKmh: slice.$3,
      avgSpeedKmh: slice.$4,
      calories: slice.$5,
      caloriesLessThanOne: slice.$8,
      distanceSource: slice.$6,
      activityType: activityType,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
      compact: compact,
      statusText: statusText,
      gpsLabel: gpsLabel,
      gpsColor: colors.primary,
      onExpand: onExpand,
    );
  }
}

class RecordControlDockLayer extends ConsumerWidget {
  const RecordControlDockLayer({
    super.key,
    required this.isLocked,
    required this.isVi,
    required this.onPauseResume,
    required this.onStop,
    required this.onToggleLock,
    this.controlHeight = KineticTokens.liveMotionControlMin,
  });

  final bool isLocked;
  final bool isVi;
  final ValueChanged<RecordingState> onPauseResume;
  final VoidCallback onStop;
  final VoidCallback onToggleLock;
  final double controlHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(workoutSessionProvider.select((s) => s.status));
    final canToggle =
        status == RecordingState.active || status == RecordingState.paused;
    return KineticLiveControlDock(
      isPaused: status == RecordingState.paused,
      isLocked: isLocked,
      isSaving: status == RecordingState.stopping,
      canToggle: canToggle,
      isVi: isVi,
      controlHeight: controlHeight,
      onPauseResume: () => onPauseResume(status),
      onStop: onStop,
      onToggleLock: onToggleLock,
    );
  }
}

class RecordLocateLayer extends ConsumerWidget {
  const RecordLocateLayer({
    super.key,
    required this.isVi,
    required this.onPressed,
  });

  final bool isVi;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followUser = ref.watch(
      workoutSessionProvider.select((s) => s.followUser),
    );
    return LocateButton(
      isFollowEnabled: followUser,
      onPressed: onPressed,
      isVi: isVi,
    );
  }
}

/// Ground-truth controls are isolated from measurement and normal product UI.
class RecordFieldTrialLayer extends ConsumerStatefulWidget {
  const RecordFieldTrialLayer({super.key, required this.isLocked});
  final bool isLocked;
  @override
  ConsumerState<RecordFieldTrialLayer> createState() =>
      _RecordFieldTrialLayerState();
}

class _RecordFieldTrialLayerState extends ConsumerState<RecordFieldTrialLayer> {
  String? _lastMarker;
  void _mark(GroundTruthEnvironment environment) {
    if (ref
        .read(workoutSessionProvider.notifier)
        .markFieldEnvironment(environment)) {
      setState(() => _lastMarker = environment.code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(
      workoutSessionProvider.select(
        (s) => (s.status, s.environmentHint, s.recordingSource),
      ),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: FieldTrialControls(
        environment: current.$2,
        source: current.$3,
        lastMarker: _lastMarker,
        enabled: current.$1 == RecordingState.active && !widget.isLocked,
        onIndoor: () => _mark(GroundTruthEnvironment.indoor),
        onOutdoor: () => _mark(GroundTruthEnvironment.outdoor),
      ),
    );
  }
}
