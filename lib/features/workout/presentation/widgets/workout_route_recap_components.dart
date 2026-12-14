import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_route_map_overlays.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class WorkoutRoutePreviewMap extends StatefulWidget {
  const WorkoutRoutePreviewMap({
    super.key,
    required this.routePoints,
    this.routeSegments = const [],
    required this.activityType,
    this.sessionId,
    this.iconName,
    this.icon,
    this.accentColor,
    this.glowColor,
    this.highlightColor,
    this.startColor,
    this.endColor,
    this.badgeText,
    this.footerText,
    this.interactive = false,
    this.mapPadding = const EdgeInsets.fromLTRB(6, 10, 6, 16),
    this.showMapTiles = true,
    this.fallbackMapType = AppMapType.satellite,
    this.mapController,
    this.onMapReady,
    this.onBoundsResolved,
    this.onUserMapInteraction,
  });

  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final String activityType;
  final String? sessionId;
  final BladeIconName? iconName;
  final IconData? icon;
  final Color? accentColor;
  final Color? glowColor;
  final Color? highlightColor;
  final Color? startColor;
  final Color? endColor;
  final String? badgeText;
  final String? footerText;
  final bool interactive;
  final EdgeInsets mapPadding;
  final bool showMapTiles;
  final AppMapType fallbackMapType;
  final MapController? mapController;
  final VoidCallback? onMapReady;
  final ValueChanged<LatLngBounds?>? onBoundsResolved;
  final VoidCallback? onUserMapInteraction;

  @override
  State<WorkoutRoutePreviewMap> createState() => _WorkoutRoutePreviewMapState();
}

class _WorkoutRoutePreviewMapState extends State<WorkoutRoutePreviewMap> {
  MemoizedRouteGeometry? _cache;

  @override
  void initState() {
    super.initState();
    _syncCache(force: true);
  }

  @override
  void didUpdateWidget(covariant WorkoutRoutePreviewMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncCache(force: false);
  }

  void _syncCache({required bool force}) {
    final cleanPoints = filterValidRoutePoints(widget.routePoints);
    final cleanSegments = filterValidRouteSegments(widget.routeSegments);
    final signature = MemoizedRouteGeometry.computeSignature(
      sessionId: widget.sessionId,
      activityType: widget.activityType,
      cleanPoints: cleanPoints,
      cleanSegments: cleanSegments,
    );
    final current = _cache;
    if (!force &&
        current != null &&
        current.matchesInputs(
          nextSignature: signature,
          nextSessionId: widget.sessionId,
          nextActivityType: widget.activityType,
          cleanPoints: cleanPoints,
          cleanSegments: cleanSegments,
        )) {
      return;
    }
    _cache = MemoizedRouteGeometry.build(
      signature: signature,
      sessionId: widget.sessionId,
      activityType: widget.activityType,
      cleanPoints: cleanPoints,
      cleanSegments: cleanSegments,
    );
    if (widget.onBoundsResolved == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onBoundsResolved?.call(_cache?.bounds);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cache = _cache;
    final bounds = cache?.bounds;
    if (cache == null || cache.route.isEmpty || bounds == null) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final badgeTextColor = isLight ? colors.textPrimary : Colors.white;
    final spec = ActivityVisualSpec.resolve(
      widget.activityType,
      colors: colors,
      lang: AppLanguage.en,
    );
    final badgeLabel = widget.badgeText?.trim();
    final footerLabel = widget.footerText?.trim();

    return AetronMapTypeBuilder(
      fallbackType: widget.fallbackMapType,
      builder: (context, mapType) => Stack(
        children: [
          FlutterMap(
            mapController: widget.mapController,
            options: MapOptions(
              backgroundColor: colors.surface2,
              minZoom: 4,
              maxZoom: 22,
              initialCameraFit: CameraFit.bounds(
                bounds: bounds,
                padding: widget.mapPadding,
                maxZoom: 20.5,
              ),
              onMapReady: widget.onMapReady,
              onPositionChanged: (_, hasGesture) {
                if (hasGesture) {
                  widget.onUserMapInteraction?.call();
                }
              },
              interactionOptions: InteractionOptions(
                flags: widget.interactive
                    ? InteractiveFlag.all & ~InteractiveFlag.rotate
                    : InteractiveFlag.none,
              ),
            ),
            children: [
              if (widget.showMapTiles) ...buildAetronMapTileLayers(mapType),
              AetronRoutePolylineLayer(
                routePoints: cache.route,
                routeSegments: cache.segments,
                activityType: widget.activityType,
                mapType: mapType,
                isDark: !isLight,
                coreWidth: 4.8,
                lite: cache.route.length > 700,
              ),
              MarkerLayer(
                markers: [
                  for (final segment in cache.segments)
                    if (segment.length == 1)
                      Marker(
                        point: segment.single,
                        width: 14,
                        height: 14,
                        alignment: Alignment.center,
                        child: const _RouteObservationDot(),
                      ),
                  if (cache.route.length > 1)
                    Marker(
                      point: cache.route.first,
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      child: const _RouteAnchorOrb(isFinish: false),
                    ),
                  if (cache.route.length > 1)
                    Marker(
                      point: cache.route.last,
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      child: const _RouteAnchorOrb(isFinish: true),
                    ),
                ],
              ),
            ],
          ),
          if (badgeLabel != null && badgeLabel.isNotEmpty)
            Positioned(
              left: 12,
              top: 12,
              child: RouteMapGlassBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BladeIcon(
                      widget.iconName ?? spec.icon,
                      color: spec.accentColor,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        badgeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: badgeTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (footerLabel != null && footerLabel.isNotEmpty)
            Positioned(
              right: 12,
              bottom: 12,
              child: RouteMapGlassBadge(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                child: Text(
                  footerLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: badgeTextColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RouteAnchorOrb extends StatelessWidget {
  const _RouteAnchorOrb({required this.isFinish});

  final bool isFinish;

  @override
  Widget build(BuildContext context) {
    final core = isFinish
        ? const [
            AetronLogoPaths.lightAccentColor,
            AetronLogoPaths.darkAccentColor,
          ]
        : const [Color(0xFF15803D), Color(0xFF22C55E)];
    final glow = isFinish
        ? AetronLogoPaths.lightAccentColor
        : const Color(0xFF15803D);
    return Container(
      width: isFinish ? 26.0 : 20.0,
      height: isFinish ? 26.0 : 20.0,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: glow.withValues(alpha: 0.22),
      ),
      child: Center(
        child: Container(
          width: isFinish ? 18.0 : 12.0,
          height: isFinish ? 18.0 : 12.0,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: core),
            border: Border.all(
              color: Colors.white,
              width: isFinish ? 2.2 : 2.0,
            ),
          ),
          child: isFinish
              ? const BladeIcon(
                  BladeIconName.flag,
                  color: Colors.white,
                  size: 10,
                )
              : null,
        ),
      ),
    );
  }
}

class _RouteObservationDot extends StatelessWidget {
  const _RouteObservationDot();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('route-observation-dot'),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.kinetic.primary,
      border: Border.all(color: Colors.white, width: 2),
    ),
  );
}
