import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_sport_option.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ActivityPillShell extends StatelessWidget {
  const ActivityPillShell({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.borderColor,
    this.overMap = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final bool overMap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final shadows = highContrast
        ? null
        : (colors.isDark
              ? KineticTokens.shadowCardDark()
              : KineticTokens.shadowCardLight());
    if (overMap &&
        !highContrast &&
        KineticGlassSurface.canRenderGlass(context)) {
      return KineticGlassSurface(
        borderRadius: KineticTokens.radiusPill,
        sigma: KineticTokens.blurPill,
        padding: padding,
        borderColor: borderColor,
        gradient: colors.isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0x611C1C1E), Color(0x572C2C2E)],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0x76FFFFFF), Color(0x6EF2F2F7)],
              ),
        shadows: shadows,
        child: child,
      );
    }
    final sideColor =
        borderColor ??
        (highContrast ? colors.borderControl : colors.borderSubtle);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surface1,
        shape: StadiumBorder(
          side: BorderSide(color: sideColor, width: highContrast ? 1.5 : 0.5),
        ),
        shadows: shadows,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class ActivityTopSportPill extends StatelessWidget {
  const ActivityTopSportPill({
    super.key,
    required this.option,
    required this.isVi,
    this.compact = false,
    this.overMap = true,
  });

  final ActivitySportOption option;
  final bool isVi;
  final bool compact;
  final bool overMap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final label = activityTopPillLabel(option, isVi: isVi, compact: compact);
    final isCycling = option.type == 'cycling';
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: KeyedSubtree(
        key: const Key('activity-top-sport-pill'),
        child: ActivityPillShell(
          overMap: overMap,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BladeIcon(
                isCycling && !compact ? BladeIconName.gps : option.icon,
                size: 15,
                color: colors.primary,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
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

class ActivityGpsStatusPill extends StatelessWidget {
  const ActivityGpsStatusPill({
    super.key,
    required this.isVi,
    required this.checking,
    required this.ready,
    required this.accuracyMeters,
    required this.onTap,
    this.overMap = true,
  });

  final bool isVi;
  final bool checking;
  final bool ready;
  final double? accuracyMeters;
  final VoidCallback onTap;
  final bool overMap;

  Color _resolveStatusInk(KineticColors colors) {
    if (checking) {
      return colors.primary;
    }
    if (ready) {
      return colors.isDark ? const Color(0xFF4ADE80) : const Color(0xFF166534);
    }
    return colors.isDark ? const Color(0xFFEFCB82) : const Color(0xFF92400E);
  }

  Widget _buildLeadingGlyph(Color ink) {
    if (checking) {
      return KineticLoadingIndicator(color: ink, width: 16, height: 5);
    }
    return BladeIcon(
      ready ? BladeIconName.check : BladeIconName.info,
      size: 14,
      color: ink,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final ink = _resolveStatusInk(colors);
    final label = activityGpsBadgeLabel(
      isVi: isVi,
      checking: checking,
      ready: ready,
      accuracyMeters: accuracyMeters,
    );
    final hint = ready
        ? (isVi ? 'Chạm để làm mới vị trí' : 'Tap to refresh location')
        : (isVi ? 'Chạm để mở cài đặt GPS' : 'Tap to open GPS settings');
    return Semantics(
      button: true,
      label: label,
      hint: hint,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        key: const Key('activity-gps-pill'),
        onTap: onTap,
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        pressedOpacity: 0.78,
        pressedScale: 0.97,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          widthFactor: 1.0,
          child: ActivityPillShell(
            overMap: overMap,
            borderColor: !checking && !ready
                ? ink.withValues(alpha: 0.55)
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLeadingGlyph(ink),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: !checking && !ready ? ink : colors.textPrimary,
                      fontFeatures: KineticTypography.tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ActivityOfflinePill extends ConsumerWidget {
  const ActivityOfflinePill({super.key, required this.isVi});

  final bool isVi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.exists(appConnectionProvider)) {
      return const SizedBox.shrink();
    }
    final isOffline = ref.watch(
      appConnectionProvider.select((value) => value.valueOrNull == false),
    );
    if (!isOffline) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final fill = colors.isDark
        ? const Color(0xFF272A2C)
        : const Color(0xFFEFE8DC);
    final ink = colors.isDark
        ? const Color(0xFFEFCB82)
        : const Color(0xFF92400E);
    final message = isVi
        ? 'Ngoại tuyến · GPS vẫn ghi bình thường'
        : 'Offline · GPS still records';
    return Semantics(
      liveRegion: true,
      container: true,
      label: message,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: fill,
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusMD,
            side: BorderSide(
              color: colors.offlineBannerBorder,
              width: highContrast ? 1.5 : 0.75,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BladeIcon(BladeIconName.info, size: 14, color: ink),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ink,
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
