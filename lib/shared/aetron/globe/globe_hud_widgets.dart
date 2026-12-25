import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

String _resolvePrimaryChipLabel(bool compactWidth, bool isVi) {
  if (compactWidth) {
    return 'GPS';
  }
  return isVi ? 'Định vị GPS' : 'GPS tracking';
}

String _resolveSyncChipLabel(bool compactWidth, bool isVi) {
  if (compactWidth) {
    return isVi ? 'Đồng bộ' : 'Sync';
  }
  return isVi ? 'Đồng bộ trực tiếp' : 'Live sync';
}

class GlobeStatusPill extends StatelessWidget {
  const GlobeStatusPill({
    super.key,
    required this.label,
    required this.colors,
    required this.highContrast,
  });

  final String label;
  final KineticColors colors;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final dotShadows = highContrast
        ? null
        : <BoxShadow>[
            BoxShadow(
              color: colors.primary.withValues(alpha: 0.55),
              blurRadius: 6.0,
            ),
          ];

    final useOpaque =
        highContrast ||
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    final pillBackground = useOpaque
        ? colors.surface2
        : colors.surface2.withValues(
            alpha: KineticTokens.scaleGlassAlpha(0.88),
          );
    return Semantics(
      liveRegion: true,
      container: true,
      child: KineticGlassSurface(
        borderRadius: KineticTokens.radiusPill,
        sigma: KineticTokens.blurDroplet,
        backgroundColor: pillBackground,
        borderColor: borderColor,
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7.0,
              height: 7.0,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
                boxShadow: dotShadows,
              ),
            ),
            const SizedBox(width: 7.0),
            Flexible(
              fit: FlexFit.loose,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.unitLabel.copyWith(
                  color: colors.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GlobeTopBar extends StatelessWidget {
  const GlobeTopBar({
    super.key,
    required this.showClose,
    required this.onClose,
    required this.statusLabel,
    required this.colors,
    required this.highContrast,
    required this.isVi,
    required this.centerPill,
  });

  final bool showClose;
  final VoidCallback onClose;
  final String statusLabel;
  final KineticColors colors;
  final bool highContrast;
  final bool isVi;
  final bool centerPill;

  @override
  Widget build(BuildContext context) {
    final horizontalInset = showClose ? 60.0 : 16.0;
    return SizedBox(
      height: KineticTokens.minTouchTarget,
      child: Stack(
        alignment: centerPill ? Alignment.center : Alignment.centerLeft,
        children: [
          if (showClose)
            PositionedDirectional(
              start: 12.0,
              child: KineticGlassIconButton(
                label: isVi ? 'Đóng' : 'Close',
                size: KineticTokens.minTouchTarget,
                visualSize: KineticTokens.iconControlVisualSize,
                blurBackdrop: true,
                onPressed: onClose,
                icon: BladeIcon(
                  BladeIconName.x,
                  size: 17.0,
                  color: colors.textPrimary,
                ),
              ),
            ),
          if (centerPill)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalInset),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: GlobeStatusPill(
                  label: statusLabel,
                  colors: colors,
                  highContrast: highContrast,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class GlobeCapabilityRow extends StatelessWidget {
  const GlobeCapabilityRow({
    super.key,
    required this.compactWidth,
    required this.isVi,
    required this.colors,
    required this.highContrast,
  });

  final bool compactWidth;
  final bool isVi;
  final KineticColors colors;
  final bool highContrast;

  Widget _buildBadge({
    required BladeIconName icon,
    required String label,
    required String semanticLabel,
  }) {
    final borderSide = BorderSide(
      color: highContrast ? colors.borderControl : colors.borderSubtle,
      width: highContrast ? 1.5 : 0.5,
    );
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
        decoration: ShapeDecoration(
          color: colors.surface2,
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusLG,
            side: borderSide,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BladeIcon(icon, size: 14.0, color: colors.primary),
            const SizedBox(width: 6.0),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: KineticTypography.unitLabel.copyWith(
                    color: colors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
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
    final gpsLabel = _resolvePrimaryChipLabel(compactWidth, isVi);
    final syncLabel = _resolveSyncChipLabel(compactWidth, isVi);
    return Row(
      children: [
        Expanded(
          child: _buildBadge(
            icon: BladeIconName.globe,
            label: gpsLabel,
            semanticLabel: isVi ? 'Định vị GPS' : 'GPS tracking',
          ),
        ),
        const SizedBox(width: 8.0),
        Expanded(
          child: _buildBadge(
            icon: BladeIconName.route,
            label: syncLabel,
            semanticLabel: isVi ? 'Đồng bộ trực tiếp' : 'Live sync',
          ),
        ),
      ],
    );
  }
}
