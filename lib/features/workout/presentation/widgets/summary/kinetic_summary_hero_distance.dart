import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_consistency_feedback.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';

class KineticSummaryHeroDistance extends StatefulWidget {
  final double distanceKm;
  final String activityType;
  final bool useMetricUnits;
  final WorkoutValidityFlag validityFlag;
  final AppLanguage currentLang;
  final MetricAvailabilityStatus? distanceAvailability;
  final bool isCoverageMalformed;

  const KineticSummaryHeroDistance({
    super.key,
    required this.distanceKm,
    required this.activityType,
    required this.useMetricUnits,
    this.validityFlag = WorkoutValidityFlag.unverified,
    required this.currentLang,
    this.distanceAvailability,
    this.isCoverageMalformed = false,
  });

  @override
  State<KineticSummaryHeroDistance> createState() =>
      _KineticSummaryHeroDistanceState();
}

class _KineticSummaryHeroDistanceState extends State<KineticSummaryHeroDistance>
    with TickerProviderStateMixin {
  late final AnimationController _countController;
  late final AnimationController _entranceController;
  late final Animation<double> _count;
  late final Animation<double> _entranceScale;
  bool _motionStarted = false;

  double get _displayDistance => widget.useMetricUnits
      ? widget.distanceKm
      : WorkoutFormatters.kmToMi(widget.distanceKm);

  bool get _hasDistance => WorkoutFormatters.canDisplayDistance(
    distanceKm: widget.distanceKm,
    distanceAvailability: widget.distanceAvailability,
    isCoverageMalformed: widget.isCoverageMalformed,
  );

  @override
  void initState() {
    super.initState();
    // Controllers are created once here — never in build().
    _countController = AnimationController(
      vsync: this,
      duration: KineticTokens.motionCounter,
    );
    _count = CurvedAnimation(
      parent: _countController,
      curve: KineticTokens.motionCounterCurve,
    );
    _entranceController = AnimationController(
      vsync: this,
      duration: KineticTokens.motionSuccess,
    );
    _entranceScale = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: KineticTokens.motionSuccessCurve,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduce Motion is an inherited (MediaQuery) dependency —
    // safe to read here, not in initState().
    if (_motionStarted) return;
    _motionStarted = true;
    if (KineticTokens.reduceMotionOf(context)) {
      _countController.value = 1.0;
      _entranceController.value = 1.0;
    } else {
      _countController.forward();
      _entranceController.forward();
    }
  }

  @override
  void didUpdateWidget(covariant KineticSummaryHeroDistance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.distanceKm != widget.distanceKm ||
        oldWidget.useMetricUnits != widget.useMetricUnits ||
        oldWidget.distanceAvailability != widget.distanceAvailability ||
        oldWidget.isCoverageMalformed != widget.isCoverageMalformed) {
      _countController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _countController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final distanceUnit = widget.useMetricUnits ? 'KM' : 'MI';
    final validityText = workoutValidityLabel(
      widget.validityFlag,
      widget.currentLang,
    );
    final validityAccent = switch (widget.validityFlag) {
      WorkoutValidityFlag.verified => colors.primary,
      WorkoutValidityFlag.partial => colors.tertiary,
      WorkoutValidityFlag.unverified => colors.textMuted,
    };

    return ScaleTransition(
      scale: _entranceScale,
      child: KineticCard(
        useLiquidGlass: true,
        borderRadius: 21,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: validityAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.currentLang == AppLanguage.vi
                        ? (_hasDistance
                              ? 'Hoàn thành xuất sắc'
                              : 'Đã lưu buổi tập')
                        : (_hasDistance ? 'Session complete' : 'Session saved'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.unitLabel.copyWith(
                      color: colors.primary,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  key: const ValueKey('summary-hero-validity-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: validityAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(
                      KineticTokens.radiusPill,
                    ),
                    border: Border.all(
                      color: validityAccent.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Text(
                    validityText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.caption.copyWith(
                      color: validityAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              workoutRouteQualityExplanation(
                widget.validityFlag,
                widget.currentLang,
              ),
              style: KineticTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),

            // Big Metric Value — count-up (450ms easeOutCubic)
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                AnimatedBuilder(
                  animation: _count,
                  builder: (context, child) {
                    return Text(
                      _hasDistance
                          ? (_displayDistance * _count.value).toStringAsFixed(2)
                          : '--',
                      style: KineticTypography.metricMega.copyWith(
                        color: colors.textPrimary,
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
                if (_hasDistance)
                  Text(
                    distanceUnit,
                    style: KineticTypography.metricUnit.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
              ],
            ),
            if (!_hasDistance) ...[
              const SizedBox(height: 4),
              Text(
                AppTranslations.get('metric_unavailable', widget.currentLang),
                style: KineticTypography.caption.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
