import 'dart:async';
import 'package:fitness_exercise_application/core/services/compass_heading_service.dart';

import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';

import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_canvas_view.dart';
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

class RecordMapLayer extends ConsumerStatefulWidget {
  const RecordMapLayer({
    super.key,
    this.overlayBuilder,
    required this.activityType,
    required this.currentLang,
    required this.topControlOffset,
    this.bottomAttributionOffset = 0.0,
    required this.onTileErrorChanged,
    this.showControls = true,
    this.showMapTiles = true,
  });

  final TrackingMapOverlayBuilder? overlayBuilder;
  final String activityType;
  final AppLanguage currentLang;
  final double topControlOffset;
  final double bottomAttributionOffset;
  final ValueChanged<bool> onTileErrorChanged;
  final bool showControls;
  final bool showMapTiles;

  @override
  ConsumerState<RecordMapLayer> createState() => _RecordMapLayerState();
}

class _RecordMapLayerState extends ConsumerState<RecordMapLayer> {
  StreamSubscription<Position>? _headingSubscription;
  Timer? _headingExpiry;
  Position? _position;

  @override
  void initState() {
    super.initState();
    _headingSubscription = ref
        .read(locationTrackingServiceProvider)
        .positionStream
        .listen(
          (position) {
            _headingExpiry?.cancel();
            if (!mounted) return;
            setState(() => _position = position);
            final age = DateTime.now().difference(position.timestamp);
            final remaining = const Duration(seconds: 6) - age;
            if (remaining > Duration.zero) {
              _headingExpiry = Timer(remaining, () {
                if (mounted) setState(() => _position = null);
              });
            }
          },
          onError: (Object error) {
            _headingExpiry?.cancel();
            if (mounted) setState(() => _position = null);
          },
        );
  }

  @override
  void dispose() {
    _headingExpiry?.cancel();
    unawaited(_headingSubscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
          s.status,
          s.recordingSource,
          s.isStationaryByGps,
        ),
      ),
    );
    final shouldShowRoute = slice.$2.length >= 2 || slice.$13 != kIndoorMode;
    final heading = resolveRecordMapHeading(
      deviceHeadingDegrees: ref.watch(compassHeadingStreamProvider).valueOrNull,
      position: _position,
      status: slice.$14,
      recordingSource: slice.$15,
      isGpsSignalWeak: slice.$10,
      isStationary: slice.$16,
      now: DateTime.now(),
    );
    return RepaintBoundary(
      child: TrackingMapWidget(
        overlayBuilder: widget.overlayBuilder,
        headingDegrees: heading,
        routePoints: slice.$1.isNotEmpty ? slice.$1 : slice.$2,
        routeSegments: slice.$3.isNotEmpty ? slice.$3 : slice.$4,
        activityType: widget.activityType,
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
        currentLang: widget.currentLang,
        topControlOffset: widget.topControlOffset,
        bottomAttributionOffset: widget.bottomAttributionOffset,
        showControls: widget.showControls,
        showMapTiles: widget.showMapTiles,
        onTileErrorChanged: widget.onTileErrorChanged,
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

// Travel heading is presentation only; it never changes the measurement engine.
double? resolveRecordMapHeading({
  required Position? position,
  required RecordingState status,
  required String recordingSource,
  required bool isGpsSignalWeak,
  required bool isStationary,
  required DateTime now,
  double? deviceHeadingDegrees,
}) {
  if (status != RecordingState.active ||
      recordingSource != 'gps' ||
      isGpsSignalWeak ||
      isStationary ||
      position == null ||
      !position.heading.isFinite ||
      position.heading < 0 ||
      !position.speed.isFinite ||
      position.speed < 1.2 ||
      !position.headingAccuracy.isFinite ||
      position.headingAccuracy < 0 ||
      position.headingAccuracy > 45 ||
      now.difference(position.timestamp).abs() > const Duration(seconds: 6)) {
    return deviceHeadingDegrees?.isFinite == true && deviceHeadingDegrees! >= 0
        ? deviceHeadingDegrees % 360
        : null;
  }
  return position.heading % 360;
}
