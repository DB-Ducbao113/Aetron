import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/trophy_display_formatter.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void showTrophyDetailSheet({
  required BuildContext context,
  required SingleRecordItem record,
  required bool useMetricUnits,
  required AppLanguage currentLang,
  String? effectiveSport,
}) {
  HapticFeedback.lightImpact();
  showKineticGlassSheet<void>(
    context: context,
    builder: (_) => _TrophyDetailSheetContent(
      record: record,
      useMetricUnits: useMetricUnits,
      currentLang: currentLang,
      effectiveSport: effectiveSport,
    ),
  );
}

class _TrophyDetailSheetContent extends StatelessWidget {
  const _TrophyDetailSheetContent({
    required this.record,
    required this.useMetricUnits,
    required this.currentLang,
    this.effectiveSport,
  });

  final SingleRecordItem record;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final String? effectiveSport;

  Widget _buildEmblem(BuildContext ctx, KineticColors c, Color a, bool hc) {
    final unlocked = record.isUnlocked;
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: unlocked
            ? a.withValues(alpha: 0.16)
            : c.glassInnerSurface(ctx, subtle: true),
        border: Border.all(
          color: unlocked ? a : c.glassInnerBorder(ctx),
          width: hc ? 1.5 : 1.0,
        ),
      ),
      child: Center(
        child: BladeIcon(
          unlocked ? BladeIconName.trophy : BladeIconName.lock,
          size: 24,
          color: unlocked ? a : c.textSecondary,
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext ctx,
    KineticColors colors,
    Color accent,
    bool highContrast,
    bool isVi,
  ) {
    final title = formatTrophyTitle(
      record: record,
      lang: currentLang,
      effectiveSport: effectiveSport,
    );
    return Row(
      children: [
        _buildEmblem(ctx, colors, accent, highContrast),
        const SizedBox(width: KineticTokens.spaceSM),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: KineticTypography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                formatTrophyStatusLabel(record.isUnlocked, isVi),
                style: KineticTypography.unitLabel.copyWith(
                  color: record.isUnlocked ? accent : colors.textSecondary,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKeyValueRow(
    KineticColors colors,
    String label,
    String value,
    TextStyle valueStyle, {
    required bool stacked,
    bool withDivider = false,
  }) {
    final labelWidget = Text(
      label,
      style: KineticTypography.unitLabel.copyWith(
        color: colors.textSecondary,
        letterSpacing: 0.3,
      ),
    );
    final valueWidget = Text(
      value,
      textAlign: stacked ? TextAlign.start : TextAlign.end,
      style: valueStyle,
    );
    final content = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [labelWidget, const SizedBox(height: 2), valueWidget],
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: labelWidget),
              const SizedBox(width: KineticTokens.spaceSM),
              Flexible(child: valueWidget),
            ],
          );
    if (!withDivider) {
      return content;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: KineticTokens.spaceXS),
          child: KineticHairline(),
        ),
        content,
      ],
    );
  }

  Widget _buildDetailBox(
    KineticColors colors,
    TargetPlatform platform,
    Color accent,
    bool isVi,
    bool stacked,
  ) {
    if (!record.isUnlocked) {
      return Text(
        isVi ? record.unlockHintVi : record.unlockHintEn,
        textAlign: TextAlign.start,
        style: KineticTypography.label.copyWith(
          color: colors.textSecondary,
          height: 1.4,
        ),
      );
    }
    final formattedValue = formatTrophyValue(
      record: record,
      useMetricUnits: useMetricUnits,
      effectiveSport: effectiveSport,
    );
    final peakStyle = KineticTypography.tabular(
      KineticTypography.headlineSmall.copyWith(
        fontWeight: FontWeight.w800,
        color: accent,
      ),
      platform: platform,
    );
    final metaStyle = KineticTypography.tabular(
      KineticTypography.bodySmall.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      platform: platform,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildKeyValueRow(
          colors,
          isVi ? 'Thành tích đỉnh cao' : 'Peak record',
          formattedValue,
          peakStyle,
          stacked: stacked,
        ),
        if (effectiveSport case final sport?)
          _buildKeyValueRow(
            colors,
            isVi ? 'Môn tập' : 'Sport',
            formatTrophySportLabel(sport, isVi),
            metaStyle,
            stacked: stacked,
            withDivider: true,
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
        if (record.achievedAt case final achievedAt?)
          _buildKeyValueRow(
            colors,
            isVi ? 'Ngày xác lập' : 'Date achieved',
            formatFullLocalDate(achievedAt),
            metaStyle,
            stacked: stacked,
            withDivider: true,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = analyticsHighContrastOf(context, colors);
    final isVi = currentLang == AppLanguage.vi;
    final accent = colors.mixWalkText;
    final baseFont = KineticTypography.bodySmall.fontSize ?? 12.0;
    final textScale =
        MediaQuery.textScalerOf(context).scale(baseFont) / baseFont;

    return KineticGlassBottomSheet(
      floating: true,
      showCloseButton: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Builder(
        builder: (sheetContext) => SingleChildScrollView(
          primary: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(sheetContext, colors, accent, highContrast, isVi),
              const SizedBox(height: KineticTokens.spaceMD),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(KineticTokens.spaceMD),
                decoration: BoxDecoration(
                  color: colors.glassInnerSurface(sheetContext, subtle: true),
                  borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
                  border: Border.all(
                    color: highContrast
                        ? colors.borderControl
                        : colors.glassInnerBorder(sheetContext),
                    width: highContrast ? 1.5 : 0.5,
                  ),
                ),
                child: _buildDetailBox(
                  colors,
                  platform,
                  accent,
                  isVi,
                  textScale >= 1.7,
                ),
              ),
              const SizedBox(height: KineticTokens.spaceLG),
              KineticButton(
                label: isVi ? 'Đóng' : 'Close',
                variant: KineticButtonVariant.secondary,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
