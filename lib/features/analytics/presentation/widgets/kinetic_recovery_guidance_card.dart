import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _LoadLevel { low, moderate, high }

@immutable
class _LoadPresentation {
  const _LoadPresentation({
    required this.level,
    required this.badgeLabel,
    required this.adviceText,
    required this.icon,
    required this.foreground,
    required this.background,
  });

  final _LoadLevel level;
  final String badgeLabel;
  final String adviceText;
  final BladeIconName icon;
  final Color foreground;
  final Color background;
}

class KineticRecoveryGuidanceCard extends ConsumerWidget {
  const KineticRecoveryGuidanceCard({
    super.key,
    required this.workouts,
    required this.isVi,
    this.period = TimePeriod.week,
    this.embedded = false,
    this.coverageById,
  });

  final List<WorkoutSession> workouts;
  final bool isVi;
  final TimePeriod period;
  final bool embedded;
  final Map<String, CachedWorkoutCoverage>? coverageById;

  _LoadLevel _classifyLoad() {
    final credited = WorkoutEligibility.creditedForMetrics(workouts, [
      FitnessCreditMetric.distance,
      FitnessCreditMetric.workout,
    ]);
    final sessionCount = credited.length;
    final totalKm = credited.fold<double>(
      0.0,
      (sum, item) => sum + (displayableDistanceKm(item, coverageById) ?? 0.0),
    );
    final (highKm, highSessions) = switch (period) {
      TimePeriod.week => (30.0, 5),
      TimePeriod.month => (120.0, 18),
      TimePeriod.year => (1200.0, 180),
    };
    if (totalKm >= highKm || sessionCount >= highSessions) {
      return _LoadLevel.high;
    }
    final (modKm, modSessions) = switch (period) {
      TimePeriod.week => (10.0, 2),
      TimePeriod.month => (40.0, 6),
      TimePeriod.year => (400.0, 60),
    };
    if (totalKm >= modKm || sessionCount >= modSessions) {
      return _LoadLevel.moderate;
    }
    return _LoadLevel.low;
  }

  _LoadPresentation _highLoadSpec(bool isDark) => _LoadPresentation(
    level: _LoadLevel.high,
    badgeLabel: isVi ? 'Mức tải: Cao' : 'Load: High',
    adviceText: isVi
        ? 'Bạn đã hoàn thành cường độ vận động cao trong giai đoạn này. Hãy chú trọng các bài phục hồi chủ động và duy trì giấc ngủ chất lượng để tránh quá tải.'
        : 'High training volume reached for this period. Prioritize active recovery sessions and quality sleep to avoid overtraining.',
    icon: BladeIconName.info,
    foreground: isDark ? const Color(0xFFEFCB82) : const Color(0xFF92400E),
    background: isDark ? const Color(0xFF2D281C) : const Color(0xFFFEF0DA),
  );

  _LoadPresentation _moderateLoadSpec(
    KineticColors colors,
  ) => _LoadPresentation(
    level: _LoadLevel.moderate,
    badgeLabel: isVi ? 'Mức tải: Vừa' : 'Load: Moderate',
    adviceText: isVi
        ? 'Thể lực của bạn đang ở trạng thái ổn định. Bạn có thể duy trì nhịp độ này hoặc xen kẽ một buổi đạp xe biến tốc để tăng sức bền tim mạch.'
        : 'Steady training balance. Maintain this pace or add a cycling interval session to build aerobic fitness.',
    icon: BladeIconName.pulse,
    foreground: colors.isDark ? const Color(0xFF93BFFF) : colors.mixRun,
    background: colors.primaryTint,
  );

  _LoadPresentation _lowLoadSpec(bool isDark) => _LoadPresentation(
    level: _LoadLevel.low,
    badgeLabel: isVi ? 'Mức tải: Nhẹ' : 'Load: Low',
    adviceText: isVi
        ? 'Khối lượng vận động nhẹ nhàng. Bạn hoàn toàn sẵn sàng cho một cữ chạy bộ hoặc đạp xe ngoài trời tiếp theo.'
        : 'Light training load. Your body is well-rested and ready for your next endurance workout.',
    icon: BladeIconName.sun,
    foreground: isDark ? const Color(0xFF4ADE80) : const Color(0xFF166534),
    background: isDark ? const Color(0xFF102A1A) : const Color(0xFFDCFCE7),
  );

  _LoadPresentation _resolvePresentation(KineticColors colors) =>
      switch (_classifyLoad()) {
        _LoadLevel.high => _highLoadSpec(colors.isDark),
        _LoadLevel.moderate => _moderateLoadSpec(colors),
        _LoadLevel.low => _lowLoadSpec(colors.isDark),
      };

  String _resolveCtaLabel(bool isHighLoad) {
    if (isHighLoad) {
      return isVi ? 'Lên lịch đi bộ nhẹ' : 'Start light walk';
    }
    return isVi ? 'Bắt đầu buổi tập' : 'Start workout';
  }

  Widget _buildLoadBadge(bool highContrast, _LoadPresentation spec) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: spec.background,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: highContrast
            ? Border.all(color: spec.foreground, width: 1.5)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(spec.icon, size: 13, color: spec.foreground),
          const SizedBox(width: 5),
          Text(
            spec.badgeLabel,
            style: KineticTypography.unitLabel.copyWith(
              color: spec.foreground,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  void _handleAction(WidgetRef ref, bool isHighLoad) {
    if (isHighLoad) {
      ref.read(selectedActivityTypeProvider.notifier).state = 'walking';
    }
    ref.read(mainTabControllerProvider.notifier).state = activityTabIndex;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final highContrast = analyticsHighContrastOf(context, colors);
    final spec = _resolvePresentation(colors);
    final isHighLoad = spec.level == _LoadLevel.high;
    final ctaIcon = BladeIcon.iconDataFor(
      isHighLoad ? BladeIconName.walk : BladeIconName.play,
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: KineticTokens.spaceXS,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  isVi ? 'Chỉ dẫn hồi phục' : 'Recovery guidance',
                  style: KineticTypography.cardEyebrowOf(
                    colors,
                    color: colors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              _buildLoadBadge(highContrast, spec),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isVi ? 'Ước tính theo quãng đường' : 'Estimated from distance',
          style: KineticTypography.caption.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        Text(
          spec.adviceText,
          style: KineticTypography.bodySmall.copyWith(
            color: colors.textSecondary,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        KineticButton(
          label: _resolveCtaLabel(isHighLoad),
          icon: ctaIcon,
          variant: KineticButtonVariant.tinted,
          isFullWidth: true,
          height: KineticTokens.buttonHeight,
          onPressed: () => _handleAction(ref, isHighLoad),
        ),
      ],
    );

    if (embedded) {
      return body;
    }
    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.all(17),
      borderRadius: KineticTokens.radiusCard,
      child: body,
    );
  }
}
