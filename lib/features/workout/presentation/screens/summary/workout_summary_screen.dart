import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/field_trial_export_button.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_action_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_header.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_route_recap.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_splits_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_grid.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_share_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_eligibility_notice.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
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
  final validRouteSegments = routeSegments
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  // A single stale point can be emitted before the completed route is flushed.
  // Multiple singleton segments, however, represent distinct observations.
  final staleSinglePoint =
      validRouteSegments.length == 1 &&
      validRouteSegments.single.length == 1 &&
      routePoints.length >= 2 &&
      routePoints.first == validRouteSegments.single.first;
  final effectiveRouteSegments =
      validRouteSegments.isNotEmpty && !staleSinglePoint
      ? validRouteSegments
      : (routePoints.length >= 2
            ? <List<LatLng>>[routePoints]
            : const <List<LatLng>>[]);

  return (
    points: effectiveRouteSegments.isNotEmpty
        ? effectiveRouteSegments.expand((segment) => segment).toList()
        : routePoints,
    segments: effectiveRouteSegments,
  );
}

class WorkoutSummaryScreen extends ConsumerWidget {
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
  });

  void _navigateToHome(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainShell()),
      (_) => false,
    );
  }

  void _openShareSheet(
    BuildContext context, {
    required double effectiveDistanceKm,
    required MeasurementCoverageResolution measurement,
    required bool useMetricUnits,
    required AppLanguage currentLang,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => WorkoutShareCardSheet(
        activityType: activityType,
        distanceKm: effectiveDistanceKm,
        durationSeconds: durationSeconds,
        avgSpeedKmh: avgSpeedKmh,
        calories: calories,
        coverage: measurement.coverage,
        isCoverageMalformed: measurement.isMalformed,
        steps: steps,
        useMetricUnits: useMetricUnits,
        currentLang: currentLang,
      ),
    );
  }

  void _navigateToDetails(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WorkoutDetailsScreen(workoutId: sessionId),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final useMetricUnits =
        ref.watch(metricUnitsPreferenceProvider).value ?? true;

    final routePreview = resolveWorkoutSummaryRoutePreview(
      routePoints: routePoints,
      routeSegments: routeSegments,
    );
    final effectiveRouteSegments = routePreview.segments;
    final effectiveRoutePoints = routePreview.points;

    final distanceKm = distanceMeters / 1000;
    final measurement = ScientificResultMetadata.resolveCoverage(
      routeMatchMetricsJson,
      storedDurationSec: durationSeconds,
      storedMovingTimeSec: movingTimeSeconds,
      activityType: activityType,
      canonicalDistanceKm: distanceKm,
    );

    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _navigateToHome(context);
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: KineticGlasslineScaffoldBody(
          showBottomScrim: false,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Header
                Padding(
                  padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 8),
                  child: KineticSummaryHeader(
                    activityType: activityType,
                    trackingMode: trackingMode,
                    currentLang: currentLang,
                    onBackToHome: () => _navigateToHome(context),
                  ),
                ),

                // Scrollable Telemetry Body
                Expanded(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      hPad,
                      16,
                      hPad,
                      bottomInset + 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        WorkoutEligibilityNotice(
                          metadata: routeMatchMetricsJson,
                          recordedDistanceKm: distanceKm,
                        ),
                        if (kFieldBenchmarkMode)
                          FieldTrialExportButton(workoutId: sessionId),
                        // 1. Route Map Recap (Outdoor GPS routes) — board order: map first
                        if (effectiveRoutePoints.isNotEmpty) ...[
                          KineticEntrance(
                            index: 0,
                            child: KineticSummaryRouteRecap(
                              routePoints: effectiveRoutePoints,
                              routeSegments: effectiveRouteSegments,
                              activityType: activityType,
                              currentLang: currentLang,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // 2. Hero distance
                        KineticEntrance(
                          index: 1,
                          child: KineticSummaryHeroDistance(
                            distanceKm: distanceKm,
                            activityType: activityType,
                            useMetricUnits: useMetricUnits,
                            validityFlag: gpsAnalysis.validityFlag,
                            currentLang: currentLang,
                            distanceAvailability: measurement
                                .coverage
                                ?.metricAvailability
                                .distance,
                            isCoverageMalformed: measurement.isMalformed,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3. Telemetry Grid (flat 2x2, hairline dividers)
                        KineticEntrance(
                          index: 2,
                          child: KineticSummaryTelemetryGrid(
                            activityType: activityType,
                            durationSeconds: durationSeconds,
                            movingTimeSeconds: movingTimeSeconds,
                            avgSpeedKmh: avgSpeedKmh,
                            distanceKm: measurement.coverage == null
                                ? null
                                : distanceKm,
                            coverage: measurement.coverage,
                            isCoverageMalformed: measurement.isMalformed,
                            effectivePaceSecPerKm:
                                gpsAnalysis.effectivePaceSecPerKm,
                            calories: calories,
                            steps: steps,
                            sensorObservedSteps: kFieldBenchmarkMode
                                ? ScientificResultMetadata.observedSensorSteps(
                                    routeMatchMetricsJson,
                                  )
                                : null,
                            supportedCadenceSpm:
                                ScientificResultMetadata.supportedCadence(
                                  routeMatchMetricsJson,
                                ),
                            maxSpeedKmh:
                                ScientificResultMetadata.validatedMetric(
                                  routeMatchMetricsJson,
                                  'max_validated_speed_kmh',
                                ),
                            useMetricUnits: useMetricUnits,
                            currentLang: currentLang,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 4. Lap Splits Breakdown (If available)
                        if (lapSplits.isNotEmpty) ...[
                          KineticEntrance(
                            index: 3,
                            child: KineticSummarySplitsCard(
                              lapSplits: lapSplits,
                              useMetricUnits: useMetricUnits,
                              showSpeed:
                                  activityType.toLowerCase() == 'cycling',
                              currentLang: currentLang,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // 5. Action Dock (Share, Done, Details)
                        KineticEntrance(
                          index: 4,
                          child: KineticSummaryActionDock(
                            currentLang: currentLang,
                            onShare: () => _openShareSheet(
                              context,
                              effectiveDistanceKm: distanceKm,
                              measurement: measurement,
                              useMetricUnits: useMetricUnits,
                              currentLang: currentLang,
                            ),
                            onDone: () => _navigateToHome(context),
                            onViewDetails: () => _navigateToDetails(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
