import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/live_lap_toast_mapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class LiveLapToastCard extends StatelessWidget {
  const LiveLapToastCard({
    super.key,
    required this.data,
    required this.highContrast,
    required this.opaque,
    required this.onTap,
  });

  final LiveLapToastViewData data;
  final bool highContrast;
  final bool opaque;
  final VoidCallback onTap;

  Widget _buildDeltaGlyph(LapDeltaDirection direction, Color color) {
    if (direction == LapDeltaDirection.faster) {
      return RecordDirectionArrow(upward: true, size: 12, color: color);
    }
    if (direction == LapDeltaDirection.slower) {
      return RecordDirectionArrow(upward: false, size: 12, color: color);
    }
    return BladeIcon(BladeIconName.check, size: 12, color: color);
  }

  Widget _buildIndexBadge(KineticColors colors, TargetPlatform platform) {
    final badgeBorder = highContrast
        ? colors.borderControl
        : data.accentColor.withValues(alpha: 0.55);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: data.accentColor.withValues(alpha: 0.16),
        border: Border.all(color: badgeBorder, width: highContrast ? 1.4 : 0.5),
      ),
      child: SizedBox.square(
        dimension: 40,
        child: Center(
          child: Text(
            data.indexLabel,
            style: KineticTypography.tabular(
              KineticTypography.headlineSmall.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
              platform: platform,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final fill = resolveMapGlassFill(
      colors,
      opaque: opaque,
      lightAlpha: 0.94,
      darkAlpha: 0.90,
    );
    final border = resolveMapGlassBorder(
      colors,
      highContrast: highContrast,
      accent: data.accentColor,
    );
    final titleStyle = KineticTypography.label.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: data.accentColor,
    );
    final deltaStyle = KineticTypography.caption.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: colors.textPrimary,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.84,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusXL),
        child: buildRecordMapSurface(
          radius: KineticTokens.radiusXL,
          backgroundColor: fill,
          borderColor: border,
          highContrast: highContrast,
          opaque: opaque,
          shadows: opaque ? null : KineticTokens.shadowPanel(Colors.black),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              _buildIndexBadge(colors, platform),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    buildTabularMixedText(
                      data.title,
                      baseStyle: titleStyle,
                      platform: platform,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              data.paceText,
                              style: KineticTypography.tabular(
                                KineticTypography.metricSmall.copyWith(
                                  color: colors.textPrimary,
                                  height: 1.12,
                                ),
                                platform: platform,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            data.paceSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KineticTypography.caption.copyWith(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: colors.textMutedOnGlass,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (data.deltaText != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          _buildDeltaGlyph(data.direction, data.accentColor),
                          const SizedBox(width: 4),
                          Expanded(
                            child: buildTabularMixedText(
                              data.deltaText!,
                              baseStyle: deltaStyle,
                              platform: platform,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              BladeIcon(
                BladeIconName.x,
                color: colors.textMutedOnGlass,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
