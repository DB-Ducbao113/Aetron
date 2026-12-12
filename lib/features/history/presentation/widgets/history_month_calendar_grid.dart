import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_date_helpers.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_calendar_day_cell.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_calendar_header.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class HistoryMonthCalendarGrid extends StatelessWidget {
  static const List<String> _weekdaysVi = [
    'T2',
    'T3',
    'T4',
    'T5',
    'T6',
    'T7',
    'CN',
  ];
  static const List<String> _weekdaysFullVi = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ];
  static const List<String> _weekdaysEn = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const List<String> _weekdaysFullEn = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  final DateTime displayedMonth;
  final DateTime? selectedDay;
  final List<WorkoutSession> workouts;
  final HistoryCoverageCache coverageCache;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDaySelected;
  final VoidCallback onTodayTap;

  const HistoryMonthCalendarGrid({
    super.key,
    required this.displayedMonth,
    required this.selectedDay,
    required this.workouts,
    required this.coverageCache,
    required this.useMetricUnits,
    required this.currentLang,
    required this.onMonthChanged,
    required this.onDaySelected,
    required this.onTodayTap,
  });

  Map<int, HistoryCalendarDaySummary> _indexMonthDays(int year, int month) {
    final counts = <int, int>{};
    final distances = <int, double>{};
    final validFlags = <int, bool>{};
    for (final workout in workouts) {
      final local = workout.startedAt.toLocal();
      if (local.year != year || local.month != month) {
        continue;
      }
      final day = local.day;
      counts[day] = (counts[day] ?? 0) + 1;
      if (coverageCache.canDisplayDistance(workout)) {
        distances[day] = (distances[day] ?? 0.0) + workout.distanceKm;
        validFlags[day] = true;
      }
    }
    return {
      for (final entry in counts.entries)
        entry.key: HistoryCalendarDaySummary(
          sessionCount: entry.value,
          distanceKm: distances[entry.key] ?? 0.0,
          hasDistance: validFlags[entry.key] ?? false,
        ),
    };
  }

  TableRow _buildWeekdayHeaderRow(
    KineticColors colors,
    TargetPlatform platform,
  ) {
    final isVi = currentLang == AppLanguage.vi;
    final labels = isVi ? _weekdaysVi : _weekdaysEn;
    final fullLabels = isVi ? _weekdaysFullVi : _weekdaysFullEn;
    final headerStyle = KineticTypography.tabular(
      KineticTypography.caption.copyWith(
        color: colors.textSecondary,
        fontWeight: FontWeight.w700,
      ),
      platform: platform,
    );
    return TableRow(
      children: [
        for (var i = 0; i < 7; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: KineticTokens.spaceXXS),
            child: Semantics(
              label: fullLabels[i],
              excludeSemantics: true,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(labels[i], maxLines: 1, style: headerStyle),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDaySlot({
    required int dayNumber,
    required int daysInMonth,
    required int year,
    required int month,
    required DateTime today,
    required Map<int, HistoryCalendarDaySummary> dayIndex,
    required bool highContrast,
  }) {
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      return const SizedBox(height: KineticTokens.minTouchTarget);
    }
    final cellDate = DateTime(year, month, dayNumber);
    final activeDay = selectedDay;
    return HistoryCalendarDayCell(
      date: cellDate,
      summary: dayIndex[dayNumber],
      isSelected:
          activeDay != null && isSameLocalCalendarDay(activeDay, cellDate),
      isToday: isSameLocalCalendarDay(today, cellDate),
      useMetricUnits: useMetricUnits,
      highContrast: highContrast,
      currentLang: currentLang,
      onTap: () => onDaySelected(cellDate),
    );
  }

  List<TableRow> _buildWeekRows({
    required int year,
    required int month,
    required DateTime today,
    required Map<int, HistoryCalendarDaySummary> dayIndex,
    required bool highContrast,
  }) {
    final firstOfMonth = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final leadingEmpty = firstOfMonth.weekday - DateTime.monday;
    final rowCount = ((leadingEmpty + daysInMonth) / 7).ceil();
    return [
      for (var row = 0; row < rowCount; row++)
        TableRow(
          children: [
            for (var col = 0; col < 7; col++)
              _buildDaySlot(
                dayNumber: row * 7 + col - leadingEmpty + 1,
                daysInMonth: daysInMonth,
                year: year,
                month: month,
                today: today,
                dayIndex: dayIndex,
                highContrast: highContrast,
              ),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final year = displayedMonth.year;
    final month = displayedMonth.month;
    final dayIndex = _indexMonthDays(year, month);

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCardLarge,
      padding: const EdgeInsets.fromLTRB(
        KineticTokens.spaceXS,
        KineticTokens.spaceXS,
        KineticTokens.spaceXS,
        KineticTokens.spaceSM,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          HistoryMonthCalendarHeader(
            year: year,
            month: month,
            currentLang: currentLang,
            platform: platform,
            onMonthChanged: onMonthChanged,
            onTodayTap: onTodayTap,
          ),
          const SizedBox(height: KineticTokens.spaceXXS),
          const KineticHairline(),
          const SizedBox(height: KineticTokens.spaceXS),
          Table(
            defaultColumnWidth: const FlexColumnWidth(),
            children: [
              _buildWeekdayHeaderRow(colors, platform),
              ..._buildWeekRows(
                year: year,
                month: month,
                today: DateTime.now(),
                dayIndex: dayIndex,
                highContrast: highContrast,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
