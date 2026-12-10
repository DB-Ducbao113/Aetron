import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/athlete_setup_flow.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_globe_orbit_screen.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_draw_screen.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthWrapperOnboardingView extends StatelessWidget {
  const AuthWrapperOnboardingView({
    super.key,
    required this.isVi,
    required this.showingWelcomeGlobe,
    required this.welcomeSeen,
    required this.prefsFuture,
    required this.onGlobeComplete,
    required this.onWelcomeNext,
  });

  final bool isVi;
  final bool showingWelcomeGlobe;
  final bool? welcomeSeen;
  final Future<SharedPreferences?> prefsFuture;
  final VoidCallback onGlobeComplete;
  final Future<void> Function() onWelcomeNext;

  @override
  Widget build(BuildContext context) {
    if (showingWelcomeGlobe) {
      return AetronGlobeOrbitScreen(
        duration: const Duration(milliseconds: 2400),
        customTitle: 'Aetron',
        customSubtitle: isVi
            ? 'Đang chuẩn bị hồ sơ...'
            : 'Preparing your profile...',
        onComplete: onGlobeComplete,
      );
    }
    if (welcomeSeen == true) {
      return const AthleteSetupFlow();
    }
    return FutureBuilder<SharedPreferences?>(
      future: prefsFuture,
      builder: (context, prefsSnap) {
        if (prefsSnap.connectionState != ConnectionState.done) {
          return AuthWrapperLoadingView(isVi: isVi);
        }
        final seen = prefsSnap.data?.getBool(kWelcomeSeenPrefKey) ?? false;
        return seen
            ? const AthleteSetupFlow()
            : WelcomeScreen(onNext: onWelcomeNext);
      },
    );
  }
}

class AuthWrapperStartupView extends StatelessWidget {
  const AuthWrapperStartupView({
    super.key,
    required this.showLogo,
    required this.onLogoComplete,
    required this.onGlobeComplete,
  });

  final bool showLogo;
  final VoidCallback onLogoComplete;
  final VoidCallback onGlobeComplete;

  @override
  Widget build(BuildContext context) {
    final colors = resolveAetronContextColors(context);
    final switchDuration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 360);

    return ColoredBox(
      color: colors.background,
      child: AnimatedSwitcher(
        duration: switchDuration,
        switchInCurve: const Interval(0.45, 1.0, curve: Curves.easeOut),
        switchOutCurve: const Interval(0.45, 1.0, curve: Curves.easeIn),
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: showLogo
            ? AetronLogoDrawScreen(
                key: const ValueKey('startup-logo-draw'),
                duration: const Duration(milliseconds: 1500),
                forceDarkPalette: colors.isDark,
                onComplete: onLogoComplete,
              )
            : AetronGlobeOrbitScreen(
                key: const ValueKey('startup-globe-orbit'),
                duration: const Duration(milliseconds: 1400),
                customTitle: 'Aetron',
                forceDarkPalette: colors.isDark,
                onComplete: onGlobeComplete,
              ),
      ),
    );
  }
}

class AuthWrapperLoadingView extends StatelessWidget {
  const AuthWrapperLoadingView({super.key, required this.isVi});

  final bool isVi;

  Widget _buildLoadingCard(
    KineticColors colors,
    String label,
    String caption, {
    required bool includeMark,
  }) => Semantics(
    liveRegion: true,
    container: true,
    label: label,
    excludeSemantics: true,
    child: KineticCard(
      borderRadius: KineticTokens.radiusXXL,
      padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 28.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (includeMark) ...[
            AetronBrandMark(
              size: 48.0,
              color: colors.highContrast ? colors.primary : null,
              forceDark: colors.isDark,
            ),
            const SizedBox(height: KineticTokens.spaceMD),
          ],
          KineticActivitySpinner(color: colors.primary, size: 22.0),
          const SizedBox(height: KineticTokens.spaceSM),
          Text(
            caption,
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildBrandPane(KineticColors colors, double hPad) => Center(
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AetronBrandMark(
          size: 52.0,
          color: colors.highContrast ? colors.primary : null,
          forceDark: colors.isDark,
        ),
      ),
    ),
  );

  Widget _buildCardPane(Widget card, double hPad) {
    final padding = EdgeInsets.symmetric(
      horizontal: hPad,
      vertical: KineticTokens.spaceMD,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxHeight.isFinite
            ? constraints.maxHeight - padding.vertical
            : 0.0;
        final resolvedMin = available > 0.0 ? available : 0.0;
        return SingleChildScrollView(
          primary: false,
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: resolvedMin),
            child: Center(child: card),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = resolveAetronContextColors(context);
    final layout = KineticAdaptiveLayout.of(context);
    final hPad = KineticTokens.horizontalPagePaddingOf(context);
    final label = isVi ? 'Đang tải tài khoản' : 'Loading account';
    final caption = isVi ? 'Đang tải...' : 'Loading...';
    final content = layout.isTabletop || shouldUseAetronSplitLayout(layout)
        ? KineticAdaptiveSplitPane(
            spacing: KineticTokens.spaceMD,
            primary: _buildBrandPane(colors, hPad),
            secondary: _buildCardPane(
              _buildLoadingCard(colors, label, caption, includeMark: false),
              hPad,
            ),
          )
        : _buildCardPane(
            _buildLoadingCard(colors, label, caption, includeMark: true),
            hPad,
          );
    return Theme(
      data: applyAetronEffectiveColors(Theme.of(context), colors),
      child: Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          fit: StackFit.expand,
          children: [
            KineticGlasslineBackdrop(isDark: colors.isDark),
            SafeArea(child: content),
          ],
        ),
      ),
    );
  }
}
