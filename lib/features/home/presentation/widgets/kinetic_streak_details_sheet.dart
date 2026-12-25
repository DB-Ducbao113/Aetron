import 'dart:math' as math;
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Next streak target calculator
int calculateNextStreakTarget(int days) {
  if (days < 3) return 3;
  if (days < 7) return 7;
  if (days < 14) return 14;
  if (days < 30) return 30;
  if (days < 100) return 100;
  return days + 50;
}

/// Dynamic Streak Tier metadata
(Color, String) getStreakTierInfo(int days, bool isVi, KineticColors colors) {
  if (days == 0) {
    return (colors.textMuted, isVi ? 'Khởi động chuỗi' : 'Dormant Spark');
  }
  if (days < 3) {
    return (
      const Color(0xFFFF9F43),
      isVi ? 'Tia lửa khởi động' : 'Spark Initiator',
    );
  }
  if (days < 7) {
    return (colors.primary, isVi ? 'Ngọn lửa rực cháy' : 'Blaze Runner');
  }
  if (days < 14) {
    return (
      const Color(0xFFFF7A00),
      isVi ? 'Hỏa tiễn bền bỉ' : 'Inferno Streak',
    );
  }
  if (days < 30) {
    return (const Color(0xFFFF3366), isVi ? 'Chiến binh Titan' : 'Titan Flame');
  }
  return (
    const Color(0xFFA855F7),
    isVi ? 'Huyền thoại vũ trụ' : 'Supernova Legend',
  );
}

/// Presentation of the existing credited workout dates and streak totals.
class KineticStreakDetailsSheet extends ConsumerStatefulWidget {
  const KineticStreakDetailsSheet({super.key, required this.streak});

  final StreakData streak;

  @override
  ConsumerState<KineticStreakDetailsSheet> createState() =>
      _KineticStreakDetailsSheetState();
}

class _KineticStreakDetailsSheetState
    extends ConsumerState<KineticStreakDetailsSheet> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final language = ref.watch(appLanguageProvider);
    final isVi = language == AppLanguage.vi;
    final workouts = WorkoutEligibility.credited(
      ref.watch(workoutListProvider).valueOrNull ?? const <WorkoutSession>[],
    );
    final dates = workouts
        .map((workout) => DateTimeHelper.localDateOnly(workout.startedAt))
        .toSet();
    final today = DateTimeHelper.localDateOnly(DateTime.now());
    final completedToday = dates.contains(today);
    final days = widget.streak.currentStreak;
    final longest = math.max(widget.streak.longestStreak, days);

    return KineticGlassBottomSheet(
      floating: true,
      showHandle: false,
      padding: EdgeInsets.zero,
      maxHeightFactor: 0.92,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: isVi ? 'Quay lại' : 'Back',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Text(
                  'Aetron Streak',
                  textAlign: TextAlign.center,
                  style: KineticTypography.headlineSmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$days',
                      style: KineticTypography.metricMega.copyWith(
                        color: colors.textPrimary,
                        fontSize: 72,
                        height: 1,
                      ),
                    ),
                  ),
                  Text(
                    isVi ? 'ngày liên tiếp' : 'days streak',
                    style: KineticTypography.bodySmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isVi
                              ? 'Tháng ${_month.month}, ${_month.year}'
                              : '${_month.month}/${_month.year}',
                          style: KineticTypography.headlineSmall.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: isVi ? 'Tháng trước' : 'Previous month',
                        onPressed: () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month - 1),
                        ),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      IconButton(
                        tooltip: isVi ? 'Tháng sau' : 'Next month',
                        onPressed: () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month + 1),
                        ),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  _StreakCalendar(
                    month: _month,
                    today: today,
                    dates: dates,
                    isVi: isVi,
                  ),
                  const SizedBox(height: 20),
                  Divider(color: colors.borderStrong),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stats = [
                        _StreakStat(
                          label: isVi ? 'Kỷ lục tốt nhất' : 'Best streak',
                          value: '$longest ${isVi ? 'ngày' : 'days'}',
                        ),
                        _StreakStat(
                          label: isVi ? 'Mốc tiếp theo' : 'Next target',
                          value:
                              '${calculateNextStreakTarget(days)} ${isVi ? 'ngày' : 'days'}',
                        ),
                      ];
                      return MediaQuery.textScalerOf(context).scale(1) > 1.4
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                stats[0],
                                const SizedBox(height: 12),
                                stats[1],
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(child: stats[0]),
                                Expanded(child: stats[1]),
                              ],
                            );
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    isVi
                        ? 'Tập luyện ít nhất 1 buổi/ngày để duy trì chuỗi và bảo vệ ngọn lửa của bạn.'
                        : 'Record at least 1 workout daily to sustain your streak and keep your flame alive.',
                    style: KineticTypography.bodySmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    key: const ValueKey('streak-workout-action'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      minimumSize: const Size.fromHeight(52),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    label: Text(
                      completedToday
                          ? (isVi ? 'Tiếp tục tập luyện' : 'Continue workout')
                          : (isVi
                                ? 'Bắt đầu tập để giữ chuỗi'
                                : 'Start workout for streak'),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      ref.read(mainTabControllerProvider.notifier).state =
                          activityTabIndex;
                      Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakStat extends StatelessWidget {
  const _StreakStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: KineticTypography.bodySmall.copyWith(
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: KineticTypography.headlineSmall.copyWith(
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _StreakCalendar extends StatelessWidget {
  const _StreakCalendar({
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
        ? ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']
        : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 4.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = math.max(constraints.maxWidth / 7, 44.0 * scale);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cell * 7 > constraints.maxWidth + 1)
              Text(
                isVi
                    ? 'Cuộn ngang để xem các ngày'
                    : 'Scroll horizontally to see dates',
                style: KineticTypography.bodySmall.copyWith(
                  color: colors.textPrimary,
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
                                  color: colors.textPrimary,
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
                            SizedBox(
                              width: cell,
                              height: cell,
                              child: Builder(
                                builder: (context) {
                                  final day = row * 7 + column - offset + 1;
                                  if (day < 1 || day > count) {
                                    return const SizedBox.shrink();
                                  }
                                  final date = DateTime(
                                    month.year,
                                    month.month,
                                    day,
                                  );
                                  final isToday = date == today;
                                  final completed = dates.contains(date);
                                  final label = isVi
                                      ? '$day tháng ${month.month}, ${month.year}${isToday ? ', hôm nay' : ''}${completed ? ', đã tập' : ''}'
                                      : '$day/${month.month}/${month.year}${isToday ? ', today' : ''}${completed ? ', completed' : ''}';
                                  return Semantics(
                                    label: label,
                                    child: ExcludeSemantics(
                                      child: Center(
                                        child: Container(
                                          width: cell - 4,
                                          height: cell - 4,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: isToday
                                                ? Border.all(
                                                    color: colors.primary,
                                                    width: 2,
                                                  )
                                                : null,
                                          ),
                                          child: Container(
                                            width: cell * .72,
                                            height: cell * .72,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: completed
                                                  ? colors.primary
                                                  : Colors.transparent,
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  '$day',
                                                  style: TextStyle(
                                                    height: 1,
                                                    color: completed
                                                        ? colors.onPrimary
                                                        : colors.textPrimary,
                                                    fontWeight:
                                                        completed || isToday
                                                        ? FontWeight.w700
                                                        : FontWeight.w400,
                                                  ),
                                                ),
                                                if (completed)
                                                  ColorFiltered(
                                                    colorFilter:
                                                        ColorFilter.mode(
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
                                  );
                                },
                              ),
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
}
