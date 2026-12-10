import 'dart:math' as math;

import 'package:fitness_exercise_application/features/home/presentation/widgets/home_streak_pill.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class HomeTopBarActions extends StatelessWidget {
  final ImageProvider? avatarImage;
  final String profileLabel;
  final int streakCount;
  final bool isVi;
  final bool compactStreak;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onStreakTap;
  final VoidCallback? onNotificationTap;

  const HomeTopBarActions({
    super.key,
    required this.avatarImage,
    required this.profileLabel,
    required this.streakCount,
    required this.isVi,
    required this.compactStreak,
    required this.onAvatarTap,
    required this.onStreakTap,
    required this.onNotificationTap,
  });

  String _streakDisplayText() {
    if (compactStreak) {
      return '$streakCount';
    }
    if (isVi) {
      return '$streakCount ngày';
    }
    if (streakCount == 0) {
      return '0d';
    }
    return streakCount == 1 ? '1 day' : '$streakCount days';
  }

  String _streakSemanticLabel() {
    if (isVi) {
      final base = 'Chuỗi $streakCount ngày';
      return onStreakTap == null ? base : '$base, xem chi tiết';
    }
    final unit = streakCount == 1 ? 'day' : 'days';
    final base = '$streakCount $unit streak';
    return onStreakTap == null ? base : '$base, view details';
  }

  double _estimateLeadingWidth(BuildContext context, String text) {
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.24);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 13.0 * scale, fontWeight: FontWeight.w600),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return math.max(58.0, width + 44.0);
  }

  Widget _buildNativeToolbar(BuildContext context, KineticColors colors) {
    final hasPhoto = avatarImage != null;
    final tier = resolveStreakTierSpec(streakCount, isVi, colors);
    final streakText = _streakDisplayText();
    final leadingWidth = _estimateLeadingWidth(context, streakText);
    final notifLabel = isVi ? 'Thông báo' : 'Notifications';
    final symbols = hasPhoto
        ? const ['bell']
        : const ['bell', 'person.crop.circle'];
    final labels = hasPhoto ? [notifLabel] : [notifLabel, profileLabel];
    final enabled = hasPhoto
        ? [onNotificationTap != null]
        : [onNotificationTap != null, onAvatarTap != null];
    final trailingWidth = hasPhoto ? 44.0 : 88.0;
    final totalWidth = leadingWidth + 8.0 + trailingWidth;

    final nativeGroup = SizedBox(
      width: totalWidth,
      height: KineticTokens.minTouchTarget,
      child: NativeGlassControl(
        properties: {
          'kind': 'toolbar_group',
          'leadingSymbol': streakCount > 0 ? 'flame.fill' : 'flame',
          'leadingText': streakText,
          'leadingLabel': _streakSemanticLabel(),
          'leadingTint': tier.textColor.toARGB32(),
          'leadingEnabled': onStreakTap != null,
          'trailingSymbols': symbols,
          'trailingLabels': labels,
          'trailingEnabled': enabled,
          'foreground': colors.textPrimary.toARGB32(),
          'accent': colors.primary.toARGB32(),
          'dark': colors.isDark,
          'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
        },
        onTap: (tag) {
          if (tag == 0) {
            onStreakTap?.call();
          } else if (tag == 1) {
            onNotificationTap?.call();
          } else if (tag == 2) {
            onAvatarTap?.call();
          }
        },
      ),
    );
    if (!hasPhoto) {
      return nativeGroup;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        nativeGroup,
        const SizedBox(width: 6),
        _buildPhotoAvatar(colors, avatarImage!),
      ],
    );
  }

  Widget _buildDisabledOrb(KineticColors colors, String label, Widget icon) {
    return Semantics(
      container: true,
      button: true,
      enabled: false,
      label: label,
      child: SizedBox.square(
        dimension: KineticTokens.minTouchTarget,
        child: Center(
          child: Opacity(
            opacity: 0.45,
            child: Container(
              width: KineticTokens.iconControlVisualSize,
              height: KineticTokens.iconControlVisualSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.surface1,
                border: Border.all(color: colors.borderSubtle, width: 0.5),
              ),
              child: Center(child: icon),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrbAction({
    required KineticColors colors,
    required String label,
    required BladeIconName iconName,
    required VoidCallback? onPressed,
  }) {
    final glyph = BladeIcon(
      iconName,
      size: 18,
      color: colors.textPrimary,
      strokeWidth: 1.7,
    );
    if (onPressed == null) {
      return _buildDisabledOrb(colors, label, glyph);
    }
    return KineticGlassIconButton(
      label: label,
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      onPressed: onPressed,
      icon: glyph,
    );
  }

  Widget _buildPhotoAvatar(KineticColors colors, ImageProvider image) {
    const visual = 40.0;
    return Semantics(
      container: true,
      button: true,
      enabled: onAvatarTap != null,
      label: profileLabel,
      child: SizedBox.square(
        dimension: KineticTokens.minTouchTarget,
        child: KineticPressable(
          onTap: onAvatarTap,
          haptic: true,
          pressedScale: 1.06,
          pressedOpacity: 0.90,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          child: Center(
            child: Container(
              width: visual,
              height: visual,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(
                    alpha: colors.isDark ? 0.34 : 0.88,
                  ),
                  width: 1.5,
                ),
                boxShadow: KineticTokens.shadowCardLight(),
                image: DecorationImage(image: image, fit: BoxFit.cover),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    if (NativeLiquidGlass.enabledOf(context) &&
        !GlassSurfaceScope.isInsideGlass(context)) {
      return _buildNativeToolbar(context, colors);
    }
    final image = avatarImage;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HomeStreakPill(
          streakCount: streakCount,
          isVi: isVi,
          compact: compactStreak,
          onTap: onStreakTap,
        ),
        const SizedBox(width: 4),
        _buildOrbAction(
          colors: colors,
          label: isVi ? 'Thông báo' : 'Notifications',
          iconName: BladeIconName.bell,
          onPressed: onNotificationTap,
        ),
        const SizedBox(width: 2),
        if (image != null)
          _buildPhotoAvatar(colors, image)
        else
          _buildOrbAction(
            colors: colors,
            label: profileLabel,
            iconName: BladeIconName.user,
            onPressed: onAvatarTap,
          ),
      ],
    );
  }
}
