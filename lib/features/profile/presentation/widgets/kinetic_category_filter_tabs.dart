import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticCategoryFilterTabs extends StatelessWidget {
  final BadgeCategory selectedCategory;
  final AppLanguage currentLang;
  final ValueChanged<BadgeCategory> onSelectCategory;

  const KineticCategoryFilterTabs({
    super.key,
    required this.selectedCategory,
    required this.currentLang,
    required this.onSelectCategory,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    const categories = BadgeCategory.values;

    return KineticDragSelection<BadgeCategory>(
      scrollable: true,
      snapshot: SelectionSnapshot(
        items: [
          for (final category in categories)
            SelectionItem(id: category, label: category.label(currentLang)),
        ],
        visualMatchIds: {selectedCategory},
        lensAnchorId: selectedCategory,
      ),
      onCommit: onSelectCategory,
      feedback: HapticFeedback.selectionClick,
      commitFeedback: true,
      notifySameValue: true,
      itemBuilder: (context, view) {
        final category = view.id;
        final selected = view.isCommittedMatch;
        return Container(
          key: view.layoutKey,
          constraints: const BoxConstraints(
            minWidth: KineticTokens.minTouchTarget,
            minHeight: KineticTokens.minTouchTarget,
          ),
          margin: const EdgeInsets.only(right: KineticTokens.spaceXS),
          padding: const EdgeInsets.symmetric(
            horizontal: KineticTokens.spaceSM,
            vertical: KineticTokens.spaceXS,
          ),
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.surface1.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            border: Border.all(
              color: selected ? colors.primary : colors.borderSubtle,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                category.icon,
                size: 14,
                color: selected ? colors.onPrimary : colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                category.label(currentLang),
                style: KineticTypography.bodySmall.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? colors.onPrimary : colors.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
