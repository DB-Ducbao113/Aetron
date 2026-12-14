import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class AuthWrapperErrorView extends StatelessWidget {
  const AuthWrapperErrorView({
    super.key,
    required this.isVi,
    required this.isRetrying,
    this.isSigningOut = false,
    required this.onRetry,
    required this.onSignOut,
  });

  final bool isVi;
  final bool isRetrying;
  final bool isSigningOut;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  Widget _buildErrorColumn() {
    final title = isVi ? 'Lỗi đồng bộ hồ sơ' : 'Profile sync error';
    final message = isVi
        ? 'Không thể kết nối máy chủ để tải hồ sơ. Vui lòng kiểm tra mạng và thử lại.'
        : 'Unable to connect to load your profile. Please check your connection and try again.';
    final retryLabel = isVi ? 'Thử lại' : 'Retry';
    final retrySemantics = isVi
        ? 'Thử lại, tải lại hồ sơ người dùng'
        : 'Retry, reload user profile';
    final signOutLabel = isVi ? 'Đăng xuất' : 'Sign out';
    final signOutSemantics = isVi
        ? 'Đăng xuất, quay lại màn hình đăng nhập'
        : 'Sign out, return to login screen';

    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: KineticTokens.sheetMaxWidthDuoPane,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            child: KineticStatePanel(
              title: title,
              message: message,
              tone: KineticStateTone.offline,
              icon: BladeIconName.globe,
              borderRadius: KineticTokens.radiusHero,
            ),
          ),
          const SizedBox(height: KineticTokens.spaceLG),
          KineticButton(
            label: retryLabel,
            icon: BladeIcon.iconDataFor(BladeIconName.refresh),
            variant: KineticButtonVariant.primary,
            height: KineticTokens.buttonHeightHero,
            isLoading: isRetrying,
            semanticLabel: retrySemantics,
            onPressed: isSigningOut ? null : onRetry,
          ),
          const SizedBox(height: KineticTokens.spaceSM),
          KineticButton(
            label: signOutLabel,
            icon: BladeIcon.iconDataFor(BladeIconName.logout),
            variant: KineticButtonVariant.secondary,
            height: KineticTokens.buttonHeightHero,
            isLoading: isSigningOut,
            semanticLabel: signOutSemantics,
            onPressed: isSigningOut ? null : onSignOut,
          ),
        ],
      ),
    );
  }

  Widget _buildBrandPane(KineticColors colors, double hPad) => Center(
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AetronBrandLockup(
          markSize: 38.0,
          wordmarkHeight: 24.0,
          accentColor: colors.highContrast ? colors.primary : null,
          wordmarkColor: colors.highContrast ? colors.textPrimary : null,
        ),
      ),
    ),
  );

  Widget _buildCenteredScroll(
    double minHeight,
    EdgeInsets padding, {
    bool? primary,
  }) {
    final available = minHeight.isFinite ? minHeight - padding.vertical : 0.0;
    final resolvedMinHeight = available > 0.0 ? available : 0.0;
    return SingleChildScrollView(
      primary: primary,
      padding: padding,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: resolvedMinHeight),
        child: Center(child: _buildErrorColumn()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = resolveAetronContextColors(context);
    final layout = KineticAdaptiveLayout.of(context);
    final leftInset = resolveLeftSafeInset(context);
    final hPad = KineticTokens.horizontalPagePaddingOf(context);
    final padding = EdgeInsets.symmetric(
      horizontal: hPad,
      vertical: KineticTokens.spaceXL,
    );

    return Theme(
      data: applyAetronEffectiveColors(Theme.of(context), colors),
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (layout.isTabletop) {
                return KineticAdaptiveSplitPane(
                  spacing: KineticTokens.spaceMD,
                  primary: _buildBrandPane(colors, hPad),
                  secondary: LayoutBuilder(
                    builder: (context, paneConstraints) => _buildCenteredScroll(
                      paneConstraints.maxHeight,
                      EdgeInsets.symmetric(
                        horizontal: hPad,
                        vertical: KineticTokens.spaceMD,
                      ),
                      primary: false,
                    ),
                  ),
                );
              }
              if (shouldUseAetronSplitLayout(layout)) {
                final bounds = resolveAetronSplitBounds(
                  layout: layout,
                  availableWidth: constraints.maxWidth,
                  leftInset: leftInset,
                );
                return Row(
                  children: [
                    SizedBox(
                      width: bounds.primaryWidth,
                      child: _buildBrandPane(colors, hPad),
                    ),
                    SizedBox(width: bounds.gap),
                    SizedBox(
                      width: bounds.secondaryWidth,
                      child: _buildCenteredScroll(
                        constraints.maxHeight,
                        padding,
                        primary: false,
                      ),
                    ),
                  ],
                );
              }
              return _buildCenteredScroll(constraints.maxHeight, padding);
            },
          ),
        ),
      ),
    );
  }
}
