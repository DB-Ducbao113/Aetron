import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/home_weekly_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_core_metrics_row.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_hero_header.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_values.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_week_strip.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'streak_tier_values.dart'
    show
        StreakTierSpec,
        calculateNextStreakTarget,
        getStreakTierInfo,
        resolveStreakTierSpec;

class KineticStreakDetailsSheet extends ConsumerWidget {
  final StreakData streak;
  final bool syncWithProvider;

  const KineticStreakDetailsSheet({
    super.key,
    required this.streak,
    this.syncWithProvider = false,
  });

  String _ctaLabel({
    required int days,
    required bool isTodayCompleted,
    required bool isVi,
  }) {
    if (days == 0) {
      return isVi ? 'Bắt đầu buổi tập đầu tiên' : 'Start a workout';
    }
    if (isTodayCompleted) {
      return isVi ? 'Tiếp tục tập luyện' : 'Continue workout';
    }
    return isVi ? 'Bắt đầu tập để giữ chuỗi' : 'Start workout';
  }

  Widget _buildHeader(
    BuildContext context, {
    required KineticColors colors,
    required AppLanguage currentLang,
    required StreakTierSpec tier,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: KineticTokens.spaceSM),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 42,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.glassInnerTint(
                  context,
                  tier.textColor,
                  opaqueFallback: tier.textColor.withValues(alpha: 0.14),
                ),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: BladeIcon(
                  BladeIconName.flame,
                  color: tier.textColor,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: KineticTokens.spaceSM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    AppTranslations.get('aetron_streak', currentLang),
                    style: KineticTypography.headlineSmall.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.25,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  tier.title,
                  style: KineticTypography.caption.copyWith(
                    color: tier.isDormant
                        ? colors.textMutedOnGlass
                        : tier.textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReminder(KineticColors colors, StreakTierSpec tier, bool isVi) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: BladeIcon(BladeIconName.bolt, size: 15, color: tier.textColor),
        ),
        const SizedBox(width: KineticTokens.spaceXS),
        Expanded(
          child: Text(
            isVi
                ? 'Tập luyện ít nhất 1 buổi/ngày để duy trì chuỗi và bảo vệ phong độ của bạn.'
                : 'Record at least 1 workout daily to sustain your streak and momentum.',
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final activeDates = ref.watch(homeStreakActiveDatesProvider).dates;
    final (days, rawLongest) = syncWithProvider
        ? ref.watch(
            streakProvider.select(
              (data) => (data.currentStreak, data.longestStreak),
            ),
          )
        : (streak.currentStreak, streak.longestStreak);
    final longestDays = math.max(rawLongest, days);
    final targetDays = calculateNextStreakTarget(days);
    final today = DateTimeHelper.localDateOnly(DateTime.now());
    final isTodayCompleted = activeDates.contains(today);
    final tier = resolveStreakTierSpec(days, isVi, colors);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final hPad = screenWidth < 360 ? KineticTokens.spaceSM : KineticTokens.page;

    return KineticGlassBottomSheet(
      floating: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      showHandle: true,
      showCloseButton: true,
      padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 18),
      maxHeightFactor: KineticTokens.modalFullHeightOpaqueThreshold,
      child: Builder(
        builder: (sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(
              sheetContext,
              colors: colors,
              currentLang: currentLang,
              tier: tier,
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.zero,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StreakHeroHeader(
                      days: days,
                      longestDays: longestDays,
                      tier: tier,
                      isTodayCompleted: isTodayCompleted,
                      isVi: isVi,
                    ),
                    const SizedBox(height: KineticTokens.spaceSM),
                    StreakWeekStrip.detailed(
                      today: today,
                      activeDates: activeDates,
                      tier: tier,
                      isVi: isVi,
                    ),
                    const SizedBox(height: KineticTokens.spaceSM),
                    StreakCoreMetricsRow(
                      days: days,
                      longestDays: longestDays,
                      targetDays: targetDays,
                      tier: tier,
                      isVi: isVi,
                    ),
                    if (days > 0) ...[
                      const SizedBox(height: KineticTokens.spaceMD),
                      _buildReminder(colors, tier, isVi),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            KineticButton(
              label: _ctaLabel(
                days: days,
                isTodayCompleted: isTodayCompleted,
                isVi: isVi,
              ),
              icon: BladeIcon.iconDataFor(BladeIconName.play),
              preferNativeGlass: false,
              height: 50,
              onPressed: () {
                ref.read(mainTabControllerProvider.notifier).state =
                    activityTabIndex;
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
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
