import 'package:fitness_exercise_application/features/home/presentation/widgets/detailed_streak_day_capsule.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_day_capsule.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

const List<String> _shortVi = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
const List<String> _shortEn = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const List<String> _mediumEn = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];
const List<String> _fullVi = [
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ Nhật',
];
const List<String> _fullEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

class StreakWeekStrip extends StatelessWidget {
  final bool _isDetailed;
  final bool isVi;
  final Set<int> activeWeekdays;
  final int todayWeekday;
  final VoidCallback? onTap;
  final DateTime? today;
  final Set<DateTime> activeDates;
  final StreakTierSpec? tier;

  const StreakWeekStrip.compact({
    super.key,
    required this.activeWeekdays,
    required this.todayWeekday,
    required this.isVi,
    this.onTap,
  }) : _isDetailed = false,
       today = null,
       activeDates = const <DateTime>{},
       tier = null;

  const StreakWeekStrip.detailed({
    super.key,
    required DateTime this.today,
    required this.activeDates,
    required StreakTierSpec this.tier,
    required this.isVi,
  }) : _isDetailed = true,
       activeWeekdays = const <int>{},
       todayWeekday = 1,
       onTap = null;

  Widget _buildCompact() {
    final labels = isVi ? _shortVi : _shortEn;
    final fullNames = isVi ? _fullVi : _fullEn;
    final row = Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: CompactStreakDayCell(
              label: labels[i],
              fullName: fullNames[i],
              isActive: activeWeekdays.contains(i + 1),
              isToday: todayWeekday == i + 1,
              isFuture: i + 1 > todayWeekday,
              isVi: isVi,
            ),
          ),
      ],
    );
    if (onTap == null) {
      return row;
    }
    final tapLabel = isVi
        ? 'Lịch tập 7 ngày trong tuần, mở chi tiết chuỗi'
        : '7-day weekly activity strip, open streak details';
    return Semantics(
      container: true,
      button: true,
      label: tapLabel,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.72,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
        child: Center(child: row),
      ),
    );
  }

  Widget _buildDetailedHeader(
    BuildContext context,
    KineticColors colors,
    TargetPlatform platform,
    int activeThisWeek,
  ) {
    final countText = '$activeThisWeek/7 ${isVi ? 'ngày' : 'days'}';
    final badgeInk = colors.isDark ? colors.primary : colors.splitFastest;
    final badgeFill = colors.glassInnerTint(
      context,
      colors.primary,
      opaqueFallback: colors.primaryTint,
    );
    return Row(
      children: [
        BladeIcon(BladeIconName.cal, color: colors.textSecondary, size: 15),
        const SizedBox(width: KineticTokens.spaceXXS),
        Expanded(
          child: Text(
            isVi ? 'Tuần này' : 'This week',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.label.copyWith(
              color: colors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.0,
            ),
          ),
        ),
        const SizedBox(width: KineticTokens.spaceXS),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: KineticTokens.spaceXS,
            vertical: KineticTokens.spaceXXS,
          ),
          decoration: BoxDecoration(
            color: badgeFill,
            borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
          ),
          child: Text(
            countText,
            style: KineticTypography.tabular(
              KineticTypography.unitLabel.copyWith(
                color: badgeInk,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
              platform: platform,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailed(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final anchor = today!;
    final startOfWeek = DateTime(
      anchor.year,
      anchor.month,
      anchor.day - (anchor.weekday - 1),
    );
    final weekDates = List<DateTime>.generate(
      7,
      (index) => DateTime(
        startOfWeek.year,
        startOfWeek.month,
        startOfWeek.day + index,
      ),
    );
    final activeCount = weekDates.where(activeDates.contains).length;
    final enLabels = screenWidth < 360 || textScale >= 1.5
        ? _shortEn
        : _mediumEn;
    final labels = isVi ? _shortVi : enLabels;
    final fullNames = isVi ? _fullVi : _fullEn;
    final cardPad = screenWidth < 360
        ? KineticTokens.spaceSM
        : KineticTokens.spaceMD;

    return KineticCard(
      backgroundColor: GlassSurfaceScope.isInsideGlass(context)
          ? colors.glassInnerSurface(context, subtle: true)
          : null,
      borderRadius: KineticTokens.radiusXL,
      padding: EdgeInsets.all(cardPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDetailedHeader(context, colors, platform, activeCount),
          const SizedBox(height: KineticTokens.spaceSM),
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                Expanded(
                  child: DetailedStreakDayCapsule(
                    label: labels[i],
                    fullName: fullNames[i],
                    date: weekDates[i],
                    today: anchor,
                    isActive: activeDates.contains(weekDates[i]),
                    tier: tier!,
                    isVi: isVi,
                  ),
                ),
                if (i < 6) const SizedBox(width: KineticTokens.spaceXXS),
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      _isDetailed ? _buildDetailed(context) : _buildCompact();
}
