import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/current_date_provider.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/home_weekly_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_month_calendar.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_values.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'streak_tier_values.dart'
    show
        StreakTierSpec,
        calculateNextStreakTarget,
        getStreakTierInfo,
        resolveStreakTierSpec;

class KineticStreakDetailsSheet extends ConsumerStatefulWidget {
  const KineticStreakDetailsSheet({
    super.key,
    required this.streak,
    this.syncWithProvider = false,
  });

  final StreakData streak;
  final bool syncWithProvider;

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
    final now = ref.read(calendarNowProvider)();
    _month = DateTime(now.year, now.month);
  }

  void _stepMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  String _ctaLabel({
    required bool completedToday,
    required bool isVi,
  }) {
    if (completedToday) {
      return isVi ? 'Tiếp tục tập luyện' : 'Continue workout';
    }
    return isVi ? 'Bắt đầu tập để giữ chuỗi' : 'Start workout for streak';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final language = ref.watch(appLanguageProvider);
    final isVi = language == AppLanguage.vi;
    final activeDates = ref.watch(homeStreakActiveDatesProvider).dates;
    final (days, rawLongest) = widget.syncWithProvider
        ? ref.watch(
            streakProvider.select(
              (data) => (data.currentStreak, data.longestStreak),
            ),
          )
        : (widget.streak.currentStreak, widget.streak.longestStreak);
    final longest = math.max(rawLongest, days);
    final today = DateTimeHelper.localDateOnly(
      ref.watch(calendarNowProvider)(),
    );
    final completedToday = activeDates.contains(today);
    final tier = resolveStreakTierSpec(days, isVi, colors);

    return KineticGlassBottomSheet(
      floating: true,
      showHandle: false,
      padding: EdgeInsets.zero,
      maxHeightFactor: 0.92,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader(context, colors: colors, isVi: isVi),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                children: [
                  _buildHero(
                    colors: colors,
                    days: days,
                    tier: tier,
                    isVi: isVi,
                  ),
                  const SizedBox(height: 24),
                  _buildMonthBar(colors: colors, isVi: isVi),
                  const SizedBox(height: 8),
                  StreakMonthCalendar(
                    month: _month,
                    today: today,
                    dates: activeDates,
                    isVi: isVi,
                  ),
                  const SizedBox(height: 20),
                  Divider(color: colors.borderStrong),
                  const SizedBox(height: 12),
                  _buildStatsRow(
                    context,
                    days: days,
                    longest: longest,
                    isVi: isVi,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    isVi
                        ? 'Tập luyện ít nhất 1 buổi/ngày để duy trì chuỗi và bảo vệ ngọn lửa của bạn.'
                        : 'Record at least 1 workout daily to sustain your streak and keep your flame alive.',
                    style: KineticTypography.bodySmall.copyWith(
                      color: colors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  KineticButton(
                    key: const ValueKey('streak-workout-action'),
                    label: _ctaLabel(
                      completedToday: completedToday,
                      isVi: isVi,
                    ),
                    icon: BladeIcon.iconDataFor(BladeIconName.play),
                    preferNativeGlass: false,
                    allowLabelWrap: true,
                    height: 52,
                    onPressed: () {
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

  Widget _buildHeader(
    BuildContext context, {
    required KineticColors colors,
    required bool isVi,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: isVi ? 'Quay lại' : 'Back',
            icon: Icon(Icons.chevron_left, color: colors.textPrimary),
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).pop();
            },
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Aetron Streak',
                textAlign: TextAlign.center,
                style: KineticTypography.headlineSmall.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildHero({
    required KineticColors colors,
    required int days,
    required StreakTierSpec tier,
    required bool isVi,
  }) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '$days',
                style: KineticTypography.metricMega.copyWith(
                  color: colors.textPrimary,
                  fontSize: 72,
                  height: 1,
                ),
              ),
              if (days > 0) ...[
                const SizedBox(width: 8),
                BladeIcon(
                  BladeIconName.flame,
                  size: 28,
                  color: tier.textColor,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isVi ? 'ngày liên tiếp' : 'days streak',
          style: KineticTypography.bodySmall.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthBar({
    required KineticColors colors,
    required bool isVi,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            isVi
                ? 'Tháng ${_month.month}, ${_month.year}'
                : '${_month.month}/${_month.year}',
            style: KineticTypography.headlineSmall.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          tooltip: isVi ? 'Tháng trước' : 'Previous month',
          onPressed: () => _stepMonth(-1),
          icon: Icon(Icons.chevron_left, color: colors.textPrimary),
        ),
        IconButton(
          tooltip: isVi ? 'Tháng sau' : 'Next month',
          onPressed: () => _stepMonth(1),
          icon: Icon(Icons.chevron_right, color: colors.textPrimary),
        ),
      ],
    );
  }

  Widget _buildStatsRow(
    BuildContext context, {
    required int days,
    required int longest,
    required bool isVi,
  }) {
    final stats = [
      _StreakStat(
        label: isVi ? 'Kỷ lục tốt nhất' : 'Best streak',
        value: '$longest ${isVi ? 'ngày' : 'days'}',
      ),
      _StreakStat(
        label: isVi ? 'Mốc tiếp theo' : 'Next target',
        value: '${calculateNextStreakTarget(days)} ${isVi ? 'ngày' : 'days'}',
      ),
    ];
    if (MediaQuery.textScalerOf(context).scale(1) > 1.4) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [stats[0], const SizedBox(height: 12), stats[1]],
      );
    }
    return Row(
      children: [
        Expanded(child: stats[0]),
        Expanded(child: stats[1]),
      ],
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
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: KineticTypography.headlineSmall.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

Future<void> openHomeStreakSheet(BuildContext context, StreakData streak) {
  return showKineticGlassSheet<void>(
    context: context,
    builder: (_) =>
        KineticStreakDetailsSheet(streak: streak, syncWithProvider: true),
  );
}
