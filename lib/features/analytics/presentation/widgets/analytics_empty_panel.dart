import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class AnalyticsEmptyPanel extends StatelessWidget {
  const AnalyticsEmptyPanel({
    super.key,
    required this.period,
    required this.currentLang,
    required this.onStartWorkout,
  });

  final TimePeriod period;
  final AppLanguage currentLang;
  final VoidCallback onStartWorkout;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final label = period.labelFor(isVi);
    final title = isVi
        ? 'Chưa có hoạt động ($label)'
        : 'No workouts in this period ($label)';
    final subtitle = isVi
        ? 'Hãy hoàn thành thêm bài tập trong giai đoạn này để xem biểu đồ phân tích.'
        : 'Complete workouts during this time frame to unlock performance charts.';

    return Semantics(
      container: true,
      child: KineticCard(
        useLiquidGlass: false,
        padding: const EdgeInsets.all(KineticTokens.spaceXL),
        borderRadius: KineticTokens.radiusCard,
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.surface2,
              ),
              child: Center(
                child: BladeIcon(
                  BladeIconName.chart,
                  size: 28,
                  color: colors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: KineticTokens.spaceSM),
            Text(
              title,
              textAlign: TextAlign.center,
              style: KineticTypography.headlineSmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: KineticTypography.bodySmall.copyWith(
                color: colors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: KineticTokens.spaceLG),
            KineticButton(
              label: AppTranslations.get('start_workout', currentLang),
              icon: BladeIcon.iconDataFor(BladeIconName.play),
              onPressed: onStartWorkout,
            ),
          ],
        ),
      ),
    );
  }
}
