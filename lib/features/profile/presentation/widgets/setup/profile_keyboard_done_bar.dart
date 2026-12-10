import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/widgets.dart';

class ProfileSetupScaffoldShell extends StatelessWidget {
  const ProfileSetupScaffoldShell({
    super.key,
    required this.header,
    required this.body,
    required this.showDoneBar,
    required this.keyboardInset,
    required this.isVi,
    required this.onDismissKeyboard,
  });

  final Widget header;
  final Widget body;
  final bool showDoneBar;
  final double keyboardInset;
  final bool isVi;
  final VoidCallback onDismissKeyboard;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Scaffold(
      backgroundColor: colors.background,
      resizeToAvoidBottomInset: false,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: onDismissKeyboard,
        child: KineticGlasslineScaffoldBody(
          topSafeArea: false,
          showBottomScrim: false,
          child: Stack(
            children: [
              body,
              Positioned(top: 0, left: 0, right: 0, child: header),
              if (showDoneBar)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: keyboardInset,
                  child: ProfileKeyboardDoneBar(
                    isVi: isVi,
                    onDone: onDismissKeyboard,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfileKeyboardDoneBar extends StatelessWidget {
  const ProfileKeyboardDoneBar({
    super.key,
    required this.isVi,
    required this.onDone,
  });

  final bool isVi;
  final VoidCallback onDone;

  Widget _buildCapsule({
    required KineticColors colors,
    required bool useNativeGlass,
    required bool highContrast,
    required bool reduceTransparency,
    required Widget child,
  }) {
    if (useNativeGlass) {
      return Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: NativeGlassPanelBackdrop(
              dark: colors.isDark,
              cornerRadius: KineticTokens.radiusPill,
              capsule: true,
              tint: colors.isDark ? const Color(0x0AFFFFFF) : null,
            ),
          ),
          NativeLiquidGlassScope(
            enabled: false,
            child: GlassSurfaceScope(insideGlass: true, child: child),
          ),
        ],
      );
    }
    final forceOpaque = highContrast || reduceTransparency;
    final shadows = highContrast
        ? null
        : (colors.isDark
              ? KineticTokens.shadowCardDark()
              : KineticTokens.shadowCardLight());
    return KineticGlassSurface(
      borderRadius: KineticTokens.radiusPill,
      sigma: KineticTokens.blurPill,
      backgroundColor: forceOpaque ? colors.surface1 : null,
      borderColor: highContrast ? colors.borderControl : null,
      shadows: shadows,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = isSetupHighContrast(context, colors);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final useNativeGlass =
        !highContrast &&
        !reduceTransparency &&
        NativeLiquidGlass.enabledOf(context);
    final label = isVi ? 'Xong' : 'Done';
    final action = KineticTextAction(
      label: label,
      fontWeight: FontWeight.w700,
      color: colors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      onPressed: onDone,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        heightFactor: 1.0,
        child: _buildCapsule(
          colors: colors,
          useNativeGlass: useNativeGlass,
          highContrast: highContrast,
          reduceTransparency: reduceTransparency,
          child: action,
        ),
      ),
    );
  }
}
