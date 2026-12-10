import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/history/presentation/models/history_range.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_date_helpers.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_master_scroll_pane.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_split_layout.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_empty_state.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_top_bar.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_ui.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:fitness_exercise_application/features/history/presentation/models/history_range.dart';

final historyRangeProvider = StateProvider<HistoryRange>(
  (ref) => HistoryRange.all,
);

final historyActivityFilterProvider = StateProvider<String>((ref) => 'all');

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  final HistoryCoverageCache _coverageCache = HistoryCoverageCache();
  DateTime? _selectedCalendarDay;
  late DateTime _displayedMonth;
  bool? _calendarOpenOverride;
  String? _selectedWorkoutId;
  bool _isScrolled = false;
  bool _scrollResetScheduled = false;

  void _scheduleScrollReset() {
    if (!_isScrolled || _scrollResetScheduled) {
      return;
    }
    _scrollResetScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollResetScheduled = false;
      if (mounted && _isScrolled) {
        setState(() => _isScrolled = false);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month, 1);
  }

  Future<void> _handleRefresh() async {
    await ref.read(workoutListProvider.notifier).refresh();
  }

  HistoryMasterPaneCallbacks _buildCallbacks(bool isCalendarOpen) =>
      HistoryMasterPaneCallbacks(
        onToggleCalendar: () =>
            setState(() => _calendarOpenOverride = !isCalendarOpen),
        onRangeChanged: (value) {
          ref.read(historyRangeProvider.notifier).state = value;
          if (_selectedCalendarDay != null) {
            setState(() => _selectedCalendarDay = null);
          }
        },
        onActivityChanged: (value) {
          ref.read(historyActivityFilterProvider.notifier).state = value;
        },
        onMonthChanged: (month) => setState(() => _displayedMonth = month),
        onDaySelected: (day) {
          final current = _selectedCalendarDay;
          final toggled =
              current != null && isSameLocalCalendarDay(current, day)
              ? null
              : DateTime(day.year, day.month, day.day);
          setState(() {
            _selectedCalendarDay = toggled;
            _displayedMonth = DateTime(day.year, day.month, 1);
          });
        },
        onTodayTap: () {
          final now = DateTime.now();
          setState(() {
            _displayedMonth = DateTime(now.year, now.month, 1);
            _selectedCalendarDay = DateTime(now.year, now.month, now.day);
          });
        },
        onClearDay: () => setState(() => _selectedCalendarDay = null),
        onExpandRange: () {
          ref.read(historyRangeProvider.notifier).state = HistoryRange.all;
        },
        onSelectWorkout: (item) => setState(() => _selectedWorkoutId = item.id),
        onResetFilters: () {
          ref.read(historyRangeProvider.notifier).state = HistoryRange.all;
          ref.read(historyActivityFilterProvider.notifier).state = 'all';
          if (_selectedCalendarDay != null) {
            setState(() => _selectedCalendarDay = null);
          }
        },
        onScrollNotification: (notification) {
          if (notification.depth == 0 &&
              notification.metrics.axis == Axis.vertical) {
            final next = notification.metrics.pixels > 6.0;
            if (next != _isScrolled) {
              setState(() => _isScrolled = next);
            }
          }
          return false;
        },
      );

  HistoryViewSlot _buildDataView({
    required List<WorkoutSession> workouts,
    required KineticLayoutMetrics metrics,
    required HistoryRange range,
    required String activityFilter,
    required AppLanguage currentLang,
    required bool isOffline,
    required bool useMetricUnits,
    required double hPad,
    required double topPad,
    required double bottomPad,
  }) {
    if (workouts.isEmpty) {
      return buildHistoryStatusSlot(
        hPad: hPad,
        topPad: topPad,
        bottomPad: bottomPad,
        currentLang: currentLang,
        isOffline: isOffline,
        topGap: 40,
        onResetScroll: _scheduleScrollReset,
        content: KineticHistoryEmptyState(
          currentLang: currentLang,
          isFiltered: false,
        ),
      );
    }
    final timeFiltered = filterHistoryByRangeSorted(workouts, range);
    final filtered = filterHistoryBySport(timeFiltered, activityFilter);
    final sportFilteredAll = filterHistoryBySport(workouts, activityFilter);
    final selectedDay = _selectedCalendarDay;
    final displayWorkouts = filterHistoryByDay(filtered, selectedDay);
    final isSplit = metrics.isSplitHorizontal;
    final isCalendarOpen = _calendarOpenOverride ?? isSplit;
    final callbacks = _buildCallbacks(isCalendarOpen);
    final selectedWorkout = isSplit
        ? resolveSelectedHistoryWorkout(displayWorkouts, _selectedWorkoutId)
        : null;
    final masterPane = HistoryMasterScrollPane(
      sportFilteredAll: sportFilteredAll,
      filtered: filtered,
      displayWorkouts: displayWorkouts,
      coverageCache: _coverageCache,
      range: range,
      activityFilter: activityFilter,
      displayedMonth: _displayedMonth,
      selectedCalendarDay: selectedDay,
      isCalendarOpen: isCalendarOpen,
      currentLang: currentLang,
      isOffline: isOffline,
      useMetricUnits: useMetricUnits,
      isSplit: isSplit,
      selectedWorkoutId: selectedWorkout?.id,
      hPad: hPad,
      topPad: topPad,
      bottomPad: bottomPad,
      showInlineTitle: false,
      callbacks: callbacks,
    );
    final content = isSplit
        ? HistorySplitLayout(
            metrics: metrics,
            masterPane: masterPane,
            selectedWorkout: selectedWorkout,
            coverageCache: _coverageCache,
            useMetricUnits: useMetricUnits,
            currentLang: currentLang,
            hPad: hPad,
            topPad: topPad,
            bottomPad: bottomPad,
          )
        : masterPane;
    return (
      body: content,
      count: displayWorkouts.length,
      calendarOpen: isCalendarOpen,
      onCalendarTap: callbacks.onToggleCalendar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final workoutsAsync = ref.watch(workoutListProvider);
    final range = ref.watch(historyRangeProvider);
    final activityFilter = ref.watch(historyActivityFilterProvider);
    final isOffline = ref.watch(
      appConnectionProvider.select((v) => v.valueOrNull == false),
    );
    final useMetricUnits = ref.watch(
      metricUnitsPreferenceProvider.select((v) => v.value ?? true),
    );
    final metrics = KineticAdaptiveLayout.of(context);
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final headerHeight = historyHeaderHeightOf(context);
    final topPad = headerHeight + KineticTokens.spaceXS;
    final bottomPad = KineticTokens.scrollBottomPaddingOf(context);

    ref.listen(mainTabControllerProvider, (previous, next) {
      if (previous != next && next == historyTabIndex) {
        unawaited(ref.read(workoutListProvider.notifier).refresh());
      }
    });

    final view = workoutsAsync.when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      loading: () => buildHistoryEmptyViewSlot(
        Padding(
          padding: EdgeInsets.only(top: headerHeight),
          child: const CalendarSkeletonView(),
        ),
        onResetScroll: _scheduleScrollReset,
      ),
      error: (_, _) => buildHistoryStatusSlot(
        hPad: hPad,
        topPad: topPad,
        bottomPad: bottomPad,
        currentLang: currentLang,
        isOffline: isOffline,
        topGap: KineticTokens.spaceLG,
        onResetScroll: _scheduleScrollReset,
        content: HistoryErrorStatePanel(
          currentLang: currentLang,
          onRetry: () => ref.read(workoutListProvider.notifier).refresh(),
        ),
      ),
      data: (workouts) => _buildDataView(
        workouts: workouts,
        metrics: metrics,
        range: range,
        activityFilter: activityFilter,
        currentLang: currentLang,
        isOffline: isOffline,
        useMetricUnits: useMetricUnits,
        hPad: hPad,
        topPad: topPad,
        bottomPad: bottomPad,
      ),
    );

    return Scaffold(
      backgroundColor: context.kinetic.background,
      body: KineticGlasslineScaffoldBody(
        topSafeArea: false,
        child: Stack(
          children: [
            KineticPullToRefresh(
              onRefresh: _handleRefresh,
              edgeOffset: headerHeight,
              semanticsLabel: isVi
                  ? 'Đang làm mới lịch sử'
                  : 'Refreshing history',
              child: view.body,
            ),
            HistoryTopScrollEdge(
              visible: _isScrolled,
              currentLang: currentLang,
              horizontalPadding: hPad,
              totalCount: view.count,
              isCalendarOpen: view.calendarOpen,
              onCalendarTap: view.onCalendarTap,
            ),
          ],
        ),
      ),
    );
  }
}
