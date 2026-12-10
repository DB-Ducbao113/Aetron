import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievement_badge_item.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievement_detail_sheet.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_records_sliver.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class AchievementBadgeGridSliver extends StatelessWidget {
  const AchievementBadgeGridSliver({
    super.key,
    required this.badges,
    required this.currentLang,
    required this.useMetricUnits,
    required this.contentWidth,
    required this.horizontalPadding,
    required this.metrics,
  });

  final List<AchievementBadge> badges;
  final AppLanguage currentLang;
  final bool useMetricUnits;
  final double contentWidth;
  final double horizontalPadding;
  final KineticLayoutMetrics metrics;

  int _resolveColumnCount(double width, double textScale) {
    if (width < 340 && textScale >= 1.6) {
      return 1;
    }
    if (width < 520) {
      return 2;
    }
    if (width < 720) {
      return 3;
    }
    if (width < 1024) {
      return 4;
    }
    return 5;
  }

  double _resolveMainAxisExtent(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context).scale(14.0);
    final extra = scaled.isFinite ? (scaled - 14.0).clamp(0.0, 36.0) : 0.0;
    return 146.0 + extra * 3.8;
  }

  Widget _buildTile(BuildContext context, AchievementBadge badge) {
    final tag = badgeHeroTag('grid', badge.id);
    return AchievementBadgeItem(
      badge: badge,
      currentLang: currentLang,
      useMetricUnits: useMetricUnits,
      heroTag: tag,
      onTap: () => AchievementDetailSheet.show(
        context,
        badge: badge,
        currentLang: currentLang,
        useMetricUnits: useMetricUnits,
        heroTag: tag,
      ),
    );
  }

  Widget _buildPairGroup(BuildContext context, int startIndex) {
    final first = startIndex < badges.length
        ? _buildTile(context, badges[startIndex])
        : const SizedBox.shrink();
    final second = startIndex + 1 < badges.length
        ? _buildTile(context, badges[startIndex + 1])
        : const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: first),
        const SizedBox(width: KineticTokens.spaceSM),
        Expanded(child: second),
      ],
    );
  }

  Widget _buildHingeAwareSliver(BuildContext context, double rowExtent) {
    final (leftWidth, gap) = resolveAchievementCreaseSplit(
      context: context,
      metrics: metrics,
      contentWidth: contentWidth,
      horizontalPadding: horizontalPadding,
    );
    final rowCount = (badges.length + 3) ~/ 4;

    return SliverList.separated(
      itemCount: rowCount,
      separatorBuilder: (_, _) => const SizedBox(height: KineticTokens.spaceSM),
      itemBuilder: (context, rowIndex) {
        final base = rowIndex * 4;
        return SizedBox(
          height: rowExtent,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: leftWidth, child: _buildPairGroup(context, base)),
              SizedBox(width: gap),
              Expanded(child: _buildPairGroup(context, base + 2)),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawScale = MediaQuery.textScalerOf(context).scale(1.0);
    final textScale = rawScale.isFinite ? rawScale : 1.0;
    final safeWidth = contentWidth.isFinite && contentWidth > 0
        ? contentWidth
        : 360.0;
    final columns = _resolveColumnCount(safeWidth, textScale);
    final rowExtent = _resolveMainAxisExtent(context);
    final honorCrease =
        !metrics.isTabletop &&
        columns == 4 &&
        (metrics.hasHinge ||
            metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer);
    if (honorCrease) {
      return _buildHingeAwareSliver(context, rowExtent);
    }

    return SliverGrid.builder(
      itemCount: badges.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: KineticTokens.spaceSM,
        mainAxisSpacing: KineticTokens.spaceSM,
        mainAxisExtent: rowExtent,
      ),
      itemBuilder: (context, index) => _buildTile(context, badges[index]),
    );
  }
}
