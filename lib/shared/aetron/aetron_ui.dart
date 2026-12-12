import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'aetron_tokens.dart';

export 'aetron_tokens.dart';
export 'aetron_globe_orbit_screen.dart';
export 'aetron_logo_paths.dart';
export 'aetron_skeleton.dart';
export 'app_button.dart';
export 'app_card.dart';
export 'app_states.dart';

class AetronGlassCard extends StatelessWidget {
  const AetronGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.radius = AetronSpacing.cardRadius,
    this.borderColor,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: KineticCard(
      padding: padding,
      borderRadius: radius,
      borderColor: borderColor,
      backgroundColor: color,
      onTap: onTap,
      child: child,
    ),
  );
}
