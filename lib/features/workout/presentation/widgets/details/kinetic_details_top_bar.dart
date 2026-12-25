import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/material.dart';

class KineticDetailsTopBar extends StatelessWidget {
  const KineticDetailsTopBar({
    super.key,
    required this.currentLang,
    required this.onBack,
    required this.onDelete,
    this.onShare,
    this.isDeleting = false,
    this.scrolled = false,
  });

  final AppLanguage currentLang;
  final VoidCallback onBack;
  final VoidCallback? onDelete;
  final VoidCallback? onShare;
  final bool isDeleting;
  final bool scrolled;

  Widget _buildDeleteIcon(KineticColors colors) {
    if (isDeleting) {
      return KineticLoadingIndicator(
        color: colors.dangerText,
        width: 18,
        height: 5,
      );
    }
    return BladeIcon(
      BladeIconName.trash,
      size: 18,
      color: colors.dangerText,
      strokeWidth: 1.7,
    );
  }

  Widget _buildGuardedGlassAction({
    required String label,
    required VoidCallback? onPressed,
    required Widget icon,
    required double disabledOpacity,
  }) {
    final disabled = isDeleting || onPressed == null;
    return Opacity(
      opacity: disabled ? disabledOpacity : 1.0,
      child: KineticGlassIconButton(
        size: KineticTokens.minTouchTarget,
        visualSize: KineticTokens.iconControlVisualSize,
        blurBackdrop: !scrolled,
        label: label,
        onPressed: disabled ? null : onPressed,
        icon: icon,
      ),
    );
  }

  Widget _buildTrailing(KineticColors colors, bool isVi) {
    final deleteLabel = isVi ? 'Xóa buổi tập' : 'Delete workout';
    final deleteButton = _buildGuardedGlassAction(
      label: deleteLabel,
      onPressed: onDelete,
      icon: _buildDeleteIcon(colors),
      disabledOpacity: 0.55,
    );
    final shareCallback = onShare;
    if (shareCallback == null) {
      return deleteButton;
    }
    final shareLabel = isVi ? 'Chia sẻ buổi tập' : 'Share workout';
    final shareButton = _buildGuardedGlassAction(
      label: shareLabel,
      onPressed: shareCallback,
      icon: BladeIcon(
        BladeIconName.share,
        size: 18,
        color: colors.textPrimary,
        strokeWidth: 1.7,
      ),
      disabledOpacity: 0.45,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [shareButton, const SizedBox(width: 8), deleteButton],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final trailing = _buildTrailing(colors, isVi);

    return KineticScrollEdgeHeader(
      title: AppTranslations.get('workout_details', currentLang),
      scrolled: scrolled,
      padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 8),
      leading: KineticGlassIconButton(
        size: KineticTokens.minTouchTarget,
        visualSize: KineticTokens.iconControlVisualSize,
        blurBackdrop: !scrolled,
        label: isVi ? 'Quay lại' : 'Back',
        onPressed: onBack,
        icon: BladeIcon(
          BladeIconName.chevL,
          size: 18,
          color: colors.textPrimary,
          strokeWidth: 1.8,
        ),
      ),
      trailing: trailing,
    );
  }
}
