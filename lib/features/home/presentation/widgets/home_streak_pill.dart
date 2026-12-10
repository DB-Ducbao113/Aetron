import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class HomeStreakPill extends StatelessWidget {
  final int streakCount;
  final bool isVi;
  final bool compact;
  final VoidCallback? onTap;

  const HomeStreakPill({
    super.key,
    required this.streakCount,
    required this.isVi,
    this.compact = false,
    this.onTap,
  });

  String _displayText() {
    if (compact) return '$streakCount';
    if (isVi) return '$streakCount ngày';
    if (streakCount == 0) return '0d';
    return streakCount == 1 ? '1 day' : '$streakCount days';
  }

  String _semanticLabel() {
    if (isVi) {
      final base = 'Chuỗi $streakCount ngày';
      return onTap == null ? base : '$base, xem chi tiết';
    }
    final unit = streakCount == 1 ? 'day' : 'days';
    final base = '$streakCount $unit streak';
    return onTap == null ? base : '$base, view details';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final tier = resolveStreakTierSpec(streakCount, isVi, colors);
    final accent = tier.textColor;
    final activeAlpha = colors.isDark ? 0.45 : 0.35;
    final borderColor = tier.isDormant
        ? colors.borderSubtle
        : accent.withValues(alpha: activeAlpha);
    final baseShadows = colors.isDark
        ? KineticTokens.shadowCardDark()
        : KineticTokens.shadowCardLight();
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final baseSurface = colors.isDark ? colors.surface2 : colors.surface1;
    final tintedSurface = tier.isDormant
        ? baseSurface
        : Color.alphaBlend(
            accent.withValues(alpha: colors.isDark ? 0.16 : 0.10),
            baseSurface,
          );
    final pillBackground = highContrast || reduceTransparency
        ? tintedSurface
        : tintedSurface.withValues(
            alpha: KineticTokens.scaleGlassAlpha(colors.isDark ? 0.72 : 0.78),
          );
    final shadows = highContrast ? null : baseShadows;
    final glyph = streakCount > 0
        ? _PulseFlameIcon(color: accent, size: 14)
        : BladeIcon(BladeIconName.flame, color: accent, size: 14);
    final pill = KineticGlassSurface(
      borderRadius: KineticTokens.radiusPill,
      sigma: KineticTokens.blurDroplet,
      backgroundColor: pillBackground,
      borderColor: highContrast ? colors.borderControl : borderColor,
      shadows: shadows,
      padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 11, vertical: 7),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            glyph,
            const SizedBox(width: 4),
            ExcludeSemantics(
              child: Text(
                _displayText(),
                maxLines: 1,
                softWrap: false,
                style: KineticTypography.tabular(
                  KineticTypography.caption.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  platform: platform,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: _semanticLabel(),
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.86,
        pressedScale: 1.06,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(child: pill),
      ),
    );
  }
}

class _PulseFlameIcon extends StatefulWidget {
  final Color color;
  final double size;

  const _PulseFlameIcon({required this.color, required this.size});

  @override
  State<_PulseFlameIcon> createState() => _PulseFlameIconState();
}

class _PulseFlameIconState extends State<_PulseFlameIcon>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static final Animatable<double> _scaleTween = Tween<double>(
    begin: 0.94,
    end: 1.10,
  ).chain(CurveTween(curve: Curves.easeInOutSine));

  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;
  bool _reduceMotion = false;

  bool get _isBackgrounded =>
      _lifecycleState == AppLifecycleState.paused ||
      _lifecycleState == AppLifecycleState.inactive ||
      _lifecycleState == AppLifecycleState.hidden ||
      _lifecycleState == AppLifecycleState.detached;

  bool get _isStatic => isFlutterTest || _reduceMotion;

  bool get _shouldAnimate => !_isStatic && !_isBackgrounded;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycleState =
        WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _scaleAnimation = _controller.drive(_scaleTween);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion =
        KineticTokens.reduceMotionOf(context) ||
        NativeLiquidGlass.reduceMotionOf(context);
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    _syncTicker();
  }

  void _syncTicker() {
    if (_shouldAnimate) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
      return;
    }
    if (_controller.isAnimating) {
      _controller.stop();
    }
    if (_isStatic && _controller.value != 0.0) {
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = BladeIcon(
      BladeIconName.flame,
      color: widget.color,
      size: widget.size,
    );
    if (_isStatic) {
      return icon;
    }
    return ScaleTransition(scale: _scaleAnimation, child: icon);
  }
}
