import 'package:fitness_exercise_application/core/legal/legal_documents.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_section_list.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class LegalTableOfContents extends StatelessWidget {
  const LegalTableOfContents({
    super.key,
    required this.sections,
    required this.lang,
    required this.activeIndex,
    required this.highlightActive,
    required this.onSelectSection,
  });

  final List<LegalDocumentSection> sections;
  final AppLanguage lang;
  final int activeIndex;
  final bool highlightActive;
  final ValueChanged<int> onSelectSection;

  double get _rowRadius => KineticTokens.concentricRadius(
    KineticTokens.radiusCard,
    KineticTokens.spaceMD,
  );

  Decoration _resolveRowDecoration({
    required KineticColors colors,
    required bool isSelected,
    required bool highContrast,
  }) {
    if (!isSelected) {
      return const BoxDecoration();
    }
    return ShapeDecoration(
      color: colors.primaryTint,
      shape: KineticTokens.squircleBorder(
        _rowRadius,
        side: BorderSide(
          color: highContrast ? colors.borderControl : colors.borderAccent,
          width: highContrast ? 1.5 : 0.5,
        ),
      ),
    );
  }

  Widget _buildActiveIndicator(KineticColors colors) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ExcludeSemantics(
        child: SizedBox(
          width: 3.0,
          height: 16.0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow({
    required KineticColors colors,
    required TargetPlatform platform,
    required bool highContrast,
    required int index,
    required LegalDocumentSection section,
    required int titleMaxLines,
  }) {
    final isSelected = highlightActive && index == activeIndex;
    final parsed = splitLegalSectionHeading(section.title, index);
    final numberStyle = KineticTypography.tabular(
      KineticTypography.label.copyWith(
        color: isSelected ? colors.textPrimary : colors.primary,
        fontWeight: FontWeight.w700,
      ),
      platform: platform,
    );
    final titleStyle = KineticTypography.bodySmall.copyWith(
      color: isSelected ? colors.textPrimary : colors.textSecondary,
      fontSize: 13.0,
      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
      height: 1.35,
    );
    final rowBody = DecoratedBox(
      decoration: _resolveRowDecoration(
        colors: colors,
        isSelected: isSelected,
        highContrast: highContrast,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 10.0),
        child: Row(
          children: [
            if (isSelected) _buildActiveIndicator(colors),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 24.0),
              child: Text(parsed.ordinal, style: numberStyle),
            ),
            const SizedBox(width: 8.0),
            Expanded(
              child: Text(
                parsed.heading,
                maxLines: titleMaxLines,
                overflow: TextOverflow.ellipsis,
                style: titleStyle,
              ),
            ),
            const SizedBox(width: 6.0),
            BladeIcon(BladeIconName.chevR, color: colors.textMuted, size: 16.0),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(2.0),
      child: Semantics(
        button: true,
        selected: isSelected,
        label: parsed.semanticLabel,
        excludeSemantics: true,
        onTap: () => onSelectSection(index),
        child: KineticPressable(
          onTap: () => onSelectSection(index),
          haptic: true,
          minWidth: KineticTokens.minTouchTarget,
          minHeight: KineticTokens.minTouchTarget,
          borderRadius: BorderRadius.circular(_rowRadius),
          child: rowBody,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(13.0) / 13.0;
    final safeScale = scale.isFinite ? scale : 1.0;
    final titleMaxLines = safeScale >= 1.35 ? 3 : 2;
    final heading = lang == AppLanguage.vi ? 'Mục lục trang' : 'On this page';

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCard,
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              BladeIcon(BladeIconName.doc, color: colors.primary, size: 16.0),
              const SizedBox(width: 8.0),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    heading,
                    style: KineticTypography.unitLabel.copyWith(
                      color: colors.textSecondary,
                      letterSpacing: 0.9,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10.0),
          const KineticHairline(),
          const SizedBox(height: 6.0),
          for (var i = 0; i < sections.length; i++) ...[
            _buildRow(
              colors: colors,
              platform: platform,
              highContrast: highContrast,
              index: i,
              section: sections[i],
              titleMaxLines: titleMaxLines,
            ),
            if (i != sections.length - 1) const KineticHairline(indent: 34.0),
          ],
        ],
      ),
    );
  }
}
