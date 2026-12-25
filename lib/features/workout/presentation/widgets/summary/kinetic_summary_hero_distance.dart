import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_consistency_feedback.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_validity_badge.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticSummaryHeroDistance extends StatefulWidget {
  const KineticSummaryHeroDistance({
    super.key,
    required this.distanceKm,
    this.activityType = '',
    required this.useMetricUnits,
    this.validityFlag = WorkoutValidityFlag.unverified,
    required this.currentLang,
    this.distanceAvailability,
    this.isCoverageMalformed = false,
    this.trackingMode,
    this.headerLabel,
    this.animate = true,
    this.embedded = false,
    this.showValidity = true,
  });

  final double distanceKm;
  final String activityType;
  final bool useMetricUnits;
  final WorkoutValidityFlag validityFlag;
  final AppLanguage currentLang;
  final MetricAvailabilityStatus? distanceAvailability;
  final bool isCoverageMalformed;
  final String? trackingMode;
  final String? headerLabel;
  final bool animate;
  final bool embedded;
  final bool showValidity;

  @override
  State<KineticSummaryHeroDistance> createState() =>
      _KineticSummaryHeroDistanceState();
}

class _KineticSummaryHeroDistanceState extends State<KineticSummaryHeroDistance>
    with TickerProviderStateMixin {
  static final Animatable<double> _scaleTween = Tween<double>(
    begin: 0.96,
    end: 1.0,
  );

  late final AnimationController _countController;
  late final AnimationController _entranceController;
  late final CurvedAnimation _countCurve;
  late final CurvedAnimation _entranceCurve;
  late final Animation<double> _entranceScale;
  bool _motionStarted = false;

  bool get _hasDistance => WorkoutFormatters.canDisplayDistance(
    distanceKm: widget.distanceKm,
    distanceAvailability: widget.distanceAvailability,
    isCoverageMalformed: widget.isCoverageMalformed,
  );

  double get _displayDistance {
    if (!_hasDistance || !widget.distanceKm.isFinite) {
      return 0.0;
    }
    final value = widget.useMetricUnits
        ? widget.distanceKm
        : WorkoutFormatters.kmToMi(widget.distanceKm);
    return value.isFinite ? value : 0.0;
  }

  @override
  void initState() {
    super.initState();
    _countController = AnimationController(
      vsync: this,
      duration: KineticTokens.motionCounter,
    );
    _countCurve = CurvedAnimation(
      parent: _countController,
      curve: KineticTokens.motionCounterCurve,
    );
    _entranceController = AnimationController(
      vsync: this,
      duration: KineticTokens.motionSuccess,
    );
    _entranceCurve = CurvedAnimation(
      parent: _entranceController,
      curve: KineticTokens.motionSuccessCurve,
    );
    _entranceScale = _entranceCurve.drive(_scaleTween);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_motionStarted) {
      return;
    }
    _motionStarted = true;
    if (!widget.animate || NativeLiquidGlass.reduceMotionOf(context)) {
      _countController.value = 1.0;
      _entranceController.value = 1.0;
      return;
    }
    _countController.forward();
    _entranceController.forward();
  }

  @override
  void didUpdateWidget(covariant KineticSummaryHeroDistance oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bothNaN = oldWidget.distanceKm.isNaN && widget.distanceKm.isNaN;
    final distanceChanged =
        !bothNaN && oldWidget.distanceKm != widget.distanceKm;
    final changed =
        distanceChanged ||
        oldWidget.useMetricUnits != widget.useMetricUnits ||
        oldWidget.distanceAvailability != widget.distanceAvailability ||
        oldWidget.isCoverageMalformed != widget.isCoverageMalformed;
    if (!changed) {
      return;
    }
    if (!_hasDistance ||
        !widget.animate ||
        NativeLiquidGlass.reduceMotionOf(context)) {
      _countController.value = 1.0;
      return;
    }
    _countController.forward(from: 0);
  }

  @override
  void dispose() {
    _countCurve.dispose();
    _entranceCurve.dispose();
    _countController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  String _resolveHeading(bool isVi) {
    final custom = widget.headerLabel;
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }
    if (isVi) {
      return _hasDistance ? 'Hoàn thành xuất sắc' : 'Đã lưu buổi tập';
    }
    return _hasDistance ? 'Session complete' : 'Session saved';
  }

  String _resolveUnavailableReason(bool isVi) {
    if (widget.trackingMode?.trim().toLowerCase() == 'indoor') {
      return isVi
          ? 'Buổi tập trong nhà không dùng GPS'
          : 'Indoor session without GPS';
    }
    return AppTranslations.get('metric_unavailable', widget.currentLang);
  }

  Widget _buildDistanceValue(KineticColors colors, TargetPlatform platform) {
    final distanceUnit = widget.useMetricUnits ? 'KM' : 'MI';
    final megaStyle = KineticTypography.tabular(
      KineticTypography.metricMega.copyWith(color: colors.textPrimary),
      platform: platform,
    );
    final unitStyle = KineticTypography.tabular(
      KineticTypography.metricUnit.copyWith(color: colors.textSecondary),
      platform: platform,
    );
    return Semantics(
      label: _hasDistance
          ? '${_displayDistance.toStringAsFixed(2)} $distanceUnit'
          : missingMetricSemanticsLabel(widget.currentLang),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            AnimatedBuilder(
              animation: _countCurve,
              builder: (context, _) {
                final animated = _displayDistance * _countCurve.value;
                final text = _hasDistance && animated.isFinite
                    ? animated.toStringAsFixed(2)
                    : kMissingMetricSymbol;
                return Text(text, style: megaStyle);
              },
            ),
            if (_hasDistance) ...[
              const SizedBox(width: 8),
              Text(distanceUnit, style: unitStyle),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final isVi = widget.currentLang == AppLanguage.vi;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _resolveHeading(isVi),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.label.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (widget.showValidity)
              KineticValidityBadge(
                validityFlag: widget.validityFlag,
                currentLang: widget.currentLang,
                highContrast: highContrast,
              ),
          ],
        ),
        if (widget.showValidity &&
            widget.validityFlag != WorkoutValidityFlag.verified) ...[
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
        ],
        const SizedBox(height: 14),
        _buildDistanceValue(colors, platform),
        if (!_hasDistance) ...[
          const SizedBox(height: 4),
          Text(
            _resolveUnavailableReason(isVi),
            style: KineticTypography.caption.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ],
    );
    return ScaleTransition(
      scale: _entranceScale,
      child: widget.embedded
          ? Padding(padding: const EdgeInsets.all(18), child: content)
          : KineticCard(
              useLiquidGlass: false,
              borderRadius: KineticTokens.radiusCardLarge,
              padding: const EdgeInsets.all(18),
              child: content,
            ),
    );
  }
}
