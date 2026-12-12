import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/personal_records_trophy_wall.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_pill_segmented.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

bool shouldSplitAchievementOverview({
  required KineticLayoutMetrics metrics,
  required double contentWidth,
  required bool hasSpotlight,
}) {
  return hasSpotlight &&
      metrics.isSplitHorizontal &&
      !metrics.isTabletop &&
      contentWidth.isFinite &&
      contentWidth >= 680;
}

(double leftWidth, double gap) resolveAchievementCreaseSplit({
  required BuildContext context,
  required KineticLayoutMetrics metrics,
  required double contentWidth,
  required double horizontalPadding,
}) {
  final safeWidth = contentWidth.isFinite && contentWidth > 0
      ? contentWidth
      : 0.0;
  final rawGap = metrics.creaseGap.isFinite ? metrics.creaseGap : 0.0;
  final gap = rawGap.clamp(0.0, safeWidth).toDouble();
  final rightInset = MediaQuery.viewPaddingOf(context).right;
  final rawOffset =
      metrics.size.width - safeWidth - rightInset - horizontalPadding;
  final leftOffset = rawOffset.isFinite ? math.max(0.0, rawOffset) : 0.0;
  final maxLeft = math.max(0.0, safeWidth - gap);
  final rawPrimary = metrics.primaryPaneExtent - leftOffset;
  final leftWidth = rawPrimary.isFinite
      ? rawPrimary.clamp(0.0, maxLeft).toDouble()
      : 0.0;
  return (leftWidth, gap);
}

class AchievementOverviewRow extends StatelessWidget {
  const AchievementOverviewRow({
    super.key,
    required this.metrics,
    required this.contentWidth,
    required this.horizontalPadding,
    required this.progressCard,
    required this.spotlight,
  });

  final KineticLayoutMetrics metrics;
  final double contentWidth;
  final double horizontalPadding;
  final Widget progressCard;
  final Widget? spotlight;

  @override
  Widget build(BuildContext context) {
    final nextSpotlight = spotlight;
    final split = shouldSplitAchievementOverview(
      metrics: metrics,
      contentWidth: contentWidth,
      hasSpotlight: nextSpotlight != null,
    );
    if (!split || nextSpotlight == null) {
      return progressCard;
    }
    final honorCrease =
        metrics.hasHinge ||
        metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer;
    if (honorCrease) {
      final (leftWidth, gap) = resolveAchievementCreaseSplit(
        context: context,
        metrics: metrics,
        contentWidth: contentWidth,
        horizontalPadding: horizontalPadding,
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: leftWidth, child: progressCard),
          SizedBox(width: gap),
          Expanded(child: nextSpotlight),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: progressCard),
        const SizedBox(width: KineticTokens.spaceMD),
        Expanded(child: nextSpotlight),
      ],
    );
  }
}

class AchievementRecordsSection extends StatelessWidget {
  const AchievementRecordsSection({
    super.key,
    required this.currentLang,
    required this.recordActivity,
    required this.records,
    required this.useMetricUnits,
    required this.onActivityChanged,
  });

  final AppLanguage currentLang;
  final String recordActivity;
  final DetailedPersonalRecords records;
  final bool useMetricUnits;
  final ValueChanged<String> onActivityChanged;

  int _selectedIndex() => switch (recordActivity) {
    'walking' => 1,
    'cycling' => 2,
    _ => 0,
  };

  String _activityForIndex(int index) => switch (index) {
    1 => 'walking',
    2 => 'cycling',
    _ => 'running',
  };

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AchievementPillSegmented(
          key: const ValueKey('achievement-record-activity'),
          semanticLabel: isVi ? 'Môn tập kỷ lục' : 'Record activity',
          labels: [
            isVi ? 'Chạy bộ' : 'Running',
            isVi ? 'Đi bộ' : 'Walking',
            isVi ? 'Đạp xe' : 'Cycling',
          ],
          selectedIndex: _selectedIndex(),
          onChanged: (index) => onActivityChanged(_activityForIndex(index)),
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        PersonalRecordsTrophyWall(
          records: records,
          activityType: recordActivity,
          useMetricUnits: useMetricUnits,
          currentLang: currentLang,
        ),
      ],
    );
  }
}

class AchievementBadgeSectionHeader extends StatelessWidget {
  const AchievementBadgeSectionHeader({
    super.key,
    required this.selectedCategory,
    required this.currentLang,
    required this.filteredBadges,
  });

  final BadgeCategory selectedCategory;
  final AppLanguage currentLang;
  final List<AchievementBadge> filteredBadges;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final allLabel = currentLang == AppLanguage.vi
        ? 'Tất cả huy hiệu'
        : 'All badges';
    final title = selectedCategory == BadgeCategory.all
        ? allLabel
        : selectedCategory.label(currentLang);
    final unlocked = filteredBadges.where((b) => b.isUnlocked).length;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.pageEyebrow.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
        ),
        if (selectedCategory != BadgeCategory.all) ...[
          const SizedBox(width: KineticTokens.spaceXS),
          Text(
            '$unlocked / ${filteredBadges.length}',
            style: KineticTypography.tabular(
              KineticTypography.caption.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.textSecondary,
              ),
              platform: platform,
            ),
          ),
        ],
      ],
    );
  }
}
