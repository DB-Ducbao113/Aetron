import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_map_controls.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_sport_option.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_start_sheet.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_status_pills.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_top_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class ActivityCompactLayout extends StatelessWidget {
  const ActivityCompactLayout({
    super.key,
    required this.mapLayer,
    required this.option,
    required this.currentLang,
    required this.showTopScrim,
    required this.checkingLocation,
    required this.isGpsReady,
    required this.gpsAccuracyMeters,
    required this.horizontalPadding,
    required this.sheetBottomGap,
    required this.isCompactHeight,
    required this.onSelectSport,
    required this.onGpsTap,
    required this.onRecenter,
    required this.onOpenPrograms,
    required this.onStartWorkout,
    this.headingDegrees,
    this.mapRotationDegrees = 0,
    this.onResetNorth,
  });

  final Widget mapLayer;
  final ActivitySportOption option;
  final AppLanguage currentLang;
  final bool showTopScrim;
  final bool checkingLocation;
  final bool isGpsReady;
  final double? gpsAccuracyMeters;
  final double horizontalPadding;
  final double sheetBottomGap;
  final bool isCompactHeight;
  final ValueChanged<String> onSelectSport;
  final VoidCallback onGpsTap;
  final VoidCallback onRecenter;
  final VoidCallback onOpenPrograms;
  final VoidCallback onStartWorkout;
  final double? headingDegrees;
  final double mapRotationDegrees;
  final VoidCallback? onResetNorth;

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: mapLayer),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ActivityTopScrim(visible: showTopScrim),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ActivityTopBar(
            option: option,
            isVi: isVi,
            checkingLocation: checkingLocation,
            isGpsReady: isGpsReady,
            gpsAccuracyMeters: gpsAccuracyMeters,
            horizontalPadding: horizontalPadding,
            isCompactHeight: isCompactHeight,
            onGpsTap: onGpsTap,
          ),
        ),
        Positioned(
          left: horizontalPadding,
          right: horizontalPadding,
          bottom: sheetBottomGap,
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: isCompactHeight ? 6 : KineticTokens.spaceSM,
                    ),
                    child: ActivityMapControls(
                      headingDegrees: headingDegrees,
                      mapRotationDegrees: mapRotationDegrees,
                      onResetNorth: onResetNorth,
                      currentLang: currentLang,
                      onRecenter: onRecenter,
                    ),
                  ),
                  ActivityStartSheet(
                    selectedOption: option,
                    isVi: isVi,
                    isGpsReady: isGpsReady,
                    isCompactHeight: isCompactHeight,
                    floatingOverMap: true,
                    onSelectSport: onSelectSport,
                    onGpsTap: onGpsTap,
                    onOpenPrograms: onOpenPrograms,
                    onStartWorkout: onStartWorkout,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ActivitySplitMapPane extends StatelessWidget {
  const ActivitySplitMapPane({
    super.key,
    required this.mapLayer,
    required this.currentLang,
    required this.showTopScrim,
    required this.checkingLocation,
    required this.isGpsReady,
    required this.gpsAccuracyMeters,
    required this.bottomInset,
    required this.onGpsTap,
    required this.onRecenter,
    this.headingDegrees,
    this.mapRotationDegrees = 0,
    this.onResetNorth,
  });

  final Widget mapLayer;
  final AppLanguage currentLang;
  final bool showTopScrim;
  final bool checkingLocation;
  final bool isGpsReady;
  final double? gpsAccuracyMeters;
  final double bottomInset;
  final VoidCallback onGpsTap;
  final VoidCallback onRecenter;
  final double? headingDegrees;
  final double mapRotationDegrees;
  final VoidCallback? onResetNorth;

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: mapLayer),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ActivityTopScrim(visible: showTopScrim),
          ),
          Positioned(
            top: 0,
            left: 12,
            right: 12,
            child: SafeArea(
              bottom: false,
              right: false,
              child: Padding(
                padding: const EdgeInsets.only(top: KineticTokens.spaceXS),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ActivityGpsStatusPill(
                      isVi: isVi,
                      checking: checkingLocation,
                      ready: isGpsReady,
                      accuracyMeters: gpsAccuracyMeters,
                      onTap: onGpsTap,
                    ),
                    const SizedBox(height: 6),
                    ActivityOfflinePill(isVi: isVi),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: bottomInset + KineticTokens.spaceMD,
            child: ActivityMapControls(
              headingDegrees: headingDegrees,
              mapRotationDegrees: mapRotationDegrees,
              onResetNorth: onResetNorth,
              currentLang: currentLang,
              onRecenter: onRecenter,
            ),
          ),
        ],
      ),
    );
  }
}

class ActivitySplitControlPane extends StatelessWidget {
  const ActivitySplitControlPane({
    super.key,
    required this.option,
    required this.isVi,
    required this.isGpsReady,
    required this.isCompactHeight,
    required this.horizontalPadding,
    required this.onSelectSport,
    required this.onGpsTap,
    required this.onOpenPrograms,
    required this.onStartWorkout,
  });

  final ActivitySportOption option;
  final bool isVi;
  final bool isGpsReady;
  final bool isCompactHeight;
  final double horizontalPadding;
  final ValueChanged<String> onSelectSport;
  final VoidCallback onGpsTap;
  final VoidCallback onOpenPrograms;
  final VoidCallback onStartWorkout;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      left: false,
      child: Center(
        child: SingleChildScrollView(
          primary: false,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: KineticTokens.spaceMD,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActivityTopSportPill(
                    option: option,
                    isVi: isVi,
                    overMap: false,
                  ),
                ),
                const SizedBox(height: KineticTokens.spaceSM),
                ActivityStartSheet(
                  selectedOption: option,
                  isVi: isVi,
                  isGpsReady: isGpsReady,
                  isCompactHeight: isCompactHeight,
                  floatingOverMap: false,
                  onSelectSport: onSelectSport,
                  onGpsTap: onGpsTap,
                  onOpenPrograms: onOpenPrograms,
                  onStartWorkout: onStartWorkout,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
