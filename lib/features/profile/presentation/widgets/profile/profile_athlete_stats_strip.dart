import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class ProfileAthleteStatsStrip extends StatelessWidget {
  const ProfileAthleteStatsStrip({
    super.key,
    required this.currentStreak,
    required this.memberSince,
    required this.currentLang,
  });

  final int currentStreak;
  final String memberSince;
  final AppLanguage currentLang;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final labelStyle = KineticTypography.unitLabel.copyWith(
      color: colors.textMuted,
      fontSize: 11,
      letterSpacing: 0.4,
    );
    final valueStyle = KineticTypography.metricSmall.copyWith(
      color: colors.textPrimary,
      fontFeatures: KineticTypography.tabularFigures,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const KineticHairline(thickness: 0.5),
        const SizedBox(height: KineticTokens.spaceSM),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: isVi
                    ? '$currentStreak ngày liên tiếp'
                    : '$currentStreak day streak',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BladeIcon(
                          BladeIconName.flame,
                          size: 16,
                          color: colors.tertiaryText,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '$currentStreak',
                            style: valueStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isVi ? 'ngày liên tiếp' : 'day streak',
                      style: labelStyle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: KineticTokens.spaceSM),
            const KineticHairline(
              axis: Axis.vertical,
              thickness: 0.5,
              length: 34,
            ),
            const SizedBox(width: KineticTokens.spaceMD),
            Expanded(
              child: Semantics(
                container: true,
                label:
                    '${AppTranslations.get('member_since', currentLang)}: $memberSince',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      memberSince,
                      style: valueStyle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppTranslations.get('member_since', currentLang),
                      style: labelStyle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
