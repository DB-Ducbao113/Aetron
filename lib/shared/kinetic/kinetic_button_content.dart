import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_loading_indicator.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/widgets.dart';

Widget buildKineticNativeActionButton({
  required BuildContext context,
  required KineticColors colors,
  required KineticButtonVariant variant,
  required double height,
  required String label,
  required String? semanticLabel,
  required String? nativeSymbol,
  required bool isDisabled,
  required VoidCallback? onPressed,
  Color? primaryBackgroundColor,
}) {
  final destructive = variant == KineticButtonVariant.danger;
  final prominent = variant == KineticButtonVariant.primary || destructive;
  final minHeight = math.max(height, KineticTokens.minTouchTarget);
  final accentColor =
      variant == KineticButtonVariant.primary && !isDisabled
      ? (primaryBackgroundColor ?? colors.accentFill)
      : colors.accentFill;
  return SizedBox(
    width: double.infinity,
    height: minHeight,
    child: NativeGlassControl(
      properties: {
        'kind': 'action',
        'label': label,
        'accessibilityLabel': semanticLabel ?? label,
        'symbol': nativeSymbol ?? '',
        'prominent': prominent,
        'destructive': destructive,
        'enabled': !isDisabled,
        'accent': accentColor.toARGB32(),
        'destructiveFill': colors.destructiveFill.toARGB32(),
        'foreground': colors.textPrimary.toARGB32(),
        'dark': colors.isDark,
        'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
        'verticalInset': 0.0,
        'horizontalInset': 0.0,
      },
      onTap: (_) {
        if (!isDisabled) {
          onPressed?.call();
        }
      },
    ),
  );
}

Widget buildKineticButtonLeading({
  required bool isLoading,
  required bool isIOS,
  required IconData? icon,
  required Color fgColor,
}) {
  if (isLoading) {
    return KineticLoadingIndicator(
      color: fgColor,
      width: isIOS ? 22.0 : 24.0,
      height: isIOS ? 5.0 : 6.0,
    );
  }
  if (icon == null) {
    return const SizedBox.shrink();
  }
  if (isIOS) {
    final sport = bladeSportNameForIconData(icon);
    if (sport != null) {
      return BladeIcon(sport, size: 16, color: fgColor);
    }
  }
  return buildNativeMappedIcon(
    isIOS: isIOS,
    icon: icon,
    size: isIOS ? 16.0 : 18.0,
    color: fgColor,
    strokeWidth: 1.9,
  );
}

Widget buildKineticButtonLabelRow({
  required String label,
  required bool isLoading,
  required bool isFullWidth,
  required bool isIOS,
  required IconData? icon,
  required Color fgColor,
  bool allowWrap = false,
}) {
  final textStyle = KineticTypography.label.copyWith(
    color: fgColor,
    fontSize: isIOS ? 14.0 : null,
    fontWeight: FontWeight.w700,
    letterSpacing: isIOS ? -0.2 : null,
  );
  final hasLeading = isLoading || icon != null;
  final gap = isLoading ? (isIOS ? 7.0 : 10.0) : (isIOS ? 6.0 : 8.0);
  return Row(
    mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (hasLeading) ...[
        buildKineticButtonLeading(
          isLoading: isLoading,
          isIOS: isIOS,
          icon: icon,
          fgColor: fgColor,
        ),
        SizedBox(width: gap),
      ],
      Flexible(
        child: Text(
          label,
          maxLines: allowWrap ? null : 1,
          overflow: allowWrap ? TextOverflow.visible : TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: textStyle,
        ),
      ),
    ],
  );
}

Widget buildKineticButtonSurface({
  required KineticButtonStyleSpec spec,
  required double minHeight,
  required bool isDisabled,
  required bool isIOS,
  required VoidCallback onTap,
  required ValueChanged<bool> onHighlightChanged,
  required Widget content,
}) {
  final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
  return ConstrainedBox(
    constraints: BoxConstraints(minHeight: minHeight),
    child: DecoratedBox(
      decoration: ShapeDecoration(
        color: spec.gradient == null ? spec.bgColor : null,
        gradient: spec.gradient,
        shape: StadiumBorder(side: spec.border ?? BorderSide.none),
      ),
      child: KineticPressable(
        onTap: isDisabled ? null : onTap,
        onHighlightChanged: isDisabled ? null : onHighlightChanged,
        haptic: false,
        pressedOpacity: isIOS ? 0.86 : 0.82,
        pressedScale: 1.0,
        borderRadius: pillRadius,
        padding: EdgeInsets.symmetric(
          horizontal: isIOS ? 16 : 18,
          vertical: 10,
        ),
        child: content,
      ),
    ),
  );
}
