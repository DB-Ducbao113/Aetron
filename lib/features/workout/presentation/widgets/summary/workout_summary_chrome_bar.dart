import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_route_full_map_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_share_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

mixin WorkoutSplitScrollEdgeMixin<T extends StatefulWidget> on State<T> {
  final ScrollController primaryScrollController = ScrollController();
  double _primaryOffset = 0.0;
  double _secondaryOffset = 0.0;
  bool scrollEdgeActive = false;

  @override
  void initState() {
    super.initState();
    primaryScrollController.addListener(_onPrimaryScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isSplit = KineticAdaptiveLayout.of(context).isSplitHorizontal;
    if (!isSplit && _secondaryOffset != 0.0) {
      _secondaryOffset = 0.0;
      scrollEdgeActive = _primaryOffset > 4.0;
    }
  }

  @override
  void dispose() {
    primaryScrollController.removeListener(_onPrimaryScroll);
    primaryScrollController.dispose();
    super.dispose();
  }

  void _onPrimaryScroll() {
    if (primaryScrollController.positions.length == 1) {
      _syncEdge(primary: primaryScrollController.offset);
    }
  }

  bool handleSecondaryScroll(ScrollNotification notification) {
    if (!mounted || notification.depth != 0) {
      return false;
    }
    if (notification.metrics.axis == Axis.vertical) {
      _syncEdge(secondary: notification.metrics.pixels);
    }
    return false;
  }

  void _syncEdge({double? primary, double? secondary}) {
    if (primary != null) {
      _primaryOffset = primary;
    }
    if (secondary != null) {
      _secondaryOffset = secondary;
    }
    final next = _primaryOffset > 4.0 || _secondaryOffset > 4.0;
    if (next != scrollEdgeActive && mounted) {
      setState(() => scrollEdgeActive = next);
    }
  }
}

void popCurrentWorkoutRoute(BuildContext context, bool mounted) {
  if (!mounted) {
    return;
  }
  final navigator = Navigator.of(context);
  final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
  if (navigator.mounted && isCurrent && navigator.canPop()) {
    navigator.pop();
  }
}

void openWorkoutSummaryFullMap(
  BuildContext context, {
  required List<LatLng> routePoints,
  required List<List<LatLng>> routeSegments,
  required String activityType,
  required AppLanguage currentLang,
}) {
  Navigator.of(context).push(
    buildKineticAdaptiveRoute<void>(
      context,
      (_) => WorkoutRouteFullMapScreen(
        routePoints: routePoints,
        routeSegments: routeSegments,
        activityType: activityType,
        currentLang: currentLang,
      ),
    ),
  );
}

Future<void> presentWorkoutShareSheet(
  BuildContext context, {
  required String activityType,
  required double distanceKm,
  required int durationSeconds,
  required double avgSpeedKmh,
  required int calories,
  required MeasurementCoverageResolution measurement,
  required int steps,
  required bool useMetricUnits,
  required AppLanguage currentLang,
  DateTime? startedAt,
}) => showWorkoutShareCardSheet(
  context: context,
  activityType: activityType,
  distanceKm: distanceKm,
  durationSeconds: durationSeconds,
  avgSpeedKmh: avgSpeedKmh,
  calories: calories,
  coverage: measurement.coverage,
  isCoverageMalformed: measurement.isMalformed,
  steps: steps,
  useMetricUnits: useMetricUnits,
  currentLang: currentLang,
  startedAt: startedAt,
);

class WorkoutSummaryChromeBar extends StatelessWidget {
  const WorkoutSummaryChromeBar({
    super.key,
    required this.currentLang,
    required this.isSplit,
    required this.scrolled,
    required this.horizontalPadding,
    required this.onBackToHome,
    required this.onShare,
  });

  final AppLanguage currentLang;
  final bool isSplit;
  final bool scrolled;
  final double horizontalPadding;
  final VoidCallback onBackToHome;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    return KineticScrollEdgeHeader(
      title: AppTranslations.get('workout_summary', currentLang),
      centerTitle: !isSplit,
      scrolled: scrolled,
      padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 8),
      leading: KineticGlassIconButton(
        size: KineticTokens.minTouchTarget,
        visualSize: KineticTokens.iconControlVisualSize,
        blurBackdrop: !scrolled,
        label: isVi ? 'Quay về trang chủ' : 'Return to home',
        onPressed: onBackToHome,
        icon: BladeIcon(
          BladeIconName.chevL,
          size: 18,
          color: colors.textPrimary,
          strokeWidth: 1.8,
        ),
      ),
      trailing: isSplit
          ? null
          : KineticGlassIconButton(
              size: KineticTokens.minTouchTarget,
              visualSize: KineticTokens.iconControlVisualSize,
              blurBackdrop: !scrolled,
              label: isVi ? 'Chia sẻ buổi tập' : 'Share workout',
              onPressed: onShare,
              icon: BladeIcon(
                BladeIconName.share,
                size: 18,
                color: colors.textPrimary,
                strokeWidth: 1.8,
              ),
            ),
    );
  }
}
