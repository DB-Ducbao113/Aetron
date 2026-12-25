import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/models/history_range.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/daily_workout_list.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_date_helpers.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_month_calendar_grid.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_selected_day_chip.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_split_layout.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_range_tabs.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_sport_filter.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class HistoryMasterPaneCallbacks {
  final VoidCallback onToggleCalendar;
  final ValueChanged<HistoryRange> onRangeChanged;
  final ValueChanged<String> onActivityChanged;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDaySelected;
  final VoidCallback onTodayTap;
  final VoidCallback onClearDay;
  final VoidCallback onExpandRange;
  final ValueChanged<WorkoutSession> onSelectWorkout;
  final VoidCallback onResetFilters;
  final NotificationListenerCallback<ScrollNotification> onScrollNotification;

  const HistoryMasterPaneCallbacks({
    required this.onToggleCalendar,
    required this.onRangeChanged,
    required this.onActivityChanged,
    required this.onMonthChanged,
    required this.onDaySelected,
    required this.onTodayTap,
    required this.onClearDay,
    required this.onExpandRange,
    required this.onSelectWorkout,
    required this.onResetFilters,
    required this.onScrollNotification,
  });
}

class HistoryMasterScrollPane extends StatelessWidget {
  final List<WorkoutSession> sportFilteredAll;
  final List<WorkoutSession> filtered;
  final List<WorkoutSession> displayWorkouts;
  final HistoryCoverageCache coverageCache;
  final HistoryRange range;
  final String activityFilter;
  final DateTime displayedMonth;
  final DateTime? selectedCalendarDay;
  final bool isCalendarOpen;
  final AppLanguage currentLang;
  final bool isOffline;
  final bool useMetricUnits;
  final bool isSplit;
  final String? selectedWorkoutId;
  final double hPad;
  final double topPad;
  final double bottomPad;
  final bool showInlineTitle;
  final HistoryMasterPaneCallbacks callbacks;

  const HistoryMasterScrollPane({
    super.key,
    required this.sportFilteredAll,
    required this.filtered,
    required this.displayWorkouts,
    required this.coverageCache,
    required this.range,
    required this.activityFilter,
    required this.displayedMonth,
    required this.selectedCalendarDay,
    required this.isCalendarOpen,
    required this.currentLang,
    required this.isOffline,
    required this.useMetricUnits,
    required this.isSplit,
    required this.selectedWorkoutId,
    required this.hPad,
    this.topPad = KineticTokens.spaceSM,
    required this.bottomPad,
    this.showInlineTitle = true,
    required this.callbacks,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final motionDuration = reduceMotion
        ? Duration.zero
        : KineticTokens.respectingReduceMotion(
            context,
            KineticTokens.motionTab,
          );
    final selectedDay = selectedCalendarDay;
    final hasOutsideRange =
        selectedDay != null &&
        range != HistoryRange.all &&
        displayWorkouts.isEmpty &&
        sportFilteredAll.any(
          (w) => isSameLocalCalendarDay(w.startedAt.toLocal(), selectedDay),
        );
    final summary = coverageCache.computeSummary(displayWorkouts);
    final rangeCaption = selectedDay == null
        ? formatHistoryRangeCaption(range, filtered, currentLang)
        : formatHistoryDayKey(selectedDay, currentLang);
    final transitionId = '${range.name}_$activityFilter';

    final hasStackedBadge =
        displayWorkouts.isNotEmpty &&
        MediaQuery.textScalerOf(context).scale(1.0) >= 1.35;
    final showTopBarSlot = showInlineTitle || hasStackedBadge || isOffline;

    return NotificationListener<ScrollNotification>(
      onNotification: callbacks.onScrollNotification,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              hPad,
              topPad,
              hPad,
              KineticTokens.spaceSM,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showTopBarSlot) ...[
                    KineticHistoryTopBar(
                      totalCount: displayWorkouts.length,
                      currentLang: currentLang,
                      isOffline: isOffline,
                      isCalendarOpen: isCalendarOpen,
                      showTitleRow: showInlineTitle,
                      onCalendarTap: callbacks.onToggleCalendar,
                    ),
                    const SizedBox(height: KineticTokens.spaceSM),
                  ],
                  KineticHistoryRangeTabs(
                    selected: range,
                    currentLang: currentLang,
                    onChanged: callbacks.onRangeChanged,
                  ),
                  const SizedBox(height: 2.0),
                  KineticHistorySportFilter(
                    selected: activityFilter,
                    currentLang: currentLang,
                    onSelected: callbacks.onActivityChanged,
                  ),
                  if (selectedDay != null) ...[
                    const SizedBox(height: KineticTokens.spaceXS),
                    HistorySelectedDayChip(
                      selectedDay: selectedDay,
                      currentLang: currentLang,
                      showExpandRangeAction: hasOutsideRange,
                      onClear: callbacks.onClearDay,
                      onExpandRange: callbacks.onExpandRange,
                    ),
                  ],
                  AnimatedSize(
                    duration: motionDuration,
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: isCalendarOpen
                        ? Padding(
                            padding: const EdgeInsets.only(
                              top: KineticTokens.spaceSM,
                            ),
                            child: HistoryMonthCalendarGrid(
                              displayedMonth: displayedMonth,
                              selectedDay: selectedDay,
                              workouts: sportFilteredAll,
                              coverageCache: coverageCache,
                              useMetricUnits: useMetricUnits,
                              currentLang: currentLang,
                              onMonthChanged: callbacks.onMonthChanged,
                              onDaySelected: callbacks.onDaySelected,
                              onTodayTap: callbacks.onTodayTap,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (displayWorkouts.isNotEmpty) ...[
                    const SizedBox(height: KineticTokens.spaceSM),
                    AnimatedSwitcher(
                      duration: motionDuration,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: KineticHistoryTelemetryBento(
                        key: ValueKey('telemetry_$transitionId'),
                        summary: summary,
                        useMetricUnits: useMetricUnits,
                        currentLang: currentLang,
                        showCountPill: false,
                        activityFilter: activityFilter,
                        rangeCaption: rangeCaption,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, bottomPad),
            sliver: AnimatedHistorySliver(
              transitionId: transitionId,
              duration: motionDuration,
              sliver: buildHistorySliver(
                sliverKey: ValueKey('list_$transitionId'),
                workouts: displayWorkouts,
                currentLang: currentLang,
                useMetricUnits: useMetricUnits,
                coverageCache: coverageCache,
                selectedWorkoutId: isSplit ? selectedWorkoutId : null,
                onSelectWorkout: isSplit ? callbacks.onSelectWorkout : null,
                onResetFilters: callbacks.onResetFilters,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
