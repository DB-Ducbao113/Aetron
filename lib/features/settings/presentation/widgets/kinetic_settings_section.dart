import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class KineticSettingsSectionGroup extends StatelessWidget {
  const KineticSettingsSectionGroup({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final hairlineColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final hairlineThickness = highContrast ? 1.2 : 0.5;
    const radius = KineticTokens.radiusInsetGrouped;

    final groupContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i != children.length - 1)
            KineticHairline(
              indent: 60.0,
              thickness: hairlineThickness,
              color: hairlineColor,
            ),
        ],
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: KineticTokens.spaceSM,
              bottom: KineticTokens.spaceXS,
            ),
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.sectionEyebrow.copyWith(
                color: colors.textMuted,
              ),
            ),
          ),
        ),
        KineticCard(
          useLiquidGlass: false,
          borderRadius: radius,
          padding: EdgeInsets.zero,
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(radius),
            child: groupContent,
          ),
        ),
      ],
    );
  }
}

class KineticSettingsTile extends StatelessWidget {
  const KineticSettingsTile({
    super.key,
    this.icon,
    required this.title,
    this.subtitle = '',
    this.accentColor,
    this.trailingValue,
    this.trailing,
    this.showChevron = false,
    this.onTap,
    this.bladeIcon,
    this.danger = false,
    this.enabled = true,
    this.semanticLabel,
    this.mergeTrailingSemantics = false,
  });

  final IconData? icon;
  final String title;
  final String subtitle;
  final Color? accentColor;
  final String? trailingValue;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback? onTap;
  final BladeIconName? bladeIcon;
  final bool danger;
  final bool enabled;
  final String? semanticLabel;
  final bool mergeTrailingSemantics;

  Widget? _buildLeading(
    KineticColors colors,
    Color effectiveColor,
    bool isIOS,
  ) {
    final Widget glyph;
    if (bladeIcon != null) {
      glyph = BladeIcon(
        bladeIcon!,
        size: 17.0,
        color: effectiveColor,
        strokeWidth: 1.7,
      );
    } else if (icon != null) {
      glyph = buildNativeMappedIcon(
        isIOS: isIOS,
        icon: icon!,
        size: 17.0,
        color: effectiveColor,
        strokeWidth: 1.7,
      );
    } else {
      return null;
    }
    return ExcludeSemantics(
      child: Container(
        width: 32.0,
        height: 32.0,
        decoration: ShapeDecoration(
          color: effectiveColor.withValues(alpha: colors.isDark ? 0.18 : 0.12),
          shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
        ),
        child: Center(child: glyph),
      ),
    );
  }

  Widget? _buildTrailing(
    KineticColors colors,
    bool interactive,
    double maxValueWidth,
  ) {
    if (trailing != null) {
      return trailing;
    }
    final hasValue = trailingValue != null && trailingValue!.isNotEmpty;
    final hasChevron = showChevron && interactive;
    if (!hasValue && !hasChevron) {
      return null;
    }
    final chevronColor = danger ? colors.dangerText : colors.textMuted;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasValue)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxValueWidth),
              child: Text(
                trailingValue!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: KineticTypography.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          if (hasValue && hasChevron) const SizedBox(width: 4.0),
          if (hasChevron)
            BladeIcon(BladeIconName.chevR, size: 16.0, color: chevronColor),
        ],
      ),
    );
  }

  String _resolveSemanticLabel() {
    if (semanticLabel != null && semanticLabel!.isNotEmpty) {
      return semanticLabel!;
    }
    final parts = <String>[title];
    if (subtitle.isNotEmpty) {
      parts.add(subtitle);
    }
    if (trailingValue != null && trailingValue!.isNotEmpty) {
      parts.add(trailingValue!);
    }
    return parts.join(', ');
  }

  Color _resolveTitleColor(KineticColors colors, Color effectiveColor) {
    if (!enabled) {
      return colors.textMuted;
    }
    return danger ? effectiveColor : colors.textPrimary;
  }

  Widget _buildTitleBlock(KineticColors colors, Color effectiveColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.bodyLarge.copyWith(
            fontSize: 15.0,
            fontWeight: FontWeight.w500,
            color: _resolveTitleColor(colors, effectiveColor),
            height: 1.3,
          ),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 2.0),
          Text(
            subtitle,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final interactive = enabled && onTap != null;
    final effectiveColor = danger
        ? colors.dangerText
        : (accentColor ?? colors.primary);
    final width = MediaQuery.sizeOf(context).width;
    final maxValueWidth = width < 360.0 ? 108.0 : 136.0;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final leadingWidget = _buildLeading(colors, effectiveColor, isIOS);
    final trailingWidget = _buildTrailing(colors, interactive, maxValueWidth);
    final row = Row(
      children: [
        if (leadingWidget != null) ...[
          leadingWidget,
          const SizedBox(width: 12.0),
        ],
        Expanded(child: _buildTitleBlock(colors, effectiveColor)),
        if (trailingWidget != null) ...[
          const SizedBox(width: 8.0),
          trailingWidget,
        ],
      ],
    );
    final pressable = KineticPressable(
      onTap: interactive ? onTap : null,
      haptic: interactive,
      pressedOpacity: 0.68,
      minHeight: 48.0,
      padding: const EdgeInsets.symmetric(
        horizontal: KineticTokens.spaceMD,
        vertical: 11.0,
      ),
      child: row,
    );
    if (mergeTrailingSemantics) {
      return MergeSemantics(child: pressable);
    }
    return Semantics(
      container: true,
      button: interactive,
      enabled: enabled,
      label: _resolveSemanticLabel(),
      excludeSemantics: true,
      onTap: interactive ? onTap : null,
      child: pressable,
    );
  }
}
