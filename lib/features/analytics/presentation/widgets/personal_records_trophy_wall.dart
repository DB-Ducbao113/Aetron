import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PersonalRecordsTrophyWall extends StatelessWidget {
  final DetailedPersonalRecords records;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final String? activityType;

  const PersonalRecordsTrophyWall({
    super.key,
    required this.records,
    required this.useMetricUnits,
    required this.currentLang,
    this.activityType,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final all = activityType == null || activityType == 'running'
        ? records.allRecords
        : [
            records.longestDistance,
            records.fastestPace,
            records.maxCalories,
            records.longestDuration,
          ];
    final unlockedCount = all.where((r) => r.isUnlocked).length;

    return KineticCard(
      useLiquidGlass: true,
      padding: const EdgeInsets.all(KineticTokens.spaceSM),
      borderRadius: 21,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.primaryTint,
                        ),
                        child: Icon(
                          Icons.emoji_events_rounded,
                          color: colors.primary,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: KineticTokens.spaceXS),
                      Flexible(
                        child: Text(
                          currentLang == AppLanguage.vi
                              ? 'Kỷ lục cá nhân'
                              : 'Personal Bests',
                          style: KineticTypography.sectionTitleOf(colors),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: KineticTokens.spaceXS),

                // Unlocked Counter Chip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: KineticTokens.spaceXS,
                    vertical: KineticTokens.spaceXXS,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primaryTint,
                    borderRadius: BorderRadius.circular(
                      KineticTokens.radiusPill,
                    ),
                  ),
                  child: Text(
                    '$unlockedCount / ${all.length}',
                    style: KineticTypography.unitLabel.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: KineticTokens.spaceSM),

          // Two equal-width cards per row, with room for scaled text.
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth =
                  (constraints.maxWidth - KineticTokens.spaceXS) / 2;
              return Column(
                children: [
                  for (var index = 0; index < all.length; index += 2) ...[
                    if (index > 0)
                      const SizedBox(height: KineticTokens.spaceXS),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var offset = 0; offset < 2; offset++) ...[
                            if (offset > 0)
                              const SizedBox(width: KineticTokens.spaceXS),
                            Expanded(
                              child: index + offset < all.length
                                  ? ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight: tileWidth / 1.62,
                                      ),
                                      child: _TrophyCardItem(
                                        record: all[index + offset],
                                        useMetricUnits: useMetricUnits,
                                        currentLang: currentLang,
                                        activityType: activityType,
                                        onTap: () => _showRecordDetailSheet(
                                          context,
                                          all[index + offset],
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _showRecordDetailSheet(BuildContext context, SingleRecordItem record) {
    HapticFeedback.lightImpact();
    final colors = context.kinetic;
    final isUnlocked = record.isUnlocked;
    final isVi = currentLang == AppLanguage.vi;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => KineticGlassBottomSheet(
        floating: true,
        borderRadius: 28,
        borderColor: isUnlocked
            ? colors.tertiary.withValues(alpha: 0.65)
            : null,
        padding: const EdgeInsets.all(KineticTokens.spaceXL),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Emblem
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isUnlocked
                      ? colors.tertiary.withValues(alpha: 0.2)
                      : colors.surface2,
                  border: Border.all(
                    color: isUnlocked ? colors.tertiary : colors.borderSubtle,
                    width: 2,
                  ),
                ),
                child: Icon(
                  isUnlocked
                      ? Icons.emoji_events_rounded
                      : Icons.lock_outline_rounded,
                  size: 32,
                  color: isUnlocked ? colors.tertiary : colors.textSecondary,
                ),
              ),
              const SizedBox(height: KineticTokens.spaceSM),

              Text(
                _recordTitle(record, currentLang, activityType),
                style: KineticTypography.cardTitle.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),

              Text(
                isUnlocked
                    ? (isVi
                          ? 'Kỷ lục cá nhân đã xác lập'
                          : 'Personal best established')
                    : (isVi ? 'Chưa mở khóa' : 'Not yet unlocked'),
                style: KineticTypography.unitLabel.copyWith(
                  fontWeight: FontWeight.w900,
                  color: isUnlocked ? colors.tertiary : colors.textMuted,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: KineticTokens.spaceMD),

              // Detail box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(KineticTokens.spaceMD),
                decoration: BoxDecoration(
                  color: colors.surface2,
                  borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Column(
                  children: [
                    if (isUnlocked) ...[
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: KineticTokens.spaceXS,
                        runSpacing: KineticTokens.spaceXXS,
                        children: [
                          Text(
                            isVi ? 'Thành tích đỉnh cao' : 'Peak record',
                            style: KineticTypography.unitLabel.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          Text(
                            _formatRecordValue(
                              record,
                              useMetricUnits,
                              activityType,
                            ),
                            style: KineticTypography.headlineSmall.copyWith(
                              fontWeight: FontWeight.w900,
                              color: colors.tertiary,
                            ),
                          ),
                        ],
                      ),
                      if (record.isEstimated) ...[
                        const SizedBox(height: KineticTokens.spaceXS),
                        Text(
                          isVi
                              ? 'Ước tính từ tốc độ trung bình của buổi tập.'
                              : 'Estimated from the workout average pace.',
                          style: KineticTypography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                      if (record.achievedAt != null) ...[
                        const SizedBox(height: KineticTokens.spaceXS),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: KineticTokens.spaceXS,
                          runSpacing: KineticTokens.spaceXXS,
                          children: [
                            Text(
                              isVi ? 'Ngày xác lập' : 'Date achieved',
                              style: KineticTypography.unitLabel.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                            Text(
                              '${record.achievedAt!.toLocal().day.toString().padLeft(2, '0')}/${record.achievedAt!.toLocal().month.toString().padLeft(2, '0')}/${record.achievedAt!.toLocal().year}',
                              style: KineticTypography.bodySmall.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ] else ...[
                      Text(
                        isVi ? record.unlockHintVi : record.unlockHintEn,
                        textAlign: TextAlign.center,
                        style: KineticTypography.label.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: KineticTokens.spaceLG),

              KineticButton(
                label: isVi ? 'Đóng' : 'Close',
                icon: Icons.check_circle_outline_rounded,
                variant: KineticButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _recordTitle(
    SingleRecordItem record,
    AppLanguage lang,
    String? activityType,
  ) {
    if (record.id == 'pr_fastest_pace' && activityType == 'cycling') {
      return lang == AppLanguage.vi
          ? 'Tốc độ TB cao nhất'
          : 'Top Average Speed';
    }
    return lang == AppLanguage.vi ? record.titleVi : record.titleEn;
  }

  static String _formatRecordValue(
    SingleRecordItem record,
    bool useMetricUnits,
    String? activityType,
  ) {
    if (record.durationSec != null) {
      final duration = WorkoutFormatters.formatDurationFromSeconds(
        record.durationSec!,
      );
      return record.isEstimated ? '≈ $duration' : duration;
    }
    if (record.id == 'pr_longest_dist' && record.numericValue != null) {
      return WorkoutFormatters.formatDistance(
        record.numericValue!,
        useMetric: useMetricUnits,
        decimals: 1,
      );
    }
    if (record.id == 'pr_fastest_pace' && record.numericValue != null) {
      if (activityType == 'cycling') {
        final speed = useMetricUnits
            ? record.numericValue!
            : WorkoutFormatters.kmToMi(record.numericValue!);
        return '${speed.toStringAsFixed(1)} ${useMetricUnits ? 'km/h' : 'mph'}';
      }
      return WorkoutFormatters.formatPaceFromSpeedKmh(
        record.numericValue!,
        useMetric: useMetricUnits,
      );
    }
    if (record.id == 'pr_max_cal' && record.numericValue != null) {
      return '${record.numericValue!.round()} kcal';
    }
    return '—';
  }
}

class _TrophyCardItem extends StatelessWidget {
  final SingleRecordItem record;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final VoidCallback onTap;
  final String? activityType;

  const _TrophyCardItem({
    required this.record,
    required this.useMetricUnits,
    required this.currentLang,
    required this.onTap,
    this.activityType,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isUnlocked = record.isUnlocked;
    final isVi = currentLang == AppLanguage.vi;
    final title = PersonalRecordsTrophyWall._recordTitle(
      record,
      currentLang,
      activityType,
    );

    final accentColor = switch (record.category) {
      'speed' => colors.primary,
      'distance' => colors.tertiary,
      'energy' => colors.secondary,
      _ => colors.textMuted,
    };

    final icon = switch (record.id) {
      'pr_1k' => Icons.electric_bolt_rounded,
      'pr_5k' => Icons.directions_run_rounded,
      'pr_10k' => Icons.military_tech_rounded,
      'pr_21k' => Icons.emoji_events_rounded,
      'pr_longest_dist' => Icons.explore_rounded,
      'pr_fastest_pace' => Icons.speed_rounded,
      'pr_max_cal' => Icons.local_fire_department_rounded,
      _ => Icons.timer_rounded,
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isUnlocked
                ? colors.surface1
                : colors.surface2.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
            border: Border.all(
              color: isUnlocked
                  ? accentColor.withValues(alpha: 0.38)
                  : colors.borderSubtle,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Top Row: Icon & Date Tag
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    isUnlocked ? icon : Icons.lock_outline_rounded,
                    size: 16,
                    color: isUnlocked ? accentColor : colors.textMuted,
                  ),
                  if (isUnlocked && record.achievedAt != null)
                    Flexible(
                      child: Text(
                        '${record.achievedAt!.toLocal().day.toString().padLeft(2, '0')}/${record.achievedAt!.toLocal().month.toString().padLeft(2, '0')}',
                        textAlign: TextAlign.end,
                        style: KineticTypography.caption.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary.withValues(alpha: 0.8),
                          fontFeatures: KineticTypography.tabularFigures,
                        ),
                      ),
                    ),
                ],
              ),

              // Bottom Block: Title & Value grouped tightly
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isUnlocked
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isUnlocked
                        ? PersonalRecordsTrophyWall._formatRecordValue(
                            record,
                            useMetricUnits,
                            activityType,
                          )
                        : (isVi ? 'Chưa mở khóa' : 'Locked'),
                    style: isUnlocked
                        ? KineticTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                            fontFeatures: KineticTypography.tabularFigures,
                            height: 1.15,
                          )
                        : KineticTypography.caption.copyWith(
                            fontSize: 11,
                            color: colors.textMuted,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
