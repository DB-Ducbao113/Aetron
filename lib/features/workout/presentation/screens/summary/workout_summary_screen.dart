import 'dart:async';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_action_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_summary_body.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_summary_chrome_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

typedef WorkoutSummaryRoutePreview = ({
  List<LatLng> points,
  List<List<LatLng>> segments,
});

WorkoutSummaryRoutePreview resolveWorkoutSummaryRoutePreview({
  required List<LatLng> routePoints,
  required List<List<LatLng>> routeSegments,
}) {
  final effective = measurementDisplaySegments(
    routePoints: routePoints,
    routeSegments: routeSegments,
  );
  return (
    points: effective.expand((segment) => segment).toList(growable: false),
    segments: effective,
  );
}

class WorkoutSummaryScreen extends ConsumerStatefulWidget {
  const WorkoutSummaryScreen({
    super.key,
    required this.sessionId,
    required this.activityType,
    required this.trackingMode,
    required this.durationSeconds,
    required this.movingTimeSeconds,
    required this.distanceMeters,
    required this.avgSpeedKmh,
    required this.calories,
    this.routeMatchMetricsJson,
    this.steps = 0,
    this.gpsAnalysis = const WorkoutGpsAnalysis(),
    this.routePoints = const [],
    this.routeSegments = const [],
    this.lapSplits = const [],
    this.isSynced = false,
    this.startedAt,
  });

  final String sessionId;
  final String activityType;
  final String trackingMode;
  final int durationSeconds;
  final int movingTimeSeconds;
  final double distanceMeters;
  final double avgSpeedKmh;
  final int calories;
  final String? routeMatchMetricsJson;
  final int steps;
  final WorkoutGpsAnalysis gpsAnalysis;
  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final List<WorkoutLapSplit> lapSplits;
  final bool isSynced;
  final DateTime? startedAt;

  @override
  ConsumerState<WorkoutSummaryScreen> createState() =>
      _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends ConsumerState<WorkoutSummaryScreen>
    with WorkoutSplitScrollEdgeMixin<WorkoutSummaryScreen> {
  bool _shareSheetActive = false;

  bool get _isRouteCurrent =>
      mounted && (ModalRoute.of(context)?.isCurrent ?? false);

  void _navigateToHome() {
    if (!_isRouteCurrent) return;
    final navigator = Navigator.of(context);
    if (!navigator.mounted) return;
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
      return;
    }
    navigator.pushNamedAndRemoveUntil(AppRouteNames.main, (_) => false);
  }

  WorkoutSession? _findCachedWorkout() {
    final sessions = ref.read(workoutListProvider).valueOrNull;
    if (sessions == null) return null;
    for (final session in sessions) {
      if (session.id == widget.sessionId) return session;
    }
    return null;
  }

  void _navigateToDetails() {
    if (!_isRouteCurrent) return;
    Navigator.of(context).push(
      buildKineticAdaptiveRoute<void>(
        context,
        (_) => WorkoutDetailsScreen(
          workoutId: widget.sessionId,
          initialWorkout: _findCachedWorkout(),
        ),
      ),
    );
  }

  void _handleOpenFullMap(
    WorkoutSummaryRoutePreview preview,
    AppLanguage lang,
  ) {
    if (!_isRouteCurrent) return;
    openWorkoutSummaryFullMap(
      context,
      routePoints: preview.points,
      routeSegments: preview.segments,
      activityType: widget.activityType,
      currentLang: lang,
    );
  }

  Future<void> _handleShare(
    double distanceKm,
    MeasurementCoverageResolution measurement,
    bool useMetric,
    AppLanguage lang,
  ) async {
    if (_shareSheetActive || !_isRouteCurrent) return;
    _shareSheetActive = true;
    try {
      await presentWorkoutShareSheet(
        context,
        activityType: widget.activityType,
        distanceKm: distanceKm,
        durationSeconds: widget.durationSeconds,
        avgSpeedKmh: widget.avgSpeedKmh,
        calories: widget.calories,
        measurement: measurement,
        steps: widget.steps,
        useMetricUnits: useMetric,
        currentLang: lang,
        startedAt: widget.startedAt ?? _findCachedWorkout()?.startedAt,
      );
    } finally {
      _shareSheetActive = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final lang = ref.watch(appLanguageProvider);
    final useMetric = ref.watch(
      metricUnitsPreferenceProvider.select(
        (value) => value.valueOrNull ?? true,
      ),
    );
    final preview = resolveWorkoutSummaryRoutePreview(
      routePoints: widget.routePoints,
      routeSegments: widget.routeSegments,
    );
    final distanceKm = widget.distanceMeters.isFinite
        ? widget.distanceMeters / 1000.0
        : double.nan;
    final measurement = ScientificResultMetadata.resolveCoverage(
      widget.routeMatchMetricsJson,
      storedDurationSec: widget.durationSeconds,
      storedMovingTimeSec: widget.movingTimeSeconds,
      activityType: widget.activityType,
    );
    final usesGps = ScientificResultMetadata.usesRecordedGpsDistance(
      widget.routeMatchMetricsJson,
    );
    final telemetry = WorkoutTelemetryResolver.resolve(
      activityType: widget.activityType,
      durationSeconds: widget.durationSeconds,
      movingTimeSeconds: widget.movingTimeSeconds,
      avgSpeedKmh: widget.avgSpeedKmh,
      supportedCadenceSpm: ScientificResultMetadata.supportedCadence(
        widget.routeMatchMetricsJson,
      ),
      maxSpeedKmh: ScientificResultMetadata.validatedMetric(
        widget.routeMatchMetricsJson,
        'max_validated_speed_kmh',
      ),
      distanceKm: measurement.coverage == null ? null : distanceKm,
      caloriesKcal: widget.calories.toDouble(),
      steps: widget.steps,
      sensorObservedSteps: kFieldBenchmarkMode
          ? ScientificResultMetadata.observedSensorSteps(
              widget.routeMatchMetricsJson,
            )
          : null,
      coverage: measurement.coverage,
      isCoverageMalformed: measurement.isMalformed,
      usesRecordedGpsDistance: usesGps,
      allowLegacyZeroCalories: true,
      useMetricUnits: useMetric,
      currentLang: lang,
    );
    final isSplit = KineticAdaptiveLayout.of(context).isSplitHorizontal;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    void onShare() =>
        unawaited(_handleShare(distanceKm, measurement, useMetric, lang));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _navigateToHome();
      },
      child: Scaffold(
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
              child: WorkoutSummaryBody(
                scrollController: primaryScrollController,
                onSecondaryScroll: handleSecondaryScroll,
                sessionId: widget.sessionId,
                activityType: widget.activityType,
                trackingMode: widget.trackingMode,
                durationSeconds: widget.durationSeconds,
                movingTimeSeconds: widget.movingTimeSeconds,
                distanceKm: distanceKm,
                avgSpeedKmh: widget.avgSpeedKmh,
                calories: widget.calories,
                steps: widget.steps,
                validityFlag: widget.gpsAnalysis.validityFlag,
                routePoints: preview.points,
                routeSegments: preview.segments,
                lapSplits: widget.lapSplits,
                isSynced: widget.isSynced,
                routeMatchMetricsJson: widget.routeMatchMetricsJson,
                measurement: measurement,
                usesRecordedGps: usesGps,
                telemetry: telemetry,
                currentLang: lang,
                useMetricUnits: useMetric,
                isSplit: isSplit,
                horizontalPadding: hPad,
                topInset: MediaQuery.paddingOf(context).top + 68.0,
                onBackToHome: _navigateToHome,
                onShare: onShare,
                onViewDetails: _navigateToDetails,
                onOpenFullMap: () => _handleOpenFullMap(preview, lang),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: WorkoutSummaryChromeBar(
                currentLang: lang,
                isSplit: isSplit,
                scrolled: scrollEdgeActive,
                horizontalPadding: hPad,
                onBackToHome: _navigateToHome,
                onShare: onShare,
              ),
            ),
            if (!isSplit)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: KineticSummaryActionDock(
                  currentLang: lang,
                  compactSticky: true,
                  horizontalPadding: hPad,
                  onShare: onShare,
                  onDone: _navigateToHome,
                  onViewDetails: _navigateToDetails,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
