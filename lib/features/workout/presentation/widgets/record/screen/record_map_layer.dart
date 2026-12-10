import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _resolveUserInitials() {
  if (kDebugBypassAuth) {
    return 'A';
  }
  final email = Supabase.instance.client.auth.currentUser?.email?.trim();
  if (email != null && email.isNotEmpty) {
    return email.characters.first.toUpperCase();
  }
  return 'A';
}

class RecordMapLayer extends ConsumerWidget {
  const RecordMapLayer({
    super.key,
    required this.activityType,
    required this.currentLang,
    required this.topControlOffset,
    this.bottomAttributionOffset = 0.0,
    required this.onTileErrorChanged,
    this.showControls = true,
  });

  final String activityType;
  final AppLanguage currentLang;
  final double topControlOffset;
  final double bottomAttributionOffset;
  final ValueChanged<bool> onTileErrorChanged;
  final bool showControls;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = ref.watch(currentAvatarDisplayProvider);
    final slice = ref.watch(
      workoutSessionProvider.select(
        (s) => (
          s.smoothedRoutePoints,
          s.routePoints,
          s.smoothedRouteSegments,
          s.routeSegments,
          s.smoothedCurrentLatLng,
          s.currentLatLng,
          s.initialPosition,
          s.gpsGapMarker,
          s.gpsGapSegments,
          s.isGpsSignalWeak,
          s.followUser,
          s.recenterRequestId,
          s.trackingMode,
        ),
      ),
    );
    final shouldShowRoute = slice.$2.length >= 2 || slice.$13 != kIndoorMode;
    return RepaintBoundary(
      child: TrackingMapWidget(
        routePoints: slice.$1.isNotEmpty ? slice.$1 : slice.$2,
        routeSegments: slice.$3.isNotEmpty ? slice.$3 : slice.$4,
        activityType: activityType,
        initialPosition: slice.$7,
        currentLocation: slice.$5 ?? slice.$6,
        gpsGapMarker: slice.$8,
        gpsGapSegments: slice.$9,
        isGpsSignalWeak: slice.$10,
        followUser: slice.$11,
        recenterRequestId: slice.$12,
        showRoute: shouldShowRoute,
        avatarImage: avatar.imageProvider,
        initials: _resolveUserInitials(),
        currentLang: currentLang,
        topControlOffset: topControlOffset,
        bottomAttributionOffset: bottomAttributionOffset,
        showControls: showControls,
        onTileErrorChanged: onTileErrorChanged,
        onUserGesturePan: () =>
            ref.read(workoutSessionProvider.notifier).onUserDraggedMap(),
      ),
    );
  }
}

class RecordOtherUserGuardView extends StatelessWidget {
  const RecordOtherUserGuardView({
    super.key,
    required this.currentLang,
    required this.onClose,
  });

  final AppLanguage currentLang;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        showBottomScrim: false,
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  AppTranslations.get('recording_other_owner', currentLang),
                  textAlign: TextAlign.center,
                  style: KineticTypography.bodyLarge.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: 8,
              start: 12,
              child: KineticCloseButton(
                semanticsLabel: isVi ? 'Đóng' : 'Close',
                onPressed: onClose,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
