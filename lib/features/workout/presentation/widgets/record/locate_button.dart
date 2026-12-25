import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const double _kLocateOrbVisualSize = 38.0;

class LocateButton extends StatelessWidget {
  const LocateButton({
    super.key,
    required this.onPressed,
    required this.isFollowEnabled,
    this.isVi = true,
  });

  final VoidCallback onPressed;
  final bool isFollowEnabled;
  final bool isVi;

  String _resolveLabel() {
    if (isVi) {
      return isFollowEnabled
          ? 'Đang theo dõi vị trí'
          : 'Đưa bản đồ về vị trí hiện tại';
    }
    return isFollowEnabled ? 'Following location' : 'Center on my location';
  }

  void _handleOpaqueTap() {
    HapticFeedback.selectionClick();
    onPressed();
  }

  Widget _buildOpaqueOrb(
    KineticColors colors, {
    required String label,
    required Color foreground,
    required bool highContrast,
  }) {
    final borderColor = isFollowEnabled ? colors.primary : colors.borderControl;
    final orb = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surface1,
        border: Border.all(color: borderColor, width: highContrast ? 1.5 : 1.0),
      ),
      child: SizedBox.square(
        dimension: _kLocateOrbVisualSize,
        child: Center(
          child: BladeIcon(
            BladeIconName.gps,
            color: foreground,
            size: 18,
            strokeWidth: 1.7,
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      toggled: isFollowEnabled,
      label: label,
      excludeSemantics: true,
      onTap: _handleOpaqueTap,
      child: SizedBox.square(
        dimension: KineticTokens.minTouchTarget,
        child: KineticPressable(
          onTap: _handleOpaqueTap,
          pressedOpacity: 0.84,
          padding: const EdgeInsets.all(2.5),
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          child: Center(child: orb),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final label = _resolveLabel();
    final foreground = isFollowEnabled ? colors.primary : colors.textPrimary;

    if (opaque) {
      return _buildOpaqueOrb(
        colors,
        label: label,
        foreground: foreground,
        highContrast: highContrast,
      );
    }

    if (NativeLiquidGlass.enabledOf(context) &&
        !GlassSurfaceScope.isInsideGlass(context)) {
      return SizedBox.square(
        dimension: KineticTokens.minTouchTarget,
        child: NativeGlassControl(
          properties: <String, Object?>{
            'kind': 'button',
            'surfaceStyle': 'regular',
            'label': label,
            'symbol': BladeIcon.sfSymbolFor(
              BladeIconName.gps,
              active: isFollowEnabled,
            ),
            'iconSize': 17.0,
            'visualSize': _kLocateOrbVisualSize,
            'active': isFollowEnabled,
            'accent': colors.primary.toARGB32(),
            'foreground': foreground.toARGB32(),
            'dark': colors.isDark,
            'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
          },
          onTap: (_) => onPressed(),
        ),
      );
    }

    return KineticGlassIconButton(
      label: label,
      onPressed: onPressed,
      size: KineticTokens.minTouchTarget,
      visualSize: _kLocateOrbVisualSize,
      active: isFollowEnabled,
      blurBackdrop: true,
      icon: BladeIcon(
        BladeIconName.gps,
        color: foreground,
        size: 18,
        strokeWidth: 1.7,
      ),
    );
  }
}
