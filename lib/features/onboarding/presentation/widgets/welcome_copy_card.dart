import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_page_data.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

TextStyle welcomeTitleStyle(KineticColors colors) =>
    KineticTypography.headlineLarge.copyWith(
      color: colors.textPrimary,
      fontSize: 25.0,
      fontWeight: FontWeight.w700,
      height: 1.18,
      letterSpacing: -0.35,
    );

class WelcomeCopyCard extends StatelessWidget {
  const WelcomeCopyCard({
    super.key,
    required this.data,
    this.footer,
    this.horizontalInset = KineticTokens.spaceMD,
  });

  final WelcomePageData data;
  final Widget? footer;
  final double horizontalInset;

  Widget _buildEyebrowChip(KineticColors colors, bool highContrast) {
    final innerRadius = KineticTokens.concentricRadius(
      KineticTokens.radiusHero,
      KineticTokens.spaceMD,
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.primaryTint,
        shape: KineticTokens.squircleBorder(
          innerRadius,
          side: BorderSide(
            color: highContrast ? colors.borderControl : colors.borderAccent,
            width: highContrast ? 1.5 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: SizedBox.square(
                dimension: 6.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6.0),
            Flexible(
              child: Text(
                data.eyebrow,
                style: KineticTypography.sectionEyebrow.copyWith(
                  color: colors.textPrimary,
                  letterSpacing: 0.6,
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
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final stepStyle = KineticTypography.tabular(
      KineticTypography.caption.copyWith(
        color: colors.textMuted,
        fontSize: 12.0,
        fontWeight: FontWeight.w600,
      ),
      platform: platform,
    );
    final titleStyle = welcomeTitleStyle(colors);
    final cardFooter = footer;

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusHero,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalInset,
        vertical: KineticTokens.spaceMD,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8.0,
              runSpacing: 6.0,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildEyebrowChip(colors, highContrast),
                Text(data.step, style: stepStyle),
              ],
            ),
          ),
          const SizedBox(height: 14.0),
          Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                style: titleStyle,
                children: [
                  TextSpan(text: data.titlePrefix),
                  TextSpan(
                    text: data.titleAccent,
                    style: TextStyle(color: colors.primary),
                  ),
                  TextSpan(text: data.titleSuffix),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10.0),
          Text(
            data.description,
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textSecondary,
              height: 1.55,
            ),
          ),
          if (cardFooter != null) ...[
            const SizedBox(height: 16.0),
            const KineticHairline(),
            const SizedBox(height: 12.0),
            cardFooter,
          ],
        ],
      ),
    );
  }
}
