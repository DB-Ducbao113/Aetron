import 'package:fitness_exercise_application/core/legal/legal_documents.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_language_toggle.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_table_of_contents.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

const double kLegalMaxReadableWidth = 660.0;

class LegalBackButton extends StatelessWidget {
  const LegalBackButton({
    super.key,
    required this.isVi,
    required this.headerScrolled,
    required this.onBack,
  });

  final bool isVi;
  final bool headerScrolled;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return KineticGlassIconButton(
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      blurBackdrop: !headerScrolled,
      label: isVi ? 'Quay lại' : 'Back',
      onPressed: onBack,
      icon: BladeIcon(
        BladeIconName.chevL,
        color: colors.textPrimary,
        size: 18.0,
        strokeWidth: 1.8,
      ),
    );
  }
}

class LegalCompactView extends StatelessWidget {
  const LegalCompactView({
    super.key,
    required this.title,
    required this.isVi,
    required this.scrolled,
    required this.horizontalPadding,
    required this.topClearance,
    required this.bottomInset,
    required this.scrollController,
    required this.body,
    required this.onBack,
    required this.headerKey,
  });

  final GlobalKey headerKey;
  final String title;
  final bool isVi;
  final bool scrolled;
  final double horizontalPadding;
  final double topClearance;
  final double bottomInset;
  final ScrollController scrollController;
  final Widget body;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: SingleChildScrollView(
            controller: scrollController,
            primary: false,
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              topClearance,
              horizontalPadding,
              bottomInset + 28.0,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: kLegalMaxReadableWidth,
                ),
                child: body,
              ),
            ),
          ),
        ),
        Positioned(
          top: 0.0,
          left: 0.0,
          right: 0.0,
          child: KineticScrollEdgeHeader(
            key: headerKey,
            eyebrow: isVi ? 'Văn bản pháp lý' : 'Legal document',
            title: title,
            centerTitle: true,
            scrolled: scrolled,
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8.0,
              horizontalPadding,
              8.0,
            ),
            leading: LegalBackButton(
              isVi: isVi,
              headerScrolled: scrolled,
              onBack: onBack,
            ),
            trailing: const AuthLanguageToggle(),
          ),
        ),
      ],
    );
  }
}

class LegalSplitView extends StatelessWidget {
  const LegalSplitView({
    super.key,
    required this.title,
    required this.lang,
    required this.sections,
    required this.activeSectionIndex,
    required this.scrolled,
    required this.tocScrolled,
    required this.horizontalPadding,
    required this.trailingPadding,
    required this.topClearance,
    required this.bottomInset,
    required this.scrollController,
    required this.tocScrollController,
    required this.body,
    required this.onBack,
    required this.onSelectSection,
  });

  final String title;
  final AppLanguage lang;
  final List<LegalDocumentSection> sections;
  final int activeSectionIndex;
  final bool scrolled;
  final bool tocScrolled;
  final double horizontalPadding;
  final double trailingPadding;
  final double topClearance;
  final double bottomInset;
  final ScrollController scrollController;
  final ScrollController tocScrollController;
  final Widget body;
  final VoidCallback onBack;
  final ValueChanged<int> onSelectSection;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = lang == AppLanguage.vi;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final primaryPane = Stack(
      children: [
        Positioned.fill(
          child: SingleChildScrollView(
            controller: tocScrollController,
            primary: false,
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              topClearance,
              horizontalPadding,
              bottomInset + 28.0,
            ),
            child: LegalTableOfContents(
              sections: sections,
              lang: lang,
              activeIndex: activeSectionIndex,
              highlightActive: true,
              onSelectSection: onSelectSection,
            ),
          ),
        ),
        Positioned(
          top: 0.0,
          left: 0.0,
          right: 0.0,
          child: KineticScrollEdgeHeader(
            eyebrow: isVi ? 'Văn bản pháp lý' : 'Legal document',
            title: title,
            centerTitle: true,
            scrolled: tocScrolled,
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8.0,
              horizontalPadding,
              8.0,
            ),
            leading: LegalBackButton(
              isVi: isVi,
              headerScrolled: tocScrolled,
              onBack: onBack,
            ),
          ),
        ),
      ],
    );
    final secondaryPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafeArea(
          bottom: false,
          left: false,
          right: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8.0,
              trailingPadding,
              8.0,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: KineticTokens.minTouchTarget,
              ),
              child: const Align(
                alignment: AlignmentDirectional.centerEnd,
                child: AuthLanguageToggle(),
              ),
            ),
          ),
        ),
        Opacity(
          opacity: scrolled ? 1.0 : 0.0,
          child: KineticHairline(
            thickness: highContrast ? 1.2 : 0.5,
            color: highContrast ? colors.borderSubtle : null,
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: scrollController,
            primary: false,
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              12.0,
              trailingPadding,
              bottomInset + 28.0,
            ),
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: kLegalMaxReadableWidth,
                ),
                child: body,
              ),
            ),
          ),
        ),
      ],
    );

    return KineticAdaptiveSplitPane(
      spacing: KineticTokens.spaceMD,
      primaryFlex: 2,
      secondaryFlex: 3,
      primary: primaryPane,
      secondary: secondaryPane,
    );
  }
}
