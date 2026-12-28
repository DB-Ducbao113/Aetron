import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

class _ThemePreviewThumbnail extends StatelessWidget {
  const _ThemePreviewThumbnail({required this.mode});

  final ThemeMode mode;

  Widget _buildMiniColumn({
    required Color canvas,
    required Color surface,
    required Color accent,
  }) {
    return ColoredBox(
      color: canvas,
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 4.0,
              width: 12.0,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(2.0),
              ),
            ),
            const SizedBox(height: 4.0),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(4.0),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final Widget preview;
    if (mode == ThemeMode.dark) {
      preview = _buildMiniColumn(
        canvas: KineticColors.dark.background,
        surface: KineticColors.dark.surface2,
        accent: KineticColors.dark.primary,
      );
    } else if (mode == ThemeMode.light) {
      preview = _buildMiniColumn(
        canvas: KineticColors.light.background,
        surface: KineticColors.light.surface1,
        accent: KineticColors.light.primary,
      );
    } else {
      preview = Row(
        children: [
          Expanded(
            child: _buildMiniColumn(
              canvas: KineticColors.light.background,
              surface: KineticColors.light.surface1,
              accent: KineticColors.light.primary,
            ),
          ),
          Expanded(
            child: _buildMiniColumn(
              canvas: KineticColors.dark.background,
              surface: KineticColors.dark.surface2,
              accent: KineticColors.dark.primary,
            ),
          ),
        ],
      );
    }
    final radius = BorderRadius.circular(KineticTokens.radiusSM);
    return ExcludeSemantics(
      child: Container(
        width: 44.0,
        height: 32.0,
        decoration: ShapeDecoration(
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: BorderSide(
              color: highContrast
                  ? colors.borderControl
                  : colors.glassInnerBorder(context),
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
        ),
        child: ClipRSuperellipse(borderRadius: radius, child: preview),
      ),
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  const _ThemeOptionTile({
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final ThemeMode mode;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  void _handleTap() {
    HapticFeedback.lightImpact();
    onTap();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final tileRadius = KineticTokens.concentricRadius(
      KineticTokens.radiusPartialSheet,
      KineticTokens.spaceMD,
    );
    final background = isSelected
        ? colors.glassInnerTint(
            context,
            colors.primary,
            opaqueFallback: colors.primaryTint,
          )
        : colors.glassInnerSurface(context, subtle: true);
    final borderColor = isSelected
        ? (highContrast
              ? colors.primary
              : colors.primary.withValues(alpha: 0.65))
        : (highContrast
              ? colors.borderControl
              : colors.glassInnerBorder(context));

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$title, $subtitle',
      excludeSemantics: true,
      onTap: _handleTap,
      child: KineticPressable(
        onTap: _handleTap,
        pressedOpacity: 0.72,
        minHeight: 48.0,
        borderRadius: BorderRadius.circular(tileRadius),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
          decoration: ShapeDecoration(
            color: background,
            shape: KineticTokens.squircleBorder(
              tileRadius,
              side: BorderSide(
                color: borderColor,
                width: isSelected || highContrast ? 1.5 : 0.75,
              ),
            ),
          ),
          child: Row(
            children: [
              _ThemePreviewThumbnail(mode: mode),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: KineticTypography.bodyMedium.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3.0),
                    Text(
                      subtitle,
                      style: KineticTypography.bodySmall.copyWith(
                        color: GlassSurfaceScope.isInsideGlass(context)
                            ? colors.textMutedOnGlass
                            : colors.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 8.0),
                BladeIcon(
                  BladeIconName.check,
                  color: colors.primary,
                  size: 19.0,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<ThemeMode?> showSettingsThemeSheet(
  BuildContext context, {
  required AppLanguage currentLang,
  required ThemeMode currentMode,
}) {
  return showKineticGlassSheet<ThemeMode>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final colors = ctx.kinetic;
      final isVi = currentLang == AppLanguage.vi;
      return KineticGlassBottomSheet(
        floating: true,
        showCloseButton: true,
        borderRadius: KineticTokens.radiusPartialSheet,
        padding: const EdgeInsets.fromLTRB(
          KineticTokens.spaceLG,
          10.0,
          KineticTokens.spaceLG,
          KineticTokens.spaceLG,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isVi ? 'Chọn giao diện hiển thị' : 'Select Appearance',
                style: KineticTypography.headlineMedium.copyWith(
                  fontSize: 18.0,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16.0),
              KineticDragSelection<ThemeMode>(
                axis: Axis.vertical,
                itemSpacing: 10.0,
                showLensOnlyWhileDragging: true,
                lensRadius: KineticTokens.concentricRadius(
                  KineticTokens.radiusPartialSheet,
                  KineticTokens.spaceMD,
                ),
                snapshot: SelectionSnapshot<ThemeMode>(
                  items: [
                    SelectionItem(
                      id: ThemeMode.dark,
                      label: isVi ? 'Tối' : 'Dark',
                    ),
                    SelectionItem(
                      id: ThemeMode.light,
                      label: isVi ? 'Sáng' : 'Light',
                    ),
                    SelectionItem(
                      id: ThemeMode.system,
                      label: isVi ? 'Theo hệ thống' : 'System',
                    ),
                  ],
                  visualMatchIds: {currentMode},
                  lensAnchorId: currentMode,
                ),
                feedback: HapticFeedback.selectionClick,
                commitFeedback: true,
                notifySameValue: true,
                onCommit: (mode) => safePopSettingsRoute(ctx, mode),
                itemBuilder: (context, view) {
                  final highlighted =
                      view.isCommittedMatch || view.isPreviewCandidate;
                  final (title, subtitle) = switch (view.id) {
                    ThemeMode.dark => (
                      isVi ? 'Tối' : 'Dark',
                      isVi
                          ? 'Nền tối tương phản cao, dịu mắt ban đêm'
                          : 'High-contrast dark canvas for low light',
                    ),
                    ThemeMode.light => (
                      isVi ? 'Sáng' : 'Light',
                      isVi
                          ? 'Nền sáng rõ nét ngoài trời'
                          : 'Crisp light canvas for daylight clarity',
                    ),
                    ThemeMode.system => (
                      isVi ? 'Theo hệ thống' : 'System',
                      isVi
                          ? 'Tự động đổi theo chế độ sáng tối của thiết bị'
                          : 'Match your device light and dark setting',
                    ),
                  };
                  return KeyedSubtree(
                    key: view.layoutKey,
                    child: _ThemeOptionTile(
                      mode: view.id,
                      title: title,
                      subtitle: subtitle,
                      isSelected: highlighted,
                      onTap: () => safePopSettingsRoute(ctx, view.id),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
