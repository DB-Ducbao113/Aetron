import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart' show Theme, Icons, Tooltip;
import 'package:flutter/widgets.dart';

const double _kMapOrbVisualSize = 38.0;
const double _kMapOrbGap = 8.0;

class MapControlOrbs extends StatelessWidget {
  const MapControlOrbs({
    super.key,
    required this.enableTilt,
    this.headingDegrees,
    this.mapRotationDegrees = 0,
    this.onResetNorth,
    required this.is3D,
    required this.selectedType,
    required this.isVi,
    required this.useHorizontalLayout,
    required this.onToggle3D,
    required this.onOpenStylePicker,
  });

  final bool enableTilt;
  final double? headingDegrees;
  final double mapRotationDegrees;
  final VoidCallback? onResetNorth;
  final bool is3D;
  final AppMapType selectedType;
  final bool isVi;
  final bool useHorizontalLayout;
  final VoidCallback onToggle3D;
  final VoidCallback onOpenStylePicker;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      MapDirectionCompass(
        headingDegrees: headingDegrees,
        mapRotationDegrees: mapRotationDegrees,
        onTap: onResetNorth,
        isVi: isVi,
      ),
      SizedBox(
        width: useHorizontalLayout ? _kMapOrbGap : 0,
        height: useHorizontalLayout ? 0 : _kMapOrbGap,
      ),
      if (enableTilt) ...[
        Map3DPerspectiveOrb(is3D: is3D, isVi: isVi, onTap: onToggle3D),
        SizedBox(
          width: useHorizontalLayout ? _kMapOrbGap : 0.0,
          height: useHorizontalLayout ? 0.0 : _kMapOrbGap,
        ),
      ],
      MapLayerPickerOrb(
        selectedType: selectedType,
        isVi: isVi,
        onTap: onOpenStylePicker,
      ),
    ];

    if (useHorizontalLayout) {
      return Row(mainAxisSize: MainAxisSize.min, children: children);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: children);
  }
}

class Map3DPerspectiveOrb extends StatelessWidget {
  const Map3DPerspectiveOrb({
    super.key,
    required this.is3D,
    required this.isVi,
    required this.onTap,
  });

  final bool is3D;
  final bool isVi;
  final VoidCallback onTap;

  String _semanticLabel() {
    if (isVi) {
      return is3D
          ? 'Đang xem 3D, chạm để chuyển sang 2D'
          : 'Đang xem 2D, chạm để chuyển sang 3D';
    }
    return is3D
        ? '3D perspective active, tap for 2D'
        : '2D top-down active, tap for 3D';
  }

  Widget _buildOrbSurface({
    required KineticColors colors,
    required bool highContrast,
    required bool opaque,
    required Color borderColor,
    required Widget content,
  }) {
    if (opaque) {
      return DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.surface1,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            side: BorderSide(
              color: borderColor,
              width: highContrast ? 1.5 : 1.0,
            ),
          ),
        ),
        child: content,
      );
    }
    final bgColor = colors.surface1.withValues(
      alpha: colors.isDark ? 0.82 : 0.86,
    );
    final shadowColor = colors.isDark
        ? const Color(0x40000000)
        : const Color(0x1F1F406E);
    return KineticGlassSurface(
      borderRadius: KineticTokens.radiusPill,
      sigma: KineticTokens.blurDroplet,
      backgroundColor: bgColor,
      borderColor: borderColor,
      emphasis: is3D,
      shadows: <BoxShadow>[
        BoxShadow(
          color: shadowColor,
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final opaque = highContrast || reduceTransparency;
    final restBorder = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final activeInk = !colors.isDark && !highContrast
        ? colors.splitFastest
        : colors.primary;
    final borderColor = is3D ? activeInk : restBorder;
    final textColor = is3D ? activeInk : colors.textPrimary;
    final labelContent = Padding(
      padding: const EdgeInsets.all(4),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            is3D ? '3D' : '2D',
            maxLines: 1,
            style: KineticTypography.tabular(
              KineticTypography.segmentedLabel.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: textColor,
                letterSpacing: 0.2,
              ),
              platform: platform,
            ),
          ),
        ),
      ),
    );
    final orb = SizedBox.square(
      dimension: _kMapOrbVisualSize,
      child: _buildOrbSurface(
        colors: colors,
        highContrast: highContrast,
        opaque: opaque,
        borderColor: borderColor,
        content: labelContent,
      ),
    );

    return KineticPressable(
      key: const Key('map-3d-toggle-btn'),
      onTap: onTap,
      pressedOpacity: 0.82,
      pressedScale: 0.94,
      minWidth: KineticTokens.minTouchTarget,
      minHeight: KineticTokens.minTouchTarget,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: Semantics(
        button: true,
        selected: is3D,
        label: _semanticLabel(),
        excludeSemantics: true,
        onTap: onTap,
        child: Center(child: orb),
      ),
    );
  }
}

class MapLayerPickerOrb extends StatelessWidget {
  const MapLayerPickerOrb({
    super.key,
    required this.selectedType,
    required this.isVi,
    required this.onTap,
  });

  final AppMapType selectedType;
  final bool isVi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isSatellite = selectedType == AppMapType.satellite;
    final iconColor = isSatellite ? colors.primary : colors.textPrimary;
    final tooltip = isVi ? 'Chọn kiểu bản đồ' : 'Select map style';

    if (NativeLiquidGlass.enabledOf(context) &&
        !GlassSurfaceScope.isInsideGlass(context)) {
      return SizedBox.square(
        key: const Key('map-layer-picker-btn'),
        dimension: KineticTokens.minTouchTarget,
        child: NativeGlassControl(
          properties: <String, Object?>{
            'kind': 'button',
            'surfaceStyle': 'regular',
            'label': tooltip,
            'symbol': BladeIcon.sfSymbolFor(
              BladeIconName.layers,
              active: isSatellite,
            ),
            'iconSize': 17.0,
            'visualSize': _kMapOrbVisualSize,
            'active': isSatellite,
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
      key: const Key('map-layer-picker-btn'),
      child: KineticGlassIconButton(
        label: tooltip,
        active: isSatellite,
        size: KineticTokens.minTouchTarget,
        visualSize: _kMapOrbVisualSize,
        blurBackdrop: true,
        onPressed: onTap,
        icon: BladeIcon(BladeIconName.layers, size: 18, color: iconColor),
      ),
    );
  }
}

class MapDirectionCompass extends StatelessWidget {
  const MapDirectionCompass({
    super.key,
    this.headingDegrees,
    this.mapRotationDegrees = 0,
    this.onTap,
    required this.isVi,
  });

  final double? headingDegrees;
  final double mapRotationDegrees;
  final VoidCallback? onTap;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final raw = headingDegrees;
    final heading = raw != null && raw.isFinite && raw >= 0 ? raw % 360 : null;
    final rotation = mapRotationDegrees.isFinite ? mapRotationDegrees : 0.0;
    final label = heading == null
        ? (isVi ? 'Hướng Bắc' : 'North')
        : (isVi
              ? 'Hướng di chuyển: ${heading.round()}°'
              : 'Travel direction: ${heading.round()}°');
    final resetLabel = isVi ? 'Đặt lại hướng Bắc' : 'Reset map to North';
    final dial = SizedBox.square(
      dimension: KineticTokens.minTouchTarget,
      child: Center(
        child: Container(
          width: KineticTokens.iconControlVisualSize,
          height: KineticTokens.iconControlVisualSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.surface1.withValues(alpha: 0.94),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                key: const Key('compass-north-dial'),
                angle: rotation * math.pi / 180,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'N',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 9,
                      ),
                    ),
                  ),
                ),
              ),
              Transform.rotate(
                key: const Key('compass-direction-pointer'),
                angle: ((heading ?? 0) + rotation) * math.pi / 180,
                child: Icon(
                  Icons.navigation_rounded,
                  size: 20,
                  color: colors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      label: label,
      hint: onTap == null ? null : resetLabel,
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: onTap == null ? label : '$label · $resetLabel',
        child: KineticPressable(
          key: const Key('record-direction-compass'),
          onTap: onTap,
          minWidth: KineticTokens.minTouchTarget,
          minHeight: KineticTokens.minTouchTarget,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          child: dial,
        ),
      ),
    );
  }
}
