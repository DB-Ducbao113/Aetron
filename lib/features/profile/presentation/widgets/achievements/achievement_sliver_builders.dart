import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_badge_grid_sliver.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_pill_segmented.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_records_sliver.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_category_filter_tabs.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

Widget buildAchievementOverviewSliver({
  required AppLanguage currentLang,
  required double hPad,
  double topPadding = KineticTokens.spaceXS,
  required double contentWidth,
  required KineticLayoutMetrics metrics,
  required Widget progressCard,
  required Widget? spotlight,
  required bool showRecords,
  required ValueChanged<bool> onShowRecordsChanged,
}) {
  final isVi = currentLang == AppLanguage.vi;
  return SliverPadding(
    padding: EdgeInsets.fromLTRB(hPad, topPadding, hPad, KineticTokens.spaceMD),
    sliver: SliverList.list(
      children: [
        AchievementOverviewRow(
          metrics: metrics,
          contentWidth: contentWidth,
          horizontalPadding: hPad,
          progressCard: progressCard,
          spotlight: showRecords ? null : spotlight,
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        AchievementPillSegmented(
          key: const ValueKey('achievement-view'),
          semanticLabel: isVi ? 'Chế độ hiển thị' : 'View mode',
          labels: [isVi ? 'Huy hiệu' : 'Badges', isVi ? 'Kỷ lục' : 'Records'],
          selectedIndex: showRecords ? 1 : 0,
          onChanged: (index) => onShowRecordsChanged(index == 1),
        ),
      ],
    ),
  );
}

List<Widget> buildAchievementBadgeSlivers({
  required AppLanguage currentLang,
  required bool useMetricUnits,
  required BadgeCategory selectedCategory,
  required List<AchievementBadge> allBadges,
  required Widget? spotlight,
  required bool splitOverview,
  required double hPad,
  required double bottomSpace,
  required double contentWidth,
  required KineticLayoutMetrics metrics,
  required ValueChanged<BadgeCategory> onSelectCategory,
}) {
  final filtered = selectedCategory == BadgeCategory.all
      ? allBadges
      : allBadges.where((b) => b.category == selectedCategory).toList();
  return [
    SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: hPad),
      sliver: SliverList.list(
        children: [
          if (spotlight != null && !splitOverview) ...[
            spotlight,
            const SizedBox(height: KineticTokens.spaceMD),
          ],
          KineticCategoryFilterTabs(
            selectedCategory: selectedCategory,
            currentLang: currentLang,
            onSelectCategory: onSelectCategory,
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          AchievementBadgeSectionHeader(
            selectedCategory: selectedCategory,
            currentLang: currentLang,
            filteredBadges: filtered,
          ),
          const SizedBox(height: KineticTokens.spaceSM),
        ],
      ),
    ),
    SliverPadding(
      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, bottomSpace),
      sliver: AchievementBadgeGridSliver(
        badges: filtered,
        currentLang: currentLang,
        useMetricUnits: useMetricUnits,
        contentWidth: contentWidth,
        horizontalPadding: hPad,
        metrics: metrics,
      ),
    ),
  ];
}
