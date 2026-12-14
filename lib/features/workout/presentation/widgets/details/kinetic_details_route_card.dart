import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_route_map_overlays.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_route_recap_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_lucide/flutter_lucide.dart' show LucideIcons;
import 'package:latlong2/latlong.dart';

class KineticDetailsRouteCard extends StatelessWidget {
  const KineticDetailsRouteCard({
    super.key,
    required this.routePoints,
    this.routeSegments = const [],
    required this.activityType,
    required this.currentLang,
    this.sessionId,
    this.onViewFullMap,
    this.showMapTiles = true,
    this.mapHeight = 240.0,
    this.showBadge = false,
    this.showEmptyState = true,
  });

  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final String activityType;
  final AppLanguage currentLang;
  final String? sessionId;
  final VoidCallback? onViewFullMap;
  final bool showMapTiles;
  final double mapHeight;
  final bool showBadge;
  final bool showEmptyState;

  Widget _buildEmptyState(
    KineticColors colors,
    ActivityVisualSpec spec,
    bool highContrast,
    bool isVi,
  ) {
    final orbBorder = highContrast
        ? Border.all(color: spec.accentColor, width: 1.5)
        : Border.all(
            color: spec.accentColor.withValues(alpha: 0.24),
            width: 0.5,
          );
    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCardLarge,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: spec.surfaceTint,
              shape: BoxShape.circle,
              border: orbBorder,
            ),
            child: Center(
              child: BladeIcon(spec.icon, color: spec.accentColor, size: 24),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isVi ? 'Không có dữ liệu bản đồ' : 'Route unavailable',
            style: KineticTypography.headlineSmall.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            isVi
                ? 'Các chỉ số luyện tập của buổi này vẫn được lưu đầy đủ.'
                : 'All workout metrics for this session are saved.',
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildFullMapAction(
    TargetPlatform platform,
    KineticColors colors,
    String label,
    VoidCallback onPressed,
  ) {
    final isIOS = platform == TargetPlatform.iOS;
    final isApple = isIOS || platform == TargetPlatform.macOS;
    final iconData = isApple
        ? CupertinoIcons.arrow_up_left_arrow_down_right
        : LucideIcons.maximize_2;
    final fallback = Icon(iconData, size: 14, color: colors.primary);
    final glyph = isIOS
        ? NativeSfSymbol(
            symbol: 'arrow.up.left.and.arrow.down.right',
            size: 14,
            color: colors.primary,
            strokeWidth: 1.8,
            fallback: fallback,
          )
        : fallback;
    return Semantics(
      button: true,
      enabled: true,
      label: label,
      excludeSemantics: true,
      onTap: () {
        HapticFeedback.selectionClick();
        onPressed();
      },
      child: KineticPressable(
        onTap: onPressed,
        haptic: true,
        pressedOpacity: 0.48,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          widthFactor: 1.0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(child: glyph),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.label.copyWith(
                      color: colors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
              ],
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
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final isVi = currentLang == AppLanguage.vi;
    final spec = ActivityVisualSpec.resolve(
      activityType,
      colors: colors,
      lang: currentLang,
      highContrast: highContrast,
    );

    if (!hasDisplayableRoute(routePoints, routeSegments)) {
      if (!showEmptyState) {
        return const SizedBox.shrink();
      }
      return _buildEmptyState(colors, spec, highContrast, isVi);
    }

    const bottomRadius = BorderRadius.vertical(
      bottom: Radius.circular(KineticTokens.radiusCardLarge),
    );
    final fullMapHandler = onViewFullMap;
    final mapPreview = WorkoutRoutePreviewMap(
      routePoints: routePoints,
      routeSegments: routeSegments,
      activityType: activityType,
      sessionId: sessionId,
      iconName: spec.icon,
      badgeText: showBadge ? spec.label : null,
      showMapTiles: showMapTiles,
    );

    return KineticCard(
      useLiquidGlass: false,
      padding: EdgeInsets.zero,
      borderRadius: KineticTokens.radiusCardLarge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 6),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BladeIcon(
                      BladeIconName.map,
                      size: 16,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isVi ? 'Bản đồ cung đường' : 'Route map',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.sectionTitle.copyWith(
                          color: colors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (fullMapHandler != null)
                  _buildFullMapAction(
                    platform,
                    colors,
                    isVi ? 'Xem toàn bản đồ' : 'View full map',
                    fullMapHandler,
                  ),
              ],
            ),
          ),
          ClipRSuperellipse(
            borderRadius: bottomRadius,
            child: SizedBox(
              height: mapHeight,
              width: double.infinity,
              child: Semantics(
                button: fullMapHandler != null,
                label: isVi
                    ? 'Mở bản đồ toàn màn hình'
                    : 'Open full-screen map',
                child: KineticPressable(
                  onTap: fullMapHandler,
                  haptic: fullMapHandler != null,
                  pressedOpacity: fullMapHandler == null ? 1.0 : 0.94,
                  borderRadius: bottomRadius,
                  child: mapPreview,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
