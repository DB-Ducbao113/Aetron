import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticHistorySportFilter extends StatelessWidget {
  final String selected;
  final AppLanguage currentLang;
  final ValueChanged<String> onSelected;

  const KineticHistorySportFilter({
    super.key,
    required this.selected,
    required this.currentLang,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final vi = currentLang == AppLanguage.vi;
    final labels = <String, String>{
      'all': vi ? 'Tất cả' : 'All',
      'running': vi ? 'Chạy bộ' : 'Running',
      'cycling': vi ? 'Đạp xe' : 'Cycling',
      'walking': vi ? 'Đi bộ' : 'Walking',
    };
    final match = labels.containsKey(selected.toLowerCase())
        ? selected.toLowerCase()
        : null;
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
          final width = constraints.maxWidth / labels.length;
          final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
          return KineticDragSelection<String>(
            snapshot: SelectionSnapshot(
              items: [
                for (final entry in labels.entries)
                  SelectionItem(id: entry.key, label: entry.value),
              ],
              visualMatchIds: {?match},
              lensAnchorId: match,
            ),
            onCommit: onSelected,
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
                  padding: EdgeInsets.symmetric(
                    horizontal: largeText ? 10 : 2,
                    vertical: 5,
                  ),
                  child: Center(
                    child: largeText
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[view.id]!,
                              maxLines: 1,
                              softWrap: false,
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
                          )
                        : Text(
                            labels[view.id]!,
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
