import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_adaptive_layouts.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_layout_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_save_failed_overlay.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_screen_lock_overlay.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_split_pane_layout.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_startup_preflight.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_tabletop_layout.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/workout_3d_countdown_overlay.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class RecordScreenShell extends StatelessWidget {
  const RecordScreenShell({
    super.key,
    required this.config,
    required this.status,
    required this.countdown,
    required this.canSkipCountdown,
    required this.isStopping,
    required this.onUnlock,
    required this.onSkipCountdown,
    required this.onCancelCountdown,
    required this.onRetrySave,
    required this.onRequestStop,
    this.onCloseSaveError,
  });

  final RecordLayoutConfig config;
  final RecordingState status;
  final int countdown;
  final bool canSkipCountdown;
  final bool isStopping;
  final VoidCallback onUnlock;
  final VoidCallback onSkipCountdown;
  final VoidCallback onCancelCountdown;
  final VoidCallback onRetrySave;
  final VoidCallback onRequestStop;
  final VoidCallback? onCloseSaveError;

  Widget _buildPostureBody(KineticLayoutMetrics layout) {
    if (layout.isTabletop) {
      return RecordTabletopLayout(config: config);
    }
    if (layout.isSplitHorizontal) {
      return RecordSplitPaneLayout(config: config);
    }
    return RecordCompactLayout(config: config);
  }

  @override
  Widget build(BuildContext context) {
    final isRecording =
        status == RecordingState.active || status == RecordingState.paused;
    final isBlocked =
        isRecording ||
        status == RecordingState.stopping ||
        status == RecordingState.error;
    final layout = KineticAdaptiveLayout.of(context);

    return PopScope(
      canPop: !isBlocked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isRecording && !config.isLocked) {
          onRequestStop();
        }
      },
      child: Scaffold(
        backgroundColor: context.kinetic.background,
        body: Stack(
          children: [
            Positioned.fill(child: _buildPostureBody(layout)),
            if (kFieldBenchmarkMode && !config.isPreparing)
              Positioned(
                top: MediaQuery.paddingOf(context).top + 72,
                left: 16,
                right: 16,
                child: RecordFieldTrialLayer(isLocked: config.isLocked),
              ),
            if (config.isLocked)
              Positioned.fill(
                child: RecordScreenLockOverlay(
                  activityType: config.activityType,
                  useMetricUnits: config.useMetricUnits,
                  isVi: config.currentLang == AppLanguage.vi,
                  onUnlock: onUnlock,
                ),
              ),
            if (config.isPreparing)
              Positioned.fill(
                child: Workout3DCountdownOverlay(
                  countdown: countdown,
                  totalSeconds: RecordStartupPreflight.countdownSeconds,
                  isLockingGps: false,
                  canSkip: canSkipCountdown,
                  activityType: config.activityType,
                  currentLang: config.currentLang,
                  onSkip: onSkipCountdown,
                  onCancel: onCancelCountdown,
                ),
              ),
            if (status == RecordingState.error)
              Positioned.fill(
                child: RecordSaveFailedOverlay(
                  currentLang: config.currentLang,
                  isRetrying: isStopping,
                  onRetry: onRetrySave,
                  onClose: onCloseSaveError ?? onCancelCountdown,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
