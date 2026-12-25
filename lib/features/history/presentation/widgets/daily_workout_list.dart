import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/models/history_list_row.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_date_helpers.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_empty_state.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_workout_history_card.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const int _maxAnimatedHistoryRows = 8;

bool _canDisplayWorkoutDistance(
  WorkoutSession workout,
  HistoryCoverageCache? coverageCache,
) {
  if (coverageCache != null) {
    return coverageCache.canDisplayDistance(workout);
  }
  final resolved = workout.measurementCoverage;
  return WorkoutFormatters.canDisplayDistance(
    distanceKm: workout.distanceKm,
    distanceAvailability: resolved.coverage?.metricAvailability.distance,
    isCoverageMalformed: resolved.isMalformed,
  );
}

List<HistoryListRow> buildHistoryListRows(
  List<WorkoutSession> workouts,
  AppLanguage currentLang, {
  HistoryCoverageCache? coverageCache,
}) {
  final grouped = <String, List<WorkoutSession>>{};
  for (final workout in workouts) {
    final key = formatHistoryDayKey(workout.startedAt.toLocal(), currentLang);
    grouped.putIfAbsent(key, () => <WorkoutSession>[]).add(workout);
  }
  final rows = <HistoryListRow>[];
  var animationIndex = 0;
  for (final entry in grouped.entries) {
    final items = entry.value;
    var dayTotalDist = 0.0;
    var hasValidDist = false;
    for (final workout in items) {
      if (_canDisplayWorkoutDistance(workout, coverageCache)) {
        dayTotalDist += workout.distanceKm;
        hasValidDist = true;
      }
    }
    rows.add(
      HistoryDayHeaderRow(
        dateLabel: entry.key,
        totalDistanceKm: dayTotalDist,
        hasDisplayDistance:
            hasValidDist && dayTotalDist.isFinite && dayTotalDist > 0,
        sessionCount: items.length,
      ),
    );
    for (var i = 0; i < items.length; i++) {
      rows.add(
        HistoryWorkoutItemRow(
          workout: items[i],
          animationIndex: animationIndex,
          isLastInGroup: i == items.length - 1,
        ),
      );
      animationIndex++;
    }
  }
  return rows;
}

Widget _buildDayHeaderRow({
  required KineticColors colors,
  required TargetPlatform platform,
  required HistoryDayHeaderRow row,
  required bool useMetricUnits,
}) {
  final distText = row.hasDisplayDistance
      ? WorkoutFormatters.formatDistance(
          row.totalDistanceKm,
          useMetric: useMetricUnits,
          decimals: 1,
        )
      : '';
  return Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primary,
            ),
            child: const SizedBox.square(dimension: 6),
          ),
          const SizedBox(width: KineticTokens.spaceXS),
          Expanded(
            flex: 2,
            child: Text(
              row.dateLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.tabular(
                KineticTypography.cardEyebrowOf(
                  colors,
                  color: colors.textPrimary,
                ),
                platform: platform,
              ),
            ),
          ),
          if (distText.isNotEmpty) ...[
            const SizedBox(width: KineticTokens.spaceXS),
            Flexible(
              flex: 0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  distText,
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
          ],
        ],
      ),
    ),
  );
}

Widget _buildHistoryRowWidget({
  required BuildContext context,
  required HistoryListRow row,
  required AppLanguage currentLang,
  required bool useMetricUnits,
  HistoryCoverageCache? coverageCache,
  String? selectedWorkoutId,
  ValueChanged<WorkoutSession>? onSelectWorkout,
}) {
  switch (row) {
    case HistoryDayHeaderRow():
      return _buildDayHeaderRow(
        colors: context.kinetic,
        platform: Theme.of(context).platform,
        row: row,
        useMetricUnits: useMetricUnits,
      );
    case HistoryWorkoutItemRow():
      final workout = row.workout;
      final card = KineticWorkoutHistoryCard(
        workout: workout,
        useMetricUnits: useMetricUnits,
        currentLang: currentLang,
        measurement: coverageCache?.resolve(workout),
        isSelected: selectedWorkoutId == workout.id,
        onTap: onSelectWorkout == null ? null : () => onSelectWorkout(workout),
      );
      final bottomGap = row.isLastInGroup
          ? KineticTokens.spaceMD
          : KineticTokens.spaceXS;
      return Padding(
        padding: EdgeInsets.only(bottom: bottomGap),
        child: row.animationIndex < _maxAnimatedHistoryRows
            ? KineticEntrance(index: row.animationIndex, child: card)
            : card,
      );
  }
}

Widget buildHistorySliver({
  required List<WorkoutSession> workouts,
  required AppLanguage currentLang,
  required bool useMetricUnits,
  HistoryCoverageCache? coverageCache,
  String? selectedWorkoutId,
  ValueChanged<WorkoutSession>? onSelectWorkout,
  VoidCallback? onResetFilters,
  Key? sliverKey,
}) {
  if (workouts.isEmpty) {
    return SliverToBoxAdapter(
      key: sliverKey,
      child: KineticHistoryEmptyState(
        currentLang: currentLang,
        isFiltered: true,
        onResetFilters: onResetFilters,
      ),
    );
  }
  final rows = buildHistoryListRows(
    workouts,
    currentLang,
    coverageCache: coverageCache,
  );
  return SliverList.builder(
    key: sliverKey,
    itemCount: rows.length,
    itemBuilder: (context, index) => _buildHistoryRowWidget(
      context: context,
      row: rows[index],
      currentLang: currentLang,
      useMetricUnits: useMetricUnits,
      coverageCache: coverageCache,
      selectedWorkoutId: selectedWorkoutId,
      onSelectWorkout: onSelectWorkout,
    ),
  );
}

class DailyWorkoutList extends ConsumerWidget {
  final List<WorkoutSession> workouts;
  @Deprecated('Pass currentLang and use buildHistorySliver instead.')
  final String? range;
  final AppLanguage? currentLang;
  final bool? useMetricUnits;
  final HistoryCoverageCache? coverageCache;
  final String? selectedWorkoutId;
  final ValueChanged<WorkoutSession>? onSelectWorkout;
  final VoidCallback? onResetFilters;

  const DailyWorkoutList({
    super.key,
    required this.workouts,
    @Deprecated('Pass currentLang and use buildHistorySliver instead.')
    this.range,
    this.currentLang,
    this.useMetricUnits,
    this.coverageCache,
    this.selectedWorkoutId,
    this.onSelectWorkout,
    this.onResetFilters,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final explicitLang = currentLang;
    final AppLanguage lang = explicitLang ?? ref.watch(appLanguageProvider);
    final explicitMetric = useMetricUnits;
    final bool metric =
        explicitMetric ??
        ref.watch(
          metricUnitsPreferenceProvider.select((async) => async.value ?? true),
        );
    if (workouts.isEmpty) {
      return KineticHistoryEmptyState(
        currentLang: lang,
        isFiltered: true,
        onResetFilters: onResetFilters,
      );
    }
    final rows = buildHistoryListRows(
      workouts,
      lang,
      coverageCache: coverageCache,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final row in rows)
          _buildHistoryRowWidget(
            context: context,
            row: row,
            currentLang: lang,
            useMetricUnits: metric,
            coverageCache: coverageCache,
            selectedWorkoutId: selectedWorkoutId,
            onSelectWorkout: onSelectWorkout,
          ),
      ],
    );
  }
}
