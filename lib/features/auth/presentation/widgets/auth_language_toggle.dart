import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthLanguageToggle extends ConsumerWidget {
  const AuthLanguageToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final current = ref.watch(appLanguageProvider);
    return Semantics(
      container: true,
      label: current == AppLanguage.vi
          ? 'Chọn ngôn ngữ. Hiện tại: Tiếng Việt'
          : 'Choose language. Current: English',
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: colors.surface1,
          borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: KineticDragSelection<AppLanguage>(
          snapshot: SelectionSnapshot(
            items: const [
              SelectionItem(id: AppLanguage.vi, label: 'Tiếng Việt'),
              SelectionItem(id: AppLanguage.en, label: 'English'),
            ],
            visualMatchIds: {current},
            lensAnchorId: current,
          ),
          notifySameValue: false,
          isSameValue: (id) => ref.read(appLanguageProvider) == id,
          commitFeedback: true,
          feedback: HapticFeedback.selectionClick,
          onCommit: (language) =>
              ref.read(appLanguageProvider.notifier).setLanguage(language),
          itemBuilder: (context, view) => Container(
            key: view.layoutKey,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: view.isCommittedMatch
                  ? colors.primary.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: view.isCommittedMatch
                  ? Border.all(color: colors.primary.withValues(alpha: 0.55))
                  : null,
            ),
            child: Text(
              view.id == AppLanguage.vi ? 'VI' : 'EN',
              style: TextStyle(
                color: view.isCommittedMatch
                    ? colors.primary
                    : colors.textMuted,
                fontSize: 11,
                fontWeight: view.isCommittedMatch
                    ? FontWeight.w800
                    : FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
