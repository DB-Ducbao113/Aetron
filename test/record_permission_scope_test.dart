import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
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
  int permissionChecks = 0;
  @override
  Future<void> ensurePermissionsOrThrow() async {
    permissionChecks++;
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
  @override
  void startWorkout(String activityType, {Position? startupGpsLock}) {
    starts.add(activityType);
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

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final activity in ['Cycling', 'Walking', 'Running']) {
      testWidgets(
        '$platform $activity startup uses only required permissions',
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
                  home: RecordScreen(activityType: activity),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(seconds: 4));
            expect(location.permissionChecks, 1);
            if (activity == 'Cycling') {
              expect(
                permissionCalls,
                isEmpty,
                reason: 'GPS-only Cycling does not need native steps',
              );
              expect(probe.starts, ['Cycling']);
              expect(find.text('ENABLE MOTION DATA'), findsNothing);
            } else {
              expect(permissionCalls, contains('checkPermissionStatus'));
              expect(probe.starts, isEmpty);
              expect(find.text('ENABLE MOTION DATA'), findsOneWidget);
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
}
