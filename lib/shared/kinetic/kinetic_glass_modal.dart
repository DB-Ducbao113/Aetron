import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_close_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_dialog.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_sheet_route.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

export 'kinetic_glass_dialog.dart' show KineticGlassDialog;
export 'kinetic_glass_option_tile.dart';

double _resolveSheetMaxWidth(Size size) {
  if (isKineticDuoInnerViewport(size)) {
    return resolveKineticDuoRightPaneMaxWidth(
      size,
      outerMargin: 12.0,
      maxWidth: KineticTokens.sheetMaxWidthDuoPane,
    );
  }
  if (size.width >= 600) {
    return KineticTokens.sheetMaxWidthTablet;
  }
  return double.infinity;
}

Future<T?> showKineticGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useSafeArea = false,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showKineticSheetRoute<T>(
    context: context,
    builder: builder,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.34 : 0.20),
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useSafeArea: useSafeArea,
  );
}

class KineticGlassBottomSheet extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? borderColor;
  final bool floating;
  final bool showHandle;
  final bool respectViewInsets;
  final double? maxHeightFactor;
  final bool opaqueWhenExpanded;
  final bool isFullHeight;
  final bool showCloseButton;
  final VoidCallback? onClose;
  final bool highLegibility;

  const KineticGlassBottomSheet({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = KineticTokens.radiusPartialSheet,
    this.borderColor,
    this.floating = true,
    this.showHandle = true,
    this.respectViewInsets = true,
    this.maxHeightFactor,
    this.opaqueWhenExpanded = true,
    this.isFullHeight = false,
    this.showCloseButton = false,
    this.onClose,
    this.highLegibility = false,
  });

  bool _isOpaqueExpanded() {
    if (isFullHeight) {
      return true;
    }
    final factor = maxHeightFactor;
    return opaqueWhenExpanded &&
        !floating &&
        factor != null &&
        factor >= KineticTokens.modalFullHeightOpaqueThreshold;
  }

  Widget _buildGrabber(KineticColors colors) => Center(
    child: ExcludeSemantics(
      child: Container(
        width: 36,
        height: 5,
        decoration: BoxDecoration(
          color: colors.textMuted.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        ),
      ),
    ),
  );

  BorderRadius _resolveRadius() => floating
      ? BorderRadius.circular(borderRadius)
      : BorderRadius.vertical(top: Radius.circular(borderRadius));

  EdgeInsetsGeometry _resolveMargin() {
    if (margin != null) {
      return margin!;
    }
    return floating
        ? const EdgeInsets.fromLTRB(12, 0, 12, 12)
        : EdgeInsets.zero;
  }

  Widget _buildHeader(BuildContext context, KineticColors colors) {
    final closeHandler =
        onClose ?? () => Navigator.maybeOf(context)?.maybePop();
    if (!showCloseButton) {
      return _buildGrabber(colors);
    }
    return SizedBox(
      height: KineticTokens.minTouchTarget,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (showHandle) _buildGrabber(colors),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: KineticCloseButton(onPressed: closeHandler),
          ),
        ],
      ),
    );
  }

  Widget _buildSheetBody(BuildContext context, KineticColors colors) {
    final basePadding = padding ?? const EdgeInsets.fromLTRB(16, 12, 16, 20);
    final bottomMargin = _resolveMargin()
        .resolve(Directionality.of(context))
        .bottom;
    final extraBottom = floating
        ? math.max(0.0, MediaQuery.paddingOf(context).bottom - bottomMargin)
        : 0.0;
    final body = Padding(
      padding: EdgeInsets.only(bottom: extraBottom).add(basePadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHandle || showCloseButton) ...[
            _buildHeader(context, colors),
            SizedBox(height: showCloseButton ? 8 : 14),
          ],
          Flexible(child: child),
        ],
      ),
    );
    final safeBody = SafeArea(top: false, bottom: !floating, child: body);
    return floating
        ? MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: safeBody,
          )
        : safeBody;
  }

  Widget _buildPanel(
    BuildContext context, {
    required KineticColors colors,
    required BorderRadius resolvedRadius,
    required RoundedSuperellipseBorder shape,
    required bool useOpaque,
    required bool useNativeGlass,
    required double sigma,
  }) {
    final backdrop = Positioned.fill(
      child: buildKineticModalBackdrop(
        colors: colors,
        shape: shape,
        cornerRadius: borderRadius,
        flushBottom: !floating,
        useOpaque: useOpaque,
        useNativeGlass: useNativeGlass,
        isDialog: false,
        highLegibility: highLegibility,
        sigma: sigma,
      ),
    );
    final scopedBody = wrapKineticModalChrome(
      context,
      _buildSheetBody(context, colors),
      insideGlass: !useOpaque,
    );
    if (useNativeGlass) {
      return Container(
        margin: _resolveMargin(),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            backdrop,
            ClipRSuperellipse(borderRadius: resolvedRadius, child: scopedBody),
          ],
        ),
      );
    }
    final foreground = useOpaque
        ? scopedBody
        : CustomPaint(
            foregroundPainter: OpticalEdgePainter(
              radius: borderRadius,
              customBorderRadius: resolvedRadius,
              dark: colors.isDark,
            ),
            child: scopedBody,
          );
    final shadows = useOpaque
        ? KineticTokens.shadowPanel(const Color(0xFF0F172A))
        : KineticTokens.shadowGlassPanel(const Color(0xFF0F172A));
    return Container(
      margin: _resolveMargin(),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: resolvedRadius),
        shadows: shadows,
      ),
      child: ClipRSuperellipse(
        borderRadius: resolvedRadius,
        child: Stack(
          fit: StackFit.passthrough,
          children: [backdrop, foreground],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final size = MediaQuery.sizeOf(context);
    final platform = Theme.of(context).platform;
    final isApple =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final viewInsetsBottom = respectViewInsets
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;
    final useOpaque =
        highContrast ||
        reduceTransparency ||
        _isOpaqueExpanded() ||
        !isApple ||
        (!NativeLiquidGlass.enabledOf(context) &&
            !KineticGlassSurface.canRenderGlass(context));
    final useNativeGlass = !useOpaque && NativeLiquidGlass.enabledOf(context);
    final sigma = isApple ? KineticTokens.blurPane : KineticTokens.blurDroplet;
    final resolvedRadius = _resolveRadius();
    final sideColor = resolveKineticModalBorderColor(
      colors,
      override: borderColor,
      highContrast: highContrast,
      opaque: useOpaque,
    );
    final shape = RoundedSuperellipseBorder(
      borderRadius: resolvedRadius,
      side: BorderSide(color: sideColor, width: highContrast ? 1.5 : 1.0),
    );
    final panel = _buildPanel(
      context,
      colors: colors,
      resolvedRadius: resolvedRadius,
      shape: shape,
      useOpaque: useOpaque,
      useNativeGlass: useNativeGlass,
      sigma: sigma,
    );
    final maxWidth = _resolveSheetMaxWidth(size);
    final effectiveHeightFactor =
        maxHeightFactor ?? KineticTokens.modalFullHeightOpaqueThreshold;
    final maxHeight = size.height * effectiveHeightFactor;
    final isDuoInner = isKineticDuoInnerViewport(size);
    final constrained = Align(
      alignment: isDuoInner
          ? AlignmentDirectional.bottomEnd
          : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: panel,
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: constrained,
    );
  }
}
