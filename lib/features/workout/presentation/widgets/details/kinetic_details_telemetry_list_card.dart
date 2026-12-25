import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_row.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_grid.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

typedef _DetailRowSpec = ({
  BladeIconName icon,
  String label,
  String value,
  bool highlighted,
  String? caption,
});

class KineticDetailsTelemetryListCard extends StatefulWidget {
  const KineticDetailsTelemetryListCard({
    super.key,
    required this.workout,
    required this.useMetricUnits,
    required this.currentLang,
    this.initiallyExpanded = false,
    this.heroHeader,
  });

  final WorkoutSession workout;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final bool initiallyExpanded;
  final Widget? heroHeader;

  @override
  State<KineticDetailsTelemetryListCard> createState() =>
      _KineticDetailsTelemetryListCardState();
}

class _KineticDetailsTelemetryListCardState
    extends State<KineticDetailsTelemetryListCard> {
  static final DateFormat _timeFormat = DateFormat('HH:mm:ss');
  static final DateFormat _savedFormat = DateFormat('dd/MM/yyyy HH:mm');

  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  String? _missingCaption(String value, String fallback) =>
      value == kMissingMetricSymbol ? fallback : null;

  List<_DetailRowSpec> _buildDetailRows(
    WorkoutTelemetrySnapshot data,
    bool isVi,
  ) {
    final workout = widget.workout;
    final unavailableNote = AppTranslations.get(
      'metric_unavailable',
      widget.currentLang,
    );
    final rows = <_DetailRowSpec>[
      (
        icon: BladeIconName.units,
        label: isVi ? 'Quãng đường' : 'Distance',
        value: data.formattedDistanceWithUnit,
        highlighted: data.hasDistance,
        caption: _missingCaption(
          data.formattedDistanceWithUnit,
          unavailableNote,
        ),
      ),
      (
        icon: BladeIconName.clock,
        label: isVi ? 'Thời gian' : 'Duration',
        value: data.totalDurationFormatted,
        highlighted: true,
        caption: null,
      ),
    ];
    if (data.supportsSteps) {
      rows.add((
        icon: BladeIconName.bolt,
        label: isVi ? 'Guồng chân' : 'Cadence',
        value: data.cadenceWithUnit,
        highlighted: data.cadenceSpm != null,
        caption: _missingCaption(data.cadenceWithUnit, unavailableNote),
      ));
    }
    if (!data.isCycling) {
      rows.add((
        icon: BladeIconName.run,
        label: isVi ? 'Nhịp độ di chuyển' : 'Moving Pace',
        value: data.movingPaceFormatted,
        highlighted: false,
        caption: _missingCaption(data.movingPaceFormatted, unavailableNote),
      ));
    }
    rows.addAll([
      (
        icon: BladeIconName.play,
        label: isVi ? 'Thời gian di chuyển' : 'Moving Time',
        value: data.movingTimeFormatted,
        highlighted: false,
        caption: _missingCaption(data.movingTimeFormatted, unavailableNote),
      ),
      (
        icon: BladeIconName.pause,
        label: AppTranslations.get('stationary_time', widget.currentLang),
        value: data.stationaryTimeFormatted,
        highlighted: false,
        caption: _missingCaption(data.stationaryTimeFormatted, unavailableNote),
      ),
      (
        icon: BladeIconName.flag,
        label: isVi ? 'Bắt đầu' : 'Started',
        value: _timeFormat.format(workout.startedAt.toLocal()),
        highlighted: false,
        caption: null,
      ),
      (
        icon: BladeIconName.check,
        label: isVi ? 'Kết thúc' : 'Finished',
        value: _timeFormat.format(workout.endedAt.toLocal()),
        highlighted: false,
        caption: null,
      ),
      (
        icon: BladeIconName.cal,
        label: isVi ? 'Đã lưu lúc' : 'Saved at',
        value: _savedFormat.format(workout.createdAt.toLocal()),
        highlighted: false,
        caption: null,
      ),
    ]);
    return rows;
  }

  Widget _buildDisclosureCard(
    BuildContext context,
    WorkoutTelemetrySnapshot data,
    bool isVi,
  ) {
    final colors = context.kinetic;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = reduceMotion ? Duration.zero : KineticTokens.animNormal;
    final title = isVi ? 'Chi tiết ghi nhận' : 'Recording details';
    final rows = _buildDetailRows(data, isVi);

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCardLarge,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _expanded,
            label: title,
            child: KineticPressable(
              onTap: () => setState(() => _expanded = !_expanded),
              haptic: true,
              minHeight: KineticTokens.minTouchTarget,
              borderRadius: BorderRadius.circular(
                KineticTokens.radiusCardLarge,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  BladeIcon(BladeIconName.doc, size: 16, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.sectionTitle.copyWith(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: _expanded ? 0.25 : 0.0,
                    duration: duration,
                    curve: KineticTokens.animCurve,
                    child: BladeIcon(
                      BladeIconName.chevR,
                      size: 16,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: duration,
            curve: KineticTokens.animCurve,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const KineticHairline(),
                        const SizedBox(height: 12),
                        for (var i = 0; i < rows.length; i++) ...[
                          KineticDetailsTelemetryRow(
                            icon: rows[i].icon,
                            label: rows[i].label,
                            value: rows[i].value,
                            isHighlighted: rows[i].highlighted,
                            caption: rows[i].caption,
                            currentLang: widget.currentLang,
                          ),
                          if (i < rows.length - 1)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: KineticHairline(),
                            ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.currentLang == AppLanguage.vi;
    final workout = widget.workout;
    final resolved = WorkoutTelemetryResolver.fromSession(
      workout,
      useMetricUnits: widget.useMetricUnits,
      currentLang: widget.currentLang,
    );
    final safeCalories = workout.caloriesKcal.isFinite
        ? workout.caloriesKcal.round()
        : -1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        KineticSummaryTelemetryGrid(
          heroHeader: widget.heroHeader,
          activityType: workout.activityType,
          durationSeconds: workout.durationSec,
          movingTimeSeconds: workout.movingTimeSec,
          avgSpeedKmh: workout.avgSpeedKmh,
          distanceKm: workout.distanceKm,
          calories: safeCalories,
          steps: workout.steps,
          useMetricUnits: widget.useMetricUnits,
          currentLang: widget.currentLang,
          snapshot: resolved,
        ),
        const SizedBox(height: 12),
        _buildDisclosureCard(context, resolved, isVi),
      ],
    );
  }
}
