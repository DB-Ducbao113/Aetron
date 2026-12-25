import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_sheet_header.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

const double _wideBreakpoint = 600.0;
const double _nonDuoMaxWidth = 880.0;
const double _outerMarginMin = 12.0;
const double _innerHorizontalPad = 16.0;
const double _innerTopPad = 12.0;
const double _innerBottomPad = 20.0;
const double _sheetVerticalChrome =
    _outerMarginMin + _innerTopPad + _innerBottomPad;
const double _duoMinWidth = 880.0;
const double _duoMaxWidth = 1040.0;
const double _duoMinHeight = 600.0;
const double _duoMaxHeight = 760.0;
const double _minBodyHeight = 140.0;

bool shouldUseWideShareShell(KineticLayoutMetrics layout, Size screenSize) =>
    layout.isSplitHorizontal || screenSize.width >= _wideBreakpoint;

bool _usesDuoHingeSplit(KineticLayoutMetrics layout, Size screenSize) {
  if (!layout.isSplitHorizontal) {
    return false;
  }
  if (layout.hasHinge) {
    return true;
  }
  return screenSize.width >= _duoMinWidth &&
      screenSize.width <= _duoMaxWidth &&
      screenSize.height >= _duoMinHeight &&
      screenSize.height <= _duoMaxHeight;
}

class ShareSheetWideShell extends StatelessWidget {
  const ShareSheetWideShell({
    super.key,
    required this.layout,
    required this.isVi,
    required this.onClose,
    required this.previewBuilder,
    required this.controls,
  });

  final KineticLayoutMetrics layout;
  final bool isVi;
  final VoidCallback onClose;
  final Widget Function(double maxHeight) previewBuilder;
  final Widget controls;

  ({double leftWidth, double gap}) _resolveSplitWidths({
    required double contentWidth,
    required double marginLeft,
    required bool isDuoSplit,
  }) {
    if (isDuoSplit) {
      final hingeCenterX =
          layout.hingeRect?.center.dx ?? KineticTokens.hingeCenterX;
      final gap = math.max(20.0, layout.creaseGap);
      final outerLeft = marginLeft + _innerHorizontalPad;
      final maxLeft = math.max(0.0, contentWidth - gap);
      final leftWidth = (hingeCenterX - outerLeft - gap / 2).clamp(
        0.0,
        maxLeft,
      );
      return (leftWidth: leftWidth, gap: gap);
    }
    const gap = 24.0;
    final available = math.max(0.0, contentWidth - gap);
    return (leftWidth: available * 0.46, gap: gap);
  }

  List<BoxShadow>? _resolveShadows({
    required bool highContrast,
    required bool useOpaque,
  }) {
    if (highContrast) {
      return null;
    }
    return useOpaque
        ? KineticTokens.shadowPanel(const Color(0xFF0F172A))
        : KineticTokens.shadowGlassPanel(const Color(0xFF0F172A));
  }

  Widget _framePanel({
    required KineticColors colors,
    required BorderRadius resolvedRadius,
    required EdgeInsets panelMargin,
    required bool isDuoSplit,
    required bool highContrast,
    required bool useOpaque,
    required bool useNativeGlass,
    required Widget backdrop,
    required Widget scopedBody,
  }) {
    final width = isDuoSplit ? double.infinity : null;
    if (useNativeGlass) {
      return Container(
        width: width,
        margin: panelMargin,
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
              radius: KineticTokens.radiusPartialSheet,
              customBorderRadius: resolvedRadius,
              dark: colors.isDark,
            ),
            child: scopedBody,
          );
    return Container(
      width: width,
      margin: panelMargin,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: resolvedRadius),
        shadows: _resolveShadows(
          highContrast: highContrast,
          useOpaque: useOpaque,
        ),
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

  Widget _buildTwoPaneBody({
    required double marginLeft,
    required double bodyMaxHeight,
    required bool isDuoSplit,
  }) {
    final rightHeader = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: ShareSheetHeader(isVi: isVi)),
        const SizedBox(width: 8),
        KineticCloseButton(
          onPressed: onClose,
          semanticsLabel: isVi ? 'Đóng' : 'Close',
          blurBackdrop: false,
        ),
      ],
    );
    final rightColumn = SingleChildScrollView(
      primary: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [rightHeader, const SizedBox(height: 16), controls],
      ),
    );

    return SafeArea(
      top: false,
      left: false,
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _innerHorizontalPad,
          _innerTopPad,
          _innerHorizontalPad,
          _innerBottomPad,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: bodyMaxHeight),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final split = _resolveSplitWidths(
                contentWidth: constraints.maxWidth,
                marginLeft: marginLeft,
                isDuoSplit: isDuoSplit,
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: split.leftWidth,
                    child: Center(child: previewBuilder(bodyMaxHeight)),
                  ),
                  SizedBox(width: split.gap),
                  Expanded(child: rightColumn),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final screenSize = MediaQuery.sizeOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final nativeGlassEnabled = NativeLiquidGlass.enabledOf(context);
    final canRenderGlass = KineticGlassSurface.canRenderGlass(context);
    final useOpaque =
        highContrast ||
        reduceTransparency ||
        (!nativeGlassEnabled && !canRenderGlass);
    final useNativeGlass = !useOpaque && nativeGlassEnabled;
    final sigma = isIOS ? KineticTokens.blurPane : KineticTokens.blurDroplet;
    const radiusValue = KineticTokens.radiusPartialSheet;
    final resolvedRadius = BorderRadius.circular(radiusValue);
    final sideColor = resolveKineticModalBorderColor(
      colors,
      override: null,
      highContrast: highContrast,
      opaque: useOpaque,
    );
    final shape = RoundedSuperellipseBorder(
      borderRadius: resolvedRadius,
      side: BorderSide(color: sideColor, width: highContrast ? 1.5 : 0.5),
    );
    final marginLeft = math.max(_outerMarginMin, viewPadding.left);
    final marginRight = math.max(_outerMarginMin, viewPadding.right);
    final isDuoSplit = _usesDuoHingeSplit(layout, screenSize);
    final availableHeight = math.max(0.0, screenSize.height - viewInsetsBottom);
    final maxHeight =
        availableHeight * KineticTokens.modalFullHeightOpaqueThreshold;
    final bodyMaxHeight = math.max(
      _minBodyHeight,
      maxHeight - _sheetVerticalChrome - viewPadding.bottom,
    );
    final body = _buildTwoPaneBody(
      marginLeft: marginLeft,
      bodyMaxHeight: bodyMaxHeight,
      isDuoSplit: isDuoSplit,
    );
    final backdrop = Positioned.fill(
      child: buildKineticModalBackdrop(
        colors: colors,
        shape: shape,
        cornerRadius: radiusValue,
        flushBottom: false,
        useOpaque: useOpaque,
        useNativeGlass: useNativeGlass,
        isDialog: false,
        highLegibility: false,
        sigma: sigma,
      ),
    );
    final scopedBody = wrapKineticModalChrome(
      context,
      body,
      insideGlass: !useOpaque,
    );
    final panel = _framePanel(
      colors: colors,
      resolvedRadius: resolvedRadius,
      panelMargin: EdgeInsets.fromLTRB(
        marginLeft,
        0,
        marginRight,
        _outerMarginMin,
      ),
      isDuoSplit: isDuoSplit,
      highContrast: highContrast,
      useOpaque: useOpaque,
      useNativeGlass: useNativeGlass,
      backdrop: backdrop,
      scopedBody: scopedBody,
    );
    final maxWidth = isDuoSplit ? double.infinity : _nonDuoMaxWidth;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
          child: panel,
        ),
      ),
    );
  }
}
