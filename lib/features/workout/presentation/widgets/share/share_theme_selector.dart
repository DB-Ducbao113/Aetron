import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const double _focusHaloGap = 2.0;

class ShareThemeSelector extends StatelessWidget {
  const ShareThemeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.isVi,
    this.enabled = true,
  });

  final ShareCardTheme selected;
  final ValueChanged<ShareCardTheme> onChanged;
  final bool isVi;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final selectorLabel = isVi ? 'Giao diện thẻ thành tích' : 'Poster theme';
    final content = KineticDragSelection<ShareCardTheme>(
      scrollable: true,
      itemSpacing: 8,
      lensRadius: KineticTokens.radiusPill,
      showLensOnlyWhileDragging: true,
      snapshot: SelectionSnapshot<ShareCardTheme>(
        items: [
          for (final theme in ShareCardTheme.values)
            SelectionItem<ShareCardTheme>(
              id: theme,
              label: shareCardThemeLabel(theme, isVi: isVi),
              enabled: enabled,
            ),
        ],
        visualMatchIds: {selected},
        lensAnchorId: selected,
      ),
      feedback: HapticFeedback.selectionClick,
      commitFeedback: true,
      notifySameValue: false,
      isSameValue: (id) => id == selected,
      onCommit: onChanged,
      itemBuilder: (context, view) => _ShareThemePill(
        key: view.layoutKey,
        theme: view.id,
        isSelected: view.isCommittedMatch || view.isPreviewCandidate,
        isVi: isVi,
      ),
    );

    if (!enabled) {
      return Semantics(
        container: true,
        label: selectorLabel,
        value: shareCardThemeLabel(selected, isVi: isVi),
        enabled: false,
        excludeSemantics: true,
        child: ExcludeFocus(
          excluding: true,
          child: Opacity(
            opacity: 0.55,
            child: AbsorbPointer(absorbing: true, child: content),
          ),
        ),
      );
    }

    return Semantics(container: true, label: selectorLabel, child: content);
  }
}

class _ShareThemePill extends StatelessWidget {
  const _ShareThemePill({
    super.key,
    required this.theme,
    required this.isSelected,
    required this.isVi,
  });

  final ShareCardTheme theme;
  final bool isSelected;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final palette = resolveShareCardPalette(theme);
    final label = shareCardThemeLabel(theme, isVi: isVi);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = reduceMotion ? Duration.zero : KineticTokens.motionTab;
    final radius = BorderRadius.circular(KineticTokens.radiusPill);
    final bgColor = isSelected
        ? colors.glassInnerTint(
            context,
            colors.primary,
            opaqueFallback: colors.primaryTint,
          )
        : colors.glassInnerSurface(context, subtle: true);
    final borderColor = _resolveBorderColor(
      context,
      colors,
      isSelected: isSelected,
      highContrast: highContrast,
    );
    final borderWidth = isSelected || highContrast ? 1.5 : 0.5;
    final innerMinHeight = KineticTokens.minTouchTarget - _focusHaloGap * 2;

    return Padding(
      padding: const EdgeInsets.all(_focusHaloGap),
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        constraints: BoxConstraints(minHeight: innerMinHeight),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: radius,
          border: Border.all(color: borderColor, width: borderWidth),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.swatchColor,
                border: Border.all(
                  color: colors.borderControlOnSurface2,
                  width: 1.2,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.label.copyWith(
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              BladeIcon(
                BladeIconName.check,
                size: 13,
                color: colors.textPrimary,
                strokeWidth: 2.2,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Color _resolveBorderColor(
  BuildContext context,
  KineticColors colors, {
  required bool isSelected,
  required bool highContrast,
}) {
  if (highContrast) {
    return isSelected ? colors.primary : colors.borderControl;
  }
  return isSelected ? colors.primary : colors.glassInnerBorder(context);
}
