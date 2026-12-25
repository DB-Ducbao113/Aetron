import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_guided_step_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_layout_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_map_layer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_screen_shell.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_session_actions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_start_error_dialog.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_startup_preflight.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecordScreen extends ConsumerStatefulWidget {
  const RecordScreen({
    super.key,
    required this.activityType,
    this.requireGps = true,
    this.guidedProgram,
    this.workoutTarget,
  });

  final String activityType;
  final bool requireGps;
  final StructuredRunningProgram? guidedProgram;
  final WorkoutTarget? workoutTarget;

  @override
  ConsumerState<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends ConsumerState<RecordScreen> {
  late final RecordStartupPreflight _preflight;
  late final StructuredRunningProgram? _program;
  String? _navigatedSessionId;
  bool _isLargeMetricsMode = false;
  bool _isScreenLocked = false;
  bool _hasTileError = false;
  bool _isStopping = false;
  bool _isTogglingPause = false;
  bool _isStartErrorOpen = false;
  int _guidedStepIndex = 0;
  int _stepElapsedSeconds = 0;
  int _lastHandledDuration = 0;
  bool _isGuidedProgramCompleted = false;
  WorkoutLapSplit? _activeToastSplit;
  WorkoutLapSplit? _activeToastPrevSplit;

  @override
  void initState() {
    super.initState();
    final recorder = ref.read(workoutSessionProvider.notifier);
    _program = recorder.programForScreen(widget.guidedProgram);
    final progress = recorder.guidedProgress;
    if (_program != null &&
        progress != null &&
        (ref.read(workoutSessionProvider).status == RecordingState.active ||
            ref.read(workoutSessionProvider).status == RecordingState.paused)) {
      _guidedStepIndex = progress.index;
      _stepElapsedSeconds = progress.elapsedSeconds;
      _isGuidedProgramCompleted = progress.completed;
    }
    _isLargeMetricsMode = !widget.requireGps;
    _preflight = RecordStartupPreflight(
      ref: ref,
      isMounted: () => mounted,
      contextOf: () => context,
      activityType: widget.activityType,
      requireGps: widget.requireGps,
      guidedProgram: _program,
      onChanged: () => setState(() {}),
      onError: _showStartError,
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => guardRecordAsync(_preflight.begin(), 'RecordPreflightBegin'),
    );
  }

  @override
  void dispose() {
    _preflight.cancel();
    super.dispose();
  }

  void _exitRecordScreen() {
    _preflight.cancel();
    if (mounted) {
      popRecordRouteIfCurrent(context);
    }
  }

  void _showStartError(String code) =>
      guardRecordAsync(_presentStartError(code), 'RecordStartError');

  Future<void> _presentStartError(String code) async {
    if (!mounted || _isStartErrorOpen) {
      return;
    }
    _isStartErrorOpen = true;
    try {
      await presentRecordStartErrorForScreen(
        context: context,
        ref: ref,
        preflight: _preflight,
        code: code,
        onExitScreen: _exitRecordScreen,
      );
    } finally {
      _isStartErrorOpen = false;
    }
  }

  void _onLocatePressed() =>
      requestRecordRecenterOrToast(context, ref, mounted: mounted);

  void _requestStop() => guardRecordAsync(_confirmStop(), 'RecordStopFlow');

  Future<void> _confirmStop() async {
    if (_isStopping || !mounted) {
      return;
    }
    setState(() => _isStopping = true);
    var didPop = false;
    try {
      didPop = await runStopWorkoutFlow(
        context: context,
        ref: ref,
        activityType: widget.activityType,
        useMetricUnits:
            ref.read(metricUnitsPreferenceProvider).valueOrNull ?? true,
        currentLang: ref.read(appLanguageProvider),
        isMounted: () => mounted,
        onOpenSummary: _openSummary,
      );
    } finally {
      _isStopping = false;
      if (!didPop && mounted) {
        setState(() {});
      }
    }
  }

  void _handlePauseResume(RecordingState status) =>
      guardRecordAsync(_togglePauseResume(status), 'RecordPauseToggle');

  Future<void> _togglePauseResume(RecordingState status) async {
    if (_isTogglingPause) {
      return;
    }
    _isTogglingPause = true;
    try {
      await toggleRecordPauseResume(ref, status);
    } finally {
      _isTogglingPause = false;
    }
  }

  void _applyGuidedUpdate(
    StructuredRunningProgram program,
    GuidedStepProgressUpdate update,
  ) {
    if (!mounted) {
      return;
    }
    setState(() {
      _guidedStepIndex = update.stepIndex;
      _stepElapsedSeconds = update.stepElapsedSeconds;
      _isGuidedProgramCompleted = update.completed;
    });
    emitGuidedStepFeedback(
      context: context,
      lang: ref.read(appLanguageProvider),
      program: program,
      update: update,
      onFinishPressed: _requestStop,
    );
  }

  void _advanceGuidedDuration(
    WorkoutSessionState? previous,
    WorkoutSessionState next,
  ) {
    final nextDuration = next.durationSeconds;
    final program = _program;
    final active =
        nextDuration > _lastHandledDuration &&
        canAdvanceGuidedStep(
          program: program,
          isCompleted: _isGuidedProgramCompleted,
          status: next.status,
          previousStatus: previous?.status,
          isPreparing: _preflight.isPreparing,
        );
    if (!active || program == null) {
      _lastHandledDuration = nextDuration;
      return;
    }
    final progress = ref.read(workoutSessionProvider.notifier).guidedProgress;
    final update = progress != null
        ? GuidedStepProgressUpdate(
            stepIndex: progress.index,
            stepElapsedSeconds: progress.elapsedSeconds,
            completed: progress.completed,
            advanced: progress.index != _guidedStepIndex,
          )
        : computeGuidedStepAdvance(
            program: program,
            currentStepIndex: _guidedStepIndex,
            currentElapsedSeconds: _stepElapsedSeconds,
            deltaSeconds: nextDuration - _lastHandledDuration,
          );
    _lastHandledDuration = nextDuration;
    _applyGuidedUpdate(program, update);
  }

  void _skipGuidedStep() {
    final program = _program;
    if (program == null || _isGuidedProgramCompleted) {
      return;
    }
    final recorder = ref.read(workoutSessionProvider.notifier);
    if (!recorder.skipGuidedStep(_guidedStepIndex)) return;
    _applyGuidedUpdate(
      program,
      computeSkipGuidedStep(program, _guidedStepIndex),
    );
  }

  bool _openSummary(WorkoutSessionState finalState) {
    final openedId = openRecordSummaryIfEligible(
      context,
      mounted: mounted,
      ref: ref,
      navigatedSessionId: _navigatedSessionId,
      finalState: finalState,
    );
    if (openedId != null) {
      _navigatedSessionId = openedId;
    }
    return openedId != null;
  }

  void _onSessionChanged(WorkoutSessionState? prev, WorkoutSessionState next) {
    dispatchRecordSessionEvents(
      prev: prev,
      next: next,
      requireGps: widget.requireGps,
      onError: _showStartError,
      onFinished: _openSummary,
      onLap: (latest, previous) => setState(() {
        _activeToastSplit = latest;
        _activeToastPrevSplit = previous;
      }),
    );
  }

  RecordLayoutConfig _buildConfig(AppLanguage currentLang, bool useMetric) =>
      RecordLayoutConfig(
        activityType: widget.activityType,
        requireGps: widget.requireGps,
        currentLang: currentLang,
        useMetricUnits: useMetric,
        isPreparing: _preflight.isPreparing,
        isLargeMetricsMode: _isLargeMetricsMode,
        isLocked: _isScreenLocked,
        hasTileError: _hasTileError,
        activeToastSplit: _activeToastSplit,
        activeToastPrevSplit: _activeToastPrevSplit,
        guidedProgram: _program,
        guidedStepIndex: _guidedStepIndex,
        stepElapsedSeconds: _stepElapsedSeconds,
        isGuidedProgramCompleted: _isGuidedProgramCompleted,
        workoutTarget: widget.workoutTarget,
        onToggleMetricsMode: () =>
            setState(() => _isLargeMetricsMode = !_isLargeMetricsMode),
        onExpandMetrics: () => setState(() => _isLargeMetricsMode = true),
        onCollapseMetrics: () => setState(() => _isLargeMetricsMode = false),
        onLocatePressed: _onLocatePressed,
        onTileErrorChanged: (err) {
          if (mounted && _hasTileError != err) {
            setState(() => _hasTileError = err);
          }
        },
        onDismissToast: () => setState(() => _activeToastSplit = null),
        onSkipStep: _skipGuidedStep,
        onPauseResume: _handlePauseResume,
        onStop: _requestStop,
        onToggleLock: () => setState(() => _isScreenLocked = !_isScreenLocked),
      );

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final status = ref.watch(workoutSessionProvider.select((s) => s.status));
    final userId = ref.watch(currentUserIdProvider);
    if (hasOtherUserRecording(ref, userId)) {
      return RecordOtherUserGuardView(
        currentLang: currentLang,
        onClose: _exitRecordScreen,
      );
    }
    ref.listen<WorkoutSessionState>(workoutSessionProvider, _onSessionChanged);
    ref.listen<WorkoutSessionState>(
      workoutSessionProvider,
      _advanceGuidedDuration,
    );
    final useMetric =
        ref.watch(metricUnitsPreferenceProvider).valueOrNull ?? true;
    return RecordScreenShell(
      config: _buildConfig(currentLang, useMetric),
      status: status,
      countdown: _preflight.countdown,
      canSkipCountdown: _preflight.preflightVerified,
      isStopping: _isStopping,
      onUnlock: () => setState(() => _isScreenLocked = false),
      onSkipCountdown: _preflight.skipCountdown,
      onCancelCountdown: _exitRecordScreen,
      onRetrySave: _requestStop,
      onCloseSaveError: _exitRecordScreen,
      onRequestStop: _requestStop,
    );
  }
}
