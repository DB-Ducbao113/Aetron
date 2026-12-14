import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_surface_style.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_tab_spec.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/analytics_navigation_icon.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';

class SidebarNavItem extends StatefulWidget {
  const SidebarNavItem({
    super.key,
    required this.spec,
    required this.lang,
    required this.selected,
    required this.expandFactor,
    required this.opaque,
    required this.useGlass,
    required this.innerRadius,
    required this.onTap,
  });

  final DockTabSpec spec;
  final AppLanguage lang;
  final bool selected;
  final double expandFactor;
  final bool opaque;
  final bool useGlass;
  final double innerRadius;
  final VoidCallback onTap;

  @override
  State<SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<SidebarNavItem> {
  bool _hovered = false;

  ShapeDecoration _recordSelectedDecoration(
    KineticColors colors,
    BorderRadius radius,
  ) {
    final alpha = colors.isDark ? 0.16 : 0.10;
    final fill = widget.opaque
        ? colors.primaryTint
        : colors.primary.withValues(alpha: alpha);
    final side = widget.opaque
        ? BorderSide(color: colors.primary, width: 1.5)
        : BorderSide.none;
    return ShapeDecoration(
      color: fill,
      shape: RoundedSuperellipseBorder(borderRadius: radius, side: side),
    );
  }

  ShapeDecoration _itemDecoration(KineticColors colors) {
    final radius = BorderRadius.circular(widget.innerRadius);
    if (widget.selected) {
      return widget.spec.isRecordAction
          ? _recordSelectedDecoration(colors, radius)
          : sidebarSelectedDecoration(
              colors,
              radius: radius,
              opaque: widget.opaque,
              useGlass: widget.useGlass,
            );
    }
    final hoverAlpha = colors.isDark ? 0.16 : 0.14;
    final hoverColor = _hovered
        ? colors.primary.withValues(alpha: hoverAlpha)
        : null;
    return ShapeDecoration(
      color: hoverColor,
      shape: RoundedSuperellipseBorder(borderRadius: radius),
    );
  }

  Widget _buildIconAnchor(KineticColors colors) {
    if (widget.spec.isRecordAction) {
      return SizedBox.square(
        dimension: KineticTokens.minTouchTarget,
        child: Center(
          child: SizedBox.square(
            dimension: KineticTokens.bottomDockCenterOrbSize,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accentFill,
                border: widget.opaque
                    ? Border.all(color: colors.borderControl, width: 1.5)
                    : null,
              ),
              child: const Center(
                child: BladeIcon(
                  BladeIconName.plus,
                  size: 18.0,
                  color: Colors.white,
                  strokeWidth: 2.2,
                ),
              ),
            ),
          ),
        ),
      );
    }
    final iconColor = widget.selected
        ? colors.primary
        : colors.textMutedOnGlass;
    return SizedBox.square(
      dimension: KineticTokens.minTouchTarget,
      child: Center(
        child: widget.spec.isAnalytics
            ? AnalyticsNavigationIcon(
                size: 21.0,
                color: iconColor,
                strokeWidth: widget.selected ? 1.9 : 1.65,
              )
            : BladeIcon(
                widget.spec.icon,
                size: 21.0,
                color: iconColor,
                strokeWidth: widget.selected ? 1.9 : 1.65,
              ),
      ),
    );
  }

  Color _resolveLabelColor(KineticColors colors) {
    if (widget.selected) {
      return colors.primary;
    }
    return widget.spec.isRecordAction
        ? colors.textPrimary
        : colors.textSecondary;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final label = widget.spec.label(widget.lang);
    final labelOpacity = ((widget.expandFactor - 0.18) / 0.82).clamp(0.0, 1.0);
    final row = DecoratedBox(
      decoration: _itemDecoration(colors),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: KineticTokens.minTouchTarget,
        ),
        child: Row(
          children: [
            const SizedBox(width: 4.0),
            _buildIconAnchor(colors),
            if (widget.expandFactor > 0.18)
              Expanded(
                child: ClipRect(
                  child: Opacity(
                    opacity: labelOpacity,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6.0, right: 10.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: ExcludeSemantics(
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: KineticTypography.label.copyWith(
                                  color: _resolveLabelColor(colors),
                                  fontSize: 13.5,
                                  fontWeight: widget.selected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          if (widget.selected &&
                              !widget.spec.isRecordAction) ...[
                            const SizedBox(width: 6.0),
                            SizedBox.square(
                              dimension: 6.0,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final interactive = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: KineticPressable(
        onTap: widget.onTap,
        pressedOpacity: 0.72,
        borderRadius: BorderRadius.circular(widget.innerRadius),
        child: row,
      ),
    );

    return Semantics(
      container: true,
      selected: widget.selected,
      button: true,
      label: label,
      hint: widget.spec.positionHint(widget.lang),
      child: interactive,
    );
  }
}
