import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_eligibility_notice.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/field_trial_export_button.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_header.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_route_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_splits_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_route_map_overlays.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

typedef FullMapRequestCallback =
    void Function(List<LatLng> routePoints, List<List<LatLng>> routeSegments);

class WorkoutDetailsBody extends StatelessWidget {
  const WorkoutDetailsBody({
    super.key,
    required this.scrollController,
    required this.onSecondaryScroll,
    required this.workoutAsync,
    required this.resolvedWorkout,
    required this.routePresentation,
    required this.currentLang,
    required this.useMetricUnits,
    required this.showMapTiles,
    required this.horizontalPadding,
    required this.topInset,
    required this.onOpenFullMap,
    required this.onRetry,
  });

  static final DateFormat _headerDateFormat = DateFormat('dd/MM/yyyy · HH:mm');

  final ScrollController scrollController;
  final NotificationListenerCallback<ScrollNotification> onSecondaryScroll;
  final AsyncValue<WorkoutSession?> workoutAsync;
  final WorkoutSession? resolvedWorkout;
  final WorkoutRoutePresentation? routePresentation;
  final AppLanguage currentLang;
  final bool useMetricUnits;
  final bool showMapTiles;
  final double horizontalPadding;
  final double topInset;
  final FullMapRequestCallback onOpenFullMap;
  final VoidCallback onRetry;

  Widget _buildLoadedContent(BuildContext context, WorkoutSession workout) {
    final isVi = currentLang == AppLanguage.vi;
    final metrics = KineticAdaptiveLayout.of(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final bottomInset = viewPadding.bottom + 28.0;
    final routePoints = routePresentation?.routePoints ?? const <LatLng>[];
    final routeSegments =
        routePresentation?.routeSegments ?? const <List<LatLng>>[];
    final coverageResolution = workout.measurementCoverage;
    final isCycling = ActivityVisualSpec.isCyclingType(workout.activityType);
    final header = KineticDetailsHeader(
      workout: workout,
      dateLabel: _headerDateFormat.format(workout.startedAt.toLocal()),
      currentLang: currentLang,
    );
    final hero = KineticSummaryHeroDistance(
      distanceKm: workout.distanceKm,
      activityType: workout.activityType,
      useMetricUnits: useMetricUnits,
      validityFlag: workout.gpsAnalysis.validityFlag,
      currentLang: currentLang,
      distanceAvailability:
          coverageResolution.coverage?.metricAvailability.distance,
      isCoverageMalformed: coverageResolution.isMalformed,
      trackingMode: workout.mode,
      headerLabel: isVi ? 'Tổng quãng đường' : 'Total distance',
      animate: false,
      embedded: true,
      showValidity: false,
    );
    final VoidCallback? openMap =
        hasDisplayableRoute(routePoints, routeSegments)
        ? () => onOpenFullMap(routePoints, routeSegments)
        : null;
    final telemetry = KineticDetailsTelemetryListCard(
      heroHeader: hero,
      workout: workout,
      useMetricUnits: useMetricUnits,
      currentLang: currentLang,
    );
    final splits = workout.lapSplits.isEmpty
        ? null
        : KineticDetailsSplitsCard(
            lapSplits: workout.lapSplits,
            useMetricUnits: useMetricUnits,
            showSpeed: isCycling,
            currentLang: currentLang,
          );

    if (metrics.isSplitHorizontal) {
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
              header,
              WorkoutEligibilityNotice(
                currentLang: currentLang,
                metadata: workout.routeMatchMetricsJson,
                workout: workout,
              ),
              if (kFieldBenchmarkMode)
                FieldTrialExportButton(workoutId: workout.id),
              const SizedBox(height: 14),
              KineticDetailsRouteCard(
                routePoints: routePoints,
                routeSegments: routeSegments,
                activityType: workout.activityType,
                sessionId: workout.id,
                currentLang: currentLang,
                showMapTiles: showMapTiles,
                mapHeight: 420,
                onViewFullMap: openMap,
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
                telemetry,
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
        bottomInset,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          WorkoutEligibilityNotice(
            currentLang: currentLang,
            metadata: workout.routeMatchMetricsJson,
            workout: workout,
          ),
          if (kFieldBenchmarkMode)
            FieldTrialExportButton(workoutId: workout.id),
          const SizedBox(height: 14),
          KineticDetailsRouteCard(
            routePoints: routePoints,
            routeSegments: routeSegments,
            activityType: workout.activityType,
            sessionId: workout.id,
            currentLang: currentLang,
            showMapTiles: showMapTiles,
            onViewFullMap: openMap,
          ),
          const SizedBox(height: 14),
          telemetry,
          if (splits != null) ...[const SizedBox(height: 14), splits],
        ],
      ),
    );
  }

  Widget _buildCenteredPanel(KineticStatePanel panel) => Center(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        topInset,
        horizontalPadding,
        24,
      ),
      child: panel,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final immediate = resolvedWorkout;
    if (immediate != null) {
      return _buildLoadedContent(context, immediate);
    }
    final isVi = currentLang == AppLanguage.vi;
    return workoutAsync.when(
      skipLoadingOnReload: true,
      loading: () => Padding(
        padding: EdgeInsets.only(top: topInset),
        child: KineticSkeleton.workoutDetails(),
      ),
      error: (_, _) => _buildCenteredPanel(
        KineticStatePanel(
          tone: KineticStateTone.error,
          language: currentLang,
          title: isVi ? 'Không thể tải buổi tập' : 'Could not load workout',
          message: isVi
              ? 'Không thể tải buổi tập. Vui lòng thử lại.'
              : 'Could not load workout. Please try again.',
          retryLabel: isVi ? 'Thử lại' : 'Retry',
          onRetry: onRetry,
        ),
      ),
      data: (workout) {
        if (workout == null) {
          return _buildCenteredPanel(
            KineticStatePanel(
              tone: KineticStateTone.empty,
              language: currentLang,
              title: isVi ? 'Không tìm thấy buổi tập' : 'Workout not found',
              message: isVi
                  ? 'Buổi tập này có thể đã bị xóa hoặc chưa đồng bộ.'
                  : 'This session may have been removed or not synced yet.',
            ),
          );
        }
        return _buildLoadedContent(context, workout);
      },
    );
  }
}
