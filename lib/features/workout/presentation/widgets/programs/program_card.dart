import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_interval_strip.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class ProgramCard extends StatelessWidget {
  const ProgramCard({
    super.key,
    required this.program,
    required this.currentLang,
    required this.useMetric,
    required this.onGuideTap,
    required this.onStartTap,
  });

  final StructuredRunningProgram program;
  final AppLanguage currentLang;
  final bool useMetric;
  final VoidCallback onGuideTap;
  final VoidCallback onStartTap;

  (BladeIconName, Color, Color) _resolveHeaderBadge(bool isDark) {
    final style = switch (program.id) {
      'easy_base_run' => ProgramPhasePalette.of(
        ProgramPhaseType.cooldown,
        isDark: isDark,
      ),
      'pace_builder_10k' => ProgramPhasePalette.of(
        ProgramPhaseType.tempo,
        isDark: isDark,
      ),
      'speed_intervals' => ProgramPhasePalette.of(
        ProgramPhaseType.sprint,
        isDark: isDark,
      ),
      _ => ProgramPhasePalette.of(ProgramPhaseType.run, isDark: isDark),
    };
    final icon = switch (program.id) {
      'easy_base_run' => BladeIconName.heart,
      'pace_builder_10k' => BladeIconName.pulse,
      'speed_intervals' => BladeIconName.bolt,
      _ => BladeIconName.run,
    };
    return (icon, style.tintFill, style.fgInk);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final title = AppTranslations.get(program.titleKey, currentLang);
    final level = formatProgramLevel(program, isVi);
    final duration = formatProgramMinutes(
      program.totalDurationSeconds,
      isVi: isVi,
    );
    final (icon, badgeFill, badgeInk) = _resolveHeaderBadge(colors.isDark);
    const outerRadius = KineticTokens.radiusCardLarge;
    final innerRadius = KineticTokens.concentricRadius(outerRadius, 14);

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: outerRadius,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 40,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: badgeFill,
                    border: Border.all(
                      color: badgeInk.withValues(
                        alpha: highContrast ? 0.9 : 0.25,
                      ),
                      width: highContrast ? 1.5 : 0.75,
                    ),
                  ),
                  child: Center(
                    child: BladeIcon(icon, color: badgeInk, size: 19),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$level · $duration',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: badgeInk,
                        fontFeatures: KineticTypography.tabularFigures,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.headlineSmall.copyWith(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.surface2,
              shape: KineticTokens.squircleBorder(
                innerRadius,
                side: BorderSide(
                  color: highContrast
                      ? colors.borderControl
                      : colors.borderSubtle,
                  width: highContrast ? 1.5 : 0.5,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Row(
                children: [
                  Expanded(
                    child: _ProgramMetricCell(
                      icon: BladeIconName.route,
                      value: formatProgramDistance(
                        program,
                        useMetric: useMetric,
                      ),
                    ),
                  ),
                  const KineticHairline(axis: Axis.vertical, length: 14),
                  Expanded(
                    child: _ProgramMetricCell(
                      icon: BladeIconName.clock,
                      value: formatProgramPace(program, useMetric: useMetric),
                    ),
                  ),
                  const KineticHairline(axis: Axis.vertical, length: 14),
                  Expanded(
                    child: _ProgramMetricCell(
                      icon: BladeIconName.heart,
                      value: formatProgramZone(program),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          ProgramIntervalStrip(program: program, isVi: isVi, barHeight: 8),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: KineticButton(
                  label: isVi ? 'Hướng dẫn' : 'Guide',
                  icon: BladeIcon.iconDataFor(BladeIconName.doc),
                  variant: KineticButtonVariant.tinted,
                  preferNativeGlass: false,
                  height: KineticTokens.minTouchTarget,
                  onPressed: onGuideTap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: KineticButton(
                  label: isVi ? 'Bắt đầu' : 'Start',
                  icon: BladeIcon.iconDataFor(BladeIconName.play),
                  preferNativeGlass: false,
                  height: KineticTokens.minTouchTarget,
                  onPressed: onStartTap,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgramMetricCell extends StatelessWidget {
  const _ProgramMetricCell({required this.icon, required this.value});

  final BladeIconName icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BladeIcon(icon, size: 13, color: colors.primary),
            const SizedBox(width: 4),
            Text(
              value,
              maxLines: 1,
              style: KineticTypography.caption.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
                fontFeatures: KineticTypography.tabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
