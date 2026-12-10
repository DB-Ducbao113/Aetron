import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_card_formatter.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_date_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class HistoryDetailPreviewEmpty extends StatelessWidget {
  final bool isVi;

  const HistoryDetailPreviewEmpty({super.key, required this.isVi});

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusHero,
      padding: const EdgeInsets.all(KineticTokens.spaceXL),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colors.primaryTint,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: BladeIcon(
                BladeIconName.cal,
                size: 24,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          Text(
            isVi ? 'Chọn một buổi tập' : 'Select a workout',
            style: KineticTypography.headlineSmall.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: KineticTokens.spaceXXS),
          Text(
            isVi
                ? 'Chạm vào một buổi tập trong danh sách để xem nhanh chỉ số.'
                : 'Choose a workout in the list to inspect its summary.',
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class HistoryDetailPreviewHeader extends StatelessWidget {
  final HistoryCardMetrics metrics;
  final DateTime startedAt;
  final AppLanguage currentLang;
  final TargetPlatform platform;

  const HistoryDetailPreviewHeader({
    super.key,
    required this.metrics,
    required this.startedAt,
    required this.currentLang,
    required this.platform,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final dateText = formatHistoryDayKey(startedAt.toLocal(), currentLang);
    final dateLine = '$dateText · ${metrics.timeLabel}';
    return Row(
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: colors.primaryTint,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BladeIcon(
                  metrics.activityIcon,
                  size: 14,
                  color: colors.primary,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      metrics.activityName,
                      maxLines: 1,
                      style: KineticTypography.unitLabel.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: KineticTokens.spaceXS),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                dateLine,
                maxLines: 1,
                style: KineticTypography.tabular(
                  KineticTypography.caption.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  platform: platform,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
