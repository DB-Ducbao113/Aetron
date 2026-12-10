import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

class WelcomePageDots extends StatefulWidget {
  const WelcomePageDots({
    super.key,
    required this.count,
    required this.current,
    required this.isVi,
    required this.enabled,
    required this.onSelectPage,
  });

  final int count;
  final int current;
  final bool isVi;
  final bool enabled;
  final ValueChanged<int> onSelectPage;

  @override
  State<WelcomePageDots> createState() => _WelcomePageDotsState();
}

class _WelcomePageDotsState extends State<WelcomePageDots> {
  static const double _capsuleHeight = 24.0;
  static const double _activeDotWidth = 22.0;
  static const BorderRadius _pillRadius = BorderRadius.all(
    Radius.circular(KineticTokens.radiusPill),
  );

  int? _lastScrubbedPage;

  @override
  void didUpdateWidget(covariant WelcomePageDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || oldWidget.count != widget.count) {
      _lastScrubbedPage = null;
    }
  }

  void _clearScrub() => _lastScrubbedPage = null;

  void _handleScrub(BuildContext context, double localDx, double trackWidth) {
    if (!widget.enabled ||
        widget.count <= 0 ||
        trackWidth <= 0.0 ||
        !localDx.isFinite) {
      return;
    }
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final dx = isRtl ? trackWidth - localDx : localDx;
    final target = ((dx / trackWidth) * widget.count).floor().clamp(
      0,
      widget.count - 1,
    );
    if (target != _lastScrubbedPage && target != widget.current) {
      _lastScrubbedPage = target;
      HapticFeedback.selectionClick();
      widget.onSelectPage(target);
    }
  }

  String _pageLabel(int index) => widget.isVi
      ? 'Trang ${index + 1} trên ${widget.count}'
      : 'Page ${index + 1} of ${widget.count}';

  Widget _buildPlatter(
    BuildContext context,
    KineticColors colors,
    bool opaque,
    bool highContrast,
  ) {
    if (opaque) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface1,
          borderRadius: _pillRadius,
          border: Border.all(
            color: highContrast ? colors.borderControl : colors.borderSubtle,
            width: highContrast ? 1.5 : 1.0,
          ),
        ),
      );
    }
    final isDark = colors.isDark;
    final rimColor = Color(
      isDark ? 0xFFFFFFFF : 0xFF3C3C43,
    ).withValues(alpha: KineticTokens.scaleGlassAlpha(isDark ? 0.34 : 0.28));
    final rimBorder = Border.all(color: rimColor, width: 0.75);
    if (NativeLiquidGlass.enabledOf(context)) {
      return ClipRRect(
        borderRadius: _pillRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NativeGlassPanelBackdrop(dark: isDark, capsule: true),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: _pillRadius,
                border: rimBorder,
              ),
            ),
          ],
        ),
      );
    }
    final fillColor = Color(
      isDark ? 0xFF3A3A40 : 0xFFFFFFFF,
    ).withValues(alpha: KineticTokens.scaleGlassAlpha(isDark ? 0.54 : 0.62));
    return ClipRRect(
      borderRadius: _pillRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: KineticTokens.blurPill,
          sigmaY: KineticTokens.blurPill,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: _pillRadius,
            border: rimBorder,
          ),
        ),
      ),
    );
  }

  BoxDecoration _buildDotDecoration(
    KineticColors colors,
    bool selected,
    bool emphasized,
  ) {
    if (selected) {
      return BoxDecoration(color: colors.primary, borderRadius: _pillRadius);
    }
    if (emphasized) {
      return BoxDecoration(
        color: colors.surface1,
        borderRadius: _pillRadius,
        border: Border.all(color: colors.textSecondary, width: 1.75),
      );
    }
    return BoxDecoration(
      color: colors.textPrimary.withValues(alpha: 0.56),
      borderRadius: _pillRadius,
    );
  }

  Widget _buildDot(
    int index,
    double slotWidth,
    KineticColors colors,
    bool emphasized,
    Duration duration,
  ) {
    final selected = index == widget.current;
    final activeHeight = emphasized ? 8.0 : 7.0;
    final inactive = emphasized ? 7.5 : 7.0;
    final width = math.min(selected ? _activeDotWidth : inactive, slotWidth);
    final height = selected ? activeHeight : inactive;
    final label = widget.isVi
        ? 'Chuyển đến trang ${index + 1}'
        : 'Go to page ${index + 1}';
    final onTap = widget.enabled ? () => widget.onSelectPage(index) : null;
    final dot = AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      width: width,
      height: height,
      decoration: _buildDotDecoration(colors, selected, emphasized),
    );
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: widget.enabled,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: KineticPressable(
          key: Key('welcome-page-dot-$index'),
          onTap: onTap,
          haptic: true,
          minWidth: slotWidth,
          minHeight: KineticTokens.minTouchTarget,
          borderRadius: _pillRadius,
          child: Center(child: dot),
        ),
      ),
    );
  }

  Widget _buildTrack(
    BuildContext context,
    BoxConstraints constraints,
    Widget platter,
    KineticColors colors,
    bool emphasized,
    Duration duration,
  ) {
    const minTarget = KineticTokens.minTouchTarget;
    final maxW = constraints.maxWidth;
    final bounded = constraints.hasBoundedWidth && maxW > 0.0 && maxW.isFinite;
    final slotWidth = bounded
        ? math.min(minTarget, maxW / widget.count)
        : minTarget;
    final trackWidth = slotWidth * widget.count;
    return Center(
      heightFactor: 1.0,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (d) =>
            _handleScrub(context, d.localPosition.dx, trackWidth),
        onHorizontalDragUpdate: (d) =>
            _handleScrub(context, d.localPosition.dx, trackWidth),
        onHorizontalDragEnd: (_) => _clearScrub(),
        onHorizontalDragCancel: _clearScrub,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 0.0,
              right: 0.0,
              height: _capsuleHeight,
              child: platter,
            ),
            SizedBox(
              width: trackWidth,
              height: minTarget,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List<Widget>.generate(
                  widget.count,
                  (i) => _buildDot(i, slotWidth, colors, emphasized, duration),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.count <= 0) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isApple =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast ||
        NativeLiquidGlass.reduceTransparencyOf(context) ||
        !isApple;
    final emphasized =
        highContrast || NativeLiquidGlass.differentiateWithoutColorOf(context);
    final duration = NativeLiquidGlass.reduceMotionOf(context) || isFlutterTest
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final platter = _buildPlatter(context, colors, opaque, highContrast);
    final safeCurrent = widget.current.clamp(0, widget.count - 1);
    final canIncrease = widget.enabled && safeCurrent < widget.count - 1;
    final canDecrease = widget.enabled && safeCurrent > 0;
    return Semantics(
      container: true,
      liveRegion: true,
      label: widget.isVi ? 'Chỉ báo trang' : 'Page indicator',
      value: _pageLabel(safeCurrent),
      increasedValue: canIncrease ? _pageLabel(safeCurrent + 1) : null,
      decreasedValue: canDecrease ? _pageLabel(safeCurrent - 1) : null,
      onIncrease: canIncrease
          ? () => widget.onSelectPage(safeCurrent + 1)
          : null,
      onDecrease: canDecrease
          ? () => widget.onSelectPage(safeCurrent - 1)
          : null,
      child: LayoutBuilder(
        builder: (context, constraints) => _buildTrack(
          context,
          constraints,
          platter,
          colors,
          emphasized,
          duration,
        ),
      ),
    );
  }
}
