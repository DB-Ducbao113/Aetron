import 'dart:math' as math;

import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_language_toggle.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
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

  static const double _toggleBaseFontSize = 12.0;
  static const double _toggleBaseWidth = 98.0;
  static const double _toggleMaxWidth = 156.0;

  bool _shouldHideBrand(double width, double safeScale) {
    if (width < 360.0) {
      return safeScale >= 2.0 || (canGoBack && safeScale >= 1.35);
    }
    return width < 410.0 && safeScale >= 2.0;
  }

  double _estimateToggleWidth(TextScaler scaler) {
    final raw = scaler.scale(_toggleBaseFontSize) / _toggleBaseFontSize;
    final scale = raw.isFinite ? raw : 1.0;
    final extraScale = (scale - 1.0).clamp(0.0, 1.5);
    return (_toggleBaseWidth + extraScale * 36.0).clamp(
      _toggleBaseWidth,
      _toggleMaxWidth,
    );
  }

  List<Widget> _buildRowContent({
    required bool hideBrand,
    required bool isTight,
    required double? maxRowWidth,
    required double toggleWidth,
  }) {
    final skipButton = WelcomeSkipButton(
      isVi: isVi,
      isProcessing: isProcessing,
      onSkip: onSkip,
    );
    if (hideBrand) {
      return <Widget>[
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AuthLanguageToggle(),
                const SizedBox(width: 4.0),
                Flexible(child: skipButton),
              ],
            ),
          ),
        ),
      ];
    }
    final backFootprint = canGoBack ? KineticTokens.minTouchTarget + 6.0 : 0.0;
    final boundedSkip = maxRowWidth == null
        ? skipButton
        : ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(
                0.0,
                maxRowWidth - backFootprint - toggleWidth - 10.0,
              ),
            ),
            child: skipButton,
          );
    return <Widget>[
      Expanded(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: WelcomeBrandBadge(condensed: isTight, canGoBack: canGoBack),
          ),
        ),
      ),
      const SizedBox(width: 6.0),
      const AuthLanguageToggle(),
      const SizedBox(width: 4.0),
      boundedSkip,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final scaler = MediaQuery.textScalerOf(context);
    final scale = scaler.scale(13.0) / 13.0;
    final safeScale = scale.isFinite ? scale : 1.0;
    final isTight = width < 360.0 || safeScale >= 1.5;
    final hideBrand = _shouldHideBrand(width, safeScale);
    final toggleWidth = _estimateToggleWidth(scaler);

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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxRowWidth =
                constraints.hasBoundedWidth && constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : null;
            if (hideBrand) {
              return Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4.0,
                runSpacing: 6.0,
                children: [
                  if (canGoBack)
                    WelcomeBackButton(
                      isVi: isVi,
                      isProcessing: isProcessing,
                      onBack: onBack,
                    ),
                  const AuthLanguageToggle(),
                  WelcomeSkipButton(
                    isVi: isVi,
                    isProcessing: isProcessing,
                    onSkip: onSkip,
                  ),
                ],
              );
            }
            return Row(
              children: [
                if (canGoBack) ...[
                  WelcomeBackButton(
                    isVi: isVi,
                    isProcessing: isProcessing,
                    onBack: onBack,
                  ),
                  const SizedBox(width: 6.0),
                ],
                ..._buildRowContent(
                  hideBrand: hideBrand,
                  isTight: isTight,
                  maxRowWidth: maxRowWidth,
                  toggleWidth: toggleWidth,
                ),
              ],
            );
          },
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

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final iconColor = isProcessing
        ? colors.textPrimary.withValues(alpha: highContrast ? 0.62 : 0.45)
        : colors.textPrimary;
    return KineticGlassIconButton(
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      label: isVi ? 'Quay lại' : 'Back',
      onPressed: isProcessing ? null : onBack,
      icon: BladeIcon(
        BladeIconName.chevL,
        color: iconColor,
        size: 18.0,
        strokeWidth: 1.8,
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
