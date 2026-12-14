import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/edit_display_name_sheet.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_athlete_stats_strip.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_avatar_orb.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class KineticAthleteCard extends ConsumerWidget {
  const KineticAthleteCard({
    super.key,
    required this.user,
    required this.profile,
    required this.avatarState,
    required this.currentStreak,
    required this.onCameraTap,
    required this.currentLang,
  });

  final User? user;
  final UserProfile? profile;
  final AvatarState avatarState;
  final int currentStreak;
  final VoidCallback onCameraTap;
  final AppLanguage currentLang;

  String _getAthleteDisplayName() {
    final userMetadata = user?.userMetadata;
    final metaName =
        (userMetadata?['display_name'] ??
                userMetadata?['full_name'] ??
                userMetadata?['name'])
            ?.toString()
            .trim();
    if (metaName != null && metaName.isNotEmpty) {
      return metaName;
    }
    final email = user?.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return currentLang == AppLanguage.vi
        ? 'Thành viên Aetron'
        : 'Aetron Member';
  }

  String _formatMemberSince() {
    final rawDate =
        profile?.createdAt ??
        (user?.createdAt != null ? DateTime.tryParse(user!.createdAt) : null);
    if (rawDate == null) {
      return '--';
    }
    final local = rawDate.toLocal();
    return currentLang == AppLanguage.vi
        ? '${local.month.toString().padLeft(2, '0')}/${local.year}'
        : DateFormat('MMM yyyy').format(local);
  }

  Future<void> _handleEditName(
    BuildContext context,
    WidgetRef ref,
    String displayName,
  ) async {
    final successMessage = AppTranslations.get(
      'name_updated_success',
      currentLang,
    );
    final updated = await showEditDisplayNameSheet(
      context,
      currentName: displayName,
    );
    if (updated == true) {
      if (!context.mounted) {
        return;
      }
      ref.invalidate(currentUserProfileProvider);
      KineticToast.show(
        context,
        successMessage,
        variant: KineticToastVariant.success,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final imageProvider = ref.watch(
      currentAvatarDisplayProvider.select((state) => state.imageProvider),
    );
    final displayName = _getAthleteDisplayName();
    final memberSince = _formatMemberSince();
    final editLabel = isVi
        ? 'Đổi tên hiển thị: $displayName'
        : 'Edit display name: $displayName';

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusHero,
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ProfileAvatarOrb(
                imageProvider: imageProvider,
                isUploading: avatarState.isUploading,
                isVi: isVi,
                onTap: onCameraTap,
              ),
              const SizedBox(width: KineticTokens.spaceSM),
              Expanded(
                child: Semantics(
                  button: true,
                  label: editLabel,
                  excludeSemantics: true,
                  onTap: () => _handleEditName(context, ref, displayName),
                  child: KineticPressable(
                    onTap: () => _handleEditName(context, ref, displayName),
                    haptic: true,
                    pressedOpacity: 0.64,
                    minHeight: KineticTokens.minTouchTarget,
                    padding: const EdgeInsets.symmetric(
                      horizontal: KineticTokens.spaceXXS,
                      vertical: KineticTokens.spaceXS,
                    ),
                    borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              displayName,
                              style: KineticTypography.displayName.copyWith(
                                color: colors.textPrimary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          BladeIcon(
                            BladeIconName.edit,
                            size: 15,
                            color: colors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceSM),
          ProfileAthleteStatsStrip(
            currentStreak: currentStreak,
            memberSince: memberSince,
            currentLang: currentLang,
          ),
          if (avatarState.errorMessage != null) ...[
            const SizedBox(height: KineticTokens.spaceXS),
            Text(
              avatarState.errorMessage!,
              style: KineticTypography.caption.copyWith(
                color: colors.dangerText,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
