import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticInsetDivider extends StatelessWidget {
  const KineticInsetDivider({super.key, this.indent = 56, this.endIndent = 0});

  final double indent;
  final double endIndent;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final hairline = highContrast ? 1.0 : (1.0 / dpr).clamp(0.5, 1.0);
    final color = highContrast ? colors.borderControl : colors.borderSubtle;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent, end: endIndent),
      child: SizedBox(
        height: hairline,
        child: ColoredBox(color: color),
      ),
    );
  }
}

class KineticInsetRow extends StatelessWidget {
  const KineticInsetRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leading,
    this.iconColor,
    this.trailingValue,
    this.trailing,
    this.showChevron = true,
    this.isDestructive = false,
    this.enabled = true,
    this.semanticLabel,
    this.borderRadius = 0,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final BladeIconName? leadingIcon;
  final Widget? leading;
  final Color? iconColor;
  final String? trailingValue;
  final Widget? trailing;
  final bool showChevron;
  final bool isDestructive;
  final bool enabled;
  final String? semanticLabel;
  final double borderRadius;
  final VoidCallback? onTap;

  Widget? _buildLeading(KineticColors colors, Color accent) {
    if (leading != null) return leading;
    if (leadingIcon == null) return null;
    final bg = accent.withValues(alpha: colors.isDark ? 0.18 : 0.12);
    return Container(
      width: 30,
      height: 30,
      decoration: ShapeDecoration(
        color: bg,
        shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
      ),
      child: Center(child: BladeIcon(leadingIcon!, size: 16, color: accent)),
    );
  }

  Widget? _buildTrailing(KineticColors colors, bool interactive) {
    if (trailing != null) return trailing;
    final hasValue = trailingValue != null && trailingValue!.isNotEmpty;
    final hasChevron = showChevron && interactive;
    if (!hasValue && !hasChevron) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasValue)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              trailingValue!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
        if (hasValue && hasChevron) const SizedBox(width: 4),
        if (hasChevron)
          BladeIcon(BladeIconName.chevR, size: 16, color: colors.textMuted),
      ],
    );
  }

  String _resolveLabel() =>
      semanticLabel ??
      [
        title,
        if (subtitle != null && subtitle!.isNotEmpty) subtitle!,
        if (trailingValue != null && trailingValue!.isNotEmpty) trailingValue!,
      ].join(', ');

  Color _resolveTitleColor(KineticColors colors) {
    if (!enabled) return colors.textMuted;
    return isDestructive ? colors.dangerText : colors.textPrimary;
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    onTap?.call();
  }

  Widget _buildTitleColumn(KineticColors colors) {
    final hasSub = subtitle != null && subtitle!.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: KineticTypography.bodyMedium.copyWith(
            color: _resolveTitleColor(colors),
            fontWeight: FontWeight.w600,
          ),
        ),
        if (hasSub) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textMuted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _wrapBuiltInSemantics(Widget? built, Widget? custom) {
    if (built == null) return const SizedBox.shrink();
    return custom == null ? ExcludeSemantics(child: built) : built;
  }

  Widget _buildRowBody(
    KineticColors colors, {
    required bool interactive,
    required bool hasCustomSlot,
    required Widget? lead,
    required Widget? trail,
  }) {
    final titleColumn = _buildTitleColumn(colors);
    final labelNode = hasCustomSlot
        ? Semantics(
            button: interactive,
            enabled: enabled,
            label: _resolveLabel(),
            excludeSemantics: true,
            onTap: interactive ? _handleTap : null,
            child: titleColumn,
          )
        : titleColumn;
    return Row(
      children: [
        if (lead != null) ...[
          _wrapBuiltInSemantics(lead, leading),
          const SizedBox(width: 12),
        ],
        Expanded(child: labelNode),
        if (trail != null) ...[
          const SizedBox(width: 8),
          _wrapBuiltInSemantics(trail, trailing),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final interactive = enabled && onTap != null;
    final accent = isDestructive
        ? colors.dangerText
        : (iconColor ?? colors.primary);
    final hasCustomSlot = leading != null || trailing != null;
    final rowButton = interactive && !hasCustomSlot;
    final body = _buildRowBody(
      colors,
      interactive: interactive,
      hasCustomSlot: hasCustomSlot,
      lead: _buildLeading(colors, accent),
      trail: _buildTrailing(colors, interactive),
    );

    return Semantics(
      container: true,
      button: rowButton,
      enabled: enabled,
      label: hasCustomSlot ? null : _resolveLabel(),
      excludeSemantics: !hasCustomSlot,
      onTap: rowButton ? _handleTap : null,
      child: KineticPressable(
        onTap: interactive ? _handleTap : null,
        pressedOpacity: 0.68,
        minHeight: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        borderRadius: borderRadius > 0
            ? BorderRadius.circular(borderRadius)
            : null,
        child: body,
      ),
    );
  }
}
