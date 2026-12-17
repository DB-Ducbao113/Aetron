import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_workout_stop_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

WorkoutSummaryScreen buildWorkoutSummaryScreen(
  String sessionId,
  WorkoutSessionState finalState,
) {
  final routePoints = <List<LatLng>>[
    finalState.filteredRoutePoints,
    finalState.smoothedRoutePoints,
    finalState.routePoints,
  ].firstWhere((pts) => pts.isNotEmpty, orElse: () => const <LatLng>[]);
  final routeSegments =
      <List<List<LatLng>>>[
            finalState.smoothedRouteSegments,
            finalState.routeSegments,
          ]
          .map(
            (segs) => segs.where((s) => s.isNotEmpty).toList(growable: false),
          )
          .firstWhere(
            (segs) => segs.isNotEmpty,
            orElse: () => const <List<LatLng>>[],
          );
  return WorkoutSummaryScreen(
    sessionId: sessionId,
    activityType: finalState.activityType,
    trackingMode: finalState.trackingMode,
    durationSeconds: finalState.durationSeconds,
    movingTimeSeconds: finalState.movingTimeSeconds,
    distanceMeters: finalState.distanceMeters,
    avgSpeedKmh: finalState.avgSpeedKmh,
    calories: finalState.caloriesBurned,
    routeMatchMetricsJson: finalState.finalRouteMatchMetricsJson,
    steps: finalState.stepCount,
    gpsAnalysis: finalState.gpsAnalysis,
    routePoints: routePoints,
    routeSegments: routeSegments,
    lapSplits: finalState.lapSplits,
    startedAt: finalState.startedAt,
  );
}

bool _hasNewSessionError(WorkoutSessionState? prev, WorkoutSessionState next) =>
    next.status != RecordingState.error &&
    next.errorMessage != null &&
    next.errorMessage != prev?.errorMessage;

bool _justFinished(WorkoutSessionState next) =>
    next.status == RecordingState.finished && (next.sessionId ?? '').isNotEmpty;

bool _hasNewLapSplit(WorkoutSessionState? prev, WorkoutSessionState next) =>
    next.status == RecordingState.active &&
    next.lapSplits.length > (prev?.lapSplits.length ?? 0) &&
    next.lapSplits.isNotEmpty;

void dispatchRecordSessionEvents({
  required WorkoutSessionState? prev,
  required WorkoutSessionState next,
  required bool requireGps,
  required ValueChanged<String> onError,
  required ValueChanged<WorkoutSessionState> onFinished,
  required void Function(WorkoutLapSplit latest, WorkoutLapSplit? prev) onLap,
}) {
  final optionalMotionFailure =
      requireGps &&
      (next.errorMessage == 'activity_permission_denied' ||
          next.errorMessage == 'activity_permission_denied_forever' ||
          (next.errorMessage?.startsWith('sensor_unavailable') ?? false));
  if (!optionalMotionFailure && _hasNewSessionError(prev, next)) {
    onError(next.errorMessage!);
  }
  if (_justFinished(next)) {
    onFinished(next);
  }
  if (_hasNewLapSplit(prev, next)) {
    final splits = next.lapSplits;
    final previous = splits.length >= 2 ? splits[splits.length - 2] : null;
    onLap(splits.last, previous);
  }
}

Future<void> toggleRecordPauseResume(
  WidgetRef ref,
  RecordingState status,
) async {
  final notifier = ref.read(workoutSessionProvider.notifier);
  if (status == RecordingState.paused) {
    await notifier.resumeWorkout();
  } else if (status == RecordingState.active) {
    await notifier.pauseWorkout();
  }
}

bool pushWorkoutSummaryIfCurrent(
  BuildContext context, {
  required String sessionId,
  required WorkoutSessionState finalState,
  required String summaryOwner,
}) {
  final navigator = Navigator.maybeOf(context);
  final route = ModalRoute.of(context);
  if (navigator == null ||
      !navigator.mounted ||
      route == null ||
      !route.isActive) {
    return false;
  }
  if (!route.isCurrent) {
    navigator.popUntil((entry) => identical(entry, route));
  }
  if (!navigator.mounted) {
    return false;
  }
  guardRecordAsync(
    navigator.pushReplacement<void, void>(
      buildKineticAdaptiveRoute<void>(
        context,
        (_) => Consumer(
          builder: (context, routeRef, _) {
            final owner = routeRef.watch(currentUserIdProvider) ?? 'local_user';
            if (owner != summaryOwner) {
              return Scaffold(
                appBar: AppBar(),
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      AppTranslations.get(
                        'recording_other_owner',
                        routeRef.watch(appLanguageProvider),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }
            return buildWorkoutSummaryScreen(sessionId, finalState);
          },
        ),
      ),
    ),
    'RecordOpenSummary',
  );
  return true;
}

String? openRecordSummaryIfEligible(
  BuildContext context, {
  required bool mounted,
  required WidgetRef ref,
  required String? navigatedSessionId,
  required WorkoutSessionState finalState,
}) {
  final sessionId = finalState.sessionId;
  if (!mounted ||
      sessionId == null ||
      sessionId.isEmpty ||
      navigatedSessionId == sessionId ||
      !ref
          .read(workoutSessionProvider.notifier)
          .canAcknowledgeFinished(sessionId)) {
    return null;
  }
  final pushed = pushWorkoutSummaryIfCurrent(
    context,
    sessionId: sessionId,
    finalState: finalState,
    summaryOwner: ref.read(currentUserIdProvider) ?? 'local_user',
  );
  return pushed ? sessionId : null;
}

bool hasOtherUserRecording(WidgetRef ref, String? currentUserId) => ref
    .read(workoutSessionProvider.notifier)
    .hasUnfinishedRecordingForOtherUser(currentUserId);

void requestRecordRecenterOrToast(
  BuildContext context,
  WidgetRef ref, {
  required bool mounted,
}) {
  final ok = ref.read(workoutSessionProvider.notifier).requestRecenter();
  if (!ok && mounted) {
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    showWaitingForGpsToast(context, isVi: isVi);
  }
}

void showWaitingForGpsToast(BuildContext context, {required bool isVi}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null || !overlay.mounted) {
    return;
  }
  KineticToast.showOnOverlay(
    overlay,
    isVi ? 'Đang đợi tín hiệu GPS...' : 'Waiting for GPS fix...',
    duration: const Duration(milliseconds: 2500),
  );
}

bool _isStoppableStatus(RecordingState status) =>
    status == RecordingState.error ||
    status == RecordingState.active ||
    status == RecordingState.paused;

Future<bool> _confirmStopIfNeeded({
  required BuildContext context,
  required WorkoutSessionState state,
  required String activityType,
  required bool useMetricUnits,
  required bool isVi,
  VoidCallback? onDiscard,
}) async {
  if (state.status == RecordingState.error) {
    return true;
  }
  final confirmed = await showKineticWorkoutStopConfirmation(
    context,
    distanceMeters: state.distanceMeters,
    durationSeconds: state.durationSeconds,
    caloriesBurned: state.caloriesBurned,
    caloriesAvailable: state.liveCaloriesAvailable != false,
    caloriesLessThanOne: state.liveCaloriesLessThanOne,
    speedKmh: state.speedKmh,
    avgSpeedKmh: state.avgSpeedKmh,
    distanceSource: state.recordingSource,
    activityType: activityType,
    useMetricUnits: useMetricUnits,
    isVi: isVi,
    onDiscard: onDiscard,
  );
  return confirmed == true;
}

void _showGenericStopError(OverlayState? overlay, {required bool isVi}) {
  if (overlay == null || !overlay.mounted) {
    return;
  }
  final message = isVi
      ? 'Không thể lưu buổi tập. Vui lòng thử lại.'
      : 'Could not save workout. Please try again.';
  KineticToast.showOnOverlay(
    overlay,
    message,
    variant: KineticToastVariant.error,
  );
}

Future<bool> runStopWorkoutFlow({
  required BuildContext context,
  required WidgetRef ref,
  required String activityType,
  required bool useMetricUnits,
  required AppLanguage currentLang,
  required bool Function() isMounted,
  required bool Function(WorkoutSessionState) onOpenSummary,
}) async {
  final state = ref.read(workoutSessionProvider);
  if (!_isStoppableStatus(state.status)) {
    return false;
  }
  final isVi = currentLang == AppLanguage.vi;
  final notifier = ref.read(workoutSessionProvider.notifier);
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final pausedForConfirmation = state.status == RecordingState.active;
  var discardRequested = false;
  var saveRequested = false;
  try {
    if (pausedForConfirmation) {
      await notifier.pauseWorkout();
    }
    if (!isMounted() || !context.mounted) return false;
    final frozen = ref.read(workoutSessionProvider);
    if (pausedForConfirmation && frozen.status != RecordingState.paused) {
      return false;
    }
    final confirmed = await _confirmStopIfNeeded(
      context: context,
      state: frozen,
      onDiscard: () {
        discardRequested = true;
        guardRecordAsync(() async {
          try {
            await notifier.discardWorkout();
            if (isMounted() && context.mounted) Navigator.of(context).pop();
          } catch (_) {
            _showGenericStopError(overlay, isVi: isVi);
          }
        }(), 'RecordDiscard');
      },
      activityType: activityType,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
    );
    if (!confirmed || !isMounted()) {
      return false;
    }
    saveRequested = true;
    await notifier.stopWorkout();
    if (!isMounted()) {
      return false;
    }
    final latest = ref.read(workoutSessionProvider);
    return latest.status == RecordingState.finished && onOpenSummary(latest);
  } catch (error) {
    if (kDebugMode) {
      debugPrint('[RecordScreen] stop failed: ${error.runtimeType}');
    }
    _showGenericStopError(overlay, isVi: isVi);
    return false;
  } finally {
    // A cancelled/failed dialog restores only the pause owned by this flow.
    if (pausedForConfirmation &&
        !saveRequested &&
        !discardRequested &&
        isMounted()) {
      final latest = ref.read(workoutSessionProvider);
      if (latest.status == RecordingState.paused &&
          latest.sessionId == state.sessionId) {
        try {
          await notifier.resumeWorkout();
        } catch (error) {
          if (kDebugMode) {
            debugPrint('[RecordScreen] resume failed: ${error.runtimeType}');
          }
          _showGenericStopError(overlay, isVi: isVi);
        }
      }
    }
  }
}
