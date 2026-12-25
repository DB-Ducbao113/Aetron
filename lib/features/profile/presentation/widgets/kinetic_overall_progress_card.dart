import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class KineticOverallProgressCard extends StatelessWidget {
  const KineticOverallProgressCard({
    super.key,
    required this.currentLang,
    required this.unlockedCount,
    required this.totalCount,
    required this.overallProgress,
    required this.totalWorkouts,
    required this.longestStreak,
    required this.totalDistanceKm,
    this.useMetricUnits = true,
  });

  final AppLanguage currentLang;
  final int unlockedCount;
  final int totalCount;
  final double overallProgress;
  final int totalWorkouts;
  final int longestStreak;
  final double totalDistanceKm;
  final bool useMetricUnits;

  double _safeProgress() {
    if (!overallProgress.isFinite) {
      return 0.0;
    }
    return overallProgress.clamp(0.0, 1.0).toDouble();
  }

  String _formatDistanceLabel() {
    final safeKm = totalDistanceKm.isFinite && totalDistanceKm > 0
        ? totalDistanceKm
        : 0.0;
    final converted = useMetricUnits
        ? safeKm
        : WorkoutFormatters.kmToMi(safeKm);
    final display = converted.isFinite && converted > 0 ? converted : 0.0;
    final unit = WorkoutFormatters.distanceUnitLabel(useMetric: useMetricUnits);
    return '${display.toStringAsFixed(1)} $unit';
  }

  Widget _buildHeader({
    required KineticColors colors,
    required TargetPlatform platform,
    required bool isVi,
    required int progressPercent,
    required bool stacked,
  }) {
    final title = Text(
      isVi ? 'Tiến trình danh hiệu' : 'Achievement progress',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: KineticTypography.pageEyebrow.copyWith(
        color: colors.textSecondary,
      ),
    );
    final summary = buildTabularMixedText(
      '$progressPercent%',
      baseStyle: KineticTypography.headlineSmall.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w800,
      ),
      platform: platform,
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [title, const SizedBox(height: 4), summary],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: title),
        const SizedBox(width: KineticTokens.spaceXS),
        Flexible(child: summary),
      ],
    );
  }

  Widget _buildMiniStat({
    required KineticColors colors,
    required TargetPlatform platform,
    required BladeIconName icon,
    required String label,
    required String value,
    required Color iconColor,
    required bool compactHorizontal,
  }) {
    final valueText = buildTabularMixedText(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      baseStyle: KineticTypography.label.copyWith(
        fontWeight: FontWeight.w800,
        color: colors.textPrimary,
      ),
      platform: platform,
    );
    final labelText = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: KineticTypography.caption.copyWith(color: colors.textMuted),
    );
    if (compactHorizontal) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            BladeIcon(icon, size: 15, color: iconColor),
            const SizedBox(width: KineticTokens.spaceXS),
            Expanded(child: labelText),
            const SizedBox(width: KineticTokens.spaceXS),
            Flexible(child: valueText),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: KineticTokens.spaceXS),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(icon, size: 14, color: iconColor),
          const SizedBox(height: KineticTokens.spaceXXS),
          valueText,
          labelText,
        ],
      ),
    );
  }

  List<Widget> _buildStatItems({
    required KineticColors colors,
    required TargetPlatform platform,
    required bool isVi,
    required bool compactHorizontal,
  }) {
    final streakValue = isVi ? '$longestStreak ngày' : '${longestStreak}d';
    return [
      _buildMiniStat(
        colors: colors,
        platform: platform,
        icon: BladeIconName.run,
        label: isVi ? 'Buổi tập' : 'Sessions',
        value: '$totalWorkouts',
        iconColor: colors.primary,
        compactHorizontal: compactHorizontal,
      ),
      _buildMiniStat(
        colors: colors,
        platform: platform,
        icon: BladeIconName.flame,
        label: isVi ? 'Chuỗi dài nhất' : 'Best streak',
        value: streakValue,
        iconColor: colors.tertiaryText,
        compactHorizontal: compactHorizontal,
      ),
      _buildMiniStat(
        colors: colors,
        platform: platform,
        icon: BladeIconName.route,
        label: isVi ? 'Quãng đường' : 'Distance',
        value: _formatDistanceLabel(),
        iconColor: colors.goalTealText,
        compactHorizontal: compactHorizontal,
      ),
    ];
  }

  Widget _buildStatsSection(List<Widget> stats, bool stackStats) {
    if (stackStats) {
      return Column(
        children: [
          stats[0],
          const KineticHairline(thickness: 0.5),
          stats[1],
          const KineticHairline(thickness: 0.5),
          stats[2],
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: stats[0]),
        const KineticHairline(axis: Axis.vertical, thickness: 0.5, length: 40),
        Expanded(child: stats[1]),
        const KineticHairline(axis: Axis.vertical, thickness: 0.5, length: 40),
        Expanded(child: stats[2]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isVi = currentLang == AppLanguage.vi;
    final progress = _safeProgress();
    final progressPercent = (progress * 100.0).round();
    final rawScale = MediaQuery.textScalerOf(context).scale(1.0);
    final textScale = rawScale.isFinite ? rawScale : 1.0;

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCard,
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 320.0;
          final stackHeader = textScale >= 1.55 || maxWidth < 250;
          final stackStats = textScale >= 1.6 && maxWidth < 340;
          final stats = _buildStatItems(
            colors: colors,
            platform: platform,
            isVi: isVi,
            compactHorizontal: stackStats,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(
                colors: colors,
                platform: platform,
                isVi: isVi,
                progressPercent: progressPercent,
                stacked: stackHeader,
              ),
              const SizedBox(height: KineticTokens.spaceXS),
              KineticProgressTrack(
                progress: progress,
                height: 8.0,
                fillColor: colors.accentFill,
              ),
              const SizedBox(height: KineticTokens.spaceMD),
              const KineticHairline(thickness: 0.5),
              const SizedBox(height: KineticTokens.spaceSM),
              _buildStatsSection(stats, stackStats),
            ],
          );
        },
      ),
    );
  }
}
