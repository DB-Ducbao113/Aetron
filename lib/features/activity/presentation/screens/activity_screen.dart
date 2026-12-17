import 'dart:async';
import 'package:fitness_exercise_application/core/services/compass_heading_service.dart';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_adaptive_body.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_layout_panes.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_sport_option.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/running_programs_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

final selectedActivityTypeProvider = StateProvider<String>((ref) => 'running');

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key, this.showMapTiles = true});

  final bool showMapTiles;

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen>
    with WidgetsBindingObserver {
  final WorkoutTarget _selectedTarget = WorkoutTarget.free;
  int _recenterCount = 0;
  bool _gpsEnabled = false;
  bool _checkingLocation = true;
  LocationPermission _permission = LocationPermission.denied;
  LatLng? _currentLocation;
  double? _gpsAccuracyM;
  final MapController _mapController = MapController();
  double _mapRotationDegrees = 0;

  bool _isPermissionGranted(LocationPermission permission) =>
      permission == LocationPermission.always ||
      permission == LocationPermission.whileInUse;

  bool get _isGpsReady => _gpsEnabled && _isPermissionGranted(_permission);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshLocationStatus(requestIfNeeded: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshLocationStatus(requestIfNeeded: false));
    }
  }

  void _applyDebugLocation() {
    setState(() {
      _gpsEnabled = true;
      _permission = LocationPermission.whileInUse;
      _gpsAccuracyM = 4.2;
      _currentLocation = const LatLng(10.7769, 106.7009);
      _checkingLocation = false;
    });
  }

  Future<
    ({
      bool gpsEnabled,
      LocationPermission permission,
      LatLng? location,
      double? accuracy,
    })
  >
  _queryDeviceLocation({required bool requestIfNeeded}) async {
    final gpsEnabled = kIsWeb
        ? true
        : await Geolocator.isLocationServiceEnabled();
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestIfNeeded) {
      permission = await Geolocator.requestPermission();
    }
    if (!gpsEnabled || !_isPermissionGranted(permission)) {
      return (
        gpsEnabled: gpsEnabled,
        permission: permission,
        location: _currentLocation,
        accuracy: null,
      );
    }
    final pos = await Geolocator.getLastKnownPosition();
    return (
      gpsEnabled: gpsEnabled,
      permission: permission,
      location: pos == null
          ? _currentLocation
          : LatLng(pos.latitude, pos.longitude),
      accuracy: pos?.accuracy,
    );
  }

  Future<void> _refreshLocationStatus({bool requestIfNeeded = false}) async {
    if (!mounted) {
      return;
    }
    setState(() => _checkingLocation = true);
    if (kDebugBypassAuth) {
      _applyDebugLocation();
      return;
    }
    try {
      final result = await _queryDeviceLocation(
        requestIfNeeded: requestIfNeeded,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _gpsEnabled = result.gpsEnabled;
        _permission = result.permission;
        _currentLocation = result.location;
        _gpsAccuracyM = result.accuracy;
        _checkingLocation = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _checkingLocation = false);
      }
    }
  }

  Future<void> _handleGpsAction() async {
    if (!_gpsEnabled && !kIsWeb) {
      await Geolocator.openLocationSettings();
      await _refreshLocationStatus();
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    } else if (permission == LocationPermission.deniedForever && !kIsWeb) {
      await Geolocator.openAppSettings();
    }
    await _refreshLocationStatus();
  }

  void _handleGpsPillTap() {
    if (_isGpsReady) {
      unawaited(_refreshLocationStatus(requestIfNeeded: true));
      return;
    }
    unawaited(_handleGpsAction());
  }

  void _handleRecenter() {
    setState(() => _recenterCount++);
    unawaited(_refreshLocationStatus(requestIfNeeded: true));
  }

  void _selectSport(String type) {
    final notifier = ref.read(selectedActivityTypeProvider.notifier);
    if (notifier.state != type) {
      notifier.state = type;
    }
  }

  void _openPrograms() {
    Navigator.of(context).push(
      buildKineticAdaptiveRoute(context, (_) => const RunningProgramsScreen()),
    );
  }

  void _startWorkout() {
    final option = activityOptionFor(ref.read(selectedActivityTypeProvider));
    Navigator.of(context).push(
      buildKineticAdaptiveRoute(
        context,
        (_) => RecordScreen(
          activityType: option.type,
          requireGps: option.requireGps,
          workoutTarget: _selectedTarget,
        ),
      ),
    );
  }

  double _resolveSheetBottomGap(BuildContext context, bool isCompactHeight) {
    final dockFootprint = AetronBottomBar.bottomFootprintOf(context);
    final inheritedBottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final physicalBottomInset = MediaQueryData.fromView(
      View.of(context),
    ).viewPadding.bottom;
    final missingAndroidInset =
        Theme.of(context).platform == TargetPlatform.android &&
            physicalBottomInset > inheritedBottomInset
        ? physicalBottomInset - inheritedBottomInset
        : 0.0;
    return dockFootprint + missingAndroidInset + (isCompactHeight ? 8.0 : 10.0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    // The shell keeps visited tabs mounted; release sensors on inactive tabs.
    final heading = TickerMode.valuesOf(context).enabled
        ? ref.watch(compassHeadingStreamProvider).valueOrNull
        : null;
    final currentLang = ref.watch(appLanguageProvider);
    final selectedType = ref.watch(selectedActivityTypeProvider);
    final isSatellite = ref.watch(
      appMapTypeProvider.select((mode) => mode == AppMapType.satellite),
    );
    final option = activityOptionFor(selectedType);
    final isVi = currentLang == AppLanguage.vi;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final isCompactHeight = MediaQuery.sizeOf(context).height < 700;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final showTopScrim = colors.isDark || isSatellite;
    final mapLayer = ExcludeSemantics(
      child: TrackingMapWidget(
        mapController: _mapController,
        headingDegrees: heading,
        onMapRotationChanged: (rotation) {
          if (mounted) setState(() => _mapRotationDegrees = rotation);
        },
        routePoints: const [],
        activityType: option.type,
        initialPosition: _currentLocation,
        currentLocation: _currentLocation,
        followUser: true,
        recenterRequestId: _recenterCount,
        showRoute: false,
        currentLang: currentLang,
        showControls: false,
        enableTilt: false,
        showMapTiles: widget.showMapTiles,
      ),
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: ActivityAdaptiveBody(
        primary: ActivitySplitMapPane(
          headingDegrees: heading,
          mapRotationDegrees: _mapRotationDegrees,
          onResetNorth: () => _mapController.rotate(0),
          mapLayer: mapLayer,
          currentLang: currentLang,
          showTopScrim: showTopScrim,
          checkingLocation: _checkingLocation,
          isGpsReady: _isGpsReady,
          gpsAccuracyMeters: _gpsAccuracyM,
          bottomInset: bottomInset,
          onGpsTap: _handleGpsPillTap,
          onRecenter: _handleRecenter,
        ),
        secondary: ActivitySplitControlPane(
          option: option,
          isVi: isVi,
          isGpsReady: _isGpsReady,
          isCompactHeight: isCompactHeight,
          horizontalPadding: hPad,
          onSelectSport: _selectSport,
          onGpsTap: _handleGpsPillTap,
          onOpenPrograms: _openPrograms,
          onStartWorkout: _startWorkout,
        ),
        compactChild: ActivityCompactLayout(
          headingDegrees: heading,
          mapRotationDegrees: _mapRotationDegrees,
          onResetNorth: () => _mapController.rotate(0),
          mapLayer: mapLayer,
          option: option,
          currentLang: currentLang,
          showTopScrim: showTopScrim,
          checkingLocation: _checkingLocation,
          isGpsReady: _isGpsReady,
          gpsAccuracyMeters: _gpsAccuracyM,
          horizontalPadding: hPad,
          sheetBottomGap: _resolveSheetBottomGap(context, isCompactHeight),
          isCompactHeight: isCompactHeight,
          onSelectSport: _selectSport,
          onGpsTap: _handleGpsPillTap,
          onRecenter: _handleRecenter,
          onOpenPrograms: _openPrograms,
          onStartWorkout: _startWorkout,
        ),
      ),
    );
  }
}
