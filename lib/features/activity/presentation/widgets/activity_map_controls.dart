import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_control_orbs.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class ActivityMapControls extends StatelessWidget {
  const ActivityMapControls({
    super.key,
    required this.currentLang,
    required this.onRecenter,
    this.headingDegrees,
    this.mapRotationDegrees = 0,
    this.onResetNorth,
  });

  final AppLanguage currentLang;
  final VoidCallback onRecenter;
  final double? headingDegrees;
  final double mapRotationDegrees;
  final VoidCallback? onResetNorth;

  String _layerTooltip(bool isVi, bool isSatellite) {
    if (isVi) {
      return isSatellite ? 'Kiểu bản đồ: Vệ tinh' : 'Kiểu bản đồ: Đường phố';
    }
    return isSatellite ? 'Map style: Satellite' : 'Map style: Streets';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MapDirectionCompass(
          headingDegrees: headingDegrees,
          mapRotationDegrees: mapRotationDegrees,
          isVi: isVi,
          onTap: onResetNorth,
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        AetronMapTypeBuilder(
          builder: (context, mapType) {
            final isSatellite = mapType == AppMapType.satellite;
            return _MapHudDropletButton(
              buttonKey: const Key('activity-map-layer-btn'),
              iconName: BladeIconName.layers,
              iconColor: isSatellite ? colors.primary : colors.textSecondary,
              tooltip: _layerTooltip(isVi, isSatellite),
              isHighlighted: isSatellite,
              onTap: () => showAetronMapStylePicker(
                context: context,
                currentType: mapType,
                currentLang: currentLang,
              ),
            );
          },
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        _MapHudDropletButton(
          buttonKey: const Key('activity-recenter-btn'),
          iconName: BladeIconName.locate,
          iconColor: colors.primary,
          tooltip: isVi ? 'Định vị lại' : 'Recenter map',
          onTap: onRecenter,
        ),
      ],
    );
  }
}

class _MapHudDropletButton extends StatelessWidget {
  const _MapHudDropletButton({
    required this.buttonKey,
    required this.iconName,
    required this.iconColor,
    required this.tooltip,
    required this.onTap,
    this.isHighlighted = false,
  });

  final Key buttonKey;
  final BladeIconName iconName;
  final Color iconColor;
  final String tooltip;
  final VoidCallback onTap;
  final bool isHighlighted;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    if (NativeLiquidGlass.enabledOf(context) &&
        !GlassSurfaceScope.isInsideGlass(context)) {
      return SizedBox.square(
        key: buttonKey,
        dimension: KineticTokens.minTouchTarget,
        child: NativeGlassControl(
          properties: {
            'kind': 'button',
            'surfaceStyle': 'regular',
            'label': tooltip,
            'symbol': BladeIcon.sfSymbolFor(iconName, active: isHighlighted),
            'iconSize': 17.0,
            'visualSize': KineticTokens.iconControlVisualSize,
            'active': isHighlighted,
            'accent': colors.primary.toARGB32(),
            'foreground': iconColor.toARGB32(),
            'dark': colors.isDark,
            'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
          },
          onTap: (_) => onTap(),
        ),
      );
    }
    return KeyedSubtree(
      key: buttonKey,
      child: KineticGlassIconButton(
        label: tooltip,
        active: isHighlighted,
        size: KineticTokens.minTouchTarget,
        visualSize: KineticTokens.iconControlVisualSize,
        onPressed: onTap,
        icon: BladeIcon(iconName, size: 18, color: iconColor),
      ),
    );
  }
}
