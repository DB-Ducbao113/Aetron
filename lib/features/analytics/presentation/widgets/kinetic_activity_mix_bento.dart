import 'package:fitness_exercise_application/features/analytics/presentation/widgets/activity_mix_models.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/activity_mix_sport_tile.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/activity_mix_stacked_bar.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class KineticActivityMixBento extends StatefulWidget {
  const KineticActivityMixBento({
    super.key,
    required this.workouts,
    required this.useMetricUnits,
    required this.isVi,
    this.coverageById,
  });

  final List<WorkoutSession> workouts;
  final bool useMetricUnits;
  final bool isVi;
  final Map<String, CachedWorkoutCoverage>? coverageById;

  @override
  State<KineticActivityMixBento> createState() =>
      _KineticActivityMixBentoState();
}

class _KineticActivityMixBentoState extends State<KineticActivityMixBento> {
  int? _selectedIndex;
  bool _showTable = false;

  @override
  void didUpdateWidget(covariant KineticActivityMixBento oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.workouts, widget.workouts)) {
      _selectedIndex = null;
    }
  }

  void _toggleIndex(int index) {
    setState(() {
      _selectedIndex = _selectedIndex == index ? null : index;
    });
  }

  String _summaryLabel(List<ActivityMixSegment> segments) {
    final prefix = widget.isVi ? 'Cơ cấu môn tập: ' : 'Activity mix: ';
    final details = segments
        .map(
          (segment) =>
              '${segment.label} ${segment.displayPercent}%, ${segment.formattedDistance()}, ${segment.formattedSessions(widget.isVi)}',
        )
        .join('. ');
    return '$prefix$details';
  }

  Widget _buildTiles(List<ActivityMixSegment> segments, double textScale) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final perTileWidth = constraints.maxWidth / segments.length;
        final stackVertically = perTileWidth < 104.0 * textScale;
        if (stackVertically) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < segments.length; i++) ...[
                if (i > 0) const SizedBox(height: KineticTokens.spaceXS),
                ActivityMixSportTile(
                  segment: segments[i],
                  isVi: widget.isVi,
                  isSelected: _selectedIndex == i,
                  onTap: () => _toggleIndex(i),
                ),
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < segments.length; i++) ...[
                if (i > 0) const SizedBox(width: KineticTokens.spaceXS),
                Expanded(
                  child: ActivityMixSportTile(
                    segment: segments[i],
                    isVi: widget.isVi,
                    isSelected: _selectedIndex == i,
                    compact: true,
                    onTap: () => _toggleIndex(i),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildSelectedBanner(
    KineticColors colors,
    TargetPlatform platform,
    ActivityMixSegment segment,
  ) {
    final summary =
        '${segment.label} · ${segment.displayPercent}% · ${segment.formattedDistance()} · ${segment.formattedSessions(widget.isVi)}';
    return Semantics(
      liveRegion: true,
      label: summary,
      child: Padding(
        padding: const EdgeInsets.only(bottom: KineticTokens.spaceXS),
        child: Text(
          summary,
          style: KineticTypography.tabular(
            KineticTypography.caption.copyWith(
              color: segment.textColor,
              fontWeight: FontWeight.w700,
            ),
            platform: platform,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isVi = widget.isVi;
    final segments = buildActivityMixSegments(
      workouts: widget.workouts,
      useMetricUnits: widget.useMetricUnits,
      isVi: isVi,
      colors: colors,
      coverageById: widget.coverageById,
    );
    final baseFont = KineticTypography.caption.fontSize ?? 11.0;
    final textScale =
        MediaQuery.textScalerOf(context).scale(baseFont) / baseFont;
    final toggleLabel = _showTable
        ? (isVi ? 'Ẩn bảng' : 'Hide table')
        : (isVi ? 'Bảng' : 'Table');
    final switchDuration = analyticsMotionDuration(
      context,
      KineticTokens.motionTab,
    );

    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.all(17),
      borderRadius: KineticTokens.radiusCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    isVi ? 'Cơ cấu môn tập' : 'Activity mix',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.cardEyebrowOf(
                      colors,
                      color: colors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: KineticTokens.spaceXS),
              KineticTextAction(
                label: toggleLabel,
                leadingIcon: BladeIconName.doc,
                style: KineticTextActionStyle.tinted,
                color: colors.mixRun,
                fontSize: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                onPressed: () => setState(() => _showTable = !_showTable),
              ),
            ],
          ),
          ActivityMixStackedBar(
            segments: segments,
            selectedIndex: _selectedIndex,
            onSelectIndex: _toggleIndex,
            summaryLabel: _summaryLabel(segments),
          ),
          if (_selectedIndex case final active?)
            _buildSelectedBanner(colors, platform, segments[active]),
          const SizedBox(height: KineticTokens.spaceXXS),
          _buildTiles(segments, textScale),
          AnimatedSwitcher(
            duration: switchDuration,
            child: _showTable
                ? Padding(
                    padding: const EdgeInsets.only(top: KineticTokens.spaceSM),
                    child: ActivityMixDataTable(
                      segments: segments,
                      isVi: isVi,
                      selectedIndex: _selectedIndex,
                      onSelectIndex: _toggleIndex,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
