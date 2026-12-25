import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_route_card.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

class KineticSummaryRouteRecap extends StatelessWidget {
  const KineticSummaryRouteRecap({
    super.key,
    required this.routePoints,
    this.routeSegments = const [],
    required this.activityType,
    required this.currentLang,
    this.sessionId,
    this.onViewFullMap,
    this.mapHeight = 240.0,
    this.showMapTiles = true,
  });

  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final String activityType;
  final AppLanguage currentLang;
  final String? sessionId;
  final VoidCallback? onViewFullMap;
  final double mapHeight;
  final bool showMapTiles;

  @override
  Widget build(BuildContext context) {
    final effectiveSegments = routeSegments.isNotEmpty
        ? routeSegments
        : <List<LatLng>>[routePoints];
    return KineticDetailsRouteCard(
      routePoints: routePoints,
      routeSegments: effectiveSegments,
      activityType: activityType,
      currentLang: currentLang,
      sessionId: sessionId,
      onViewFullMap: onViewFullMap,
      mapHeight: mapHeight,
      showMapTiles: showMapTiles,
      showBadge: true,
      showEmptyState: false,
    );
  }
}
