import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_confirm_dialog.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart' show LucideIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

class KineticAvatarSourceSheet extends ConsumerWidget {
  const KineticAvatarSourceSheet({
    super.key,
    required this.hasAvatar,
    required this.currentLang,
  });

  final bool hasAvatar;
  final AppLanguage currentLang;

  void _pick(BuildContext context, WidgetRef ref, ImageSource source) {
    final notifier = ref.read(avatarUploadProvider.notifier);
    Navigator.of(context).pop();
    unawaited(notifier.pickAndUpload(source));
  }

  Future<void> _confirmRemove(BuildContext context, WidgetRef ref) async {
    final isVi = currentLang == AppLanguage.vi;
    final notifier = ref.read(avatarUploadProvider.notifier);
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    Navigator.of(context).pop();
    if (!rootNavigator.mounted) {
      return;
    }
    final confirmed = await showProfileConfirmDialog(
      context: rootNavigator.context,
      icon: BladeIconName.trash,
      title: isVi ? 'Gỡ ảnh đại diện hiện tại?' : 'Remove current photo?',
      message: isVi
          ? 'Ảnh đại diện của bạn sẽ trở về biểu tượng mặc định.'
          : 'Your profile avatar will return to the default icon.',
      cancelLabel: AppTranslations.get('cancel', currentLang),
      confirmLabel: isVi ? 'Gỡ ảnh' : 'Remove',
      isDestructive: true,
    );
    if (confirmed == true) {
      await notifier.removeAvatar();
    }
  }

  Widget _buildGalleryLeading(BuildContext context, KineticColors colors) {
    final platform = Theme.of(context).platform;
    final isIOS = platform == TargetPlatform.iOS;
    final isApple = isIOS || platform == TargetPlatform.macOS;
    final iconData = isApple
        ? CupertinoIcons.photo_on_rectangle
        : LucideIcons.image;
    final fallback = Icon(iconData, size: 16, color: colors.primary);
    final glyph = isIOS
        ? NativeSfSymbol(
            symbol: 'photo.on.rectangle',
            size: 16,
            color: colors.primary,
            strokeWidth: 1.7,
            fallback: fallback,
          )
        : fallback;
    final bg = colors.primary.withValues(alpha: colors.isDark ? 0.18 : 0.12);
    return ExcludeSemantics(
      child: Container(
        width: 30,
        height: 30,
        decoration: ShapeDecoration(
          color: bg,
          shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
        ),
        child: Center(child: glyph),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final groupRadius = KineticTokens.concentricRadius(
      KineticTokens.radiusPartialSheet,
      KineticTokens.spaceSM,
    );

    return KineticGlassBottomSheet(
      floating: true,
      showCloseButton: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      padding: const EdgeInsets.fromLTRB(
        KineticTokens.spaceMD,
        10,
        KineticTokens.spaceMD,
        KineticTokens.spaceMD,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: KineticTokens.spaceXXS,
              ),
              child: Text(
                isVi ? 'Ảnh đại diện' : 'Profile avatar',
                textAlign: TextAlign.start,
                style: KineticTypography.headlineMedium.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: KineticTokens.spaceSM),
            KineticCard(
              useLiquidGlass: false,
              borderRadius: groupRadius,
              padding: EdgeInsets.zero,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(groupRadius),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KineticInsetRow(
                      leading: _buildGalleryLeading(context, colors),
                      title: AppTranslations.get(
                        'choose_from_gallery',
                        currentLang,
                      ),
                      onTap: () => _pick(context, ref, ImageSource.gallery),
                    ),
                    const KineticHairline(indent: 58, thickness: 0.5),
                    KineticInsetRow(
                      leadingIcon: BladeIconName.cam,
                      iconColor: colors.primary,
                      title: AppTranslations.get('take_a_photo', currentLang),
                      onTap: () => _pick(context, ref, ImageSource.camera),
                    ),
                    if (hasAvatar) ...[
                      const KineticHairline(indent: 58, thickness: 0.5),
                      KineticInsetRow(
                        leadingIcon: BladeIconName.trash,
                        title: AppTranslations.get(
                          'remove_current_photo',
                          currentLang,
                        ),
                        isDestructive: true,
                        showChevron: false,
                        onTap: () => unawaited(_confirmRemove(context, ref)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: KineticTokens.spaceSM),
            KineticButton(
              label: AppTranslations.get('cancel', currentLang),
              variant: KineticButtonVariant.secondary,
              height: KineticTokens.buttonHeight,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
