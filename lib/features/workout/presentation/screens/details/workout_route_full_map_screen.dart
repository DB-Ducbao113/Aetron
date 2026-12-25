import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_clear_map_hud_button.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_full_map_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_route_map_overlays.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_route_navigation.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_route_recap_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class WorkoutRouteFullMapScreen extends StatefulWidget {
  const WorkoutRouteFullMapScreen({
    super.key,
    this.ownerUserId,
    required this.routePoints,
    this.routeSegments = const [],
    required this.activityType,
    required this.currentLang,
    this.showMapTiles = true,
  });

  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final String? ownerUserId;
  final String activityType;
  final AppLanguage currentLang;
  final bool showMapTiles;

  @override
  State<WorkoutRouteFullMapScreen> createState() =>
      _WorkoutRouteFullMapScreenState();
}

class _WorkoutRouteFullMapScreenState extends State<WorkoutRouteFullMapScreen> {
  static const EdgeInsets _mapPadding = EdgeInsets.fromLTRB(28, 112, 28, 128);

  final MapController _mapController = MapController();
  AppMapType _fallbackMapType = AppMapType.satellite;
  LatLngBounds? _routeBounds;
  bool _mapReady = false;
  bool _showHint = true;

  String? _openingOwner;
  bool _ownerInvalidated = false;
  ProviderContainer? _ownerContainer;
  ProviderSubscription<String?>? _ownerSubscription;
  bool _ownerAvailable = true;

  String? _readOwner() {
    try {
      final owner = _ownerContainer?.read(currentUserIdProvider);
      _ownerAvailable = true;
      return owner;
    } catch (_) {
      // A preview can have a scope without an initialized auth adapter.
      _ownerAvailable = false;
      return null;
    }
  }

  void _closeForOwnerChange() {
    if (_ownerInvalidated) return;
    setState(() => _ownerInvalidated = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      final navigator = Navigator.of(context);
      if (route != null && route.isActive && !route.isFirst) {
        navigator.removeRoute(route);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
        null) {
      _ownerContainer = ProviderScope.containerOf(context, listen: false);
    }
    _openingOwner = widget.ownerUserId ?? _readOwner();
    _ownerSubscription = _ownerContainer?.listen<String?>(
      currentUserIdProvider,
      (_, next) {
        if (next != _openingOwner) _closeForOwnerChange();
      },
      onError: (_, _) {
        if (_ownerAvailable) _closeForOwnerChange();
      },
    );
  }

  @override
  void dispose() {
    _ownerSubscription?.close();
    _mapController.dispose();
    super.dispose();
  }

  void _dismissHint() {
    if (_showHint && mounted) {
      setState(() => _showHint = false);
    }
  }

  void _zoomBy(double delta) {
    _dismissHint();
    if (!_mapReady || _routeBounds == null) {
      return;
    }
    final camera = _mapController.camera;
    if (!isValidRouteLatLng(camera.center)) {
      return;
    }
    final rawZoom = camera.zoom + delta;
    final nextZoom = rawZoom.isFinite
        ? rawZoom.clamp(4.0, 22.0).toDouble()
        : 16.0;
    _mapController.move(camera.center, nextZoom);
  }

  void _recenterRoute() {
    _dismissHint();
    final bounds = _routeBounds;
    if (!_mapReady || bounds == null) {
      return;
    }
    _mapController.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: _mapPadding, maxZoom: 20.5),
    );
  }

  Widget _buildHintSlot(bool isSplit, double leftPaneBudget) {
    final hint = WorkoutFullMapExploreHint(
      visible: _showHint,
      currentLang: widget.currentLang,
    );
    final bounded = isSplit
        ? ConstrainedBox(
            constraints: BoxConstraints(maxWidth: leftPaneBudget),
            child: hint,
          )
        : hint;
    return Padding(
      padding: EdgeInsets.only(right: isSplit ? 0 : 56, bottom: 8),
      child: bounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final owner = _readOwner();
    if (_ownerInvalidated || owner != _openingOwner) {
      if (!_ownerInvalidated) _closeForOwnerChange();
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final isVi = widget.currentLang == AppLanguage.vi;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final leftInset = MediaQuery.viewPaddingOf(context).left;
    final metrics = KineticAdaptiveLayout.of(context);
    final leftPaneBudget = math.max(
      120.0,
      metrics.primaryPaneExtent - hPad - leftInset,
    );
    final spec = ActivityVisualSpec.resolve(
      widget.activityType,
      colors: colors,
      lang: widget.currentLang,
    );
    final titleMaxWidth = metrics.isSplitHorizontal
        ? math.max(120.0, leftPaneBudget - 64.0)
        : 420.0;

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: WorkoutRoutePreviewMap(
              routePoints: widget.routePoints,
              routeSegments: widget.routeSegments,
              activityType: widget.activityType,
              iconName: spec.icon,
              interactive: true,
              mapPadding: _mapPadding,
              showMapTiles: widget.showMapTiles,
              fallbackMapType: _fallbackMapType,
              mapController: _mapController,
              onMapReady: () {
                if (mounted) {
                  _mapReady = true;
                }
              },
              onBoundsResolved: (bounds) => _routeBounds = bounds,
              onUserMapInteraction: _dismissHint,
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPad + 116.0,
            child: AetronMapTypeBuilder(
              fallbackType: _fallbackMapType,
              builder: (context, mapType) {
                final isSatellite = mapType == AppMapType.satellite;
                final useDarkOverlay = isSatellite || colors.isDark;
                final overlayFg = useDarkOverlay
                    ? Colors.white
                    : colors.textPrimary;
                final titleShadow = useDarkOverlay
                    ? const Color(0xBF000000)
                    : const Color(0xD9FFFFFF);
                return Stack(
                  children: [
                    buildFullMapTopScrim(
                      colors,
                      topPad,
                      isSatellite: isSatellite,
                    ),
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 0),
                        child: Row(
                          children: [
                            WorkoutClearMapHudButton(
                              tooltip: isVi ? 'Quay lại' : 'Back',
                              sfSymbol: BladeIcon.sfSymbolFor(
                                BladeIconName.chevL,
                              ),
                              foregroundColor: overlayFg,
                              forceDark: isSatellite,
                              icon: BladeIcon(
                                BladeIconName.chevL,
                                size: 18,
                                color: overlayFg,
                                strokeWidth: 1.8,
                              ),
                              onPressed: () =>
                                  popCurrentWorkoutRoute(context, mounted),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: titleMaxWidth,
                                  ),
                                  child: Text(
                                    isVi
                                        ? 'Toàn bộ cung đường'
                                        : 'Full route map',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: KineticTypography.headlineMedium
                                        .copyWith(
                                          color: overlayFg,
                                          fontWeight: FontWeight.w700,
                                          shadows: [
                                            Shadow(
                                              color: titleShadow,
                                              blurRadius: 10,
                                              offset: const Offset(0, 1),
                                            ),
                                          ],
                                        ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            WorkoutClearMapHudButton(
                              buttonKey: const Key('full-map-layer-btn'),
                              tooltip: isVi
                                  ? 'Chọn kiểu bản đồ'
                                  : 'Select map style',
                              sfSymbol: BladeIcon.sfSymbolFor(
                                BladeIconName.layers,
                                active: isSatellite,
                              ),
                              foregroundColor: overlayFg,
                              forceDark: isSatellite,
                              isHighlighted: isSatellite,
                              icon: BladeIcon(
                                BladeIconName.layers,
                                size: 19,
                                color: overlayFg,
                              ),
                              onPressed: () => showAetronMapStylePicker(
                                context: context,
                                currentType: mapType,
                                currentLang: widget.currentLang,
                                onFallbackSelect: (selected) {
                                  if (mounted) {
                                    setState(() => _fallbackMapType = selected);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 16),
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHintSlot(
                          metrics.isSplitHorizontal,
                          leftPaneBudget,
                        ),
                        WorkoutFullMapLegend(currentLang: widget.currentLang),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: WorkoutFullMapZoomStack(
                      currentLang: widget.currentLang,
                      onZoomIn: () => _zoomBy(1.0),
                      onZoomOut: () => _zoomBy(-1.0),
                      onRecenter: _recenterRoute,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
