import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_sliding_selection.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticSegmentedControl extends StatelessWidget {
  const KineticSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.icons = const [],
    this.height = KineticTokens.minTouchTarget,
    this.preferNativeGlass = true,
    this.semanticLabel,
  });

  final List<String> labels;
  final List<BladeIconName> icons;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double height;
  final bool preferNativeGlass;
  final String? semanticLabel;

  Widget _buildSegment({
    required BuildContext context,
    required KineticColors colors,
    required int index,
    required int safeIndex,
    required double resolvedHeight,
  }) {
    final label = labels[index];
    final isSelected = index == safeIndex;
    final hasIcon = index < icons.length;
    final fg = isSelected ? colors.textPrimary : colors.textSecondary;

    void handleTap() {
      if (isSelected) {
        return;
      }
      HapticFeedback.selectionClick();
      onChanged(index);
    }

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        excludeSemantics: true,
        onTap: handleTap,
        child: KineticPressable(
          onTap: handleTap,
          pressedOpacity: 0.72,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          child: SizedBox(
            height: resolvedHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasIcon) ...[
                    BladeIcon(icons[index], size: 15, color: fg),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.segmentedLabel.copyWith(
                        color: fg,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleNativeChanged(int index, int safeIndex) {
    if (index >= 0 && index < labels.length && index != safeIndex) {
      onChanged(index);
    }
  }

  Widget _buildNative(double resolvedHeight, int safeIndex) {
    final symbols = icons
        .map((name) => BladeIcon.sfSymbolFor(name))
        .toList(growable: false);
    return Semantics(
      container: true,
      label: semanticLabel,
      child: SizedBox(
        height: resolvedHeight,
        child: NativeGlassSegmentedControl(
          labels: labels,
          symbols: symbols,
          selectedIndex: safeIndex,
          onChanged: (index) => _handleNativeChanged(index, safeIndex),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) {
      return const SizedBox.shrink();
    }
    final resolvedHeight = math.max(height, KineticTokens.minTouchTarget);
    final safeIndex = selectedIndex.clamp(0, labels.length - 1);

    if (preferNativeGlass && NativeLiquidGlass.enabledOf(context)) {
      return _buildNative(resolvedHeight, safeIndex);
    }

    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final useGlassInner =
        GlassSurfaceScope.isInsideGlass(context) &&
        !highContrast &&
        !reduceTransparency;
    final fallbackTrack = colors.isDark ? colors.surface1 : colors.surface2;
    final fallbackBorder = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final trackColor = useGlassInner
        ? colors.glassInnerSurface(context, subtle: true)
        : fallbackTrack;
    final borderColor = useGlassInner
        ? colors.glassInnerBorder(context)
        : fallbackBorder;

    return Semantics(
      container: true,
      label: semanticLabel,
      child: Container(
        height: resolvedHeight,
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          border: Border.all(
            color: borderColor,
            width: highContrast ? 1.5 : 1.0,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: KineticSlidingSelection(
                  index: safeIndex,
                  count: labels.length,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    _buildSegment(
                      context: context,
                      colors: colors,
                      index: i,
                      safeIndex: safeIndex,
                      resolvedHeight: resolvedHeight,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
