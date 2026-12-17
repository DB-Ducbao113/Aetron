import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticSummaryActionDock extends StatelessWidget {
  const KineticSummaryActionDock({
    super.key,
    required this.currentLang,
    required this.onShare,
    required this.onDone,
    required this.onViewDetails,
    this.compactSticky = false,
    this.horizontalPadding = 16.0,
  });

  final AppLanguage currentLang;
  final VoidCallback onShare;
  final VoidCallback onDone;
  final VoidCallback onViewDetails;
  final bool compactSticky;
  final double horizontalPadding;

  Color _resolveCapsuleBorder(
    KineticColors colors, {
    required bool highContrast,
    required bool useBlur,
  }) {
    if (highContrast) {
      return colors.borderControl;
    }
    if (!useBlur) {
      return colors.borderSubtle;
    }
    return colors.isDark
        ? const Color(0x29FFFFFF)
        : const Color.fromRGBO(60, 60, 67, 0.14);
  }

  Widget _buildStickyBar(BuildContext context, bool isVi) {
    final colors = context.kinetic;
    final pad = MediaQuery.viewPaddingOf(context);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final allowGlass = !highContrast && !reduceTransparency;
    final useNativeGlass = allowGlass && NativeLiquidGlass.enabledOf(context);
    final margin = EdgeInsets.fromLTRB(16, 0, 16, pad.bottom + 8);
    final buttonSlot = Padding(
      padding: const EdgeInsets.all(6),
      child: KineticButton(
        label: isVi ? 'Hoàn thành' : 'Done',
        icon: BladeIcon.iconDataFor(BladeIconName.check),
        variant: KineticButtonVariant.primary,
        height: KineticTokens.buttonHeightHero,
        onPressed: onDone,
      ),
    );
    final scopedButton = NativeLiquidGlassScope(
      enabled: false,
      child: GlassSurfaceScope(insideGlass: true, child: buttonSlot),
    );
    if (useNativeGlass) {
      return Container(
        margin: margin,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: NativeGlassPanelBackdrop(
                dark: colors.isDark,
                capsule: true,
                tint: colors.isDark ? const Color(0x0AFFFFFF) : null,
              ),
            ),
            scopedButton,
          ],
        ),
      );
    }
    final useBlur = allowGlass && KineticGlassSurface.canRenderGlass(context);
    final glassFill = colors.isDark
        ? const Color(
            0xFF1C1C1E,
          ).withValues(alpha: KineticTokens.scaleGlassAlpha(0xCC / 0xFF))
        : const Color(
            0xFFF2F2F7,
          ).withValues(alpha: KineticTokens.scaleGlassAlpha(0xE0 / 0xFF));
    const capsuleRadius = KineticTokens.radiusPill;
    final borderRadius = BorderRadius.circular(capsuleRadius);
    final borderColor = _resolveCapsuleBorder(
      colors,
      highContrast: highContrast,
      useBlur: useBlur,
    );
    final shape = RoundedSuperellipseBorder(
      borderRadius: borderRadius,
      side: BorderSide(color: borderColor, width: highContrast ? 1.5 : 0.75),
    );
    if (!useBlur) {
      return Container(
        margin: margin,
        decoration: ShapeDecoration(
          color: colors.surface1,
          shape: shape,
          shadows: highContrast ? null : KineticTokens.shadowCardLight(),
        ),
        child: buttonSlot,
      );
    }
    return Container(
      margin: margin,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: borderRadius),
        shadows: KineticTokens.shadowGlassPanel(const Color(0xFF0F172A)),
      ),
      child: ClipRSuperellipse(
        borderRadius: borderRadius,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: KineticTokens.blurPill,
                  sigmaY: KineticTokens.blurPill,
                ),
                child: DecoratedBox(
                  decoration: ShapeDecoration(color: glassFill, shape: shape),
                ),
              ),
            ),
            CustomPaint(
              foregroundPainter: OpticalEdgePainter(
                radius: capsuleRadius,
                dark: colors.isDark,
              ),
              child: scopedButton,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    if (compactSticky) {
      return _buildStickyBar(context, isVi);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        KineticButton(
          label: isVi ? 'Hoàn thành' : 'Done',
          icon: BladeIcon.iconDataFor(BladeIconName.check),
          variant: KineticButtonVariant.primary,
          height: KineticTokens.buttonHeightHero,
          onPressed: onDone,
        ),
        const SizedBox(height: KineticTokens.spaceSM),
        KineticButton(
          label: isVi ? 'Chia sẻ buổi tập' : 'Share workout',
          icon: BladeIcon.iconDataFor(BladeIconName.share),
          variant: KineticButtonVariant.secondary,
          height: KineticTokens.buttonHeightHero,
          onPressed: onShare,
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        KineticButton(
          label: isVi ? 'Xem chi tiết buổi tập' : 'View workout details',
          icon: BladeIcon.iconDataFor(BladeIconName.pulse),
          variant: KineticButtonVariant.ghost,
          height: KineticTokens.buttonHeight,
          onPressed: onViewDetails,
        ),
      ],
    );
  }
}
