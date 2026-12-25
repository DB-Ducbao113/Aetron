import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

const double _kFocusStandoff = 3.0;

@immutable
class _OptionCardStyle {
  const _OptionCardStyle({
    required this.fillColor,
    required this.borderColor,
    required this.borderWidth,
    required this.innerBorderWidth,
    required this.badgeFill,
    required this.badgeTextColor,
    required this.iconColor,
  });

  final Color fillColor;
  final Color borderColor;
  final double borderWidth;
  final double innerBorderWidth;
  final Color badgeFill;
  final Color badgeTextColor;
  final Color iconColor;

  static _OptionCardStyle resolve(
    BuildContext context,
    KineticColors colors, {
    required bool isSelected,
    required bool highContrast,
  }) {
    final fillAlpha = colors.isDark ? 0.18 : 0.12;
    final badgeAlpha = colors.isDark ? 0.26 : 0.16;
    final selectedFill = colors.glassInnerTint(
      context,
      colors.primary,
      opaqueFallback: Color.alphaBlend(
        colors.primary.withValues(alpha: fillAlpha),
        colors.surface1,
      ),
    );
    final selectedBadgeFill = colors.glassInnerTint(
      context,
      colors.primary,
      opaqueFallback: Color.alphaBlend(
        colors.primary.withValues(alpha: badgeAlpha),
        colors.surface1,
      ),
    );
    final restBorder = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    return _OptionCardStyle(
      fillColor: isSelected
          ? selectedFill
          : colors.glassInnerSurface(context, subtle: true),
      borderColor: isSelected ? colors.primary : restBorder,
      borderWidth: isSelected || highContrast ? 1.5 : 0.5,
      innerBorderWidth: highContrast ? 1.2 : 0.5,
      badgeFill: isSelected
          ? selectedBadgeFill
          : colors.glassInnerSurface(context),
      badgeTextColor: isSelected ? colors.textPrimary : colors.textSecondary,
      iconColor: isSelected ? colors.primary : colors.textSecondary,
    );
  }
}

class MapStyleOptionCard extends StatelessWidget {
  const MapStyleOptionCard({
    super.key,
    required this.optionKey,
    required this.iconName,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.isSelected,
    required this.enabled,
    required this.radius,
    required this.onTap,
  });

  final Key optionKey;
  final BladeIconName iconName;
  final String title;
  final String subtitle;
  final String badge;
  final bool isSelected;
  final bool enabled;
  final double radius;
  final VoidCallback onTap;

  Widget _buildLeadingIcon(
    BuildContext context,
    KineticColors colors,
    _OptionCardStyle style,
  ) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: colors.glassInnerSurface(context),
      border: Border.all(
        color: style.borderColor,
        width: style.innerBorderWidth,
      ),
    ),
    child: Center(child: BladeIcon(iconName, color: style.iconColor, size: 20)),
  );

  Widget _buildBadge(_OptionCardStyle style) => DecoratedBox(
    decoration: ShapeDecoration(
      color: style.badgeFill,
      shape: KineticTokens.squircleBorder(
        6,
        side: BorderSide(
          color: style.borderColor,
          width: style.innerBorderWidth,
        ),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              badge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: style.badgeTextColor,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildLabels(KineticColors colors, _OptionCardStyle style) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.bodyMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          _buildBadge(style),
        ],
      ),
      const SizedBox(height: 3),
      Text(
        subtitle,
        style: KineticTypography.bodySmall.copyWith(
          color: colors.textSecondary,
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final style = _OptionCardStyle.resolve(
      context,
      colors,
      isSelected: isSelected,
      highContrast: highContrast,
    );
    final tapHandler = enabled ? onTap : null;

    return KineticPressable(
      key: optionKey,
      onTap: tapHandler,
      haptic: true,
      pressedOpacity: 0.78,
      minHeight: 56,
      padding: const EdgeInsets.all(_kFocusStandoff),
      borderRadius: BorderRadius.circular(radius + _kFocusStandoff),
      child: Semantics(
        button: true,
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        enabled: enabled,
        label: '$title, $badge, $subtitle',
        excludeSemantics: true,
        onTap: tapHandler,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: style.fillColor,
            shape: KineticTokens.squircleBorder(
              radius,
              side: BorderSide(
                color: style.borderColor,
                width: style.borderWidth,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
            child: Row(
              children: [
                _buildLeadingIcon(context, colors, style),
                const SizedBox(width: KineticTokens.spaceSM),
                Expanded(child: _buildLabels(colors, style)),
                if (isSelected) ...[
                  const SizedBox(width: KineticTokens.spaceXS),
                  BladeIcon(
                    BladeIconName.check,
                    color: colors.primary,
                    size: 20,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
