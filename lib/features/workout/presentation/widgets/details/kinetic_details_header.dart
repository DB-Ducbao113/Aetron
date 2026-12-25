import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticDetailsHeader extends StatelessWidget {
  const KineticDetailsHeader({
    super.key,
    required this.workout,
    this.dateLabel,
    required this.currentLang,
  });

  final WorkoutSession workout;
  final String? dateLabel;
  final AppLanguage currentLang;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final spec = ActivityVisualSpec.resolve(
      workout.activityType,
      colors: colors,
      lang: currentLang,
      highContrast: highContrast,
    );
    final modeLabel = formatTrackingModeBadge(workout.mode, currentLang);
    final timestamp = dateLabel;
    final orbBorder = highContrast
        ? Border.all(color: spec.accentColor, width: 1.5)
        : Border.all(
            color: spec.accentColor.withValues(alpha: 0.24),
            width: 0.5,
          );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: spec.surfaceTint,
            shape: BoxShape.circle,
            border: orbBorder,
          ),
          child: Center(
            child: BladeIcon(spec.icon, color: spec.accentColor, size: 22),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    spec.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.headlineMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (modeLabel != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface2,
                        borderRadius: BorderRadius.circular(
                          KineticTokens.radiusPill,
                        ),
                        border: highContrast
                            ? Border.all(color: colors.borderControl, width: 1)
                            : null,
                      ),
                      child: Text(
                        modeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.caption.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              if (timestamp != null && timestamp.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  timestamp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.tabular(
                    KineticTypography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                    platform: platform,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
