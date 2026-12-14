import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_modal_chrome.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

export 'kinetic_modal_chrome.dart';

class KineticGlassDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget> actions;
  final Widget? child;
  final Color? borderColor;
  final EdgeInsetsGeometry? padding;
  final bool showCloseButton;
  final VoidCallback? onClose;
  final bool highLegibility;

  const KineticGlassDialog({
    super.key,
    this.title,
    this.content,
    this.actions = const [],
    this.child,
    this.borderColor,
    this.padding,
    this.showCloseButton = false,
    this.onClose,
    this.highLegibility = false,
  });

  Widget _buildHeader(BuildContext context) {
    final closeHandler =
        onClose ?? () => Navigator.maybeOf(context)?.maybePop();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Expanded(
            child: DefaultTextStyle.merge(
              textAlign: TextAlign.start,
              child: title!,
            ),
          )
        else
          const Spacer(),
        if (showCloseButton) ...[
          const SizedBox(width: 8),
          KineticGlassIconButton(
            label:
                Localizations.of<MaterialLocalizations>(
                  context,
                  MaterialLocalizations,
                )?.closeButtonLabel ??
                'Close',
            icon: const BladeIcon(BladeIconName.x, size: 16),
            blurBackdrop: false,
            onPressed: closeHandler,
          ),
        ],
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    if (child != null) {
      return child!;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null || showCloseButton) ...[
          _buildHeader(context),
          const SizedBox(height: 12),
        ],
        if (content != null) ...[
          Flexible(
            child: SingleChildScrollView(
              child: DefaultTextStyle.merge(
                textAlign: TextAlign.start,
                child: content!,
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (actions.isNotEmpty) _buildDialogActions(context, actions),
      ],
    );
  }

  Widget _buildDialogActions(BuildContext context, List<Widget> items) {
    final stackVertically = MediaQuery.textScalerOf(context).scale(1.0) >= 1.35;
    if (items.length == 2 && !stackVertically) {
      return Row(
        children: [
          Expanded(child: items[0]),
          const SizedBox(width: 10),
          Expanded(child: items[1]),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          items[i],
        ],
      ],
    );
  }

  Widget _buildDialogCard(
    BuildContext context, {
    required KineticColors colors,
    required BorderRadius radius,
    required RoundedSuperellipseBorder shape,
    required bool useOpaque,
    required bool useNativeGlass,
    required double sigma,
    required String? titleLabel,
  }) {
    final body = Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: _buildBody(context),
    );
    final backdrop = Positioned.fill(
      child: buildKineticModalBackdrop(
        colors: colors,
        shape: shape,
        cornerRadius: KineticTokens.radiusPartialSheet,
        flushBottom: false,
        useOpaque: useOpaque,
        useNativeGlass: useNativeGlass,
        isDialog: true,
        highLegibility: highLegibility,
        sigma: sigma,
      ),
    );
    final scopedBody = wrapKineticModalChrome(
      context,
      body,
      label: titleLabel,
      insideGlass: !useOpaque,
    );
    if (useNativeGlass) {
      final rimOverlay = Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(
            foregroundPainter: OpticalEdgePainter(
              radius: KineticTokens.radiusPartialSheet,
              dark: colors.isDark,
            ),
            child: DecoratedBox(decoration: ShapeDecoration(shape: shape)),
          ),
        ),
      );
      return ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: KineticTokens.dialogMaxWidth,
        ),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            backdrop,
            ClipRSuperellipse(borderRadius: radius, child: scopedBody),
            rimOverlay,
          ],
        ),
      );
    }
    final foreground = useOpaque
        ? scopedBody
        : CustomPaint(
            foregroundPainter: OpticalEdgePainter(
              radius: KineticTokens.radiusPartialSheet,
              dark: colors.isDark,
            ),
            child: scopedBody,
          );
    final shadows = useOpaque
        ? KineticTokens.shadowPanel(const Color(0xFF0F172A))
        : KineticTokens.shadowGlassPanel(const Color(0xFF0F172A));
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: KineticTokens.dialogMaxWidth),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: RoundedSuperellipseBorder(borderRadius: radius),
          shadows: shadows,
        ),
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: Stack(
            fit: StackFit.passthrough,
            children: [backdrop, foreground],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isApple =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final useOpaque =
        highContrast ||
        reduceTransparency ||
        !isApple ||
        (!NativeLiquidGlass.enabledOf(context) &&
            !KineticGlassSurface.canRenderGlass(context));
    final useNativeGlass = !useOpaque && NativeLiquidGlass.enabledOf(context);
    final sigma = isApple ? KineticTokens.blurPane : KineticTokens.blurDroplet;
    final radius = BorderRadius.circular(KineticTokens.radiusPartialSheet);
    final sideColor = resolveKineticModalBorderColor(
      colors,
      override: borderColor,
      highContrast: highContrast,
      opaque: useOpaque,
    );
    final shape = RoundedSuperellipseBorder(
      borderRadius: radius,
      side: BorderSide(color: sideColor, width: highContrast ? 1.5 : 1.0),
    );
    final titleWidget = title;
    final titleLabel = titleWidget is Text ? titleWidget.data : null;
    final dialogCard = _buildDialogCard(
      context,
      colors: colors,
      radius: radius,
      shape: shape,
      useOpaque: useOpaque,
      useNativeGlass: useNativeGlass,
      sigma: sigma,
      titleLabel: titleLabel,
    );
    final insets =
        MediaQuery.viewInsetsOf(context) +
        const EdgeInsets.symmetric(horizontal: 20, vertical: 24);
    final insetDuration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 100);
    final size = MediaQuery.sizeOf(context);
    final isDuoInner = isKineticDuoInnerViewport(size);
    final maxWidth = resolveKineticDuoRightPaneMaxWidth(
      size,
      outerMargin: 20.0,
      maxWidth: KineticTokens.dialogMaxWidth,
    );
    return AnimatedPadding(
      padding: insets,
      duration: insetDuration,
      curve: Curves.decelerate,
      child: SafeArea(
        child: Align(
          alignment: isDuoInner
              ? AlignmentDirectional.centerEnd
              : Alignment.center,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: 240.0, maxWidth: maxWidth),
            child: Material(type: MaterialType.transparency, child: dialogCard),
          ),
        ),
      ),
    );
  }
}
