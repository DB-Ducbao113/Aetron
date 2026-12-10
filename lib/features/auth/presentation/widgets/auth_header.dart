import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_language_toggle.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.leadingAction,
    this.showLanguageToggle = true,
    this.showBrandMark = true,
    this.compactUtilityOnly = false,
    this.isHeroPane = false,
    this.horizontalPadding = KineticTokens.page,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? leadingAction;
  final bool showLanguageToggle;
  final bool showBrandMark;
  final bool compactUtilityOnly;
  final bool isHeroPane;
  final double horizontalPadding;

  Widget _buildEyebrow(KineticColors colors, double fontSize) {
    final text = eyebrow;
    if (text == null || text.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Text(
        text,
        style: KineticTypography.pageEyebrow.copyWith(
          color: colors.primary,
          fontSize: fontSize,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSubtitle(KineticColors colors, double fontSize) {
    final text = subtitle;
    if (text == null || text.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4.0),
      child: Text(
        text,
        style: KineticTypography.bodyMedium.copyWith(
          color: colors.textSecondary,
          fontSize: fontSize,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _buildHeroLockup(KineticColors colors) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AetronBrandMark(size: 56.0),
        const SizedBox(height: 20.0),
        _buildEyebrow(colors, 12.0),
        Semantics(
          header: true,
          child: Text(
            title,
            style: KineticTypography.pageTitle.copyWith(
              color: colors.textPrimary,
              fontSize: 26.0,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
        ),
        _buildSubtitle(colors, 14.0),
      ],
    );
  }

  Widget _buildInlineBrandRow(
    KineticColors colors, {
    required bool includeToggle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showBrandMark) ...[
          const AetronBrandMark(size: 44.0),
          const SizedBox(width: 12.0),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildEyebrow(colors, 11.0),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: KineticTypography.pageTitleCompact.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _buildSubtitle(colors, 13.0),
            ],
          ),
        ),
        if (includeToggle) ...[
          const SizedBox(width: 8.0),
          const AuthLanguageToggle(),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    if (isHeroPane) {
      return _buildHeroLockup(colors);
    }
    if (compactUtilityOnly) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          8.0,
          horizontalPadding,
          8.0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            leadingAction ?? const AetronBrandMark(size: 32.0),
            if (showLanguageToggle) const AuthLanguageToggle(),
          ],
        ),
      );
    }
    final hasLeading = leadingAction != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        hasLeading ? 8.0 : 12.0,
        horizontalPadding,
        12.0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasLeading) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                leadingAction!,
                if (showLanguageToggle) const AuthLanguageToggle(),
              ],
            ),
            const SizedBox(height: 12.0),
          ],
          _buildInlineBrandRow(
            colors,
            includeToggle: !hasLeading && showLanguageToggle,
          ),
        ],
      ),
    );
  }
}
