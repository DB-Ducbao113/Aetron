import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class StreakMonthCalendar extends StatelessWidget {
  const StreakMonthCalendar({
    super.key,
    required this.month,
    required this.today,
    required this.dates,
    required this.isVi,
  });

  final DateTime month;
  final DateTime today;
  final Set<DateTime> dates;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final first = DateTime(month.year, month.month);
    final offset = first.weekday - 1;
    final count = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((offset + count) / 7).ceil();
    final labels = isVi
        ? const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']
        : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 4.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = math.max(constraints.maxWidth / 7, 44.0 * scale);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cell * 7 > constraints.maxWidth + 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  isVi
                      ? 'Cuộn ngang để xem các ngày'
                      : 'Scroll horizontally to see dates',
                  style: KineticTypography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: cell * 7,
                child: Column(
                  children: [
                    Row(
                      children: [
                        for (final label in labels)
                          SizedBox(
                            width: cell,
                            child: Center(
                              child: Text(
                                label,
                                style: KineticTypography.bodySmall.copyWith(
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (var row = 0; row < rows; row++)
                      Row(
                        children: [
                          for (var column = 0; column < 7; column++)
                            _buildCell(
                              colors: colors,
                              cell: cell,
                              scale: scale,
                              day: row * 7 + column - offset + 1,
                              daysInMonth: count,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCell({
    required KineticColors colors,
    required double cell,
    required double scale,
    required int day,
    required int daysInMonth,
  }) {
    if (day < 1 || day > daysInMonth) {
      return SizedBox(width: cell, height: cell);
    }
    final date = DateTime(month.year, month.month, day);
    final isToday = date == today;
    final completed = dates.contains(date);
    final semanticLabel = isVi
        ? '$day tháng ${month.month}, ${month.year}'
              '${isToday ? ', hôm nay' : ''}'
              '${completed ? ', đã tập' : ''}'
        : '$day/${month.month}/${month.year}'
              '${isToday ? ', today' : ''}'
              '${completed ? ', completed' : ''}';

    return SizedBox(
      width: cell,
      height: cell,
      child: Semantics(
        label: semanticLabel,
        child: ExcludeSemantics(
          child: Center(
            child: Container(
              width: cell - 4,
              height: cell - 4,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: isToday
                    ? Border.all(color: colors.primary, width: 2)
                    : null,
              ),
              child: Container(
                width: cell * 0.72,
                height: cell * 0.72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: completed ? colors.primary : Colors.transparent,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$day',
                      style: TextStyle(
                        height: 1,
                        color: completed
                            ? colors.onPrimary
                            : colors.textPrimary,
                        fontWeight: completed || isToday
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                    if (completed)
                      ColorFiltered(
                        colorFilter: ColorFilter.mode(
                          colors.onPrimary,
                          BlendMode.srcIn,
                        ),
                        child: Image.asset(
                          'assets/brand/AETRON_Mark_Light.png',
                          width: 9 * scale,
                          height: 7 * scale,
                          fit: BoxFit.contain,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
