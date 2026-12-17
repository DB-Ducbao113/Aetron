import 'dart:async';

import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/constants/running_programs_catalog.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/workout_3d_countdown_overlay.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _English extends AppLanguageNotifier {
  _English() {
    state = AppLanguage.en;
  }
}

class _Coordinator implements WorkoutRecordingCoordinator {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Locations extends LocationTrackingService {
  _Locations({this.permissionGate});
  final Future<void> Function()? permissionGate;
  int permissionChecks = 0;
  @override
  Future<void> ensurePermissionsOrThrow() async {
    permissionChecks++;
    await permissionGate?.call();
  }

  @override
  Future<Position?> acquireStartupLock({
    required String activityType,
    Position? fallback,
    Duration? maxWait = const Duration(seconds: 15),
  }) async => null;
}

class _StartupProbe extends WorkoutSessionNotifier {
  _StartupProbe(super.ref);
  final starts = <String>[];
  StructuredRunningProgram? lastProgram;
  @override
  void startWorkout(
    String activityType, {
    Position? startupGpsLock,
    StructuredRunningProgram? guidedProgram,
  }) {
    starts.add(activityType);
    lastProgram = guidedProgram;
  }

  void reportOptionalMotionFailure(String error) {
    state = state.copyWith(status: RecordingState.active, errorMessage: error);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'qa-placeholder',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
      ),
    );
  });
  tearDownAll(() async {
    await Supabase.instance.dispose();
  });

  testWidgets('countdown tap cannot bypass pending location permission', (
    tester,
  ) async {
    const geo = MethodChannel('flutter.baseflow.com/geolocator_android');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(geo, (call) async {
      if (call.method == 'getLastKnownPosition') return null;
      throw MissingPluginException(call.method);
    });
    final gate = Completer<void>();
    final location = _Locations(permissionGate: () => gate.future);
    late _StartupProbe probe;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => null),
            appLanguageProvider.overrideWith((ref) => _English()),
            locationTrackingServiceProvider.overrideWithValue(location),
            workoutRecordingCoordinatorProvider.overrideWithValue(
              _Coordinator(),
            ),
            workoutSessionProvider.overrideWith(
              (ref) => probe = _StartupProbe(ref),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme.copyWith(
              platform: TargetPlatform.android,
            ),
            home: const RecordScreen(activityType: 'Cycling'),
          ),
        ),
      );
      await tester.pump();
      expect(location.permissionChecks, 1);
      await tester.tap(find.byType(Workout3DCountdownOverlay));
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byType(Workout3DCountdownOverlay),
        findsOneWidget,
        reason: 'The preparation UI must not exit before permission',
      );
      expect(
        probe.starts,
        isEmpty,
        reason: 'Neither tap nor countdown can start before permission',
      );

      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect(probe.starts, [
        'Cycling',
      ], reason: 'The originally authorized Start resumes only after grant');
    } finally {
      if (!gate.isCompleted) gate.complete();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      messenger.setMockMethodCallHandler(geo, null);
    }
  });

  testWidgets('permission Settings return never starts without new Start', (
    tester,
  ) async {
    const geo = MethodChannel('flutter.baseflow.com/geolocator_android');
    const geoFallback = MethodChannel('flutter.baseflow.com/geolocator');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var openedSettings = 0;
    Future<dynamic> handleGeo(MethodCall call) async {
      if (call.method == 'openAppSettings') {
        openedSettings++;
        return true;
      }
      if (call.method == 'getLastKnownPosition') return null;
      throw MissingPluginException(call.method);
    }

    messenger.setMockMethodCallHandler(geo, handleGeo);
    messenger.setMockMethodCallHandler(geoFallback, handleGeo);
    var granted = false;
    final location = _Locations(
      permissionGate: () async {
        if (!granted) throw Exception('permission_denied_forever');
      },
    );
    late _StartupProbe probe;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => null),
            appLanguageProvider.overrideWith((ref) => _English()),
            locationTrackingServiceProvider.overrideWithValue(location),
            workoutRecordingCoordinatorProvider.overrideWithValue(
              _Coordinator(),
            ),
            workoutSessionProvider.overrideWith(
              (ref) => probe = _StartupProbe(ref),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme.copyWith(
              platform: TargetPlatform.android,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const RecordScreen(activityType: 'Cycling'),
                      ),
                    ),
                    child: const Text('Explicit Start Cycling'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Explicit Start Cycling'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Permission Blocked'), findsOneWidget);
      expect(probe.starts, isEmpty);

      await tester.tap(find.text('Open Settings'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(openedSettings, 1);
      expect(find.text('Explicit Start Cycling'), findsOneWidget);
      granted = true; // Device permission is changed while app is in Settings.
      await tester.pump(const Duration(seconds: 5));
      expect(
        probe.starts,
        isEmpty,
        reason: 'Settings grant cannot reanimate the abandoned Start',
      );

      await tester.tap(find.text('Explicit Start Cycling'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect(probe.starts, ['Cycling']);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      messenger.setMockMethodCallHandler(geo, null);
      messenger.setMockMethodCallHandler(geoFallback, null);
    }
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final (activity, requireGps, plan) in [
      ('Cycling', true, null),
      ('Walking', true, null),
      ('Running', true, null),
      ('Running', true, kRunningProgramsCatalog.first),
      ('Walking', false, null),
      ('Running', false, null),
    ]) {
      testWidgets(
        '$platform $activity GPS=$requireGps plan=${plan?.id} startup uses only required permissions',
        (tester) async {
          final permissionCalls = <String>[];
          final messenger =
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(permissions, (call) async {
            permissionCalls.add(call.method);
            return call.method == 'requestPermissions' ? <int, int>{} : 0;
          });
          final location = _Locations();
          late _StartupProbe probe;
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          try {
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  currentUserIdProvider.overrideWith((ref) => null),
                  appLanguageProvider.overrideWith((ref) => _English()),
                  locationTrackingServiceProvider.overrideWithValue(location),
                  workoutRecordingCoordinatorProvider.overrideWithValue(
                    _Coordinator(),
                  ),
                  workoutSessionProvider.overrideWith(
                    (ref) => probe = _StartupProbe(ref),
                  ),
                ],
                child: MaterialApp(
                  theme: KineticTheme.darkTheme.copyWith(platform: platform),
                  home: RecordScreen(
                    activityType: activity,
                    requireGps: requireGps,
                    guidedProgram: plan,
                  ),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(seconds: 4));
            expect(location.permissionChecks, requireGps ? 1 : 0);
            if (activity == 'Cycling') {
              expect(
                permissionCalls,
                isEmpty,
                reason: 'GPS-only Cycling does not need native steps',
              );
              expect(probe.starts, ['Cycling']);
              expect(find.text('Enable motion data'), findsNothing);
            } else {
              expect(permissionCalls, contains('checkPermissionStatus'));
              expect(probe.starts, isEmpty);
              expect(find.text('Enable motion data'), findsOneWidget);
              await tester.tap(find.text('Not now'));
              await tester.pump();
              await tester.pump(const Duration(seconds: 4));
              expect(
                probe.starts,
                requireGps ? [activity] : isEmpty,
                reason:
                    'Declining optional motion must not block authorized GPS',
              );
              if (!requireGps) {
                expect(find.text('Motion Permission Needed'), findsOneWidget);
              }
              expect(permissionCalls, isNot(contains('requestPermissions')));
              if (requireGps) {
                expect(probe.lastProgram, same(plan));
                probe.reportOptionalMotionFailure('activity_permission_denied');
                await tester.pump();
                expect(
                  find.text('Motion Permission Needed'),
                  findsNothing,
                  reason:
                      'Unavailable optional motion must not cover active GPS controls',
                );
              }
            }
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            messenger.setMockMethodCallHandler(permissions, null);
          }
        },
      );
    }
  }
  for (final mode in ['gps', 'steps', 'gps-failure']) {
    testWidgets('guided program reaches actual $mode Start caller', (
      tester,
    ) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(permissions, (call) async => 1);
      final program = kRunningProgramsCatalog.first;
      final location = _Locations(
        permissionGate: () async {
          if (mode == 'gps-failure') throw Exception('gps_startup_lock_failed');
        },
      );
      late _StartupProbe probe;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWith((_) => null),
              appLanguageProvider.overrideWith((_) => _English()),
              locationTrackingServiceProvider.overrideWithValue(location),
              workoutRecordingCoordinatorProvider.overrideWithValue(
                _Coordinator(),
              ),
              workoutSessionProvider.overrideWith(
                (ref) => probe = _StartupProbe(ref),
              ),
            ],
            child: MaterialApp(
              theme: KineticTheme.darkTheme.copyWith(
                platform: TargetPlatform.android,
              ),
              home: RecordScreen(
                activityType: 'Running',
                requireGps: mode != 'steps',
                guidedProgram: program,
              ),
            ),
          ),
        );
        await tester.pump();
        if (mode == 'gps-failure') {
          await tester.pump(const Duration(milliseconds: 400));
          await tester.tap(find.text('Start with Steps'));
          await tester.pump();
        } else {
          await tester.pump(const Duration(seconds: 4));
        }
        expect(probe.starts, ['Running']);
        expect(probe.lastProgram, same(program));
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        messenger.setMockMethodCallHandler(permissions, null);
      }
    });
  }
}
