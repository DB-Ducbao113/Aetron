import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class ActivityEnvironmentHint extends StatelessWidget {
  const ActivityEnvironmentHint({
    super.key,
    required this.activityType,
    required this.isGpsReady,
    required this.isVi,
    required this.onGpsTap,
  });

  final String activityType;
  final bool isGpsReady;
  final bool isVi;
  final VoidCallback onGpsTap;

  ({Color fill, Color ink, BladeIconName icon, String text})
  _resolveCyclingVisual(bool isDark) {
    if (isGpsReady) {
      return (
        fill: isDark ? const Color(0xFF16283E) : const Color(0xFFEAF3FF),
        ink: isDark ? const Color(0xFF93BFFF) : const Color(0xFF0E58BE),
        icon: BladeIconName.gps,
        text: isVi
            ? 'Chỉ ngoài trời · Cần tín hiệu GPS'
            : 'Outdoor only · GPS required',
      );
    }
    return (
      fill: isDark ? const Color(0xFF422006) : const Color(0xFFFEF3C7),
      ink: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
      icon: BladeIconName.info,
      text: isVi
          ? 'Đạp xe chỉ đo ngoài trời · Chạm để bật GPS'
          : 'Cycling tracks outdoors only · Tap to enable GPS',
    );
  }

  Widget _buildCyclingBadge(BuildContext context, KineticColors colors) {
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final visual = _resolveCyclingVisual(colors.isDark);
    final radius = BorderRadius.circular(KineticTokens.radiusMD);
    final badge = DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.glassInnerTint(
          context,
          visual.ink,
          opaqueFallback: visual.fill,
        ),
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(
            color: highContrast
                ? visual.ink
                : visual.ink.withValues(alpha: 0.24),
            width: highContrast ? 1.5 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          children: [
            BladeIcon(visual.icon, size: 14, color: visual.ink),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                visual.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.caption.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: visual.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (isGpsReady) {
      return Semantics(
        container: true,
        label: visual.text,
        excludeSemantics: true,
        child: badge,
      );
    }
    return Semantics(
      button: true,
      label: visual.text,
      excludeSemantics: true,
      onTap: onGpsTap,
      child: KineticPressable(
        onTap: onGpsTap,
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        pressedOpacity: 0.78,
        borderRadius: radius,
        child: Center(child: badge),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    if (activityType == 'cycling') {
      return _buildCyclingBadge(context, colors);
    }
    final text = isVi
        ? 'Tự động ngoài trời (GPS) và trong nhà (bước chân)'
        : 'Auto outdoor (GPS) & indoor (steps)';
    return Semantics(
      container: true,
      label: text,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 26),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              BladeIcon(
                BladeIconName.gps,
                size: 13,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isVi
                      ? 'Ngoài trời: GPS · Trong nhà: bước chân'
                      : 'Outdoors: GPS · Indoors: steps',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
