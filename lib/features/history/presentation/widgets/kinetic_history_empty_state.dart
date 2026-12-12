import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class KineticHistoryEmptyState extends StatelessWidget {
  final AppLanguage currentLang;
  final bool isFiltered;
  final VoidCallback? onResetFilters;

  const KineticHistoryEmptyState({
    super.key,
    required this.currentLang,
    this.isFiltered = false,
    this.onResetFilters,
  });

  void _openActivityTab(BuildContext context) {
    final hasScope =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
        null;
    if (!hasScope) {
      return;
    }
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(mainTabControllerProvider.notifier).state = activityTabIndex;
  }

  String _resolveTitle(bool isVi) {
    if (!isFiltered) {
      return AppTranslations.get('no_workouts_yet', currentLang);
    }
    return isVi
        ? 'Không có buổi tập phù hợp bộ lọc'
        : 'No workouts match your filter';
  }

  String _resolveDescription(bool isVi) {
    if (!isFiltered) {
      return AppTranslations.get('empty_history_desc', currentLang);
    }
    return isVi
        ? 'Thử đổi khoảng thời gian hoặc môn tập khác để xem lại lịch sử.'
        : 'Try selecting a different time range or sport filter.';
  }

  Widget? _buildAction(BuildContext context, bool isVi) {
    if (!isFiltered) {
      return KineticButton(
        label: isVi ? 'Bắt đầu buổi tập' : 'Start a workout',
        icon: BladeIcon.iconDataFor(BladeIconName.run),
        isFullWidth: true,
        onPressed: () => _openActivityTab(context),
      );
    }
    final resetCallback = onResetFilters;
    if (resetCallback == null) {
      return null;
    }
    return KineticButton(
      label: isVi ? 'Đặt lại bộ lọc' : 'Reset filters',
      icon: BladeIcon.iconDataFor(BladeIconName.refresh),
      variant: KineticButtonVariant.tinted,
      isFullWidth: true,
      onPressed: resetCallback,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final action = _buildAction(context, isVi);

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusHero,
      padding: const EdgeInsets.symmetric(
        horizontal: KineticTokens.spaceXL,
        vertical: KineticTokens.spaceXXL,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: colors.primaryTint,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: BladeIcon(
                isFiltered ? BladeIconName.sliders : BladeIconName.hist,
                size: 30,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          Text(
            _resolveTitle(isVi),
            style: KineticTypography.headlineMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          Text(
            _resolveDescription(isVi),
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[
            const SizedBox(height: KineticTokens.spaceLG),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: action,
            ),
          ],
        ],
      ),
    );
  }
}
