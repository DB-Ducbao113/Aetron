// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_control_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_metrics_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/locate_button.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_control_orbs.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/workout_environment_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/iod_composite_classifier.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void expectWholeWords(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText();
  for (final word in RegExp(r'\S+').allMatches(text)) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: word.start, extentOffset: word.end),
    );
    if (boxes.isNotEmpty) {
      for (final box in boxes) {
        expect(
          (box.top - boxes.first.top).abs(),
          lessThan(0.5),
          reason: word.group(0),
        );
      }
    }
  }
}

class _RecordingRepository implements WorkoutRepository {
  final attempts = <WorkoutSession>[];
  final persisted = <String, WorkoutSession>{};
  Completer<void>? checkpointBlocker;
  bool rejectFinalSave = false;
  Completer<void>? finalBlocker;
  final finalStarted = Completer<void>();
  final remoteAttempts = <WorkoutSession>[];
  String? Function()? currentOwner;
  final syncAttempts = <({String? current, List<WorkoutSession> sessions})>[];

  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    attempts.add(session);
    final metrics = jsonDecode(session.routeMatchMetricsJson) as Map;
    if (metrics['recording_checkpoint'] == true) {
      await checkpointBlocker?.future;
    } else if (finalBlocker != null) {
      if (!finalStarted.isCompleted) finalStarted.complete();
      await finalBlocker!.future;
    } else if (rejectFinalSave) {
      throw StateError('injected local save failure');
    }
    persisted[session.id] = session;
  }

  @override
  Future<void> saveSessionRemote(WorkoutSession session) async {
    remoteAttempts.add(session);
  }

  @override
  Future<void> syncPendingData() async {
    syncAttempts.add((
      current: currentOwner?.call(),
      sessions: List.of(persisted.values),
    ));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoStorageCoordinator implements WorkoutRecordingCoordinator {
  @override
  Future<Map<String, dynamic>> captureCheckpointEvidence() async => {
    'version': 1,
    'gps_max_local_id': 0,
    'step_max_local_id': 0,
    'gps': <List<Object?>>[],
    'steps': <List<Object?>>[],
  };

  bool finalizationSucceeds = false;
  final events = <String>[];
  Completer<void>? drainBlocker;
  final drainStarted = Completer<void>();
  @override
  Future<void> drainLocalWrites() async {
    if (drainBlocker != null) {
      if (!drainStarted.isCompleted) drainStarted.complete();
      await drainBlocker!.future;
    }
  }

  @override
  void dispose() {}

  @override
  void markRemoteWorkoutShellReady() => events.add('ready');

  @override
  Future<bool> flushForFinalization(String id) async {
    events.add('flush:$id');
    return finalizationSucceeds;
  }

  @override
  Future<void> enqueueProcessingForSession(WorkoutSession session) async {
    events.add('enqueue:${session.id}');
  }

  @override
  Future<void> enqueueRouteCorrectionForSession(WorkoutSession session) async {
    events.add('route:${session.id}');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LocationService implements LocationTrackingService {
  int starts = 0;
  @override
  Stream<Position> get positionStream => const Stream<Position>.empty();
  @override
  Future<void> startTracking(String activityType) async {
    starts++;
  }

  @override
  void stopTracking() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StepService implements StepTrackingService {
  int starts = 0;
  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {
    starts++;
  }

  @override
  Future<void>? flushPendingWalkingSteps() => null;

  @override
  void pauseTracking([DateTime? timestamp]) {}

  @override
  void stopTracking() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// The test injects active Record state directly. Supply the independently
// authored monotonic duration instead of deriving it from the display scalar.
class _FixedStopwatch extends Fake implements Stopwatch {
  _FixedStopwatch(this.elapsed);

  @override
  final Duration elapsed;

  @override
  int get elapsedMicroseconds => elapsed.inMicroseconds;

  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;

  @override
  void start() {}

  @override
  void stop() {}
}

class _HistoryTrace {
  void Function()? afterInsert;
  final attempts = <({String? current, String owner})>[];
  int created = 0;
}

class _History extends WorkoutList {
  _History(this.trace) {
    trace.created++;
  }
  final _HistoryTrace trace;
  @override
  Future<List<WorkoutSession>> build() async => [];
  @override
  void insertLocalSession(WorkoutSession session) {
    trace.attempts.add((
      current: ref.read(currentUserIdProvider),
      owner: session.userId,
    ));
    trace.afterInsert?.call();
  }
}

class _AuthFeed extends Fake implements GoTrueClient {
  String? selected = 'A';
  final changes = StreamController<AuthState>.broadcast(sync: true);
  @override
  User? get currentUser => selected == null
      ? null
      : User(
          id: selected!,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        );
  @override
  Stream<AuthState> get onAuthStateChange => changes.stream;
  void change(String? user) {
    selected = user;
    changes.add(
      AuthState(
        user == null ? AuthChangeEvent.signedOut : AuthChangeEvent.signedIn,
        null,
      ),
    );
  }
}

class _AuthSupabase extends Fake implements SupabaseClient {
  _AuthSupabase(this.feed);
  final _AuthFeed feed;
  @override
  GoTrueClient get auth => feed;
}

class _Routes extends NavigatorObserver {
  int replacements = 0;
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    replacements++;
  }
}

class _Harness {
  final repo = _RecordingRepository();
  final coordinator = _NoStorageCoordinator();
  final history = _HistoryTrace();
  final authFeed = _AuthFeed();
  final StateProvider<String?> owner;
  final acquisition = IodSensorAcquisitionService();
  final location = _LocationService();
  final steps = _StepService();
  late final IodController iod = IodController(
    acquisitionService: acquisition,
    storage: IodExperimentStorage(),
    classifier: IodCompositeClassifier.liveMobile(),
  );
  late final ProviderContainer container;
  late final WorkoutSessionNotifier notifier;
  bool closed = false;
  static const id = 'a6e3e2f7-2bd1-4a23-873b-1c9fe8ff649d';
  _Harness({String? initialOwner = 'A', bool actualAuth = false})
    : owner = StateProvider<String?>((ref) => initialOwner) {
    var clockRequested = false;
    container = ProviderContainer(
      overrides: [
        workoutRecordingClockProvider.overrideWithValue((
          now: DateTime.now,
          stopwatch: () {
            final time = clockRequested
                ? Duration.zero
                : const Duration(seconds: 4);
            clockRequested = true;
            return _FixedStopwatch(time);
          },
        )),
        if (actualAuth) ...[
          supabaseClientProvider.overrideWith((ref) => _AuthSupabase(authFeed)),
          authStateChangesProvider.overrideWith(
            (ref) => authFeed.onAuthStateChange,
          ),
        ] else
          currentUserIdProvider.overrideWith((ref) => ref.watch(owner)),
        appConnectionProvider.overrideWith((ref) => Stream.value(false)),
        userProfileProvider('A').overrideWith((ref) async => null),
        userProfileProvider('B').overrideWith((ref) async => null),
        metricUnitsPreferenceProvider.overrideWith((ref) async => true),
        workoutRepositoryProvider.overrideWithValue(repo),
        workoutListProvider.overrideWith(() => _History(history)),
        workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
        iodControllerProvider.overrideWith((ref) => iod),
        locationTrackingServiceProvider.overrideWithValue(location),
        stepTrackingServiceProvider.overrideWithValue(steps),
      ],
    );
    repo.currentOwner = () => container.read(currentUserIdProvider);
    notifier = container.read(workoutSessionProvider.notifier);
  }
  Future<void> prepare() async {
    notifier.state = WorkoutSessionState(
      status: RecordingState.active,
      sessionId: id,
      activityType: 'Walking',
      trackingMode: 'indoor',
      recordingSource: 'step_fallback',
      durationSeconds: 4,
      movingTimeSeconds: 4,
      distanceMeters: 8,
      stepCount: 10,
      startedAt: DateTime.now().subtract(const Duration(seconds: 4)),
    );
    LocalDB.registerRecording(id);
    await notifier.pauseWorkout();
    expect(repo.attempts.single.userId, container.read(owner) ?? 'local_user');
  }

  void close() {
    if (closed) return;
    closed = true;
    LocalDB.unregisterRecording(id);
    container.dispose();
    acquisition.dispose();
    authFeed.changes.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('BeVietnamPro');
    for (final weight in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      font.addFont(
        Future.value(
          ByteData.sublistView(
            await File('fonts/BeVietnamPro-$weight.ttf').readAsBytes(),
          ),
        ),
      );
    }
    await font.load();
    final metricFont = FontLoader('SpaceGrotesk');
    metricFont.addFont(rootBundle.load('fonts/SpaceGrotesk-Variable.ttf'));
    await metricFont.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final lucide = FontLoader('packages/flutter_lucide/lucide');
    lucide.addFont(
      rootBundle.load('packages/flutter_lucide/lib/fonts/lucide.ttf'),
    );
    await lucide.load();
    final cupertino = FontLoader('packages/cupertino_icons/CupertinoIcons');
    cupertino.addFont(
      rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
    );
    await cupertino.load();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'synthetic',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
      ),
    );
  });
  tearDownAll(() async => Supabase.instance.dispose());
  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final vi in [false, true]) {
        testWidgets(
          'Record panel does not cover locate or badge at $width ${scale}x vi=$vi',
          (tester) async {
            expect(HttpOverrides.current, isNotNull);
            final client = HttpClient();
            expect(client.runtimeType.toString(), contains('MockHttpClient'));
            client.close();
            final h = _Harness();
            SharedPreferences.setMockInitialValues({
              kAppLanguagePrefKey: vi ? 'vi' : 'en',
            });
            await h.container
                .read(appLanguageProvider.notifier)
                .setLanguage(vi ? AppLanguage.vi : AppLanguage.en);
            final semantics = tester.ensureSemantics();
            addTearDown(h.close);
            await h.prepare();
            tester.view.physicalSize = Size(width, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: h.container,
                child: MaterialApp(
                  theme: KineticTheme.darkTheme,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: const RecordScreen(
                    activityType: 'Walking',
                    requireGps: false,
                  ),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
            final renderFailure = tester.takeException();
            try {
              expect(find.byType(KineticLiveMetricsHud), findsOneWidget);
              await tester.tap(
                find.bySemanticsLabel(vi ? 'Xem bản đồ' : 'Map View'),
              );
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 300));
              expect(find.byType(KineticMiniMetricsCard), findsOneWidget);
              expect(find.byType(MapControlOrbs), findsOneWidget);
              expect(
                tester
                    .getRect(find.byType(KineticLiveTopBar))
                    .overlaps(tester.getRect(find.byType(MapControlOrbs))),
                isFalse,
                reason: 'top bar must not cover map controls',
              );
              final metrics = tester.getRect(
                find.byType(KineticMiniMetricsCard),
              );
              final dock = tester.getRect(find.byType(KineticLiveControlDock));
              final locate = tester.getRect(find.byType(LocateButton));
              final badge = tester.getRect(
                find.byType(WorkoutEnvironmentBadge),
              );
              expect(
                locate.overlaps(metrics) || locate.overlaps(dock),
                isFalse,
              );
              expect(badge.overlaps(metrics) || badge.overlaps(dock), isFalse);
              expect(renderFailure, isNull);
              for (final element
                  in find
                      .descendant(
                        of: find.byType(KineticMiniMetricsCard),
                        matching: find.byType(RichText),
                      )
                      .evaluate()) {
                final paragraph = element.renderObject as RenderParagraph;
                expect(
                  paragraph.didExceedMaxLines,
                  isFalse,
                  reason: paragraph.text.toPlainText(),
                );
                expectWholeWords(paragraph);
                expect(
                  paragraph.size.height,
                  greaterThanOrEqualTo(
                    paragraph.getMinIntrinsicHeight(paragraph.size.width),
                  ),
                );
              }
              final bar = tester.widget<KineticLiveTopBar>(
                find.byType(KineticLiveTopBar),
              );
              final status = find.descendant(
                of: find.byType(KineticLiveTopBar),
                matching: find.textContaining(vi ? 'Tạm dừng' : 'Paused'),
              );
              expect(status, findsOneWidget);
              final statusParagraph = tester.renderObject<RenderParagraph>(
                find
                    .descendant(of: status, matching: find.byType(RichText))
                    .first,
              );
              expect(statusParagraph.didExceedMaxLines, isFalse);
              expectWholeWords(statusParagraph);
              expect(
                statusParagraph.size.height,
                greaterThanOrEqualTo(
                  statusParagraph.getMinIntrinsicHeight(
                    statusParagraph.size.width,
                  ),
                ),
              );
              final resume = find.text(vi ? 'Tiếp tục' : 'Resume');
              final resumeParagraph = tester.renderObject<RenderParagraph>(
                find
                    .descendant(of: resume, matching: find.byType(RichText))
                    .first,
              );
              expect(resumeParagraph.didExceedMaxLines, isFalse);
              expect(
                resumeParagraph.size.width,
                greaterThanOrEqualTo(
                  resumeParagraph.getMinIntrinsicWidth(
                    resumeParagraph.size.height,
                  ),
                ),
              );
              final gpsLabel = recordDistanceSourceLabel(
                source:
                    bar.distanceSource ??
                    (bar.isOutdoor ? 'gps' : 'step_fallback'),
                isGpsWeak: bar.isGpsWeak,
                isVi: vi,
              );
              expect(find.bySemanticsLabel(gpsLabel), findsOneWidget);
              expect(
                find.bySemanticsLabel(
                  RegExp(vi ? '^Môi trường:' : '^Environment:'),
                ),
                findsOneWidget,
              );
              final locateWidget = tester.widget<LocateButton>(
                find.byType(LocateButton),
              );
              expect(locateWidget.isFollowEnabled, isTrue);
              final locateAction = find.bySemanticsLabel(
                vi ? 'Đang theo dõi vị trí' : 'Following location',
              );
              expect(locateAction, findsOneWidget);
              await tester.tap(locateAction);
              await tester.pump();
              expect(
                find.text(
                  vi ? 'Đang đợi tín hiệu GPS...' : 'Waiting for GPS fix...',
                ),
                findsOneWidget,
              );
              await tester.pump(const Duration(seconds: 3));
              await tester.tap(
                find.bySemanticsLabel(vi ? 'Số liệu lớn' : 'Big Metrics'),
              );
              await tester.pump();
              expect(find.byType(KineticMiniMetricsCard), findsNothing);
              await tester.pump(const Duration(milliseconds: 300));
              final topBarRect = tester.getRect(find.byType(KineticLiveTopBar));
              final distanceRect = tester.getRect(find.text('0.01'));
              expect(
                topBarRect.overlaps(distanceRect),
                isFalse,
                reason: 'top control must not cover distance',
              );
              final mapAction = find.bySemanticsLabel(
                vi ? 'Xem bản đồ' : 'Map View',
              );
              expect(mapAction, findsOneWidget);
              final mapText = find.text(vi ? 'Xem bản đồ' : 'Map View');
              if (mapText.evaluate().isNotEmpty) {
                final mapParagraph = tester.renderObject<RenderParagraph>(
                  find
                      .descendant(of: mapText, matching: find.byType(RichText))
                      .first,
                );
                expect(mapParagraph.didExceedMaxLines, isFalse);
                expect(
                  mapParagraph.size.width + 0.01,
                  greaterThanOrEqualTo(
                    mapParagraph.getMinIntrinsicWidth(mapParagraph.size.height),
                  ),
                );
              }
              await tester.tap(
                find.bySemanticsLabel(vi ? 'Xem bản đồ' : 'Map View'),
              );
              await tester.pump();
              expect(find.byType(KineticMiniMetricsCard), findsOneWidget);
              await tester.tap(find.byType(KineticMiniMetricsCard));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 300));
              expect(find.byType(KineticMiniMetricsCard), findsNothing);
              expect(find.byType(LocateButton), findsNothing);
              final average = find.text(vi ? 'Bước chân' : 'Steps');
              final list = find
                  .ancestor(
                    of: average,
                    matching: find.byType(SingleChildScrollView),
                  )
                  .first;
              await tester.drag(list, const Offset(0, -1500));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 300));
              expect(find.byType(WorkoutEnvironmentBadge), findsNothing);
              expect(
                tester.getRect(average).top,
                greaterThanOrEqualTo(
                  tester.getRect(find.byType(KineticLiveTopBar)).bottom,
                ),
              );
              expect(
                tester
                    .getRect(average)
                    .overlaps(
                      tester.getRect(find.byType(KineticLiveControlDock)),
                    ),
                isFalse,
              );
              expect(
                tester
                    .getRect(find.byType(KineticLiveTopBar))
                    .overlaps(
                      tester.getRect(find.byType(KineticLiveControlDock)),
                    ),
                isFalse,
              );
              final dockRect = tester.getRect(
                find.byType(KineticLiveControlDock),
              );
              expect(dockRect.top, greaterThanOrEqualTo(0));
              expect(dockRect.bottom, lessThanOrEqualTo(844));
              final lock = find.descendant(
                of: find.byType(KineticLiveControlDock),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is Semantics &&
                      widget.properties.label ==
                          (vi ? 'Khóa màn hình' : 'Lock screen'),
                ),
              );
              await tester.tap(lock);
              await tester.pump();
              expect(
                find.text(vi ? 'Màn hình đã khóa' : 'Screen locked'),
                findsOneWidget,
              );
            } finally {
              semantics.dispose();
              SharedPreferences.setMockInitialValues({});
              await tester.pumpWidget(const SizedBox());
              h.close();
              await tester.pump();
            }
          },
        );
      }
    }
  }
  for (final state in [RecordingState.active, RecordingState.stopping]) {
    testWidgets('Record parent renders ${state.name} controls at large text', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final h = _Harness();
      await h.prepare();
      h.notifier.state = h.notifier.state.copyWith(status: state);
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: h.container,
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: const RecordScreen(
                activityType: 'Walking',
                requireGps: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final label = find.descendant(
          of: find.byType(KineticLiveControlDock),
          matching: find.text(
            state == RecordingState.active ? 'Pause' : 'Saving',
          ),
        );
        expect(label, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: label, matching: find.byType(RichText)).first,
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(
          paragraph.size.width,
          greaterThanOrEqualTo(
            paragraph.getMinIntrinsicWidth(paragraph.size.height),
          ),
        );
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        h.close();
      }
    });
  }
  test(
    'duplicate active start keeps session and does not acquire again',
    () async {
      final h = _Harness();
      addTearDown(h.close);
      await h.prepare();
      h.notifier.state = h.notifier.state.copyWith(
        status: RecordingState.active,
      );
      final before = h.notifier.state;
      final writes = h.repo.attempts.length;
      final locationStarts = h.location.starts;
      final stepStarts = h.steps.starts;
      h.notifier.startWorkout('Walking');
      expect(h.notifier.state, same(before));
      expect(h.notifier.state.sessionId, _Harness.id);
      expect(h.repo.attempts.length, writes);
      expect(h.location.starts, locationStarts);
      expect(h.steps.starts, stepStarts);
    },
  );

  test('duplicate paused pause does not checkpoint again', () async {
    final h = _Harness();
    addTearDown(h.close);
    await h.prepare();
    final before = h.notifier.state;
    final writes = h.repo.attempts.length;
    await h.notifier.pauseWorkout();
    expect(h.notifier.state, same(before));
    expect(h.repo.attempts.length, writes);
  });

  test('active stop publishes stopping while final write is held', () async {
    final h = _Harness();
    addTearDown(h.close);
    await h.prepare();
    h.notifier.state = h.notifier.state.copyWith(status: RecordingState.active);
    h.repo.finalBlocker = Completer<void>();
    final stopping = h.notifier.stopWorkout();
    await h.repo.finalStarted.future;
    expect(h.notifier.state.status, RecordingState.stopping);
    h.repo.finalBlocker!.complete();
    await stopping;
  });
  for (final nextOwner in <String?>['B', null]) {
    test(
      'owner $nextOwner during final write blocks finished and remote, then A retries frozen data',
      () async {
        final h = _Harness();
        addTearDown(h.close);
        await h.prepare();
        h.repo.finalBlocker = Completer<void>();
        final stop = h.notifier.stopWorkout();
        await h.repo.finalStarted.future;
        expect(h.repo.attempts.length, 2);
        final frozen = h.repo.attempts.last;
        await h.notifier.stopWorkout();
        expect(
          h.repo.attempts.length,
          2,
          reason: 'duplicate stop while in flight',
        );
        h.container.read(h.owner.notifier).state = nextOwner;
        h.repo.finalBlocker!.complete();
        await stop;
        expect(
          h.container.read(workoutSessionProvider).status,
          RecordingState.error,
        );
        expect(h.repo.remoteAttempts, isEmpty);
        expect(
          h.history.attempts,
          isEmpty,
          reason: 'no B-context history insertion',
        );
        expect(LocalDB.isRecordingActive(_Harness.id), isTrue);
        expect(
          h.repo.persisted[_Harness.id],
          same(frozen),
          reason: 'completed A write is not rolled back',
        );
        h.container.read(h.owner.notifier).state = 'A';
        h.repo.finalBlocker = null;
        await h.notifier.stopWorkout();
        expect(
          h.container.read(workoutSessionProvider).status,
          RecordingState.finished,
        );
        expect(h.repo.attempts.last, same(frozen));
        expect(h.repo.attempts.last.id, _Harness.id);
        expect(h.repo.attempts.last.userId, 'A');
        expect(h.history.attempts, [(current: 'A', owner: 'A')]);
        expect(LocalDB.isRecordingActive(_Harness.id), isFalse);
      },
    );
    test(
      'owner $nextOwner during raw drain blocks local final write and same A retry works',
      () async {
        final h = _Harness();
        addTearDown(h.close);
        await h.prepare();
        h.coordinator.drainBlocker = Completer<void>();
        final stop = h.notifier.stopWorkout();
        await h.coordinator.drainStarted.future;
        h.container.read(h.owner.notifier).state = nextOwner;
        h.coordinator.drainBlocker!.complete();
        await stop;
        expect(
          h.container.read(workoutSessionProvider).status,
          RecordingState.error,
        );
        expect(
          h.repo.attempts.length,
          1,
          reason: 'no final write in foreign account',
        );
        expect(h.repo.remoteAttempts, isEmpty);
        expect(
          h.history.attempts,
          isEmpty,
          reason: 'no B-context history insertion',
        );
        expect(LocalDB.isRecordingActive(_Harness.id), isTrue);
        h.container.read(h.owner.notifier).state = 'A';
        h.coordinator.drainBlocker = null;
        await h.notifier.stopWorkout();
        expect(
          h.container.read(workoutSessionProvider).status,
          RecordingState.finished,
        );
        expect(h.repo.attempts.last.userId, 'A');
        expect(h.repo.attempts.last.id, _Harness.id);
      },
    );
  }

  for (final nextOwner in <String?>['B', null]) {
    test(
      'owner $nextOwner during checkpoint queue wait blocks final write',
      () async {
        final owner = StateProvider<String?>((ref) => 'A');
        final repo = _RecordingRepository();
        final coordinator = _NoStorageCoordinator();
        final provider = Provider<RecordSessionStore>(
          (ref) => RiverpodRecordSessionStore(ref, coordinator),
        );
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => ref.watch(owner)),
            workoutRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);
        final store = container.read(provider);
        final at = DateTime.utc(2026, 12, 11);
        final session = WorkoutSession(
          id: 'queue-owner',
          userId: 'A',
          activityType: 'walking',
          startedAt: at,
          endedAt: at,
          durationSec: 1,
          distanceKm: 0,
          steps: 0,
          avgSpeedKmh: 0,
          caloriesKcal: 0,
          mode: 'indoor',
          createdAt: at,
        );
        final finalization = WorkoutSessionFinalization(
          sessionId: session.id,
          caloriesBurned: 0,
          avgSpeedKmh: 0,
          gpsAnalysis: const WorkoutGpsAnalysis(),
          session: session,
        );
        final queue = RecordingPersistence<WorkoutSessionFinalization>();
        final checkpointStarted = Completer<void>();
        final release = Completer<void>();
        queue.checkpoint(() async {
          checkpointStarted.complete();
          await release.future;
        }, onError: (_, _) => fail('unexpected checkpoint error'));
        queue.freezeFinalization(() => finalization);
        store.registerRecording(session.id);
        addTearDown(() => LocalDB.unregisterRecording(session.id));
        final pending = expectLater(
          store.saveFinalLocally(finalization, queue),
          throwsStateError,
        );
        await checkpointStarted.future;
        await Future<void>.delayed(Duration.zero);
        container.read(owner.notifier).state = nextOwner;
        release.complete();
        await pending;
        expect(repo.attempts, isEmpty);
        expect(LocalDB.isRecordingActive(session.id), isTrue);
        container.read(owner.notifier).state = 'A';
        await store.saveFinalLocally(finalization, queue);
        expect(repo.attempts.single, same(session));
      },
    );
  }
  test(
    'anonymous recording cannot finish under signed-in account and retries as local user',
    () async {
      final h = _Harness(initialOwner: null);
      addTearDown(h.close);
      await h.prepare();
      h.coordinator.drainBlocker = Completer<void>();
      final stop = h.notifier.stopWorkout();
      await h.coordinator.drainStarted.future;
      h.container.read(h.owner.notifier).state = 'B';
      h.coordinator.drainBlocker!.complete();
      await stop;
      expect(
        h.container.read(workoutSessionProvider).status,
        RecordingState.error,
      );
      expect(h.repo.attempts.length, 1);
      expect(h.repo.remoteAttempts, isEmpty);
      h.container.read(h.owner.notifier).state = null;
      h.coordinator.drainBlocker = null;
      await h.notifier.stopWorkout();
      expect(
        h.container.read(workoutSessionProvider).status,
        RecordingState.finished,
      );
      expect(h.repo.attempts.last.userId, 'local_user');
      expect(h.repo.remoteAttempts, isEmpty);
    },
  );
  test(
    'synchronous account switch at publication prevents remote dispatch',
    () async {
      final h = _Harness();
      addTearDown(h.close);
      await h.prepare();
      final listener = h.container.listen(workoutSessionProvider, (_, state) {
        if (state.status == RecordingState.finished) {
          h.container.read(h.owner.notifier).state = 'B';
        }
      });
      addTearDown(listener.close);
      final observedOwners = <String?>[];
      final secondListener = h.container.listen(workoutSessionProvider, (
        _,
        state,
      ) {
        if (state.status == RecordingState.finished) {
          observedOwners.add(h.container.read(h.owner));
        }
      });
      addTearDown(secondListener.close);
      await h.notifier.stopWorkout();
      expect(
        observedOwners,
        ['B'],
        reason:
            'raw A event remains in synchronous dispatch after account switch',
      );
      expect(h.repo.remoteAttempts, isEmpty);
      expect(
        h.container.read(workoutSessionProvider).status,
        RecordingState.error,
      );
      expect(LocalDB.isRecordingActive(_Harness.id), isTrue);
    },
  );
  test(
    'account switch inside history callback keeps registration and suppresses finished',
    () async {
      final h = _Harness();
      addTearDown(h.close);
      await h.prepare();
      h.history.afterInsert = () =>
          h.container.read(h.owner.notifier).state = 'B';
      await h.notifier.stopWorkout();
      expect(h.history.attempts, [(current: 'A', owner: 'A')]);
      expect(h.repo.remoteAttempts, isEmpty);
      expect(
        h.container.read(workoutSessionProvider).status,
        RecordingState.error,
      );
      expect(LocalDB.isRecordingActive(_Harness.id), isTrue);
      final first = h.repo.attempts.last;
      h.history.afterInsert = null;
      h.container.read(h.owner.notifier).state = 'A';
      await h.notifier.stopWorkout();
      expect(h.repo.attempts.last, same(first));
      expect(
        h.container.read(workoutSessionProvider).status,
        RecordingState.finished,
      );
    },
  );

  for (final nextOwner in <String?>['B', null]) {
    testWidgets(
      'RecordScreen does not navigate A summary after reentrant switch to $nextOwner',
      (tester) async {
        final h = _Harness();
        addTearDown(h.close);
        await h.prepare();
        final first = h.container.listen(workoutSessionProvider, (_, state) {
          if (state.status == RecordingState.finished) {
            h.container.read(h.owner.notifier).state = nextOwner;
          }
        });
        final routes = _Routes();
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: h.container,
            child: MaterialApp(
              navigatorObservers: [routes],
              home: const RecordScreen(
                activityType: 'Walking',
                requireGps: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await h.notifier.stopWorkout();
        await tester.pump();
        expect(
          routes.replacements,
          0,
          reason: 'foreign owner cannot acknowledge A summary',
        );
        expect(find.byType(WorkoutSummaryScreen), findsNothing);
        expect(h.repo.remoteAttempts, isEmpty);
        expect(
          h.container.read(workoutSessionProvider).status,
          RecordingState.error,
        );
        first.close();
        await tester.pumpWidget(const SizedBox());
        h.close();
        await tester.pump(const Duration(milliseconds: 1));
      },
    );
  }
  for (final nextOwner in <String?>['B', null]) {
    testWidgets(
      'actual auth provider re-entry after reentrant switch to $nextOwner',
      (tester) async {
        final h = _Harness(actualAuth: true);
        h.coordinator.finalizationSucceeds = true;
        addTearDown(h.close);
        await h.prepare();
        final first = h.container.listen(workoutSessionProvider, (_, state) {
          if (state.status == RecordingState.finished) {
            h.authFeed.change(nextOwner);
          }
        });
        final routes = _Routes();
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: h.container,
            child: MaterialApp(
              navigatorObservers: [routes],
              home: const RecordScreen(
                activityType: 'Walking',
                requireGps: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await h.notifier.stopWorkout();
        await tester.pump();
        expect(
          routes.replacements,
          0,
          reason: 'foreign owner cannot acknowledge A summary',
        );
        expect(find.byType(WorkoutSummaryScreen), findsNothing);
        expect(h.repo.remoteAttempts, isEmpty);
        expect(
          h.repo.syncAttempts,
          isEmpty,
          reason: 'foreign owner must not launch A outbox synchronization',
        );
        expect(
          h.container.read(workoutSessionProvider).status,
          RecordingState.error,
        );
        final frozen = h.repo.attempts.last;
        expect(frozen.id, _Harness.id);
        expect(
          h.history.attempts,
          everyElement((row) => row.current == 'A' && row.owner == 'A'),
        );
        expect(h.coordinator.events, isEmpty);
        first.close();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.textContaining('another account'),
          findsOneWidget,
          reason: 'B guard must actually render before A returns',
        );
        h.authFeed.change('A');
        await tester.pump();
        expect(find.textContaining('another account'), findsNothing);
        final retry = find.textContaining(
          RegExp(r'^(Retry save|Thử lưu lại)$'),
        );
        expect(retry, findsOneWidget);
        await tester.tap(retry);
        await tester.pump();
        expect(routes.replacements, 1, reason: 'same owner retry may navigate');
        expect(
          h.repo.attempts.last,
          same(frozen),
          reason: 'retry must retain the frozen session',
        );
        expect(h.repo.attempts.last.userId, 'A');
        // Native retry hands the persisted session to the durable outbox.
        expect(h.coordinator.events, isEmpty);
        expect(h.repo.remoteAttempts, isEmpty);
        expect(h.repo.syncAttempts, hasLength(1));
        final sync = h.repo.syncAttempts.single;
        expect(sync.current, 'A');
        expect(sync.sessions, [same(frozen)]);
        expect(
          sync.sessions,
          everyElement(
            isA<WorkoutSession>().having(
              (session) => session.userId,
              'owner',
              sync.current,
            ),
          ),
        );
        expect(h.history.attempts, contains((current: 'A', owner: 'A')));
        expect(
          h.history.attempts,
          everyElement(
            (({String? current, String owner}) row) =>
                row.current == 'A' && row.owner == 'A',
          ),
        );
        expect(h.history.created, greaterThanOrEqualTo(2));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        h.close();
        await tester.pump(const Duration(milliseconds: 1));
      },
    );
  }
  testWidgets(
    'RecordScreen navigates once for same-owner completion and matching session',
    (tester) async {
      final h = _Harness();
      addTearDown(h.close);
      await h.prepare();
      final routes = _Routes();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: h.container,
          child: MaterialApp(
            navigatorObservers: [routes],
            home: const RecordScreen(
              activityType: 'Walking',
              requireGps: false,
            ),
          ),
        ),
      );
      await tester.pump();
      await h.notifier.stopWorkout();
      await tester.pump();
      expect(routes.replacements, 1);
      expect(h.notifier.canAcknowledgeFinished(_Harness.id), isTrue);
      expect(h.notifier.canAcknowledgeFinished('different-session'), isFalse);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      h.close();
      await tester.pump();
    },
  );

  testWidgets(
    'queued A summary is hidden after a later finished listener switches to B',
    (tester) async {
      final h = _Harness();
      addTearDown(h.close);
      await h.prepare();
      final routes = _Routes();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: h.container,
          child: MaterialApp(
            navigatorObservers: [routes],
            home: const RecordScreen(
              activityType: 'Walking',
              requireGps: false,
            ),
          ),
        ),
      );
      await tester.pump();
      final later = h.container.listen(workoutSessionProvider, (_, state) {
        if (state.status == RecordingState.finished) {
          h.container.read(h.owner.notifier).state = 'B';
        }
      });
      await h.notifier.stopWorkout();
      expect(
        routes.replacements,
        1,
        reason: 'A was current when route was accepted',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.byType(WorkoutSummaryScreen),
        findsNothing,
        reason: 'the queued builder must recheck the owner',
      );
      h.container.read(h.owner.notifier).state = 'A';
      await tester.pump();
      expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
      h.container.read(h.owner.notifier).state = 'B';
      await tester.pump();
      expect(find.byType(WorkoutSummaryScreen), findsNothing);
      h.container.read(h.owner.notifier).state = 'A';
      await tester.pump();
      expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
      later.close();
      await tester.pumpWidget(const SizedBox());
      h.close();
      await tester.pump(const Duration(milliseconds: 1));
    },
  );
}
