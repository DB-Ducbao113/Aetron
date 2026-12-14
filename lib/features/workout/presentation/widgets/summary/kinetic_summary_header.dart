import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticSummaryHeader extends StatelessWidget {
  const KineticSummaryHeader({
    super.key,
    required this.activityType,
    this.trackingMode = 'outdoor',
    required this.currentLang,
    required this.onBackToHome,
    this.onShare,
    this.isSynced = false,
    this.dateLabel,
    this.scrolled = false,
    this.showTopBar = true,
  });

  final String activityType;
  final String trackingMode;
  final AppLanguage currentLang;
  final VoidCallback onBackToHome;
  final VoidCallback? onShare;
  final bool isSynced;
  final String? dateLabel;
  final bool scrolled;
  final bool showTopBar;

  String _syncStatusLabel(bool isVi) {
    if (isSynced) {
      return isVi ? 'Đã lưu' : 'Saved';
    }
    return isVi ? 'Đã ghi trên thiết bị' : 'Saved on device';
  }

  Widget _buildTopBar(KineticColors colors, bool isVi) {
    final shareCallback = onShare;
    return Row(
      children: [
        KineticGlassIconButton(
          size: KineticTokens.minTouchTarget,
          visualSize: KineticTokens.iconControlVisualSize,
          blurBackdrop: !scrolled,
          label: isVi ? 'Quay về trang chủ' : 'Return to home',
          onPressed: onBackToHome,
          icon: BladeIcon(
            BladeIconName.chevL,
            color: colors.textPrimary,
            size: 18,
            strokeWidth: 1.8,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            AppTranslations.get('workout_summary', currentLang),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.headlineMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (shareCallback != null)
          KineticGlassIconButton(
            size: KineticTokens.minTouchTarget,
            visualSize: KineticTokens.iconControlVisualSize,
            blurBackdrop: !scrolled,
            label: isVi ? 'Chia sẻ buổi tập' : 'Share workout',
            onPressed: shareCallback,
            icon: BladeIcon(
              BladeIconName.share,
              color: colors.textPrimary,
              size: 18,
              strokeWidth: 1.8,
            ),
          )
        else
          const SizedBox(width: KineticTokens.minTouchTarget),
      ],
    );
  }

  Widget _buildIdentityRow(
    KineticColors colors,
    TargetPlatform platform,
    bool highContrast,
    bool isVi,
  ) {
    final spec = ActivityVisualSpec.resolve(
      activityType,
      colors: colors,
      lang: currentLang,
      highContrast: highContrast,
    );
    final modeLabel = formatTrackingModeBadge(trackingMode, currentLang);
    final statusLabel = _syncStatusLabel(isVi);
    final timestamp = dateLabel;
    final orbBorder = highContrast
        ? Border.all(color: spec.accentColor, width: 1.5)
        : Border.all(
            color: spec.accentColor.withValues(alpha: 0.24),
            width: 0.5,
          );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: spec.surfaceTint,
            shape: BoxShape.circle,
            border: orbBorder,
          ),
          child: Center(
            child: BladeIcon(spec.icon, size: 22, color: spec.accentColor),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    spec.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.headlineMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (modeLabel != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface2,
                        borderRadius: BorderRadius.circular(
                          KineticTokens.radiusPill,
                        ),
                        border: highContrast
                            ? Border.all(color: colors.borderControl, width: 1)
                            : null,
                      ),
                      child: Text(
                        modeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.caption.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              buildTabularMixedText(
                timestamp != null && timestamp.isNotEmpty
                    ? '$timestamp · $statusLabel'
                    : statusLabel,
                baseStyle: KineticTypography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
                platform: platform,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final isVi = currentLang == AppLanguage.vi;
    final identity = _buildIdentityRow(colors, platform, highContrast, isVi);

    if (!showTopBar) {
      return identity;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildTopBar(colors, isVi),
        const SizedBox(height: 14),
        identity,
      ],
    );
  }
}
