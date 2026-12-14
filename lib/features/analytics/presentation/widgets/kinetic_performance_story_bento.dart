import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_calculator.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_header_and_table.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_chart_data_table.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_weekday_bar_chart.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticPerformanceStoryBento extends StatefulWidget {
  const KineticPerformanceStoryBento({
    super.key,
    required this.workouts,
    required this.period,
    required this.currentDistanceKm,
    required this.previousDistanceKm,
    required this.useMetricUnits,
    required this.isVi,
    this.showInlineTableToggle = true,
    this.coverageById,
  });

  final List<WorkoutSession> workouts;
  final TimePeriod period;
  final double currentDistanceKm;
  final double previousDistanceKm;
  final bool useMetricUnits;
  final bool isVi;
  final bool showInlineTableToggle;
  final Map<String, CachedWorkoutCoverage>? coverageById;

  @override
  State<KineticPerformanceStoryBento> createState() =>
      _KineticPerformanceStoryBentoState();
}

class _KineticPerformanceStoryBentoState
    extends State<KineticPerformanceStoryBento> {
  int? _selectedDayIndex;
  bool _showTable = false;

  @override
  void didUpdateWidget(covariant KineticPerformanceStoryBento oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period ||
        !listEquals(oldWidget.workouts, widget.workouts)) {
      _selectedDayIndex = null;
    }
  }

  void _toggleDay(int index) {
    setState(() {
      _selectedDayIndex = _selectedDayIndex == index ? null : index;
    });
  }

  void _scrubDay(int index) {
    if (_selectedDayIndex == index) {
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _selectedDayIndex = index);
  }

  void _clearSelection() {
    if (_selectedDayIndex == null) {
      return;
    }
    setState(() => _selectedDayIndex = null);
  }

  Widget? _buildChartToolbar(KineticColors colors, StoryBentoMetrics metrics) {
    final subLabel = metrics.groupingSubLabel;
    if (subLabel == null && !widget.showInlineTableToggle) {
      return null;
    }
    final toggleLabel = _showTable
        ? (widget.isVi ? 'Ẩn bảng' : 'Hide table')
        : (widget.isVi ? 'Bảng' : 'Table');
    return Row(
      children: [
        Expanded(
          child: subLabel == null
              ? const SizedBox.shrink()
              : Text(
                  subLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
        if (widget.showInlineTableToggle) ...[
          const SizedBox(width: KineticTokens.spaceXS),
          KineticTextAction(
            label: toggleLabel,
            leadingIcon: BladeIconName.doc,
            style: KineticTextActionStyle.tinted,
            color: colors.mixRun,
            fontSize: 12,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            onPressed: () => setState(() => _showTable = !_showTable),
          ),
        ],
      ],
    );
  }

  Widget _buildFootnote(
    KineticColors colors,
    TargetPlatform platform,
    StoryBentoMetrics metrics,
  ) {
    final peakDay = metrics.dayNames[metrics.peakDayIndex];
    final summary = metrics.isVi
        ? 'Ngày bùng nổ: $peakDay (${metrics.peakSharePercent}% khối lượng)'
        : 'Peak Day: $peakDay (${metrics.peakSharePercent}% volume)';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.isDark
                      ? const Color(0xFF93BFFF)
                      : colors.mixRun,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.tabular(
                    KineticTypography.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                    platform: platform,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: KineticTokens.spaceXS),
        Text(
          metrics.totalLabel,
          style: KineticTypography.tabular(
            KineticTypography.caption.copyWith(color: colors.textSecondary),
            platform: platform,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = viewportWidth <= 380 ? 12.0 : 17.0;
    final metrics = computeStoryBentoMetrics(
      workouts: widget.workouts,
      period: widget.period,
      currentDistanceKm: widget.currentDistanceKm,
      previousDistanceKm: widget.previousDistanceKm,
      useMetricUnits: widget.useMetricUnits,
      isVi: widget.isVi,
      coverageById: widget.coverageById,
    );
    final toolbar = _buildChartToolbar(colors, metrics);
    final switchDuration = analyticsMotionDuration(
      context,
      KineticTokens.motionTab,
    );

    return KineticCard(
      useLiquidGlass: false,
      padding: EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 17),
      borderRadius: KineticTokens.radiusCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StoryBentoHeaderHero(
            metrics: metrics,
            currentDistanceKm: metrics.safeCurrentDistanceKm,
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          const KineticHairline(),
          if (toolbar != null) ...[
            const SizedBox(height: KineticTokens.spaceXXS),
            toolbar,
            const SizedBox(height: KineticTokens.spaceXXS),
          ] else
            const SizedBox(height: KineticTokens.spaceMD),
          StoryWeekdayBarChart(
            metrics: metrics,
            selectedDayIndex: _selectedDayIndex,
            onToggleDay: _toggleDay,
            onScrubDay: _scrubDay,
            onClearSelection: _clearSelection,
          ),
          const SizedBox(height: KineticTokens.spaceSM),
          if (_selectedDayIndex case final selectedDay?) ...[
            StorySelectedDayBanner(
              dayName: metrics.dayNames[selectedDay],
              exactDistance: metrics.exactDayDistance(
                metrics.dayDistancesKm[selectedDay],
              ),
              distanceUnit: metrics.distanceUnit,
              isVi: widget.isVi,
              onDismiss: _clearSelection,
            ),
            const SizedBox(height: KineticTokens.spaceSM),
          ],
          AnimatedSwitcher(
            duration: switchDuration,
            child: _showTable
                ? Padding(
                    padding: const EdgeInsets.only(
                      bottom: KineticTokens.spaceSM,
                    ),
                    child: StoryChartDataTable(
                      metrics: metrics,
                      selectedDayIndex: _selectedDayIndex,
                      onSelectDay: _toggleDay,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          if (metrics.peakDayIndex >= 0 && metrics.peakValueKm > 0.05)
            _buildFootnote(colors, platform, metrics),
        ],
      ),
    );
  }
}
