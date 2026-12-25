import 'package:fitness_exercise_application/features/home/presentation/widgets/recent_activity_mapper.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/recent_metric_cell.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_route_recap_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

class RecentWorkoutItem extends ConsumerWidget {
  final WorkoutSession workout;
  final bool useMetricUnits;
  final bool isVi;
  final bool showMapTiles;
  final double mapHeight;
  final VoidCallback onTap;

  const RecentWorkoutItem({
    super.key,
    required this.workout,
    required this.useMetricUnits,
    required this.isVi,
    required this.showMapTiles,
    this.mapHeight = 140.0,
    required this.onTap,
  });

  Widget _buildHeader(
    KineticColors colors,
    TargetPlatform platform,
    RecentActivityViewData view,
  ) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.primaryTint,
            border: Border.all(color: colors.borderAccent, width: 1.0),
          ),
          child: Center(
            child: BladeIcon(
              view.activityBlade,
              color: colors.primary,
              size: 17,
              strokeWidth: 1.7,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  view.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.headlineSmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  view.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.tabular(
                    KineticTypography.caption.copyWith(
                      color: colors.textSecondary,
                      fontSize: 11.5,
                    ),
                    platform: platform,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        BladeIcon(
          BladeIconName.chevR,
          color: colors.textSecondary,
          size: 16,
          strokeWidth: 1.8,
        ),
      ],
    );
  }

  Widget _buildRouteMap(
    KineticColors colors,
    RecentActivityViewData view,
    List<LatLng> routePoints,
    List<List<LatLng>> routeSegments,
  ) {
    final radius = BorderRadius.circular(KineticTokens.radiusMD);
    final routeAccent = colors.primary;
    final side = BorderSide(
      color: colors.highContrast ? colors.borderControl : colors.borderSubtle,
      width: 1.0,
    );

    return Padding(
      padding: const EdgeInsets.only(top: KineticTokens.spaceSM),
      child: SizedBox(
        height: mapHeight,
        width: double.infinity,
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: radius,
                side: side,
              ),
            ),
            child: ExcludeSemantics(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  WorkoutRoutePreviewMap(
                    routePoints: routePoints,
                    routeSegments: routeSegments,
                    activityType: workout.activityType,
                    iconName: view.activityBlade,
                    accentColor: routeAccent,
                    glowColor: colors.accentFill.withValues(alpha: 0.25),
                    highlightColor: colors.primaryTint,
                    startColor: colors.success,
                    endColor: routeAccent,
                    interactive: false,
                    showMapTiles: showMapTiles,
                    fallbackMapType: AppMapType.streets,
                    mapPadding: const EdgeInsets.all(18),
                  ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(
                              alpha: colors.isDark ? 0.24 : 0.14,
                            ),
                          ],
                          stops: const [0.72, 1.0],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRouteSlot(
    BuildContext context,
    KineticColors colors,
    RecentActivityViewData view,
    AsyncValue<WorkoutRoutePresentation> routeAsync,
  ) {
    final presentation = routeAsync.valueOrNull;
    final points = presentation?.routePoints ?? const <LatLng>[];
    final segments = presentation?.routeSegments ?? const <List<LatLng>>[];
    final Widget slotChild;
    if (points.isNotEmpty || segments.any((segment) => segment.isNotEmpty)) {
      slotChild = _buildRouteMap(colors, view, points, segments);
    } else if (view.expectGpsRoute && routeAsync.isLoading) {
      slotChild = Padding(
        padding: const EdgeInsets.only(top: KineticTokens.spaceSM),
        child: ExcludeSemantics(
          child: KineticShimmerHost(
            child: KineticSkeletonBox(
              height: mapHeight,
              borderRadius: KineticTokens.radiusMD,
            ),
          ),
        ),
      );
    } else {
      slotChild = const SizedBox.shrink();
    }

    return AnimatedSize(
      duration: KineticTokens.respectingReduceMotion(
        context,
        KineticTokens.animNormal,
      ),
      curve: KineticTokens.animCurve,
      alignment: Alignment.topCenter,
      child: slotChild,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final view = mapRecentActivity(
      workout,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
    );
    final routeAsync = ref.watch(workoutRoutePresentationProvider(workout.id));

    return Semantics(
      container: true,
      button: true,
      label: view.semanticSummary,
      child: KineticCard(
        padding: const EdgeInsets.all(KineticTokens.spaceMD),
        borderRadius: KineticTokens.radiusHero,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(colors, platform, view),
            _buildRouteSlot(context, colors, view, routeAsync),
            const SizedBox(height: 13),
            ExcludeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: RecentMetricCell(
                      value: view.distanceValue,
                      label: view.distanceLabel,
                      semanticLabel: view.distanceSemantic,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RecentMetricCell(
                      value: view.durationValue,
                      label: view.durationLabel,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RecentMetricCell(
                      value: view.secondaryValue,
                      label: view.secondaryLabel,
                      semanticLabel: view.secondarySemantic,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
