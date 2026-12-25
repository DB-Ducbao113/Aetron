import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

/// Shares the current session with nested notice consumers in Summary layouts.
class WorkoutEligibilityScope extends InheritedWidget {
  const WorkoutEligibilityScope({
    super.key,
    required this.workout,
    required this.activityType,
    required this.trackingMode,
    required super.child,
  });

  final WorkoutSession? workout;
  final String activityType;
  final String trackingMode;

  @override
  bool updateShouldNotify(WorkoutEligibilityScope oldWidget) =>
      workout != oldWidget.workout ||
      activityType != oldWidget.activityType ||
      trackingMode != oldWidget.trackingMode;
}

/// High-visibility status banner for workout verification; recorded metrics
/// remain visible in the same view.
class WorkoutEligibilityNotice extends StatelessWidget {
  const WorkoutEligibilityNotice({
    super.key,
    required this.metadata,
    this.recordedDistanceKm,
    this.workout,
    this.currentLang = AppLanguage.en,
    this.conciseSummary = false,
  });

  final Object? metadata;
  final double? recordedDistanceKm;
  final WorkoutSession? workout;
  final AppLanguage currentLang;
  final bool conciseSummary;

  _EligibilityVisualSpec _resolveVisual({
    required WorkoutEligibilityStatus status,
    required KineticColors colors,
    required bool isVi,
    required List<String> reasons,
  }) {
    final redAccent = colors.error;
    final redTitle = colors.dangerText;
    final amberAccent = colors.tertiary;
    final amberTitle = colors.tertiaryText;
    final primaryAccent = colors.primary;

    return switch (status) {
      WorkoutEligibilityStatus.pending => _EligibilityVisualSpec(
        title: isVi ? 'Đang xác minh' : 'Verifying',
        message: isVi
            ? 'Đã lưu buổi tập. Đang kiểm tra để tính thành tích.'
            : 'Workout saved. Checking whether it counts toward your goals.',
        icon: BladeIconName.clock,
        accent: amberAccent,
        titleColor: amberTitle,
      ),
      WorkoutEligibilityStatus.unverified => _EligibilityVisualSpec(
        title: isVi ? 'Chưa xác minh' : 'Not verified',
        message: isVi
            ? 'Đã lưu buổi tập. Chưa thể tính vào mục tiêu hoặc kỷ lục.${_reasonMessage(reasons, isVi: true)}'
            : 'Workout saved. It can’t count toward goals or records yet.${_reasonMessage(reasons, isVi: false)}',
        icon: BladeIconName.shield,
        accent: redAccent,
        titleColor: redTitle,
      ),
      WorkoutEligibilityStatus.invalid => _EligibilityVisualSpec(
        title: isVi ? 'Không tính thành tích' : 'Not counted',
        message: isVi
            ? 'Đã lưu buổi tập. Buổi này không tính vào mục tiêu hoặc kỷ lục.'
            : 'Workout saved. This activity won’t count toward goals or records.',
        icon: BladeIconName.x,
        accent: redAccent,
        titleColor: redTitle,
      ),
      WorkoutEligibilityStatus.valid => _EligibilityVisualSpec(
        title: isVi ? 'Xác minh một phần' : 'Partially verified',
        message: isVi
            ? 'Đã lưu buổi tập. Chỉ số đã xác nhận mới được tính thành tích.'
            : 'Workout saved. Only confirmed measurements count toward goals and records.',
        icon: BladeIconName.check,
        accent: primaryAccent,
        titleColor: primaryAccent,
      ),
      WorkoutEligibilityStatus.legacy => _EligibilityVisualSpec(
        title: '',
        message: '',
        icon: BladeIconName.check,
        accent: primaryAccent,
        titleColor: primaryAccent,
      ),
    };
  }

  String _reasonMessage(List<String> reasons, {required bool isVi}) {
    for (final reason in reasons) {
      final message = switch (reason) {
        'ADAPTIVE_CANONICAL_INVALID' ||
        'aligned_gps_distance_discrepancy' ||
        'accepted_edge_recorded_distance_mismatch' =>
          isVi
              ? 'Số đo đã lưu chưa nhất quán.'
              : 'The saved measurements are inconsistent.',
        'cycling_pedal_evidence_unavailable' =>
          isVi
              ? 'Đạp xe trong nhà cần bằng chứng từ cảm biến bàn đạp.'
              : 'Indoor cycling needs pedal sensor evidence.',
        'measurement_coverage_or_clock_uncertain' ||
        'session_timestamps_unreliable' ||
        'step_interval_timestamps_unreliable' =>
          isVi
              ? 'Chưa xác nhận được thời gian hoặc dữ liệu cảm biến.'
              : 'Sensor timing or coverage could not be confirmed.',
        'insufficient_sustained_gps_movement' =>
          isVi
              ? 'Cần ít nhất 30 giây và 100 m chuyển động có GPS xác nhận.'
              : 'At least 30 seconds and 100 m of GPS-supported movement are required.',
        'sustained_step_activity_not_corroborated' =>
          isVi
              ? 'Cần ít nhất 30 giây chuyển động có dữ liệu bước chân hỗ trợ.'
              : 'At least 30 seconds of step-supported movement are required.',
        'incomplete_raw_gps_evidence' ||
        'incomplete_raw_step_evidence' ||
        'independent_gps_edge_evidence_unavailable' ||
        'platform_step_source_not_supported' ||
        'raw_gps_identity_count_unconfirmed' =>
          isVi
              ? 'Dữ liệu cảm biến còn thiếu hoặc chưa được hỗ trợ.'
              : 'Sensor evidence is missing or unsupported.',
        'outdoor_gps_segments_not_corroborated' ||
        'outdoor_gps_speed_implausible' =>
          isVi
              ? 'Đường GPS chưa đủ dữ liệu chuyển động hợp lệ.'
              : 'The GPS route lacks enough supported movement.',
        _ => null,
      };
      if (message != null) return ' $message';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<WorkoutEligibilityScope>();
    final workout = this.workout ?? scope?.workout;
    final activityType = workout?.activityType ?? scope?.activityType;
    final trackingMode = workout?.mode ?? scope?.trackingMode;
    final status = workout == null
        ? WorkoutEligibility.statusFromMetadata(metadata)
        : WorkoutEligibility.status(workout);
    final effectiveMetadata = workout?.routeMatchMetricsJson ?? metadata;
    final credit = WorkoutEligibility.contractFromMetadata(effectiveMetadata);
    final distanceCredited =
        status == WorkoutEligibilityStatus.valid &&
        (credit?.allows(FitnessCreditMetric.distance) ?? false) &&
        ((workout != null &&
                WorkoutEligibility.countsTowardMetric(
                  workout,
                  FitnessCreditMetric.distance,
                )) ||
            (recordedDistanceKm != null &&
                (credit?.matchesDistanceKm(recordedDistanceKm!) ?? false)));
    final indoorCycling = activityType == 'cycling' && trackingMode == 'indoor';
    final applicable = FitnessCreditMetric.values.where(
      (metric) => switch (metric) {
        FitnessCreditMetric.steps => activityType != 'cycling',
        FitnessCreditMetric.distance ||
        FitnessCreditMetric.personalRecords => !indoorCycling,
        _ => true,
      },
    );
    final grantsAllMetrics = applicable.every(
      (metric) => credit?.allows(metric) ?? false,
    );
    if (status == WorkoutEligibilityStatus.legacy ||
        (status == WorkoutEligibilityStatus.valid && grantsAllMetrics)) {
      return const SizedBox.shrink();
    }

    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final isVi = currentLang == AppLanguage.vi;
    final visual = _resolveVisual(
      status: status,
      colors: colors,
      isVi: isVi,
      reasons: WorkoutEligibility.reasonCodes(effectiveMetadata),
    );

    String formatDistance(double value) {
      final formatted = value.toStringAsFixed(2);
      return isVi ? formatted.replaceAll('.', ',') : formatted;
    }

    final title = conciseSummary && status == WorkoutEligibilityStatus.valid
        ? (isVi ? 'Tính một phần vào mục tiêu' : 'Limited goal credit')
        : visual.title;
    final message = conciseSummary
        ? switch (status) {
            WorkoutEligibilityStatus.pending =>
              isVi
                  ? 'Đang kiểm tra điều kiện tính mục tiêu.'
                  : 'Checking goal eligibility.',
            WorkoutEligibilityStatus.unverified =>
              isVi
                  ? 'Chưa được tính vào mục tiêu hoặc kỷ lục.'
                  : 'Does not count toward goals or records yet.',
            WorkoutEligibilityStatus.invalid =>
              isVi
                  ? 'Không tính vào mục tiêu hoặc kỷ lục.'
                  : 'Does not count toward goals or records.',
            WorkoutEligibilityStatus.valid =>
              isVi
                  ? 'Chỉ số đủ điều kiện mới được tính.'
                  : 'Only eligible measurements count.',
            WorkoutEligibilityStatus.legacy => '',
          }
        : visual.message;

    final fillColor = visual.accent.withValues(
      alpha: highContrast ? 0.22 : (colors.isDark ? 0.16 : 0.10),
    );
    final borderColor = visual.accent.withValues(
      alpha: highContrast ? 0.95 : (colors.isDark ? 0.55 : 0.42),
    );
    final iconBadgeFill = visual.accent.withValues(
      alpha: highContrast ? 0.30 : (colors.isDark ? 0.24 : 0.16),
    );
    final chipFill = colors.isDark
        ? Colors.black.withValues(alpha: 0.28)
        : Colors.white.withValues(alpha: 0.72);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: DecoratedBox(
          key: ValueKey('workout-eligibility-banner-${status.name}'),
          decoration: ShapeDecoration(
            color: fillColor,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
              side: BorderSide(
                color: borderColor,
                width: highContrast ? 1.5 : 1.0,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: visual.accent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: iconBadgeFill,
                        borderRadius: BorderRadius.circular(
                          KineticTokens.radiusSM,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: BladeIcon(
                        visual.icon,
                        size: 16,
                        color: visual.titleColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: KineticTypography.label.copyWith(
                            color: visual.titleColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          message,
                          style: KineticTypography.caption.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                          ),
                        ),
                        if (!conciseSummary && recordedDistanceKm != null) ...[
                          const SizedBox(height: 8),
                          DecoratedBox(
                            decoration: ShapeDecoration(
                              color: chipFill,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(
                                  KineticTokens.radiusSM,
                                ),
                                side: BorderSide(
                                  color: visual.accent.withValues(alpha: 0.25),
                                  width: 0.75,
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              child: Text(
                                '${isVi ? 'Đã ghi' : 'Recorded'}: ${formatDistance(recordedDistanceKm!)} km · '
                                '${isVi ? 'Được tính' : 'Counted'}: ${formatDistance(distanceCredited ? recordedDistanceKm! : 0)} km',
                                style: KineticTypography.caption.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EligibilityVisualSpec {
  const _EligibilityVisualSpec({
    required this.title,
    required this.message,
    required this.icon,
    required this.accent,
    required this.titleColor,
  });

  final String title;
  final String message;
  final BladeIconName icon;
  final Color accent;
  final Color titleColor;
}
