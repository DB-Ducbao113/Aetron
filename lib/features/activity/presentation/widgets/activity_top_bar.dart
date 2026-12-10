import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_sport_option.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_status_pills.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class ActivityTopScrim extends StatelessWidget {
  const ActivityTopScrim({super.key, required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) {
      return const SizedBox.shrink();
    }
    final height = MediaQuery.viewPaddingOf(context).top + 48.0;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: height,
      child: const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x8C0C1420),
                Color(0x330C1420),
                Colors.transparent,
              ],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}

class ActivityTopBar extends StatelessWidget {
  const ActivityTopBar({
    super.key,
    required this.option,
    required this.isVi,
    required this.checkingLocation,
    required this.isGpsReady,
    required this.gpsAccuracyMeters,
    required this.horizontalPadding,
    required this.isCompactHeight,
    required this.onGpsTap,
  });

  final ActivitySportOption option;
  final bool isVi;
  final bool checkingLocation;
  final bool isGpsReady;
  final double? gpsAccuracyMeters;
  final double horizontalPadding;
  final bool isCompactHeight;
  final VoidCallback onGpsTap;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final compactLabel = width <= 355 || textScale >= 1.5;
    final stackRows = width <= 335 && textScale >= 1.8;
    final sportPill = ActivityTopSportPill(
      option: option,
      isVi: isVi,
      compact: compactLabel,
    );
    final gpsPill = ActivityGpsStatusPill(
      isVi: isVi,
      checking: checkingLocation,
      ready: isGpsReady,
      accuracyMeters: gpsAccuracyMeters,
      onTap: onGpsTap,
    );

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          isCompactHeight ? 4 : KineticTokens.spaceXS,
          horizontalPadding,
          0,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stackRows)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [sportPill, gpsPill],
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: sportPill),
                      const SizedBox(width: 8),
                      Flexible(child: gpsPill),
                    ],
                  ),
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActivityOfflinePill(isVi: isVi),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
