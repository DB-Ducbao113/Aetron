import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class NotificationTimeChip extends StatelessWidget {
  const NotificationTimeChip({
    super.key,
    required this.time,
    this.onTap,
    this.semanticsLabel,
    this.expanded = false,
  });

  final String time;
  final VoidCallback? onTap;
  final String? semanticsLabel;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final radius = KineticTokens.radiusMD;
    final capsule = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: 72.0,
        minHeight: KineticTokens.minTouchTarget,
      ),
      child: Container(
        width: expanded ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
        decoration: ShapeDecoration(
          color: colors.surface2,
          shape: KineticTokens.squircleBorder(
            radius,
            side: BorderSide(
              color: highContrast ? colors.borderControl : colors.borderSubtle,
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          time,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.tabular(
            KineticTypography.label.copyWith(
              color: colors.primary,
              fontSize: 15.0,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.0,
            ),
            platform: platform,
          ),
        ),
      ),
    );

    if (onTap == null) {
      return capsule;
    }
    return Semantics(
      button: true,
      label: semanticsLabel ?? time,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.70,
        pressedScale: 0.98,
        minWidth: 72.0,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.all(2.0),
        borderRadius: BorderRadius.circular(radius + 2.0),
        child: capsule,
      ),
    );
  }
}
