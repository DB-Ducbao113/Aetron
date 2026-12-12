import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SettingsProfileHeroCard extends ConsumerWidget {
  const SettingsProfileHeroCard({
    super.key,
    required this.displayName,
    required this.email,
    required this.hasAuthenticatedUser,
    required this.nameLabel,
    required this.editLabel,
    required this.onTap,
  });

  final String displayName;
  final String? email;
  final bool hasAuthenticatedUser;
  final String nameLabel;
  final String editLabel;
  final VoidCallback onTap;

  Widget _buildInitials(KineticColors colors, String initials) {
    return Center(
      child: Text(
        initials,
        maxLines: 1,
        style: KineticTypography.headlineMedium.copyWith(
          color: colors.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildAvatar(
    KineticColors colors,
    bool highContrast,
    ImageProvider? imageProvider,
    String initials,
  ) {
    final subtleBorderAlpha = colors.isDark ? 0.34 : 0.24;
    final borderColor = highContrast
        ? colors.borderControl
        : colors.primary.withValues(alpha: subtleBorderAlpha);
    final fillAlpha = colors.isDark ? 0.18 : 0.12;
    return ExcludeSemantics(
      child: Container(
        width: 56.0,
        height: 56.0,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.primary.withValues(alpha: fillAlpha),
          border: Border.all(
            color: borderColor,
            width: highContrast ? 1.5 : 0.5,
          ),
        ),
        child: ClipOval(
          child: imageProvider != null
              ? Image(
                  image: imageProvider,
                  width: 56.0,
                  height: 56.0,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _buildInitials(colors, initials),
                )
              : _buildInitials(colors, initials),
        ),
      ),
    );
  }

  Widget _buildIdentityText(KineticColors colors, bool hasEmail) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.headlineSmall.copyWith(
            fontSize: 17.0,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
            letterSpacing: -0.2,
          ),
        ),
        if (hasEmail) ...[
          const SizedBox(height: 2.0),
          Text(
            email!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ] else ...[
          const SizedBox(height: 2.0),
          Text(
            nameLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textMuted,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final imageProvider = hasAuthenticatedUser
        ? ref.watch(
            currentAvatarDisplayProvider.select((state) => state.imageProvider),
          )
        : null;
    final hasEmail = email != null && email!.isNotEmpty;
    final initials = extractSettingsInitials(displayName);
    final semanticLabel = hasEmail
        ? '$nameLabel, $displayName, $email, $editLabel'
        : '$nameLabel, $displayName, $editLabel';
    const radius = KineticTokens.radiusInsetGrouped;

    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticCard(
        useLiquidGlass: false,
        borderRadius: radius,
        padding: EdgeInsets.zero,
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(radius),
          child: KineticPressable(
            onTap: onTap,
            haptic: true,
            pressedOpacity: 0.72,
            minHeight: 48.0,
            borderRadius: BorderRadius.circular(radius),
            padding: const EdgeInsets.all(KineticTokens.spaceMD),
            child: Row(
              children: [
                _buildAvatar(colors, highContrast, imageProvider, initials),
                const SizedBox(width: 14.0),
                Expanded(child: _buildIdentityText(colors, hasEmail)),
                const SizedBox(width: 8.0),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 88.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          editLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KineticTypography.label.copyWith(
                            fontSize: 13.0,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4.0),
                      BladeIcon(
                        BladeIconName.chevR,
                        size: 16.0,
                        color: colors.textMuted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
