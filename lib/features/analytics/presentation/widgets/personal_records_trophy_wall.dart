import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/trophy_card_item.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/trophy_detail_sheet.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/trophy_display_formatter.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/trophy_sport_filter_strip.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class PersonalRecordsTrophyWall extends StatelessWidget {
  const PersonalRecordsTrophyWall({
    super.key,
    required this.records,
    required this.useMetricUnits,
    required this.currentLang,
    this.activityType,
    this.selectedSport = 'all',
    this.onSportChanged,
    this.workoutSportById,
  });

  final DetailedPersonalRecords records;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final String? activityType;
  final String selectedSport;
  final ValueChanged<String>? onSportChanged;
  final Map<String, String>? workoutSportById;

  List<SingleRecordItem> _visibleRecords(String? scopedActivity) {
    if (scopedActivity == null || scopedActivity == 'running') {
      return records.allRecords;
    }
    return [
      records.longestDistance,
      records.fastestPace,
      records.maxCalories,
      records.longestDuration,
    ];
  }

  int _resolveColumns(double width, double textScale) {
    if (width < 340 && textScale >= 1.6) {
      return 1;
    }
    if (width >= 840) {
      return 4;
    }
    return 2;
  }

  Widget _buildHeader(
    KineticColors colors,
    TargetPlatform platform,
    bool isVi,
    int unlockedCount,
    int totalCount,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primaryTint,
                    ),
                    child: Center(
                      child: BladeIcon(
                        BladeIconName.trophy,
                        color: colors.primary,
                        size: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: KineticTokens.spaceXS),
                  Flexible(
                    child: Text(
                      isVi ? 'Kỷ lục cá nhân' : 'Personal Bests',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.sectionTitleOf(colors),
                    ),
                  ),
                ],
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
              color: colors.primaryTint,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            ),
            child: Text(
              '$unlockedCount / $totalCount',
              style: KineticTypography.tabular(
                KineticTypography.unitLabel.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.primary,
                  letterSpacing: 0.4,
                ),
                platform: platform,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridRows({
    required BuildContext context,
    required List<SingleRecordItem> items,
    required int columns,
    required String? scopedActivity,
    required bool showSportTag,
  }) {
    final rows = <Widget>[];
    for (var start = 0; start < items.length; start += columns) {
      if (start > 0) {
        rows.add(const SizedBox(height: KineticTokens.spaceXS));
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var col = 0; col < columns; col++) ...[
                if (col > 0) const SizedBox(width: KineticTokens.spaceXS),
                Expanded(
                  child: start + col < items.length
                      ? _buildTile(
                          context,
                          items[start + col],
                          scopedActivity,
                          showSportTag,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _buildTile(
    BuildContext context,
    SingleRecordItem record,
    String? scopedActivity,
    bool showSportTag,
  ) {
    final effectiveSport = resolveEffectiveRecordSport(
      record: record,
      activityType: scopedActivity,
      workoutSportById: workoutSportById,
    );
    return TrophyCardItem(
      record: record,
      useMetricUnits: useMetricUnits,
      currentLang: currentLang,
      effectiveSport: effectiveSport,
      showSportTag: showSportTag,
      onTap: () => showTrophyDetailSheet(
        context: context,
        record: record,
        useMetricUnits: useMetricUnits,
        currentLang: currentLang,
        effectiveSport: effectiveSport,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isVi = currentLang == AppLanguage.vi;
    final scopedActivity =
        activityType ?? (selectedSport == 'all' ? null : selectedSport);
    final items = _visibleRecords(scopedActivity);
    final unlockedCount = items.where((item) => item.isUnlocked).length;
    final baseFont = KineticTypography.caption.fontSize ?? 11.0;
    final textScale =
        MediaQuery.textScalerOf(context).scale(baseFont) / baseFont;
    final sportCallback = onSportChanged;

    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.all(KineticTokens.spaceSM),
      borderRadius: KineticTokens.radiusCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(colors, platform, isVi, unlockedCount, items.length),
          if (sportCallback != null) ...[
            const SizedBox(height: KineticTokens.spaceXXS),
            TrophySportFilterStrip(
              selectedSport: selectedSport,
              isVi: isVi,
              onChanged: sportCallback,
            ),
            const SizedBox(height: KineticTokens.spaceXXS),
          ] else
            const SizedBox(height: KineticTokens.spaceSM),
          LayoutBuilder(
            builder: (context, constraints) => _buildGridRows(
              context: context,
              items: items,
              columns: _resolveColumns(constraints.maxWidth, textScale),
              scopedActivity: scopedActivity,
              showSportTag: scopedActivity == null && workoutSportById != null,
            ),
          ),
        ],
      ),
    );
  }
}
