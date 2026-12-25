import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/workout_share_card_sheet.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_route_full_map_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'dart:async';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_action_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_summary_body.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_eligibility_notice.dart';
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
  WorkoutSession? workout,
}) {
  final saved = workout == null
      ? null
      : WorkoutRoutePresentation.fromWorkout(workout);
  final effective = measurementDisplaySegments(
    routePoints: saved?.routePoints ?? routePoints,
    routeSegments: saved?.routeSegments ?? routeSegments,
  );
  return (
    points: effective.expand((segment) => segment).toList(growable: false),
    segments: effective,
  );
}

class WorkoutSummaryScreen extends ConsumerStatefulWidget {
  const WorkoutSummaryScreen({
    super.key,
    this.expectedUserId,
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

  final String? expectedUserId;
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

/// One render/action snapshot; an empty saved route is authoritative too.
class _SummarySnapshot {
  const _SummarySnapshot(this.args, this.workout);

  final WorkoutSummaryScreen args;
  final WorkoutSession? workout;

  String get activityType => workout?.activityType ?? args.activityType;
  String get trackingMode => workout?.mode ?? args.trackingMode;
  int get durationSeconds => workout?.durationSec ?? args.durationSeconds;
  int get movingTimeSeconds => workout?.movingTimeSec ?? args.movingTimeSeconds;
  double get distanceKm => workout?.distanceKm ?? args.distanceMeters / 1000;
  double get avgSpeedKmh => workout?.avgSpeedKmh ?? args.avgSpeedKmh;
  double get caloriesKcal => workout?.caloriesKcal ?? args.calories.toDouble();
  int get calories => caloriesKcal.isFinite ? caloriesKcal.round() : -1;
  int get steps => workout?.steps ?? args.steps;
  String? get metadata =>
      workout?.routeMatchMetricsJson ?? args.routeMatchMetricsJson;
  DateTime? get startedAt => workout?.startedAt ?? args.startedAt;
  WorkoutGpsAnalysis get gpsAnalysis =>
      workout?.gpsAnalysis ?? args.gpsAnalysis;
  List<WorkoutLapSplit> get lapSplits => workout?.lapSplits ?? args.lapSplits;
  WorkoutSummaryRoutePreview get preview => resolveWorkoutSummaryRoutePreview(
    routePoints: args.routePoints,
    routeSegments: args.routeSegments,
    workout: workout,
  );
}

class _WorkoutSummaryScreenState extends ConsumerState<WorkoutSummaryScreen>
    with WorkoutSplitScrollEdgeMixin<WorkoutSummaryScreen> {
  bool _shareSheetActive = false;
  late final String? _expectedUserId;
  bool _ownerInvalidated = false;
  late bool _hasOwnedSnapshot;

  bool get _ownerIsCurrent =>
      !_ownerInvalidated &&
      _expectedUserId != null &&
      ref.read(currentUserIdProvider) == _expectedUserId;

  @override
  void initState() {
    super.initState();
    _expectedUserId = widget.expectedUserId ?? ref.read(currentUserIdProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    _hasOwnedSnapshot =
        widget.expectedUserId != null ||
        (container.exists(workoutSessionProvider) &&
            container
                .read(workoutSessionProvider.notifier)
                .canAcknowledgeFinished(widget.sessionId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshPendingSession());
    });
  }

  Future<void> _refreshPendingSession() async {
    final sessionId = widget.sessionId;
    try {
      final session = await ref.read(workoutProvider(sessionId).future);
      if (!mounted || !_ownerIsCurrent || widget.sessionId != sessionId) return;
      final metadata =
          session?.routeMatchMetricsJson ?? widget.routeMatchMetricsJson;
      if (WorkoutEligibility.statusFromMetadata(metadata) !=
              WorkoutEligibilityStatus.pending ||
          ref.read(currentUserIdProvider) == null) {
        return;
      }
      final online = await ref.read(appConnectionProvider.future);
      if (!mounted ||
          !_ownerIsCurrent ||
          widget.sessionId != sessionId ||
          !online) {
        return;
      }
      // The list owns bounded polling, upload retries and owner isolation.
      await ref.read(workoutListProvider.notifier).refresh();
    } catch (error) {
      debugPrint('[WorkoutSummary] Verdict refresh unavailable: $error');
    }
  }

  bool get _isRouteCurrent =>
      mounted &&
      _ownerIsCurrent &&
      (ModalRoute.of(context)?.isCurrent ?? false);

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

  void _navigateToDetails(_SummarySnapshot snapshot) {
    if (!_isRouteCurrent) return;
    Navigator.of(context).push(
      buildKineticAdaptiveRoute<void>(
        context,
        (_) => WorkoutDetailsScreen(
          workoutId: widget.sessionId,
          initialWorkout: snapshot.workout,
        ),
      ),
    );
  }

  void _handleOpenFullMap(
    WorkoutSummaryRoutePreview preview,
    AppLanguage lang,
    String activityType,
  ) {
    if (!_isRouteCurrent) return;
    Navigator.of(context).push(
      buildKineticAdaptiveRoute<void>(
        context,
        (_) => WorkoutRouteFullMapScreen(
          ownerUserId: _expectedUserId,
          routePoints: preview.points,
          routeSegments: preview.segments,
          activityType: activityType,
          currentLang: lang,
        ),
      ),
    );
  }

  Future<void> _handleShare(
    _SummarySnapshot snapshot,
    MeasurementCoverageResolution measurement,
    bool useMetric,
    AppLanguage lang,
  ) async {
    if (_shareSheetActive || !_isRouteCurrent) return;
    _shareSheetActive = true;
    try {
      await showKineticGlassSheet<void>(
        context: context,
        builder: (_) => WorkoutShareCardSheet(
          ownerUserId: _expectedUserId,
          activityType: snapshot.activityType,
          distanceKm: snapshot.distanceKm,
          durationSeconds: snapshot.durationSeconds,
          avgSpeedKmh: snapshot.avgSpeedKmh,
          calories: snapshot.calories,
          coverage: measurement.coverage,
          isCoverageMalformed: measurement.isMalformed,
          steps: snapshot.steps,
          useMetricUnits: useMetric,
          currentLang: lang,
          startedAt: snapshot.startedAt,
        ),
      );
    } finally {
      _shareSheetActive = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(currentUserIdProvider, (_, next) {
      if (next != _expectedUserId) {
        _ownerInvalidated = true;
      }
    });
    final owner = ref.watch(currentUserIdProvider);
    if (_ownerInvalidated || owner == null || owner != _expectedUserId) {
      return const SizedBox.shrink();
    }
    final lookup = ref.watch(workoutProvider(widget.sessionId));
    final candidate = lookup.valueOrNull;
    final session =
        candidate != null &&
            candidate.id == widget.sessionId &&
            candidate.userId == ref.watch(currentUserIdProvider)
        ? candidate
        : null;
    if (session != null) _hasOwnedSnapshot = true;
    // Bare scalar arguments carry no ownership proof when lookup is missing.
    if (session == null && !_hasOwnedSnapshot) {
      final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
      final colors = context.kinetic;
      final loading = lookup.isLoading && !lookup.hasValue;
      return Scaffold(
        backgroundColor: colors.background,
        appBar: loading ? null : AppBar(),
        body: Center(
          child: loading
              ? Semantics(
                  label: isVi ? 'Đang tải buổi tập' : 'Loading workout',
                  child: KineticActivitySpinner(
                    color: colors.primary,
                    size: 28,
                  ),
                )
              : Text(
                  isVi ? 'Không thể tải buổi tập' : 'Could not load workout',
                ),
        ),
      );
    }
    final snapshot = _SummarySnapshot(widget, session);
    final routeMatchMetricsJson = snapshot.metadata;
    // A terminal server verdict proves persistence; optimistic rows do not.
    final isSynced =
        widget.isSynced ||
        (session != null &&
            WorkoutEligibility.statusFromMetadata(routeMatchMetricsJson) !=
                WorkoutEligibilityStatus.pending);
    final colors = context.kinetic;
    final lang = ref.watch(appLanguageProvider);
    final useMetric = ref.watch(
      metricUnitsPreferenceProvider.select(
        (value) => value.valueOrNull ?? true,
      ),
    );
    final preview = snapshot.preview;
    final distanceKm = snapshot.distanceKm;
    final measurement = ScientificResultMetadata.resolveCoverage(
      routeMatchMetricsJson,
      storedDurationSec: snapshot.durationSeconds,
      storedMovingTimeSec: snapshot.movingTimeSeconds,
      activityType: snapshot.activityType,
    );
    final usesGps = ScientificResultMetadata.usesRecordedGpsDistance(
      routeMatchMetricsJson,
    );
    final telemetry = WorkoutTelemetryResolver.resolve(
      activityType: snapshot.activityType,
      durationSeconds: snapshot.durationSeconds,
      movingTimeSeconds: snapshot.movingTimeSeconds,
      avgSpeedKmh: snapshot.avgSpeedKmh,
      supportedCadenceSpm: ScientificResultMetadata.supportedCadence(
        routeMatchMetricsJson,
      ),
      maxSpeedKmh: ScientificResultMetadata.validatedMetric(
        routeMatchMetricsJson,
        'max_validated_speed_kmh',
      ),
      distanceKm: measurement.coverage == null ? null : distanceKm,
      caloriesKcal: snapshot.caloriesKcal,
      steps: snapshot.steps,
      sensorObservedSteps: kFieldBenchmarkMode
          ? ScientificResultMetadata.observedSensorSteps(routeMatchMetricsJson)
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
        unawaited(_handleShare(snapshot, measurement, useMetric, lang));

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
              child: WorkoutEligibilityScope(
                workout: snapshot.workout,
                activityType: snapshot.activityType,
                trackingMode: snapshot.trackingMode,
                child: WorkoutSummaryBody(
                  scrollController: primaryScrollController,
                  onSecondaryScroll: handleSecondaryScroll,
                  sessionId: widget.sessionId,
                  activityType: snapshot.activityType,
                  trackingMode: snapshot.trackingMode,
                  durationSeconds: snapshot.durationSeconds,
                  movingTimeSeconds: snapshot.movingTimeSeconds,
                  distanceKm: distanceKm,
                  avgSpeedKmh: snapshot.avgSpeedKmh,
                  calories: snapshot.calories,
                  steps: snapshot.steps,
                  validityFlag: snapshot.gpsAnalysis.validityFlag,
                  routePoints: preview.points,
                  routeSegments: preview.segments,
                  lapSplits: snapshot.lapSplits,
                  isSynced: isSynced,
                  routeMatchMetricsJson: routeMatchMetricsJson,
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
                  onViewDetails: () => _navigateToDetails(snapshot),
                  onOpenFullMap: () =>
                      _handleOpenFullMap(preview, lang, snapshot.activityType),
                ),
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
                  onViewDetails: () => _navigateToDetails(snapshot),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
