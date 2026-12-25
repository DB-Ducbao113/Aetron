import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/trophy_display_formatter.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class TrophyCardItem extends StatelessWidget {
  const TrophyCardItem({
    super.key,
    required this.record,
    required this.useMetricUnits,
    required this.currentLang,
    required this.onTap,
    this.effectiveSport,
    this.showSportTag = false,
  });

  final SingleRecordItem record;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final VoidCallback onTap;
  final String? effectiveSport;
  final bool showSportTag;

  Color _resolveBorderColor(
    KineticColors colors,
    Color accentColor,
    bool highContrast,
  ) {
    if (highContrast) {
      return record.isUnlocked ? accentColor : colors.borderControl;
    }
    return record.isUnlocked
        ? accentColor.withValues(alpha: 0.28)
        : colors.borderSubtle;
  }

  Color _resolveFillColor(KineticColors colors) {
    if (record.isUnlocked) {
      return colors.surface2.withValues(alpha: colors.isDark ? 0.5 : 0.45);
    }
    return colors.surface2.withValues(alpha: colors.isDark ? 0.3 : 0.28);
  }

  String _resolveValueText(bool isVi) {
    if (!record.isUnlocked) {
      return isVi ? 'Chưa mở khóa' : 'Locked';
    }
    return formatTrophyValue(
      record: record,
      useMetricUnits: useMetricUnits,
      effectiveSport: effectiveSport,
    );
  }

  String? _resolveDateText() {
    final achievedAt = record.achievedAt;
    if (!record.isUnlocked || achievedAt == null) {
      return null;
    }
    return formatShortDayMonth(achievedAt);
  }

  String? _resolveSportText(bool isVi) {
    final sport = effectiveSport;
    if (!showSportTag || !record.isUnlocked || sport == null) {
      return null;
    }
    return formatTrophySportLabel(sport, isVi);
  }

  TextStyle _resolveValueStyle(
    KineticColors colors,
    TargetPlatform platform,
    Color accentColor,
  ) {
    if (!record.isUnlocked) {
      return KineticTypography.caption.copyWith(
        fontSize: 11,
        color: colors.textSecondary,
      );
    }
    return KineticTypography.tabular(
      KineticTypography.bodyMedium.copyWith(
        fontWeight: FontWeight.w800,
        color: accentColor,
        height: 1.15,
      ),
      platform: platform,
    );
  }

  Widget _buildTopRow(
    KineticColors colors,
    TargetPlatform platform,
    Color accentColor,
    String? dateText,
  ) {
    final iconName = record.isUnlocked
        ? resolveTrophyIcon(record.id)
        : BladeIconName.lock;
    final iconColor = record.isUnlocked ? accentColor : colors.textSecondary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        BladeIcon(iconName, size: 16, color: iconColor),
        if (dateText != null) ...[
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              dateText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.tabular(
                KineticTypography.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
                platform: platform,
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = analyticsHighContrastOf(context, colors);
    final isVi = currentLang == AppLanguage.vi;
    final title = formatTrophyTitle(
      record: record,
      lang: currentLang,
      effectiveSport: effectiveSport,
    );
    final valueText = _resolveValueText(isVi);
    final dateText = _resolveDateText();
    final sportText = _resolveSportText(isVi);
    final accentColor = resolveTrophyAccent(colors, record.category);
    final spokenParts = <String>[title, valueText, ?sportText, ?dateText];

    return Semantics(
      button: true,
      container: true,
      label: spokenParts.join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            color: _resolveFillColor(colors),
            borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
            border: Border.all(
              color: _resolveBorderColor(colors, accentColor, highContrast),
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildTopRow(colors, platform, accentColor, dateText),
              const SizedBox(height: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: record.isUnlocked
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      valueText,
                      maxLines: 1,
                      style: _resolveValueStyle(colors, platform, accentColor),
                    ),
                  ),
                  if (sportText != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      sportText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.caption.copyWith(
                        fontSize: 11,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
