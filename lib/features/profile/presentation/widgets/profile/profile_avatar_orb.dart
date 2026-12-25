import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

class ProfileAvatarOrb extends StatelessWidget {
  const ProfileAvatarOrb({
    super.key,
    required this.imageProvider,
    required this.isUploading,
    required this.isVi,
    required this.onTap,
  });

  final ImageProvider? imageProvider;
  final bool isUploading;
  final bool isVi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final tapCallback = isUploading ? null : onTap;
    final avatarLabel = isVi ? 'Đổi ảnh đại diện' : 'Change profile photo';

    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: Semantics(
              button: true,
              enabled: !isUploading,
              label: avatarLabel,
              excludeSemantics: true,
              onTap: tapCallback,
              child: KineticPressable(
                onTap: tapCallback,
                haptic: true,
                pressedOpacity: 0.84,
                pressedScale: 0.97,
                borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surface2,
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.65),
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.surface1,
                        image: imageProvider != null
                            ? DecorationImage(
                                image: imageProvider!,
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: imageProvider == null
                          ? Center(
                              child: BladeIcon(
                                BladeIconName.user,
                                size: 32,
                                color: colors.textMuted,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (isUploading)
            Positioned(
              left: 0,
              top: 0,
              width: 76,
              height: 76,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.48),
                ),
                child: const Center(
                  child: KineticLoadingIndicator(
                    color: Color(0xFFFFFFFF),
                    width: 28,
                    height: 6,
                  ),
                ),
              ),
            ),
          if (!isUploading)
            Positioned(
              right: 0,
              bottom: 0,
              child: ExcludeFocus(
                child: ExcludeSemantics(
                  child: KineticPressable(
                    onTap: onTap,
                    haptic: true,
                    pressedOpacity: 0.80,
                    pressedScale: 1.06,
                    minWidth: KineticTokens.minTouchTarget,
                    minHeight: KineticTokens.minTouchTarget,
                    borderRadius: BorderRadius.circular(
                      KineticTokens.radiusPill,
                    ),
                    child: Center(
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: colors.accentFill,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.surface1, width: 2),
                        ),
                        child: const Center(
                          child: BladeIcon(
                            BladeIconName.cam,
                            color: Color(0xFFFFFFFF),
                            size: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
