import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

enum AppButtonVariant { primary, secondary, outlined, danger, ghost }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.fullWidth = true,
    this.height = 52.0,
    this.fontSize,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool fullWidth;
  final double height;
  final double? fontSize;
  final String? semanticLabel;

  KineticButtonVariant _mapVariant() => switch (variant) {
    AppButtonVariant.primary => KineticButtonVariant.primary,
    AppButtonVariant.secondary => KineticButtonVariant.secondary,
    AppButtonVariant.outlined => KineticButtonVariant.secondary,
    AppButtonVariant.danger => KineticButtonVariant.danger,
    AppButtonVariant.ghost => KineticButtonVariant.ghost,
  };

  @override
  Widget build(BuildContext context) => KineticButton(
    label: label,
    onPressed: onPressed,
    icon: icon,
    variant: _mapVariant(),
    isLoading: isLoading,
    isFullWidth: fullWidth,
    height: height,
    semanticLabel: semanticLabel,
  );
}
