import 'package:fitness_exercise_application/core/legal/legal_documents.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show SelectableText, Theme;
import 'package:flutter/widgets.dart';

final RegExp _leadingOrdinalPattern = RegExp(r'^(\d+)\.\s*(.+)$');

({String ordinal, String heading, String semanticLabel})
splitLegalSectionHeading(String raw, int index) {
  final trimmed = raw.trim();
  final match = _leadingOrdinalPattern.firstMatch(trimmed);
  if (match != null) {
    final number = match.group(1)!;
    final body = match.group(2)!.trim();
    if (body.isNotEmpty) {
      return (ordinal: '$number.', heading: body, semanticLabel: trimmed);
    }
  }
  final fallbackOrdinal = '${index + 1}.';
  final label = trimmed.isEmpty ? fallbackOrdinal : '$fallbackOrdinal $trimmed';
  return (ordinal: fallbackOrdinal, heading: raw, semanticLabel: label);
}

class LegalSectionList extends StatelessWidget {
  const LegalSectionList({
    super.key,
    required this.sections,
    required this.sectionKeys,
  });

  final List<LegalDocumentSection> sections;
  final List<GlobalKey> sectionKeys;

  Widget _buildSection({
    required KineticColors colors,
    required TargetPlatform platform,
    required int index,
    required LegalDocumentSection section,
  }) {
    final sectionKey = index < sectionKeys.length ? sectionKeys[index] : null;
    final parsed = splitLegalSectionHeading(section.title, index);
    final headingStyle = KineticTypography.headlineSmall.copyWith(
      color: colors.textPrimary,
      fontWeight: FontWeight.w700,
      height: 1.35,
    );
    final numberStyle = KineticTypography.tabular(
      headingStyle.copyWith(color: colors.primary),
      platform: platform,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: KineticTokens.spaceMD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KeyedSubtree(
            key: sectionKey,
            child: Semantics(
              header: true,
              label: parsed.semanticLabel,
              excludeSemantics: true,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  double widthOf(String text, TextStyle style) {
                    final painter = TextPainter(
                      text: TextSpan(text: text, style: style),
                      textDirection: Directionality.of(context),
                      textScaler: MediaQuery.textScalerOf(context),
                    )..layout();
                    final width = painter.width;
                    painter.dispose();
                    return width;
                  }

                  final ordinalWidth = widthOf(
                    parsed.ordinal,
                    numberStyle,
                  ).clamp(26.0, double.infinity);
                  final words = RegExp(r'\S+').allMatches(parsed.heading);
                  final widestWord = words.fold<double>(0, (width, word) {
                    final candidate = widthOf(word.group(0)!, headingStyle);
                    return candidate > width ? candidate : width;
                  });
                  final stacked =
                      ordinalWidth + 8.0 + widestWord > constraints.maxWidth;
                  return stacked
                      ? Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(parsed.ordinal, style: numberStyle),
                                  Text(parsed.heading, style: headingStyle),
                                ],
                              ),
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 26.0),
                              child: Text(parsed.ordinal, style: numberStyle),
                            ),
                            const SizedBox(width: 8.0),
                            Expanded(
                              child: Text(parsed.heading, style: headingStyle),
                            ),
                          ],
                        );
                },
              ),
            ),
          ),
          const SizedBox(height: 10.0),
          SelectableText(
            section.content,
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textPrimary,
              height: 1.65,
            ),
          ),
        ],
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

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCard,
      padding: const EdgeInsets.symmetric(
        horizontal: KineticTokens.spaceMD,
        vertical: KineticTokens.spaceXS,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sections.length; i++) ...[
            _buildSection(
              colors: colors,
              platform: platform,
              index: i,
              section: sections[i],
            ),
            if (i != sections.length - 1) const KineticHairline(),
          ],
        ],
      ),
    );
  }
}
