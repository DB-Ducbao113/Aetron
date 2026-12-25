import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/workout_target_formatter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class WorkoutTargetProgressHud extends StatelessWidget {
  const WorkoutTargetProgressHud({
    super.key,
    required this.target,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.calories,
    this.caloriesLessThanOne = false,
    required this.currentLang,
    required this.accentColor,
    this.useMetricUnits = true,
    this.distanceSource = 'gps',
  });

  final WorkoutTarget target;
  final double distanceMeters;
  final int durationSeconds;
  final int? calories;
  final bool caloriesLessThanOne;
  final AppLanguage currentLang;
  final Color accentColor;
  final bool useMetricUnits;
  final String distanceSource;

  Widget _buildPercentBadge(
    KineticColors colors,
    TargetPlatform platform,
    String percentLabel,
    Color displayColor,
    bool highContrast,
  ) => DecoratedBox(
    decoration: ShapeDecoration(
      color: displayColor.withValues(alpha: colors.isDark ? 0.22 : 0.14),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
        side: BorderSide(
          color: highContrast
              ? colors.borderControl
              : displayColor.withValues(alpha: 0.42),
          width: highContrast ? 1.2 : 0.5,
        ),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      child: Text(
        percentLabel,
        style: KineticTypography.tabular(
          KineticTypography.caption.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
          platform: platform,
        ),
      ),
    ),
  );

  Widget _buildHeader(
    Widget titleGroup,
    Widget statusGroup, {
    required bool useWrap,
  }) {
    if (useWrap) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [titleGroup, const SizedBox(height: 6), statusGroup],
      );
    }
    return Row(
      children: [
        Expanded(flex: 3, child: titleGroup),
        const SizedBox(width: 8),
        Flexible(
          flex: 2,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            widthFactor: 1.0,
            child: statusGroup,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    final formatted = formatWorkoutTargetProgress(
      target: target,
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
      calories: calories,
      caloriesLessThanOne: caloriesLessThanOne,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
      distanceSource: distanceSource,
    );
    if (formatted == null) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final displayColor = formatted.isDone
        ? resolveRecordSuccessInk(colors, highContrast: highContrast)
        : accentColor;
    final fill = resolveMapGlassFill(
      colors,
      opaque: opaque,
      lightAlpha: 0.93,
      darkAlpha: 0.88,
    );
    final border = resolveMapGlassBorder(
      colors,
      highContrast: highContrast,
      accent: displayColor,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final titleStyle = KineticTypography.label.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );
    final remainingStyle = KineticTypography.caption.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: formatted.isDone ? displayColor : colors.textSecondary,
    );
    final titleGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BladeIcon(
          formatted.isDone ? BladeIconName.medal : BladeIconName.target,
          color: displayColor,
          size: 15,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: buildTabularMixedText(
            formatted.targetLabel,
            baseStyle: titleStyle,
            platform: platform,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
    final statusGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: buildTabularMixedText(
            formatted.remainingLabel,
            baseStyle: remainingStyle,
            platform: platform,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 6),
        _buildPercentBadge(
          colors,
          platform,
          formatted.percentLabel,
          displayColor,
          highContrast,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Semantics(
        container: true,
        label: formatted.targetLabel,
        value: '${formatted.remainingLabel}, ${formatted.percentLabel}',
        excludeSemantics: true,
        child: buildRecordMapSurface(
          radius: KineticTokens.radiusLG,
          backgroundColor: fill,
          borderColor: border,
          highContrast: highContrast,
          opaque: opaque,
          shadows: opaque ? null : KineticTokens.shadowPanel(Colors.black),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final useWrap = textScale >= 1.3 || constraints.maxWidth < 310;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(titleGroup, statusGroup, useWrap: useWrap),
                  const SizedBox(height: 8),
                  KineticProgressTrack(
                    progress: formatted.progress,
                    height: 5.5,
                    fillColor: displayColor,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
