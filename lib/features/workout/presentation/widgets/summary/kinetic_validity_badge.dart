import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_consistency_feedback.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class KineticValidityBadge extends StatelessWidget {
  const KineticValidityBadge({
    super.key,
    required this.validityFlag,
    required this.currentLang,
    required this.highContrast,
  });

  final WorkoutValidityFlag validityFlag;
  final AppLanguage currentLang;
  final bool highContrast;

  Color _resolveAccent(KineticColors palette, bool effectiveHighContrast) {
    final useToken = palette.isDark || effectiveHighContrast;
    return switch (validityFlag) {
      WorkoutValidityFlag.verified =>
        useToken ? palette.primary : const Color(0xFF0B57D0),
      WorkoutValidityFlag.partial =>
        useToken ? palette.tertiaryText : const Color(0xFF92400E),
      WorkoutValidityFlag.unverified =>
        useToken ? palette.textSecondary : const Color(0xFF475769),
    };
  }

  BladeIconName _resolveIcon() => switch (validityFlag) {
    WorkoutValidityFlag.verified => BladeIconName.check,
    WorkoutValidityFlag.partial => BladeIconName.info,
    WorkoutValidityFlag.unverified => BladeIconName.help,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final effectiveHighContrast =
        highContrast ||
        colors.highContrast ||
        NativeLiquidGlass.increaseContrastOf(context);
    final palette = effectiveHighContrast && !colors.highContrast
        ? (colors.isDark
              ? KineticColors.darkHighContrast
              : KineticColors.lightHighContrast)
        : colors;
    final accent = _resolveAccent(palette, effectiveHighContrast);
    final label = workoutValidityLabel(validityFlag, currentLang);
    return Container(
      key: const ValueKey('summary-hero-validity-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: effectiveHighContrast ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: effectiveHighContrast
            ? Border.all(color: palette.borderControl, width: 1.5)
            : Border.all(color: accent.withValues(alpha: 0.28), width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(_resolveIcon(), size: 12, color: accent),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.caption.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
