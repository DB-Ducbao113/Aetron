import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/guided_program_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/live_lap_hud_toast.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/workout_target_progress_hud.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecordTopFloatingHudSlot extends ConsumerWidget {
  const RecordTopFloatingHudSlot({
    super.key,
    required this.activityType,
    required this.currentLang,
    required this.useMetricUnits,
    required this.compactHeight,
    required this.showPersistentCards,
    required this.hasTileError,
    required this.activeToastSplit,
    required this.activeToastPrevSplit,
    required this.onDismissToast,
    required this.guidedProgram,
    required this.guidedStepIndex,
    required this.stepElapsedSeconds,
    required this.isGuidedProgramCompleted,
    required this.onSkipStep,
    required this.workoutTarget,
  });

  final String activityType;
  final AppLanguage currentLang;
  final bool useMetricUnits;
  final bool compactHeight;
  final bool showPersistentCards;
  final bool hasTileError;
  final WorkoutLapSplit? activeToastSplit;
  final WorkoutLapSplit? activeToastPrevSplit;
  final VoidCallback onDismissToast;
  final StructuredRunningProgram? guidedProgram;
  final int guidedStepIndex;
  final int stepElapsedSeconds;
  final bool isGuidedProgramCompleted;
  final VoidCallback onSkipStep;
  final WorkoutTarget? workoutTarget;

  int _remainingSeconds(StructuredRunningProgram program) {
    if (guidedStepIndex < 0 || guidedStepIndex >= program.steps.length) {
      return 0;
    }
    final duration = safeNonNegativeInt(
      program.steps[guidedStepIndex].durationSeconds,
    );
    return safeNonNegativeInt(
      duration - safeNonNegativeInt(stepElapsedSeconds),
    );
  }

  bool _hasActiveProgram(StructuredRunningProgram? program) =>
      program != null &&
      !isGuidedProgramCompleted &&
      guidedStepIndex >= 0 &&
      guidedStepIndex < program.steps.length;

  Widget _buildGuidedCard(WidgetRef ref, StructuredRunningProgram program) {
    final speedKmh = ref.watch(
      workoutSessionProvider.select((s) => s.speedKmh),
    );
    final safeSpeed = safeNonNegativeFinite(speedKmh);
    final paceSecKm = safeSpeed > 0.5 ? 3600.0 / safeSpeed : 0.0;
    return GuidedProgramHud(
      program: program,
      currentStepIndex: guidedStepIndex,
      stepRemainingSeconds: _remainingSeconds(program),
      stepElapsedSeconds: safeNonNegativeInt(stepElapsedSeconds),
      currentPaceMinSecKm: paceSecKm,
      currentLang: currentLang,
      onSkipStep: onSkipStep,
      compact: compactHeight,
    );
  }

  Widget _buildTargetCard(
    BuildContext context,
    WidgetRef ref,
    WorkoutTarget target,
  ) {
    final metrics = ref.watch(
      workoutSessionProvider.select(
        (s) => (
          s.distanceMeters,
          s.durationSeconds,
          s.liveCaloriesAvailable == false ? null : s.caloriesBurned,
          s.recordingSource,
          s.liveCaloriesLessThanOne,
        ),
      ),
    );
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    return WorkoutTargetProgressHud(
      target: target,
      distanceMeters: metrics.$1,
      durationSeconds: metrics.$2,
      calories: metrics.$3,
      caloriesLessThanOne: metrics.$5,
      currentLang: currentLang,
      useMetricUnits: useMetricUnits,
      distanceSource: metrics.$4,
      accentColor: resolveRecordActivityAccent(
        activityType,
        colors,
        highContrast: highContrast,
        lang: currentLang,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toastSplit = activeToastSplit;
    if (toastSplit != null) {
      return LiveLapHudToast(
        split: toastSplit,
        previousSplit: activeToastPrevSplit,
        useMetricUnits: useMetricUnits,
        currentLang: currentLang,
        onDismiss: onDismissToast,
      );
    }
    if (!showPersistentCards) {
      return const SizedBox.shrink();
    }
    final program = guidedProgram;
    if (_hasActiveProgram(program)) {
      return _buildGuidedCard(ref, program!);
    }
    final target = workoutTarget;
    if (target != null && target.type != WorkoutTargetType.none) {
      return _buildTargetCard(context, ref, target);
    }
    if (hasTileError) {
      return RecordOfflineTilePill(isVi: currentLang == AppLanguage.vi);
    }
    return const SizedBox.shrink();
  }
}

class RecordOfflineTilePill extends StatelessWidget {
  const RecordOfflineTilePill({super.key, required this.isVi});

  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final warningInk = resolveRecordWarningInk(
      colors,
      highContrast: highContrast,
    );
    final label = isVi ? 'Bản đồ đang ngoại tuyến' : 'Map tiles unavailable';
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: buildRecordMapSurface(
          radius: KineticTokens.radiusPill,
          sigma: KineticTokens.blurDroplet,
          backgroundColor: resolveMapGlassFill(colors, opaque: opaque),
          borderColor: highContrast ? colors.borderControl : warningInk,
          highContrast: highContrast,
          opaque: opaque,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BladeIcon(BladeIconName.map, size: 13, color: warningInk),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
