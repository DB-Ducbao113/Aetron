import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_delete_dialog.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_details_body.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_summary_chrome_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

typedef _DeleteCopy = ({String deleted, String cancelled, String failed});

_DeleteCopy _resolveDeleteCopy(AppLanguage lang) {
  if (lang == AppLanguage.vi) {
    return (
      deleted: 'Đã xóa buổi tập',
      cancelled: 'Đã hủy xóa do tài khoản thay đổi.',
      failed: 'Không thể xóa buổi tập. Vui lòng thử lại.',
    );
  }
  return (
    deleted: 'Workout deleted',
    cancelled: 'Deletion cancelled because the account changed.',
    failed: 'Could not delete workout. Please try again.',
  );
}

class WorkoutDetailsScreen extends ConsumerStatefulWidget {
  const WorkoutDetailsScreen({
    super.key,
    required this.workoutId,
    this.initialWorkout,
    this.showMapTiles = true,
  });

  final String workoutId;
  final bool showMapTiles;
  final WorkoutSession? initialWorkout;

  @override
  ConsumerState<WorkoutDetailsScreen> createState() =>
      _WorkoutDetailsScreenState();
}

class _WorkoutDetailsScreenState extends ConsumerState<WorkoutDetailsScreen>
    with WorkoutSplitScrollEdgeMixin<WorkoutDetailsScreen> {
  bool _deleteFlowActive = false;
  bool _isDeleting = false;
  bool _shareSheetActive = false;

  void _showOverlayToast(
    OverlayState? overlay,
    String message,
    KineticToastVariant variant,
  ) {
    if (overlay != null && overlay.mounted) {
      KineticToast.showOnOverlay(overlay, message, variant: variant);
    }
  }

  Future<bool> _runDeleteMutation(
    OverlayState? rootOverlay,
    ModalRoute<dynamic>? route,
    _DeleteCopy copy,
  ) async {
    try {
      await ref
          .read(workoutListProvider.notifier)
          .deleteWorkout(widget.workoutId);
      return true;
    } on WorkoutMutationCancelled {
      if (mounted && (route?.isCurrent ?? false)) {
        _showOverlayToast(
          rootOverlay,
          copy.cancelled,
          KineticToastVariant.info,
        );
      }
      return false;
    } on Object catch (error) {
      if (kDebugMode) {
        debugPrint('deleteWorkout failed: ${error.runtimeType}');
      }
      if (mounted) {
        _showOverlayToast(rootOverlay, copy.failed, KineticToastVariant.error);
      }
      return false;
    }
  }

  Future<void> _showDeleteDialog() async {
    final route = ModalRoute.of(context);
    if (_deleteFlowActive || (route?.isCurrent ?? false) != true) {
      return;
    }
    _deleteFlowActive = true;
    var didPop = false;
    final copy = _resolveDeleteCopy(ref.read(appLanguageProvider));
    final lang = ref.read(appLanguageProvider);
    final navigator = Navigator.of(context);
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    try {
      final confirmed = await showKineticDetailsDeleteDialog(
        context,
        currentLang: lang,
      );
      if (!confirmed || !mounted || (route?.isCurrent ?? false) != true) {
        return;
      }
      setState(() => _isDeleting = true);
      final deleted = await _runDeleteMutation(rootOverlay, route, copy);
      if (!deleted || !mounted) {
        return;
      }
      final canDismiss =
          navigator.mounted &&
          (route?.isCurrent ?? false) &&
          navigator.canPop();
      if (canDismiss) {
        didPop = true;
        navigator.pop();
      }
      _showOverlayToast(rootOverlay, copy.deleted, KineticToastVariant.success);
    } finally {
      _deleteFlowActive = false;
      if (mounted && !didPop) {
        setState(() => _isDeleting = false);
      }
    }
  }

  void _openFullMap(
    List<LatLng> routePoints,
    List<List<LatLng>> routeSegments,
    String activityType,
    AppLanguage currentLang,
  ) {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (!mounted || _isDeleting || _deleteFlowActive || !isCurrent) {
      return;
    }
    openWorkoutSummaryFullMap(
      context,
      routePoints: routePoints,
      routeSegments: routeSegments,
      activityType: activityType,
      currentLang: currentLang,
    );
  }

  Future<void> _openShareSheet(
    WorkoutSession workout,
    bool useMetricUnits,
    AppLanguage currentLang,
  ) async {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (!mounted ||
        _shareSheetActive ||
        _deleteFlowActive ||
        _isDeleting ||
        !isCurrent) {
      return;
    }
    _shareSheetActive = true;
    final resolution = workout.measurementCoverage;
    final safeCalories = workout.caloriesKcal.isFinite
        ? workout.caloriesKcal.round()
        : -1;
    final safeDistance = workout.distanceKm.isFinite
        ? workout.distanceKm
        : double.nan;
    try {
      await presentWorkoutShareSheet(
        context,
        activityType: workout.activityType,
        distanceKm: safeDistance,
        durationSeconds: workout.durationSec,
        avgSpeedKmh: workout.avgSpeedKmh,
        calories: safeCalories,
        measurement: resolution,
        steps: workout.steps,
        useMetricUnits: useMetricUnits,
        currentLang: currentLang,
        startedAt: workout.startedAt,
      );
    } finally {
      _shareSheetActive = false;
    }
  }

  void _retryLoad() {
    ref.invalidate(workoutProvider(widget.workoutId));
    ref.invalidate(workoutRoutePresentationProvider(widget.workoutId));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final workoutAsync = ref.watch(workoutProvider(widget.workoutId));
    final routeAsync = ref.watch(
      workoutRoutePresentationProvider(widget.workoutId),
    );
    final useMetricUnits = ref.watch(
      metricUnitsPreferenceProvider.select(
        (value) => value.valueOrNull ?? true,
      ),
    );
    final resolved = workoutAsync.hasValue
        ? workoutAsync.valueOrNull
        : widget.initialWorkout;
    final routePresentation =
        routeAsync.valueOrNull ??
        (resolved != null
            ? WorkoutRoutePresentation.fromWorkout(resolved)
            : null);
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final topInset = MediaQuery.paddingOf(context).top + 68.0;

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: KineticGlasslineBackdrop(isDark: colors.isDark),
              ),
            ),
          ),
          Positioned.fill(
            child: WorkoutDetailsBody(
              scrollController: primaryScrollController,
              onSecondaryScroll: handleSecondaryScroll,
              workoutAsync: workoutAsync,
              resolvedWorkout: resolved,
              routePresentation: routePresentation,
              currentLang: currentLang,
              useMetricUnits: useMetricUnits,
              showMapTiles: widget.showMapTiles,
              horizontalPadding: hPad,
              topInset: topInset,
              onOpenFullMap: (points, segments) => _openFullMap(
                points,
                segments,
                resolved?.activityType ?? '',
                currentLang,
              ),
              onRetry: _retryLoad,
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: KineticDetailsTopBar(
              currentLang: currentLang,
              isDeleting: _isDeleting,
              scrolled: scrollEdgeActive,
              onBack: () => popCurrentWorkoutRoute(context, mounted),
              onDelete: resolved == null
                  ? null
                  : () => unawaited(_showDeleteDialog()),
              onShare: resolved == null
                  ? null
                  : () => unawaited(
                      _openShareSheet(resolved, useMetricUnits, currentLang),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
