import 'dart:math' as math;

import 'package:fitness_exercise_application/core/legal/legal_documents.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_info_panel.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_section_list.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_table_of_contents.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

final RegExp _digitRunPattern = RegExp(r'\d+');
const double _activeLegalSectionOffset = 160.0;

int resolveLegalActiveSectionIndex(List<GlobalKey> sectionKeys) {
  var active = 0;
  for (var i = 0; i < sectionKeys.length; i++) {
    final renderObject = sectionKeys[i].currentContext?.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      continue;
    }
    final topY = renderObject.localToGlobal(Offset.zero).dy;
    if (topY.isFinite && topY <= _activeLegalSectionOffset) {
      active = i;
    }
  }
  return active;
}

bool isLegalTargetRenderReady(BuildContext? target) {
  if (target == null || !target.mounted || Scrollable.maybeOf(target) == null) {
    return false;
  }
  final renderObject = target.findRenderObject();
  if (renderObject == null || !renderObject.attached) {
    return false;
  }
  return renderObject is! RenderBox || renderObject.hasSize;
}

double resolveLegalHeaderClearance(BuildContext context) {
  final topInset = MediaQuery.paddingOf(context).top;
  final scale = MediaQuery.textScalerOf(context).scale(16.0) / 16.0;
  final safeScale = scale.isFinite ? scale.clamp(1.0, 3.5) : 1.0;
  return topInset + math.max(52.0, 4.0 + 38.0 * safeScale) + 24.0;
}

double resolveLegalJumpAlignment(
  BuildContext context,
  ScrollController controller,
) {
  if (KineticAdaptiveLayout.of(context).isSplitHorizontal) {
    return 0.04;
  }
  if (controller.positions.length != 1) {
    return 0.14;
  }
  final viewport = controller.position.viewportDimension;
  if (!viewport.isFinite || viewport <= 0.0) {
    return 0.14;
  }
  final clearance = resolveLegalHeaderClearance(context);
  return (clearance / viewport).clamp(0.10, 0.38);
}

class LegalDocumentBody extends StatelessWidget {
  const LegalDocumentBody({
    super.key,
    required this.title,
    required this.lastUpdated,
    required this.sections,
    required this.sectionKeys,
    required this.lang,
    required this.showDisclaimer,
    required this.includeInlineToc,
    required this.activeSectionIndex,
    required this.onSelectSection,
  });

  final String title;
  final String lastUpdated;
  final List<LegalDocumentSection> sections;
  final List<GlobalKey> sectionKeys;
  final AppLanguage lang;
  final bool showDisclaimer;
  final bool includeInlineToc;
  final int activeSectionIndex;
  final ValueChanged<int> onSelectSection;

  List<InlineSpan> _buildDateSpans(TextStyle tabularStyle) {
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _digitRunPattern.allMatches(lastUpdated)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: lastUpdated.substring(cursor, match.start)));
      }
      spans.add(TextSpan(text: match.group(0), style: tabularStyle));
      cursor = match.end;
    }
    if (cursor < lastUpdated.length) {
      spans.add(TextSpan(text: lastUpdated.substring(cursor)));
    }
    return spans;
  }

  Widget _buildMetadataRow(
    KineticColors colors,
    TargetPlatform platform,
    bool isVi,
  ) {
    final prefix = isVi ? 'Cập nhật lần cuối:' : 'Last updated:';
    final baseStyle = KineticTypography.bodySmall.copyWith(
      color: colors.textSecondary,
      fontSize: 13.0,
      fontWeight: FontWeight.w500,
    );
    final tabularStyle = KineticTypography.tabular(
      baseStyle.copyWith(fontWeight: FontWeight.w600),
      platform: platform,
    );
    return Wrap(
      spacing: 6.0,
      runSpacing: 4.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(prefix, style: baseStyle),
        Text.rich(
          TextSpan(style: baseStyle, children: _buildDateSpans(tabularStyle)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isVi = lang == AppLanguage.vi;
    final endLabel = isVi ? 'Hết tài liệu' : 'End of document';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            key: const ValueKey('legal-document-title'),
            style: KineticTypography.headlineMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.25,
            ),
          ),
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        _buildMetadataRow(colors, platform, isVi),
        const SizedBox(height: KineticTokens.spaceMD),
        if (showDisclaimer) ...[
          LegalInfoPanel(lang: lang),
          const SizedBox(height: KineticTokens.spaceMD),
        ],
        if (includeInlineToc) ...[
          LegalTableOfContents(
            sections: sections,
            lang: lang,
            activeIndex: activeSectionIndex,
            highlightActive: false,
            onSelectSection: onSelectSection,
          ),
          const SizedBox(height: KineticTokens.spaceLG),
        ],
        LegalSectionList(sections: sections, sectionKeys: sectionKeys),
        const SizedBox(height: KineticTokens.spaceXL),
        Center(
          child: Text(
            '— $endLabel —',
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
