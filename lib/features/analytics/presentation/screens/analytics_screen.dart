import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_screen_body.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final selectedPeriodProvider = StateProvider<TimePeriod>(
  (ref) => TimePeriod.week,
);

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  bool _scrolled = false;
  bool _scrollResetScheduled = false;

  void _scheduleScrollReset() {
    if (!_scrolled || _scrollResetScheduled) {
      return;
    }
    _scrollResetScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollResetScheduled = false;
      if (mounted && _scrolled) {
        setState(() => _scrolled = false);
      }
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      final next = notification.metrics.pixels > 6.0;
      if (next != _scrolled) {
        setState(() => _scrolled = next);
      }
    }
    return false;
  }

  double _headerHeightOf(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final scaler = MediaQuery.textScalerOf(context);
    final titleHeight =
        scaler.scale(11.0) * 1.2 + 2.0 + scaler.scale(28.0) * 1.22;
    return topInset +
        math.max(KineticTokens.minTouchTarget, titleHeight) +
        16.0;
  }

  Future<void> _handleRefresh() async {
    await Future.wait([
      ref.read(workoutListProvider.notifier).refresh(),
      ref.read(userGoalProvider.notifier).refresh(),
    ]);
  }

  Widget _buildErrorView(
    AppLanguage currentLang,
    double topPad,
    double bottomPad,
  ) {
    final isVi = currentLang == AppLanguage.vi;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        KineticTokens.spaceXL,
        topPad + KineticTokens.spaceMD,
        KineticTokens.spaceXL,
        bottomPad,
      ),
      children: [
        KineticStatePanel(
          title: isVi ? 'Không thể tải phân tích' : 'Analytics unavailable',
          message: isVi
              ? 'Hiện tại không thể phân tích dữ liệu buổi tập đã lưu của bạn.'
              : 'Your saved workout data could not be analyzed right now.',
          tone: KineticStateTone.error,
          language: currentLang,
          retryLabel: isVi ? 'Thử lại' : 'Retry',
          onRetry: () => ref.read(workoutListProvider.notifier).refresh(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final period = ref.watch(selectedPeriodProvider);
    final isOffline = ref.watch(
      appConnectionProvider.select((async) => async.valueOrNull == false),
    );
    final useMetricUnits = ref.watch(
      metricUnitsPreferenceProvider.select((async) => async.value ?? true),
    );
    final workoutsAsync = ref.watch(workoutListProvider);

    ref.listen(mainTabControllerProvider, (previous, next) {
      if (previous != next && next == analyticsTabIndex) {
        unawaited(ref.read(workoutListProvider.notifier).refresh());
      }
    });

    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final headerHeight = _headerHeightOf(context);
    final topPad = headerHeight + KineticTokens.spaceXS;
    final bottomPad = KineticTokens.scrollBottomPaddingOf(context);
    final refreshLabel = isVi
        ? 'Đang làm mới phân tích'
        : 'Refreshing analytics';

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        topSafeArea: false,
        child: Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: KineticPullToRefresh(
                onRefresh: _handleRefresh,
                refreshingOverlayBuilder: (_) =>
                    KineticSkeleton.analytics(isVi: isVi),
                edgeOffset: headerHeight,
                semanticsLabel: refreshLabel,
                child: workoutsAsync.when(
                  skipLoadingOnReload: true,
                  skipLoadingOnRefresh: true,
                  loading: () {
                    _scheduleScrollReset();
                    return Padding(
                      padding: EdgeInsets.only(top: headerHeight),
                      child: KineticSkeleton.analytics(isVi: isVi),
                    );
                  },
                  error: (_, _) {
                    _scheduleScrollReset();
                    return _buildErrorView(currentLang, topPad, bottomPad);
                  },
                  data: (workouts) {
                    final snapshot = ref.watch(
                      analyticsPeriodSnapshotProvider(period),
                    );
                    final selectedSport = ref.watch(
                      analyticsSelectedTrophySportProvider,
                    );
                    final records = ref.watch(
                      analyticsRecordsBySportProvider(selectedSport),
                    );
                    final coverageById = ref.watch(
                      analyticsCoverageIndexProvider,
                    );
                    final workoutSportById = ref.watch(
                      analyticsWorkoutSportMapProvider,
                    );
                    final goalProgress = ref.watch(goalProgressProvider);
                    final goalPeriod = ref.watch(
                      userGoalProvider.select(
                        (async) => async.valueOrNull?.period,
                      ),
                    );

                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        hPad,
                        topPad,
                        hPad,
                        bottomPad,
                      ),
                      children: [
                        AnalyticsScreenBody(
                          hasAnyWorkouts: workouts.isNotEmpty,
                          filtered: snapshot.filtered,
                          telemetryFiltered: snapshot.telemetryFiltered,
                          comparison: snapshot.comparison,
                          records: records,
                          coverageById: coverageById,
                          workoutSportById: workoutSportById,
                          period: period,
                          selectedSport: selectedSport,
                          onPeriodChanged: (value) {
                            ref.read(selectedPeriodProvider.notifier).state =
                                value;
                          },
                          onSportChanged: (sport) {
                            ref
                                    .read(
                                      analyticsSelectedTrophySportProvider
                                          .notifier,
                                    )
                                    .state =
                                sport;
                          },
                          onStartWorkout: () {
                            ref.read(mainTabControllerProvider.notifier).state =
                                activityTabIndex;
                          },
                          goalProgress: goalProgress,
                          goalPeriod: goalPeriod,
                          currentLang: currentLang,
                          useMetricUnits: useMetricUnits,
                          isOffline: isOffline,
                          horizontalPadding: hPad,
                          showTitleInHeader: false,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: KineticScrollEdgeHeader(
                eyebrow: isVi ? 'Hiệu suất' : 'Performance',
                title: isVi ? 'Phân tích' : 'Analytics',
                centerTitle: false,
                largeTitle: true,
                scrolled: _scrolled,
                padding: EdgeInsets.fromLTRB(hPad, 8.0, hPad, 8.0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
