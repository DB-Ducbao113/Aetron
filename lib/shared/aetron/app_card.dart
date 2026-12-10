import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(KineticTokens.spaceMD),
    this.margin,
    this.radius = 18.0,
    this.borderColor,
    this.backgroundColor,
    this.onTap,
    this.hasGlow = false,
    this.glowColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? borderColor;
  final Color? backgroundColor;
  final VoidCallback? onTap;
  final bool hasGlow;
  final Color? glowColor;

  @override
  Widget build(BuildContext context) => KineticCard(
    padding: padding,
    margin: margin,
    borderRadius: radius,
    borderColor: borderColor,
    backgroundColor: backgroundColor,
    onTap: onTap,
    hasGlow: hasGlow,
    glowColor: glowColor,
    child: child,
  );
}
