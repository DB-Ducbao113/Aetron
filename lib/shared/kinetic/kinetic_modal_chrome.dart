import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

bool isKineticDuoInnerViewport(Size size) =>
    size.width >= 880 &&
    size.width <= 1000 &&
    size.height >= 620 &&
    size.height <= 720;

double resolveKineticDuoRightPaneMaxWidth(
  Size size, {
  double outerMargin = 0.0,
  double? maxWidth,
}) {
  if (!isKineticDuoInnerViewport(size)) {
    return maxWidth ?? double.infinity;
  }
  final rightPaneCap = math.max(
    240.0,
    size.width -
        (size.width / 2.0) -
        KineticTokens.hingeHalfClearance -
        outerMargin,
  );
  if (maxWidth == null) {
    return rightPaneCap;
  }
  return math.min(maxWidth, rightPaneCap);
}

Widget wrapKineticModalChrome(
  BuildContext context,
  Widget child, {
  String? label,
  bool insideGlass = true,
}) => Semantics(
  scopesRoute: true,
  namesRoute: label != null && label.isNotEmpty,
  explicitChildNodes: true,
  label: label,
  child: FocusTraversalGroup(
    policy: OrderedTraversalPolicy(),
    child: Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              final route = ModalRoute.of(context);
              if (route != null && !route.barrierDismissible) {
                return null;
              }
              Navigator.maybeOf(context)?.maybePop();
              return null;
            },
          ),
        },
        child: NativeLiquidGlassScope(
          enabled:
              !insideGlass &&
              (NativeLiquidGlassScope.maybeEnabledOf(context) ?? true),
          child: GlassSurfaceScope(
            insideGlass: insideGlass,
            child: Listener(behavior: HitTestBehavior.opaque, child: child),
          ),
        ),
      ),
    ),
  ),
);

LinearGradient buildKineticModalGradient(
  KineticColors colors, {
  required bool isDialog,
  bool highLegibility = false,
}) {
  if (highLegibility) {
    if (colors.isDark) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF2C2C32).withValues(alpha: 0.88),
          const Color(0xFF1C1C1E).withValues(alpha: 0.84),
        ],
      );
    }
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: 0.88),
        Colors.white.withValues(alpha: 0.84),
        const Color(0xFFF2F6FC).withValues(alpha: 0.86),
      ],
      stops: const [0.0, 0.55, 1.0],
    );
  }
  if (colors.isDark) {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        const Color(0xFF3A3A40).withValues(
          alpha: isDialog ? KineticTokens.scaleGlassAlpha(0.64) : 0.48,
        ),
        const Color(0xFF2C2C32).withValues(
          alpha: isDialog ? KineticTokens.scaleGlassAlpha(0.52) : 0.38,
        ),
      ],
    );
  }
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Colors.white.withValues(
        alpha: isDialog ? KineticTokens.scaleGlassAlpha(0.72) : 0.54,
      ),
      Colors.white.withValues(
        alpha: isDialog ? KineticTokens.scaleGlassAlpha(0.56) : 0.44,
      ),
      const Color(0xFFF2F6FC).withValues(
        alpha: isDialog ? KineticTokens.scaleGlassAlpha(0.64) : 0.50,
      ),
    ],
    stops: const [0.0, 0.55, 1.0],
  );
}

Color resolveKineticModalPanelTint(
  KineticColors colors, {
  required bool isDialog,
  bool highLegibility = false,
}) {
  if (highLegibility) {
    return colors.isDark
        ? const Color(0xFF1C1C1E).withValues(alpha: 0.80)
        : Colors.white.withValues(alpha: 0.78);
  }
  if (colors.isDark) {
    return const Color(0xFF2C2C32).withValues(alpha: isDialog ? 0.28 : 0.34);
  }
  return Colors.white.withValues(alpha: isDialog ? 0.32 : 0.36);
}

Widget buildKineticModalBackdrop({
  required KineticColors colors,
  required RoundedSuperellipseBorder shape,
  required double cornerRadius,
  required bool flushBottom,
  required bool useOpaque,
  required bool useNativeGlass,
  required bool isDialog,
  required bool highLegibility,
  required double sigma,
}) {
  if (useOpaque) {
    return DecoratedBox(
      decoration: ShapeDecoration(color: colors.surface1, shape: shape),
    );
  }
  if (useNativeGlass) {
    return NativeGlassPanelBackdrop(
      dark: colors.isDark,
      cornerRadius: cornerRadius,
      flushBottom: flushBottom,
      tint: resolveKineticModalPanelTint(
        colors,
        isDialog: isDialog,
        highLegibility: highLegibility,
      ),
    );
  }
  return BackdropFilter(
    filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
    child: DecoratedBox(
      decoration: ShapeDecoration(
        gradient: buildKineticModalGradient(
          colors,
          isDialog: isDialog,
          highLegibility: highLegibility,
        ),
        shape: shape,
      ),
    ),
  );
}

Color resolveKineticModalBorderColor(
  KineticColors colors, {
  required Color? override,
  required bool highContrast,
  required bool opaque,
}) {
  if (highContrast) {
    return override != null && override.a >= 0.999
        ? override
        : colors.borderControl;
  }
  if (opaque) {
    return override != null
        ? Color.alphaBlend(override, colors.surface1)
        : colors.borderSubtle;
  }
  if (override != null) {
    return override;
  }
  return colors.isDark
      ? Colors.white.withValues(alpha: 0.16)
      : const Color.fromRGBO(60, 60, 67, 0.14);
}

Color resolveDestructiveDialogBorderColor(
  KineticColors colors, {
  required bool highContrast,
}) => highContrast
    ? colors.dangerText
    : colors.dangerText.withValues(alpha: 0.36);
