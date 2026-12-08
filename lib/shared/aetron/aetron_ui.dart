import 'package:flutter/material.dart';

import 'aetron_tokens.dart';

export 'aetron_tokens.dart';
export 'app_button.dart';
export 'app_card.dart';
export 'app_states.dart';
export 'aetron_logo_paths.dart';
export 'aetron_skeleton.dart';
export 'aetron_globe_orbit_screen.dart';

class AetronGlassCard extends StatelessWidget {
  const AetronGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.radius = AetronSpacing.cardRadius,
    this.borderColor = AetronColors.border,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color borderColor;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Ink(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AetronColors.panel.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: AetronColors.cyan.withValues(alpha: 0.07),
            blurRadius: 28,
            spreadRadius: 1,
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: box,
      ),
    );
  }
}
