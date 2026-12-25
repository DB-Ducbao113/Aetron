import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_card_formatter.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_page_transitions.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class KineticWorkoutHistoryCard extends StatelessWidget {
  final WorkoutSession workout;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final VoidCallback? onTap;
  final bool isSelected;
  final MeasurementCoverageResolution? measurement;

  const KineticWorkoutHistoryCard({
    super.key,
    required this.workout,
    required this.useMetricUnits,
    required this.currentLang,
    this.onTap,
    this.isSelected = false,
    this.measurement,
  });

  void _handleTap(BuildContext context) {
    final customTap = onTap;
    if (customTap != null) {
      HapticFeedback.selectionClick();
      customTap();
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      buildKineticAdaptiveRoute(
        context,
        (_) => WorkoutDetailsScreen(
          workoutId: workout.id,
          initialWorkout: workout,
        ),
      ),
    );
  }

  Widget _buildStatItem(
    BladeIconName icon,
    String text,
    Color iconColor,
    TextStyle valueStyle,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BladeIcon(icon, size: 13, color: iconColor),
        const SizedBox(width: 4),
        Text(text, maxLines: 1, style: valueStyle),
      ],
    );
  }

  Widget _buildTopRow(
    KineticColors colors,
    TargetPlatform platform,
    HistoryCardMetrics metrics,
  ) {
    final pillAlpha = colors.isDark ? 0.16 : 0.10;
    return Row(
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: pillAlpha),
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BladeIcon(
                  metrics.activityIcon,
                  size: 13,
                  color: colors.primary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    metrics.activityName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.unitLabel.copyWith(
                      color: colors.primary,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: KineticTokens.spaceXS),
        Text(
          metrics.timeLabel,
          maxLines: 1,
          style: KineticTypography.tabular(
            KineticTypography.caption.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
            platform: platform,
          ),
        ),
        const Spacer(),
        BladeIcon(
          BladeIconName.chevR,
          size: 16,
          color: isSelected ? colors.primary : colors.textSecondary,
        ),
      ],
    );
  }

  Widget _buildMetricsRow(
    KineticColors colors,
    TargetPlatform platform,
    HistoryCardMetrics metrics,
  ) {
    final distanceStyle = KineticTypography.tabular(
      KineticTypography.metricMedium.copyWith(color: colors.textPrimary),
      platform: platform,
    );
    final statStyle = KineticTypography.tabular(
      KineticTypography.bodySmall.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      platform: platform,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          flex: 5,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(metrics.distanceValue, maxLines: 1, style: distanceStyle),
                if (metrics.hasDistance) ...[
                  const SizedBox(width: 4),
                  Text(
                    metrics.distanceUnit,
                    maxLines: 1,
                    style: KineticTypography.label.copyWith(
                      color: colors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: KineticTokens.spaceSM),
        Expanded(
          flex: 6,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildStatItem(
                    BladeIconName.clock,
                    metrics.durationLabel,
                    colors.textSecondary,
                    statStyle,
                  ),
                  const SizedBox(width: KineticTokens.spaceSM),
                  _buildStatItem(
                    BladeIconName.bolt,
                    metrics.paceSpeedLabel,
                    colors.textSecondary,
                    statStyle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final metrics = formatHistoryCardMetrics(
      workout: workout,
      useMetricUnits: useMetricUnits,
      currentLang: currentLang,
      measurement: measurement,
    );
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    final selectionTint = colors.primary.withValues(
      alpha: colors.isDark ? 0.16 : 0.09,
    );
    final selectedBg = isSelected
        ? (reduceTransparency || highContrast || !insideGlass
              ? Color.alphaBlend(selectionTint, colors.surface1)
              : selectionTint)
        : null;
    final selectedBorder = highContrast
        ? colors.primary
        : colors.primary.withValues(alpha: colors.isDark ? 0.56 : 0.42);
    const cardPadding = EdgeInsets.all(KineticTokens.spaceMD);
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTopRow(colors, platform, metrics),
        const SizedBox(height: KineticTokens.spaceSM),
        _buildMetricsRow(colors, platform, metrics),
        if (metrics.verificationLabel case final label?) ...[
          const SizedBox(height: KineticTokens.spaceXS),
          Text(
            label,
            style: KineticTypography.caption.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ],
    );
    final body = isSelected
        ? DecoratedBox(
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(
                  KineticTokens.radiusCardLarge,
                ),
                side: BorderSide(
                  color: selectedBorder,
                  width: highContrast ? 1.5 : 1.0,
                ),
              ),
            ),
            child: Padding(padding: cardPadding, child: column),
          )
        : column;

    return Semantics(
      button: true,
      selected: isSelected,
      container: true,
      label: metrics.semanticLabel,
      excludeSemantics: true,
      onTap: () => _handleTap(context),
      child: KineticCard(
        useLiquidGlass: false,
        padding: isSelected ? EdgeInsets.zero : cardPadding,
        borderRadius: KineticTokens.radiusCardLarge,
        backgroundColor: selectedBg,
        borderColor: isSelected ? const Color(0x00000000) : null,
        onTap: () => _handleTap(context),
        child: body,
      ),
    );
  }
}
