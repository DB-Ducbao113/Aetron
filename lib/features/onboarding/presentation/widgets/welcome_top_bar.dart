import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_language_toggle.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/widgets.dart';

class WelcomeTopBar extends StatelessWidget {
  const WelcomeTopBar({
    super.key,
    required this.isVi,
    required this.canGoBack,
    required this.isProcessing,
    required this.horizontalPadding,
    required this.onBack,
    required this.onSkip,
  });

  final bool isVi;
  final bool canGoBack;
  final bool isProcessing;
  final double horizontalPadding;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  bool _shouldHideBrand(double width, double safeScale) {
    if (width >= 360.0) {
      return false;
    }
    return safeScale >= 2.0 || (canGoBack && safeScale >= 1.5);
  }

  List<Widget> _buildBrandChildren({
    required bool hideBrand,
    required bool isTight,
  }) {
    if (hideBrand) {
      return const <Widget>[];
    }
    if (isTight) {
      return <Widget>[
        WelcomeBrandBadge(condensed: true, canGoBack: canGoBack),
        const SizedBox(width: 6.0),
      ];
    }
    return <Widget>[
      Expanded(
        flex: 3,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: WelcomeBrandBadge(condensed: false, canGoBack: canGoBack),
        ),
      ),
      const SizedBox(width: 6.0),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final scale = MediaQuery.textScalerOf(context).scale(13.0) / 13.0;
    final safeScale = scale.isFinite ? scale : 1.0;
    final isTight = width < 360.0 || safeScale >= 1.5;
    final hideBrand = _shouldHideBrand(width, safeScale);
    final skipFlex = !hideBrand && !isTight ? 2 : 1;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        8.0,
        horizontalPadding,
        6.0,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: KineticTokens.minTouchTarget,
        ),
        child: Row(
          children: [
            if (canGoBack) ...[
              WelcomeBackButton(
                isVi: isVi,
                isProcessing: isProcessing,
                onBack: onBack,
              ),
              const SizedBox(width: 6.0),
            ],
            ..._buildBrandChildren(hideBrand: hideBrand, isTight: isTight),
            const AuthLanguageToggle(),
            const SizedBox(width: 4.0),
            Expanded(
              flex: skipFlex,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: WelcomeSkipButton(
                  isVi: isVi,
                  isProcessing: isProcessing,
                  onSkip: onSkip,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WelcomeBackButton extends StatelessWidget {
  const WelcomeBackButton({
    super.key,
    required this.isVi,
    required this.isProcessing,
    required this.onBack,
  });

  final bool isVi;
  final bool isProcessing;
  final VoidCallback onBack;

  static void _noop() {}

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final label = isVi ? 'Quay lại' : 'Back';
    final button = KineticGlassIconButton(
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      label: label,
      onPressed: isProcessing ? _noop : onBack,
      icon: BladeIcon(
        BladeIconName.chevL,
        color: colors.textPrimary,
        size: 18.0,
        strokeWidth: 1.8,
      ),
    );
    if (!isProcessing) {
      return button;
    }
    return Semantics(
      button: true,
      enabled: false,
      label: label,
      child: ExcludeFocus(
        child: ExcludeSemantics(
          child: IgnorePointer(child: Opacity(opacity: 0.42, child: button)),
        ),
      ),
    );
  }
}

class WelcomeBrandBadge extends StatelessWidget {
  const WelcomeBrandBadge({
    super.key,
    required this.condensed,
    required this.canGoBack,
  });

  final bool condensed;
  final bool canGoBack;

  @override
  Widget build(BuildContext context) {
    final markSize = canGoBack ? 24.0 : 28.0;
    if (condensed) {
      return AetronBrandMark(
        key: const ValueKey('welcome-brand-lockup'),
        size: markSize,
      );
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: AetronBrandLockup(
        key: const ValueKey('welcome-brand-lockup'),
        markSize: markSize,
        wordmarkHeight: canGoBack ? 14.0 : 18.0,
        spacing: canGoBack ? 6.0 : 8.0,
      ),
    );
  }
}

class WelcomeSkipButton extends StatelessWidget {
  const WelcomeSkipButton({
    super.key,
    required this.isVi,
    required this.isProcessing,
    required this.onSkip,
  });

  final bool isVi;
  final bool isProcessing;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return KineticTextAction(
      label: isVi ? 'Bỏ qua' : 'Skip',
      color: colors.textSecondary,
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 10.0),
      semanticsLabel: isVi ? 'Bỏ qua giới thiệu' : 'Skip introduction',
      onPressed: isProcessing ? null : onSkip,
    );
  }
}
