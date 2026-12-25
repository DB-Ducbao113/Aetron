import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_center_record_button.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_nav_tab_item.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_sliding_indicator.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_surface_style.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_tab_spec.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class AetronBottomBarFallback extends StatelessWidget {
  const AetronBottomBarFallback({
    super.key,
    required this.currentIndex,
    required this.lang,
    required this.metrics,
    required this.viewportWidth,
    required this.minimized,
    required this.onChanged,
    this.onExpand,
  });

  final int currentIndex;
  final AppLanguage lang;
  final KineticDockMetrics metrics;
  final double viewportWidth;
  final bool minimized;
  final ValueChanged<int> onChanged;
  final VoidCallback? onExpand;

  static const double _minimizedWidth = 132.0;
  static const double _minimizedHeight = 50.0;
  static const Duration _minimizeDuration = Duration(milliseconds: 360);

  double _iconSizeFor(bool isCompact) {
    if (isCompact) {
      return 20.0;
    }
    return viewportWidth > 415.0 ? 22.0 : 21.0;
  }

  Widget _buildSlot(
    DockTabSpec spec, {
    required bool opaque,
    required bool useGlass,
    required double iconSize,
    required bool isCompact,
    VoidCallback? onTapOverride,
  }) {
    const labelFontSize = 10.5;
    final labelBottomInset = isCompact ? 4.0 : 5.0;
    final selected = currentIndex == spec.tabIndex;
    final label = spec.label(lang);
    final hint = spec.positionHint(lang);
    final handleTap = onTapOverride ?? () => onChanged(spec.tabIndex);
    if (spec.isRecordAction) {
      return DockCenterRecordButton(
        selected: selected,
        label: label,
        positionHint: hint,
        orbSize: isCompact ? 30.0 : 32.0,
        iconSize: isCompact ? 17.0 : 18.0,
        fontSize: labelFontSize,
        labelBottomInset: labelBottomInset,
        opaque: opaque,
        useGlass: useGlass,
        onTap: handleTap,
      );
    }
    return DockNavTabItem(
      bladeIcon: spec.icon,
      isAnalytics: spec.isAnalytics,
      label: label,
      positionHint: hint,
      selected: selected,
      fontSize: labelFontSize,
      iconSize: iconSize,
      labelBottomInset: labelBottomInset,
      onTap: handleTap,
    );
  }

  Widget _buildTrack({
    required double fullWidth,
    required double capsuleRadius,
    required bool opaque,
    required bool useGlass,
    required double iconSize,
    required bool isCompact,
    required bool isMinimized,
  }) {
    if (isMinimized) {
      final activeSpec = kDockTabSpecs.firstWhere(
        (spec) => spec.tabIndex == currentIndex,
        orElse: () => kDockTabSpecs.first,
      );
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0),
        child: Center(
          child: _buildSlot(
            activeSpec,
            opaque: opaque,
            useGlass: useGlass,
            iconSize: iconSize,
            isCompact: true,
            onTapOverride: onExpand ?? () => onChanged(activeSpec.tabIndex),
          ),
        ),
      );
    }
    return OverflowBox(
      minWidth: fullWidth,
      maxWidth: fullWidth,
      minHeight: metrics.height,
      maxHeight: metrics.height,
      alignment: AlignmentDirectional.centerStart,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DockSlidingIndicator(
            currentIndex: currentIndex,
            pillRadius: math.max(KineticTokens.radiusMin, capsuleRadius - 4.0),
            opaque: opaque,
            useGlass: useGlass,
          ),
          Row(
            children: [
              for (final spec in kDockTabSpecs)
                Expanded(
                  child: _buildSlot(
                    spec,
                    opaque: opaque,
                    useGlass: useGlass,
                    iconSize: iconSize,
                    isCompact: isCompact,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final opaque =
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    final useGlass = KineticGlassSurface.canRenderGlass(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final isMinimized = minimized && currentIndex != 1;
    final targetHeight = isMinimized
        ? math.min(_minimizedHeight, metrics.height)
        : metrics.height;
    final capsuleRadius = targetHeight / 2;
    final radius = BorderRadius.circular(capsuleRadius);
    final isCompact = metrics.height < KineticTokens.bottomDockHeight;
    final iconSize = _iconSizeFor(isCompact);
    final duration = reduceMotion ? Duration.zero : _minimizeDuration;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fullWidth = constraints.maxWidth;
        final targetWidth = isMinimized
            ? math.min(_minimizedWidth, fullWidth)
            : fullWidth;
        final innerSurface = DecoratedBox(
          decoration: dockSurfaceDecoration(
            colors,
            radius: radius,
            opaque: opaque,
            useGlass: useGlass,
          ),
          child: CustomPaint(
            foregroundPainter: opaque || !useGlass
                ? null
                : OpticalEdgePainter(
                    radius: capsuleRadius,
                    dark: colors.isDark,
                  ),
            child: NativeLiquidGlassScope(
              enabled: false,
              child: GlassSurfaceScope(
                insideGlass: true,
                child: _buildTrack(
                  fullWidth: fullWidth,
                  capsuleRadius: capsuleRadius,
                  opaque: opaque,
                  useGlass: useGlass,
                  iconSize: iconSize,
                  isCompact: isCompact,
                  isMinimized: isMinimized,
                ),
              ),
            ),
          ),
        );
        final clipped = ClipRRect(
          borderRadius: radius,
          child: useGlass
              ? BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: KineticTokens.blurPill,
                    sigmaY: KineticTokens.blurPill,
                  ),
                  child: innerSurface,
                )
              : innerSurface,
        );
        return Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedContainer(
            duration: duration,
            curve: reduceMotion ? Curves.linear : Curves.easeOutBack,
            width: targetWidth,
            height: targetHeight,
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: dockOuterShadows(colors, opaque: opaque),
            ),
            child: clipped,
          ),
        );
      },
    );
  }
}
