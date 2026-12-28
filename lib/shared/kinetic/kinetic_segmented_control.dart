import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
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

  BoxDecoration _buildLensDecoration(
    BuildContext context,
    KineticColors colors,
  ) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final solidFallback = highContrast || reduceTransparency;
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    if (solidFallback) {
      return BoxDecoration(
        color: colors.surface1,
        border: Border.all(color: colors.primary, width: 1.5),
        borderRadius: pillRadius,
      );
    }
    final isDark = colors.isDark;
    final fillColor = isIOS || isDark ? colors.recessedPill : colors.surface1;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color.fromRGBO(60, 60, 67, 0.12);
    final shadows = isDark
        ? null
        : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ];
    return BoxDecoration(
      color: fillColor,
      border: Border.all(color: borderColor, width: 0.75),
      boxShadow: shadows,
      borderRadius: pillRadius,
    );
  }

  Widget _buildSegment({
    required KineticColors colors,
    required SelectionItemView<int> view,
    required double innerHeight,
  }) {
    final index = view.id;
    final label = labels[index];
    final isHighlighted = view.isCommittedMatch || view.isPreviewCandidate;
    final hasIcon = index < icons.length;
    final fg = isHighlighted ? colors.textPrimary : colors.textSecondary;

    return SizedBox(
      key: view.layoutKey,
      height: innerHeight,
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
                  fontWeight: isHighlighted ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ],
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
    final innerHeight = math.max(resolvedHeight - 8, 36.0);

    return Semantics(
      container: true,
      label: semanticLabel,
      child: Container(
        height: resolvedHeight,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          border: Border.all(
            color: borderColor,
            width: highContrast ? 1.5 : 1.0,
          ),
        ),
        child: KineticDragSelection<int>(
          snapshot: SelectionSnapshot<int>(
            items: [
              for (var i = 0; i < labels.length; i++)
                SelectionItem<int>(id: i, label: labels[i]),
            ],
            visualMatchIds: {safeIndex},
            lensAnchorId: safeIndex,
          ),
          expandItems: true,
          lensRadius: KineticTokens.radiusPill,
          lensDecoration: _buildLensDecoration(context, colors),
          feedback: HapticFeedback.selectionClick,
          commitFeedback: true,
          notifySameValue: false,
          isSameValue: (id) => id == safeIndex,
          onCommit: onChanged,
          itemBuilder: (context, view) => _buildSegment(
            colors: colors,
            view: view,
            innerHeight: innerHeight,
          ),
        ),
      ),
    );
  }
}
