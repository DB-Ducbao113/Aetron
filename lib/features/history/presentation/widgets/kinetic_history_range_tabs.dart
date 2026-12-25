import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/models/history_range.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticHistoryRangeTabs extends StatelessWidget {
  final HistoryRange selected;
  final AppLanguage currentLang;
  final ValueChanged<HistoryRange> onChanged;

  const KineticHistoryRangeTabs({
    super.key,
    required this.selected,
    required this.currentLang,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Container(
      padding: const EdgeInsets.all(KineticTokens.spaceXXS),
      decoration: BoxDecoration(
        color: colors.isDark
            ? colors.surface1.withValues(alpha: 0.78)
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: Border.all(
          color: colors.isDark
              ? Colors.white.withValues(alpha: 0.14)
              : colors.borderSubtle,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth / HistoryRange.values.length;
          return KineticDragSelection<HistoryRange>(
            snapshot: SelectionSnapshot(
              items: [
                for (final range in HistoryRange.values)
                  SelectionItem(id: range, label: range.getLabel(currentLang)),
              ],
              visualMatchIds: {selected},
              lensAnchorId: selected,
            ),
            onCommit: onChanged,
            feedback: HapticFeedback.selectionClick,
            commitFeedback: true,
            notifySameValue: true,
            itemBuilder: (context, view) => SizedBox(
              key: view.layoutKey,
              width: width,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: KineticTokens.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 5,
                  ),
                  child: Center(
                    child: Text(
                      view.id.getLabel(currentLang),
                      textAlign: TextAlign.center,
                      style: KineticTypography.segmentedLabel.copyWith(
                        color: view.isCommittedMatch
                            ? colors.primary
                            : colors.textMuted,
                        fontWeight: view.isCommittedMatch
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
