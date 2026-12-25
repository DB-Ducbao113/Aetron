import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_eligibility_notice.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/field_trial_export_button.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_action_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_header.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_route_recap.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_splits_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_grid.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

class WorkoutSummaryBody extends StatelessWidget {
  const WorkoutSummaryBody({
    super.key,
    required this.scrollController,
    required this.onSecondaryScroll,
    required this.sessionId,
    required this.activityType,
    required this.trackingMode,
    required this.durationSeconds,
    required this.movingTimeSeconds,
    required this.distanceKm,
    required this.avgSpeedKmh,
    required this.calories,
    required this.steps,
    required this.validityFlag,
    required this.routePoints,
    required this.routeSegments,
    required this.lapSplits,
    required this.isSynced,
    required this.measurement,
    this.routeMatchMetricsJson,
    required this.usesRecordedGps,
    required this.telemetry,
    required this.currentLang,
    required this.useMetricUnits,
    required this.isSplit,
    required this.horizontalPadding,
    required this.topInset,
    required this.onBackToHome,
    required this.onShare,
    required this.onViewDetails,
    required this.onOpenFullMap,
  });

  final ScrollController scrollController;
  final NotificationListenerCallback<ScrollNotification> onSecondaryScroll;
  final String sessionId;
  final String activityType;
  final String trackingMode;
  final int durationSeconds;
  final int movingTimeSeconds;
  final double distanceKm;
  final double avgSpeedKmh;
  final int calories;
  final int steps;
  final WorkoutValidityFlag validityFlag;
  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final List<WorkoutLapSplit> lapSplits;
  final bool isSynced;
  final String? routeMatchMetricsJson;
  final MeasurementCoverageResolution measurement;
  final bool usesRecordedGps;
  final WorkoutTelemetrySnapshot telemetry;
  final AppLanguage currentLang;
  final bool useMetricUnits;
  final bool isSplit;
  final double horizontalPadding;
  final double topInset;
  final VoidCallback onBackToHome;
  final VoidCallback onShare;
  final VoidCallback onViewDetails;
  final VoidCallback onOpenFullMap;

  Widget? _buildRouteOrNotice(KineticColors colors, bool isVi, double height) {
    if (routePoints.isNotEmpty ||
        routeSegments.any((segment) => segment.isNotEmpty)) {
      return KineticEntrance(
        index: 0,
        child: KineticSummaryRouteRecap(
          routePoints: routePoints,
          routeSegments: routeSegments,
          activityType: activityType,
          sessionId: sessionId,
          currentLang: currentLang,
          mapHeight: height,
          onViewFullMap: onOpenFullMap,
        ),
      );
    }
    if (trackingMode.trim().toLowerCase() != 'indoor') {
      return null;
    }
    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusMD,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          BladeIcon(BladeIconName.info, size: 15, color: colors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isVi
                  ? 'Buổi tập trong nhà không ghi nhận bản đồ GPS.'
                  : 'Indoor workouts do not record a GPS route.',
              style: KineticTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final isCycling = ActivityVisualSpec.isCyclingType(activityType);
    final identity = KineticSummaryHeader(
      activityType: activityType,
      trackingMode: trackingMode,
      currentLang: currentLang,
      isSynced: isSynced,
      showTopBar: false,
      onBackToHome: onBackToHome,
    );
    final routeSlot = _buildRouteOrNotice(colors, isVi, isSplit ? 360 : 240);
    final hero = KineticEntrance(
      index: 1,
      child: KineticSummaryHeroDistance(
        distanceKm: distanceKm,
        activityType: activityType,
        useMetricUnits: useMetricUnits,
        validityFlag: validityFlag,
        showValidity: false,
        currentLang: currentLang,
        distanceAvailability: measurement.coverage?.metricAvailability.distance,
        isCoverageMalformed: measurement.isMalformed,
        trackingMode: trackingMode,
        embedded: true,
      ),
    );
    final grid = KineticEntrance(
      index: 2,
      child: KineticSummaryTelemetryGrid(
        heroHeader: hero,
        activityType: activityType,
        durationSeconds: durationSeconds,
        movingTimeSeconds: movingTimeSeconds,
        avgSpeedKmh: avgSpeedKmh,
        distanceKm: distanceKm,
        coverage: measurement.coverage,
        isCoverageMalformed: measurement.isMalformed,
        usesRecordedGpsDistance: usesRecordedGps,
        calories: calories,
        steps: steps,
        useMetricUnits: useMetricUnits,
        currentLang: currentLang,
        snapshot: telemetry,
      ),
    );
    final splits = lapSplits.isEmpty
        ? null
        : KineticEntrance(
            index: 3,
            child: KineticSummarySplitsCard(
              lapSplits: lapSplits,
              useMetricUnits: useMetricUnits,
              showSpeed: isCycling,
              currentLang: currentLang,
            ),
          );

    if (isSplit) {
      final bottomInset = viewPadding.bottom + 24.0;
      return KineticAdaptiveSplitPane(
        spacing: KineticTokens.spaceMD,
        primary: SingleChildScrollView(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            horizontalPadding + viewPadding.left,
            topInset,
            0,
            bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              identity,
              WorkoutEligibilityNotice(
                conciseSummary: true,
                currentLang: currentLang,
                metadata: routeMatchMetricsJson,
                recordedDistanceKm: distanceKm,
              ),
              if (kFieldBenchmarkMode)
                FieldTrialExportButton(workoutId: sessionId),
              const SizedBox(height: 14),
              if (routeSlot != null) ...[routeSlot, const SizedBox(height: 16)],
              KineticSummaryActionDock(
                currentLang: currentLang,
                onShare: onShare,
                onDone: onBackToHome,
                onViewDetails: onViewDetails,
              ),
            ],
          ),
        ),
        secondary: NotificationListener<ScrollNotification>(
          onNotification: onSecondaryScroll,
          child: SingleChildScrollView(
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              0,
              topInset,
              horizontalPadding + viewPadding.right,
              bottomInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                grid,
                if (splits != null) ...[const SizedBox(height: 14), splits],
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        horizontalPadding + viewPadding.left,
        topInset,
        horizontalPadding + viewPadding.right,
        viewPadding.bottom + 92.0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          identity,
          WorkoutEligibilityNotice(
            conciseSummary: true,
            currentLang: currentLang,
            metadata: routeMatchMetricsJson,
            recordedDistanceKm: distanceKm,
          ),
          if (kFieldBenchmarkMode) FieldTrialExportButton(workoutId: sessionId),
          const SizedBox(height: 14),
          if (routeSlot != null) ...[routeSlot, const SizedBox(height: 14)],
          grid,
          if (splits != null) ...[const SizedBox(height: 14), splits],
          const SizedBox(height: 10),
          Center(
            child: KineticTextAction(
              label: isVi ? 'Xem chi tiết buổi tập' : 'View workout details',
              leadingIcon: BladeIconName.pulse,
              color: colors.primary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              onPressed: onViewDetails,
            ),
          ),
        ],
      ),
    );
  }
}
