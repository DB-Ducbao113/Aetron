import 'dart:io';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/home_weekly_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/workout_share_card_sheet.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_canvas.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_exporter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_aspect_selector.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'dart:convert';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:fitness_exercise_application/core/services/notification_scheduler.dart';
import 'package:fitness_exercise_application/core/services/notification_state_store.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_metrics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_caption_builder.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_date_helpers.dart';
import 'package:fitness_exercise_application/features/history/presentation/models/history_range.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutSession session(
  DateTime date, {
  String id = 'row',
  double km = 2,
  double kcal = 50,
  String status = 'legacy',
}) => WorkoutSession(
  id: id,
  userId: 'owner',
  activityType: 'walking',
  startedAt: date,
  endedAt: date.add(const Duration(minutes: 10)),
  createdAt: date,
  durationSec: 600,
  distanceKm: km,
  caloriesKcal: kcal,
  steps: 1000,
  avgSpeedKmh: 12,
  mode: 'outdoor',
  routeMatchMetricsJson:
      '{"achievement_eligibility":{"version":1,"authority":"server","status":"$status"}}',
);
MeasurementCoverage coverage(MetricAvailabilityStatus status) =>
    MeasurementCoverage(
      elapsedActiveMs: 60000,
      manualPausedMs: 0,
      supportedMovingMs: 30000,
      confirmedStationaryMs: 0,
      unknownActiveMs: 30000,
      coverageCompleteness: CoverageCompleteness.partial,
      movingAvailability: MovingAvailability.partial,
      movingSupportSources: [MovingSupportSource.gpsAcceptedEdgeTicks],
      stationaryEvidenceBasis: StationaryEvidenceBasis.none,
      clockBasis: const CoverageClockBasis(
        captureClockMapping: CaptureClockMapping.compatibleUtcWall,
        wallClockReversalObserved: false,
      ),
      distanceTimeAlignment: DistanceTimeAlignment.unalignedPartialOrAggregate,
      metricAvailability: CoverageMetricAvailability(
        distance: MetricAvailabilityStatus.available,
        avgSpeed: MetricAvailabilityStatus.available,
        avgPace: MetricAvailabilityStatus.available,
        movingSpeed: MetricAvailabilityStatus.unavailable,
        movingPace: MetricAvailabilityStatus.unavailable,
        cadence: MetricAvailabilityStatus.unavailable,
        calories: status,
        maxSpeed: MetricAvailabilityStatus.unavailable,
      ),
      weightKgUsed: 60,
      weightProvenance: WeightProvenance.userProfile,
      energyBasis: EnergyBasis.grossCompendium2024_1kcalPerKgH,
      metCodeUsed: '17190',
      metValueUsed: 3.5,
    );
ShareCardMetrics metrics(
  int kcal,
  AppLanguage lang,
  MetricAvailabilityStatus status,
) => ShareCardMetrics.resolve(
  activityType: 'walking',
  distanceKm: 0.05,
  durationSeconds: 60,
  avgSpeedKmh: 3,
  calories: kcal,
  steps: 20,
  useMetricUnits: true,
  currentLang: lang,
  coverage: coverage(status),
  startedAt: DateTime(2026, 12, 13, 23, 58),
);

class DeliveryLog {
  final bodies = <int, String>{};
  final cancelled = <int>[];
  int cancelAllCount = 0;
  late final delivery = NotificationDelivery(
    scheduleZoned:
        ({
          required id,
          required title,
          required body,
          required scheduledDate,
          required payload,
          bool isAchievement = false,
        }) async {
          bodies[id] = body;
        },
    showInstant:
        ({required id, required title, required body, required payload}) async {
          bodies[id] = body;
        },
    cancel: (id) async {
      cancelled.add(id);
      bodies.remove(id);
    },
    cancelAll: () async {
      cancelAllCount++;
      bodies.clear();
    },
  );
}

final monday = DateTime(2026, 12, 14);
UserGoal goal(GoalType type, {double target = 10}) => UserGoal(
  id: 'g',
  userId: 'owner',
  goalType: type,
  targetValue: target,
  period: GoalPeriod.weekly,
  createdAt: monday,
  updatedAt: monday,
);
Future<void> schedule(
  DeliveryLog log, {
  List<WorkoutSession> rows = const [],
  UserGoal? activeGoal,
  bool metric = true,
  bool evening = true,
  bool morning = false,
  bool inactivity = false,
  bool loaded = true,
  bool authenticated = true,
  String? userId,
  bool streakEnabled = false,
  int streak = 0,
  bool achievements = false,
  NotificationStateStore? store,
}) => NotificationScheduler.refreshSchedules(
  notificationsEnabled: true,
  workoutRemindersEnabled: morning,
  morningReminderTime: '08:00',
  goalProgressEnabled: true,
  eveningCheckInEnabled: evening,
  eveningCheckInTime: '20:00',
  achievementEnabled: achievements,
  streakRemindersEnabled: streakEnabled,
  inactivityRemindersEnabled: inactivity,
  quietHoursEnabled: false,
  quietHoursStart: '22:00',
  quietHoursEnd: '07:00',
  lang: AppLanguage.en,
  workouts: rows,
  activeGoal: activeGoal,
  currentStreak: streak,
  useMetricUnits: metric,
  hasLoadedWorkouts: loaded,
  referenceTime: monday.add(const Duration(hours: 12)),
  delivery: log.delivery,
  stateStore: store ?? NotificationStateStore(),
  userId: userId,
  isAuthenticated: authenticated,
);

class Rows extends WorkoutList {
  Rows(this.rows);
  final List<WorkoutSession> rows;
  @override
  Future<List<WorkoutSession>> build() async => rows;
}

class English extends AppLanguageNotifier {
  English() {
    state = AppLanguage.en;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final heldId in [101, 102, 103]) {
    for (final ordering in [
      'same turn',
      'stale first',
      'current first',
      'current done',
    ]) {
      test('R3e late schedule $heldId at 104: $ordering', () async {
        final entered = Completer<void>(), release = Completer<void>();
        final at104 = Completer<void>(), finish104 = Completer<void>();
        final log = _AchievementRaceDelivery();
        final store = _CountingAchievementStore();
        log.beforeSchedule = (id) async {
          if (id != heldId) return;
          log.beforeSchedule = null;
          entered.complete();
          await release.future;
        };
        log.beforeCancel = (id) async {
          if (id != 104) return;
          log.beforeCancel = null;
          at104.complete();
          await finish104.future;
        };
        Future<void> refresh(
          String owner,
        ) => NotificationScheduler.refreshSchedules(
          userId: owner,
          notificationsEnabled: true,
          workoutRemindersEnabled: true,
          morningReminderTime: '08:00',
          goalProgressEnabled: true,
          eveningCheckInEnabled: true,
          eveningCheckInTime: '20:00',
          achievementEnabled: owner == 'B',
          streakRemindersEnabled: true,
          inactivityRemindersEnabled: true,
          quietHoursEnabled: false,
          quietHoursStart: '22:00',
          quietHoursEnd: '07:00',
          lang: AppLanguage.en,
          workouts: owner == 'B' ? [session(monday).copyWith(userId: 'B')] : [],
          activeGoal: goal(GoalType.distance, target: owner == 'B' ? 1 : 10),
          currentStreak: 2,
          useMetricUnits: true,
          referenceTime: monday.add(const Duration(hours: 12)),
          delivery: log.delivery,
          stateStore: store,
        );
        final old = refresh('A');
        await entered.future;
        final current = refresh('B');
        await at104.future;
        if (ordering == 'same turn') {
          release.complete();
          finish104.complete();
        } else if (ordering == 'stale first') {
          release.complete();
          await Future<void>.delayed(Duration.zero);
          finish104.complete();
        } else {
          finish104.complete();
          if (ordering == 'current done') await current;
          release.complete();
        }
        await Future.wait([old, current]);
        expect(log.contents.keys.toSet(), {105});
        expect(store.marks['B'], 1);
        expect(
          log.shown,
          hasLength(1),
          reason: 'schedule repair must not replay 105',
        );
        await refresh('B');
        expect(log.contents.keys.toSet(), {105});
        expect(log.shown, hasLength(1));
        expect(store.marks['B'], 1);
      });
    }
  }
  for (final held in ['show105', 'clearAll']) {
    for (final staleFirst in [true, false]) {
      test(
        'R3e late $held during B 105 settlement staleFirst=$staleFirst',
        () async {
          final entered = Completer<void>(), release = Completer<void>();
          final atB = Completer<void>(), finishB = Completer<void>();
          final log = _AchievementRaceDelivery();
          final store = _CountingAchievementStore();
          Future<void> holdOld() async {
            entered.complete();
            await release.future;
          }

          if (held == 'show105') {
            log.beforeShow = () async {
              log.beforeShow = null;
              await holdOld();
            };
          } else {
            log.beforeClear = () async {
              log.beforeClear = null;
              await holdOld();
            };
          }
          final old = held == 'show105'
              ? _refreshAchievementOwner(log, store, 'A', enabled: true)
              : NotificationScheduler.invalidateAndCancelForAuthChange(
                  delivery: log.delivery,
                );
          await entered.future;
          log.afterShow = () async {
            log.afterShow = null;
            atB.complete();
            await finishB.future;
          };
          final current = _refreshAchievementOwner(
            log,
            store,
            'B',
            enabled: true,
          );
          await atB.future;
          final expected = log.contents[105];
          expect(expected, isNotNull);
          if (staleFirst) {
            release.complete();
            await Future<void>.delayed(Duration.zero);
            expect(log.contents[105], isNot(expected));
            finishB.complete();
          } else {
            finishB.complete();
            await current;
            release.complete();
          }
          await Future.wait([old, current]);
          expect(log.contents, {105: expected});
          expect(store.marks['B'], 1);
          final shows = log.shown.length;
          await _refreshAchievementOwner(log, store, 'B', enabled: true);
          expect(log.contents, {105: expected});
          expect(
            log.shown,
            hasLength(shows),
            reason: 'repair versions drained',
          );
          expect(store.marks['B'], 1);
        },
      );
    }
  }
  for (final path in [
    'auth change',
    'unauthenticated',
    'disabled',
    'new owner',
  ]) {
    for (final held in ['schedule101', 'show105']) {
      test('R3e late $held during $path cancelAll settlement', () async {
        final entered = Completer<void>(), release = Completer<void>();
        final clearing = Completer<void>(), finishClear = Completer<void>();
        final log = _AchievementRaceDelivery();
        final store = _CountingAchievementStore();
        Future<void> holdOld() async {
          entered.complete();
          await release.future;
        }

        if (held == 'show105') {
          log.beforeShow = () async {
            log.beforeShow = null;
            await holdOld();
          };
        } else {
          log.beforeSchedule = (id) async {
            if (id != 101) return;
            log.beforeSchedule = null;
            await holdOld();
          };
        }
        final old = _refreshAchievementOwner(
          log,
          store,
          'A',
          enabled: held == 'show105',
          morning: held == 'schedule101',
        );
        await entered.future;
        log.afterClear = () async {
          log.afterClear = null;
          clearing.complete();
          await finishClear.future;
        };
        Future<void> refresh() => path == 'auth change'
            ? NotificationScheduler.invalidateAndCancelForAuthChange(
                delivery: log.delivery,
              )
            : _refreshAchievementOwner(
                log,
                store,
                path == 'new owner' ? 'B' : 'A',
                authenticated: path != 'unauthenticated',
                notifications: path != 'disabled',
              );
        final current = refresh();
        await clearing.future;
        release.complete();
        finishClear.complete();
        await Future.wait([old, current]);
        expect(log.contents, isEmpty);
        expect(store.marks, isEmpty);
        final shows = log.shown.length;
        await refresh();
        expect(log.contents, isEmpty);
        expect(log.shown, hasLength(shows));
      });
    }
  }
  test('R3d late show while B marks sent retains achievement repair', () async {
    final showing = Completer<void>(), show = Completer<void>();
    final marking = Completer<void>(), mark = Completer<void>();
    final log = _AchievementRaceDelivery();
    final store = _HeldAchievementMarkStore(marking, mark);
    log.beforeShow = () async {
      log.beforeShow = null;
      showing.complete();
      await show.future;
    };
    final old = _refreshAchievementOwner(log, store, 'A', enabled: true);
    await showing.future;
    final current = _refreshAchievementOwner(log, store, 'B', enabled: true);
    await marking.future;
    final bContent = log.contents[105];
    show.complete();
    await Future<void>.delayed(Duration.zero);
    expect(log.contents[105], isNot(bContent));
    mark.complete();
    await Future.wait([old, current]);
    expect(log.contents[105], bContent);
    expect(store.marks['B'], 1);
    expect(log.shown, hasLength(3));
  });
  for (final held in ['show105', 'clearAll']) {
    for (final supersede in [false, true]) {
      test('R3d B01 queued $held repair supersede=$supersede', () async {
        final entered = Completer<void>(), release = Completer<void>();
        final cancelling = Completer<void>(), cancel = Completer<void>();
        final log = _AchievementRaceDelivery();
        final store = _CountingAchievementStore();
        var hold = true;
        Future<void> barrier() async {
          if (!hold) return;
          hold = false;
          entered.complete();
          await release.future;
        }

        if (held == 'show105') {
          log.beforeShow = barrier;
        } else {
          log.beforeClear = barrier;
        }
        Future<void> refresh(String owner) => _refreshAchievementOwner(
          log,
          store,
          owner,
          enabled: owner == (held == 'show105' ? 'A' : 'B'),
        );
        final old = held == 'show105'
            ? refresh('A')
            : NotificationScheduler.invalidateAndCancelForAuthChange(
                delivery: log.delivery,
              );
        await entered.future;
        if (held == 'show105') {
          await NotificationScheduler.invalidateAndCancelForAuthChange(
            delivery: log.delivery,
          );
        }
        await refresh('B');
        final expected = Map.of(log.contents);
        expect(expected.keys.toSet(), held == 'show105' ? <int>{} : {105});
        log.beforeCancel = (id) async {
          if (id != 101) return;
          log.beforeCancel = null;
          cancelling.complete();
          await cancel.future;
        };
        final busy = refresh('B');
        await cancelling.future;
        release.complete();
        // Drain the stale completion so its repair queues behind busy's 101.
        await Future<void>.delayed(Duration.zero);
        expect(log.contents.keys.toSet(), held == 'show105' ? {105} : <int>{});
        if (supersede) await refresh('B');
        cancel.complete();
        await Future.wait([busy, old]);
        if (!supersede) await refresh('B');
        expect(log.contents, expected);
        expect(store.marks['B'] ?? 0, held == 'show105' ? 0 : 1);
        final shows = log.shown.length;
        await refresh('B');
        expect(log.contents, expected);
        expect(log.shown, hasLength(shows), reason: 'repair flags drained');
      });
    }
  }
  for (final overlap in [false, true]) {
    test('R3d B02 restored B cannot leak to C overlap=$overlap', () async {
      final clearing = Completer<void>(), clear = Completer<void>();
      final restoring = Completer<void>(), restore = Completer<void>();
      final log = _AchievementRaceDelivery();
      final store = _CountingAchievementStore();
      log.beforeClear = () async {
        log.beforeClear = null;
        clearing.complete();
        await clear.future;
      };
      log.beforeShow = () async {
        if (log.shown.length != 1) return;
        restoring.complete();
        await restore.future;
      };
      final old = NotificationScheduler.invalidateAndCancelForAuthChange(
        delivery: log.delivery,
      );
      await clearing.future;
      await _refreshAchievementOwner(log, store, 'B', enabled: true);
      final bContent = log.contents[105];
      expect(bContent, isNotNull);
      expect(store.marks['B'], 1);
      clear.complete();
      await restoring.future;
      expect(log.contents, isEmpty);
      if (overlap) await _refreshAchievementOwner(log, store, 'C');
      restore.complete();
      await old;
      if (!overlap) await _refreshAchievementOwner(log, store, 'C');
      expect(log.contents, isEmpty, reason: 'C does not own B achievement');
      expect(log.shown, [bContent, bContent]);
      expect(store.marks['B'], 1);
      expect(store.marks['C'], isNull);
      for (final owner in ['D', 'E', 'F']) {
        await _refreshAchievementOwner(log, store, owner);
        expect(log.contents, isEmpty);
        expect(log.shown, hasLength(2));
      }
    });
  }
  for (final switchUser in [false, true]) {
    test(
      'R3 S6-B02 A1-11 A1-12 late A cannot replace ${switchUser ? "B" : "logout"}',
      () async {
        final entered = Completer<void>();
        final release = Completer<void>();
        final ids = <int>{};
        var hold = true;
        final delivery = NotificationDelivery(
          scheduleZoned:
              ({
                required id,
                required title,
                required body,
                required scheduledDate,
                required payload,
                bool isAchievement = false,
              }) async {
                if (hold && id == 101) {
                  hold = false;
                  entered.complete();
                  await release.future;
                }
                ids.add(id);
              },
          showInstant:
              ({
                required id,
                required title,
                required body,
                required payload,
              }) async {},
          cancel: (id) async {
            ids.remove(id);
          },
          cancelAll: () async {
            ids.clear();
          },
        );
        Future<void> refresh(String? owner, {bool morning = true}) =>
            NotificationScheduler.refreshSchedules(
              userId: owner,
              isAuthenticated: owner != null,
              notificationsEnabled: true,
              workoutRemindersEnabled: morning,
              morningReminderTime: '08:00',
              goalProgressEnabled: false,
              eveningCheckInEnabled: owner == 'B',
              eveningCheckInTime: '20:00',
              achievementEnabled: false,
              streakRemindersEnabled: true,
              inactivityRemindersEnabled: false,
              quietHoursEnabled: false,
              quietHoursStart: '22:00',
              quietHoursEnd: '07:00',
              lang: AppLanguage.en,
              workouts: [],
              activeGoal: null,
              currentStreak: 2,
              useMetricUnits: true,
              delivery: delivery,
            );
        final old = refresh('A');
        await entered.future;
        await refresh(switchUser ? 'B' : null, morning: false);
        expect(ids, switchUser ? {103} : isEmpty);
        release.complete();
        await old;
        expect(ids, switchUser ? {103} : isEmpty);
      },
    );
  }
  for (final viaLogout in [false, true]) {
    for (final held in ['show105', 'clearAll']) {
      for (final bEnabled in held == 'show105' ? [false, true] : [true]) {
        for (final delayed in [false, true]) {
          test(
            'R3c $held logout=$viaLogout B-enabled=$bEnabled delayed=$delayed',
            () async {
              final entered = Completer<void>(), release = Completer<void>();
              final contents =
                  <int, ({String title, String body, String payload})>{};
              final shown = <String>[];
              final store = _CountingAchievementStore();
              var hold = false;
              Future<void> barrier(String kind) async {
                if (!hold || kind != held) return;
                hold = false;
                entered.complete();
                if (delayed) await release.future;
              }

              final delivery = NotificationDelivery(
                scheduleZoned:
                    ({
                      required id,
                      required title,
                      required body,
                      required scheduledDate,
                      required payload,
                      bool isAchievement = false,
                    }) async {
                      contents[id] = (
                        title: title,
                        body: body,
                        payload: payload,
                      );
                    },
                showInstant:
                    ({
                      required id,
                      required title,
                      required body,
                      required payload,
                    }) async {
                      await barrier('show105');
                      shown.add(body);
                      contents[id] = (
                        title: title,
                        body: body,
                        payload: payload,
                      );
                    },
                cancel: (id) async {
                  contents.remove(id);
                },
                cancelAll: () async {
                  await barrier('clearAll');
                  contents.clear();
                },
              );
              Future<void> refresh(String owner, {bool enabled = false}) =>
                  NotificationScheduler.refreshSchedules(
                    userId: owner,
                    notificationsEnabled: true,
                    workoutRemindersEnabled: false,
                    morningReminderTime: '08:00',
                    goalProgressEnabled: false,
                    eveningCheckInEnabled: false,
                    eveningCheckInTime: '20:00',
                    achievementEnabled: enabled,
                    streakRemindersEnabled: false,
                    inactivityRemindersEnabled: false,
                    quietHoursEnabled: false,
                    quietHoursStart: '22:00',
                    quietHoursEnd: '07:00',
                    lang: owner == 'A' ? AppLanguage.vi : AppLanguage.en,
                    workouts: [session(monday).copyWith(userId: owner)],
                    activeGoal: goal(GoalType.distance, target: 1),
                    currentStreak: 0,
                    useMetricUnits: true,
                    referenceTime: monday.add(const Duration(hours: 12)),
                    delivery: delivery,
                    stateStore: store,
                  );
              await NotificationScheduler.invalidateAndCancelForAuthChange(
                delivery: delivery,
              );
              // Establish A first so the held clear belongs to logout or A→B.
              await refresh('A');
              hold = true;
              final old = held == 'show105'
                  ? refresh('A', enabled: true)
                  : viaLogout
                  ? NotificationScheduler.invalidateAndCancelForAuthChange(
                      delivery: delivery,
                    )
                  : refresh('B');
              await entered.future;
              if (!delayed) await old;
              if (held == 'show105' && viaLogout) {
                await NotificationScheduler.invalidateAndCancelForAuthChange(
                  delivery: delivery,
                );
              }
              await refresh('B', enabled: bEnabled);
              final expected = Map.of(contents);
              expect(contents.keys.toSet(), bEnabled ? {105} : <int>{});
              final bContent = contents[105];
              final bShows = shown
                  .where((body) => body == bContent?.body)
                  .length;
              expect(store.marks['B'] ?? 0, bEnabled ? 1 : 0);
              release.complete();
              await old;
              expect(contents, expected, reason: 'stale A must not replace B');
              final restored = delayed && bEnabled ? 1 : 0;
              expect(
                shown.where((body) => body == bContent?.body).length,
                bShows + restored,
              );
              expect(store.marks['B'] ?? 0, bEnabled ? 1 : 0);
              expect(store.isAchievementSentToday(userId: 'B'), bEnabled);
              await refresh('B', enabled: bEnabled);
              expect(contents, expected);
              expect(
                shown.where((body) => body == bContent?.body).length,
                bShows + restored,
              );
              expect(store.marks['B'] ?? 0, bEnabled ? 1 : 0);
            },
          );
        }
      }
    }
  }
  for (final heldId in [101, 102, 103, 104]) {
    test(
      'R3b late A ID $heldId preserves B achievement without replay',
      () async {
        final entered = Completer<void>(), release = Completer<void>();
        final ids = <int>{};
        var hold = true, shown = 0, cleared = 0;
        final delivery = NotificationDelivery(
          scheduleZoned:
              ({
                required id,
                required title,
                required body,
                required scheduledDate,
                required payload,
                bool isAchievement = false,
              }) async {
                if (hold && id == heldId) {
                  hold = false;
                  entered.complete();
                  await release.future;
                }
                ids.add(id);
              },
          showInstant:
              ({
                required id,
                required title,
                required body,
                required payload,
              }) async {
                shown++;
                ids.add(id);
              },
          cancel: (id) async {
            ids.remove(id);
          },
          cancelAll: () async {
            cleared++;
            ids.clear();
          },
        );
        Future<void> refresh(
          String owner,
        ) => NotificationScheduler.refreshSchedules(
          userId: owner,
          notificationsEnabled: true,
          workoutRemindersEnabled: true,
          morningReminderTime: '08:00',
          goalProgressEnabled: true,
          eveningCheckInEnabled: true,
          eveningCheckInTime: '20:00',
          achievementEnabled: owner == 'B',
          streakRemindersEnabled: true,
          inactivityRemindersEnabled: true,
          quietHoursEnabled: false,
          quietHoursStart: '22:00',
          quietHoursEnd: '07:00',
          lang: AppLanguage.en,
          workouts: owner == 'B' ? [session(monday).copyWith(userId: 'B')] : [],
          activeGoal: goal(GoalType.distance, target: owner == 'B' ? 1 : 10),
          currentStreak: 2,
          useMetricUnits: true,
          delivery: delivery,
          referenceTime: monday.add(const Duration(hours: 12)),
        );
        final old = refresh('A');
        await entered.future;
        await refresh('B');
        expect(ids, {105});
        final ownerClears = cleared;
        release.complete();
        await old;
        expect(ids, {105});
        expect(shown, 1);
        expect(cleared, ownerClears);
        await refresh('B');
        expect(ids, {105});
        expect(shown, 1);
        expect(cleared, ownerClears);
      },
    );
  }
  test(
    'R3 A1-13 recent workout cancels preexisting inactivity reminder',
    () async {
      final log = DeliveryLog();
      await schedule(log, inactivity: true, userId: 'owner');
      expect(log.bodies.keys, contains(104));
      await schedule(
        log,
        inactivity: true,
        userId: 'owner',
        rows: [session(monday)],
      );
      expect(log.bodies.keys, isNot(contains(104)));
      expect(log.cancelled, contains(104));
    },
  );
  for (final branch in ['loading', 'disabled', 'cooldown']) {
    test('R3 A1-13 $branch explicitly cancels inactivity ID 104', () async {
      final log = DeliveryLog()..bodies[104] = 'stale';
      final store = NotificationStateStore(userId: 'owner');
      if (branch == 'cooldown') {
        await store.markInactivityNotificationSent(userId: 'owner');
      }
      await schedule(
        log,
        inactivity: branch != 'disabled',
        loaded: branch != 'loading',
        store: store,
        userId: 'owner',
      );
      expect(log.cancelled, contains(104));
      expect(log.bodies.keys, isNot(contains(104)));
    });
  }
  test(
    'R3 A1-12 superseded store init aborts without touching new owner schedules',
    () async {
      final entered = Completer<void>(), release = Completer<void>();
      final log = DeliveryLog();
      final old = schedule(
        log,
        userId: 'A',
        morning: true,
        store: _HeldNotificationStore(entered, release),
      );
      await entered.future;
      await schedule(log, userId: 'B', morning: true);
      final cancellations = log.cancelAllCount;
      release.complete();
      await old;
      expect(log.cancelAllCount, cancellations);
      expect(log.bodies.keys, contains(101));
    },
  );
  test('R3 S6-S01 all Settings auth failures fail closed', () {
    for (final path in [
      'lib/features/settings/presentation/screens/settings_screen.dart',
      'lib/features/settings/presentation/widgets/notifications/notification_prefs_coordinator.dart',
      'lib/features/settings/presentation/widgets/settings/settings_actions_helper.dart',
    ]) {
      expect(
        File(path).readAsStringSync(),
        contains('var isAuthenticated = false;'),
        reason: path,
      );
    }
  });
  test('S3-10 Monday 00:00 counts canonical workouts only', () async {
    final log = DeliveryLog();
    await schedule(
      log,
      rows: [
        session(monday, id: 'credited'),
        session(
          monday.add(const Duration(hours: 1)),
          id: 'pending',
          km: 99,
          status: 'pending',
        ),
      ],
      activeGoal: goal(GoalType.distance),
    );
    expect(log.bodies[102], contains('8.0 km'));
  });
  test('S3-11 Imperial remaining distance converts km to mi', () async {
    final log = DeliveryLog();
    await schedule(log, activeGoal: goal(GoalType.distance), metric: false);
    expect(log.bodies[102], contains('6.2 mi'));
  });
  for (final achieved in [false, true]) {
    test(
      'S3-12 cancels stale evening notification achieved=$achieved',
      () async {
        final log = DeliveryLog();
        log.bodies[103] = 'stale';
        await schedule(
          log,
          rows: achieved
              ? [session(monday.add(const Duration(hours: 1)), km: 10)]
              : [],
          activeGoal: achieved ? goal(GoalType.distance) : null,
        );
        expect(log.cancelled, contains(103));
        expect(log.bodies.containsKey(103), isFalse);
      },
    );
  }

  for (final lang in [AppLanguage.vi, AppLanguage.en]) {
    for (final (kcal, expected) in [(0, '<1 kcal'), (12, '~12 kcal')]) {
      test('S2-03 partial $kcal ${lang.name}', () {
        final m = metrics(kcal, lang, MetricAvailabilityStatus.partialEstimate);
        expect(m.caloriesDisplay, expected);
        expect(
          formatShareCaptionFromMetrics(m, currentLang: lang),
          contains(
            lang == AppLanguage.vi
                ? 'Chỉ phần GPS đủ dữ liệu'
                : 'Supported GPS portion only',
          ),
        );
      });
    }
  }
  for (final range in [
    HistoryRange.week,
    HistoryRange.month,
    HistoryRange.year,
  ]) {
    test('S2-11 calendar ${range.name} excludes extra day', () {
      final now = DateTime(2026, 12, 14, 23, 59, 59);
      final days = switch (range) {
        HistoryRange.week => 7,
        HistoryRange.month => 30,
        _ => 365,
      };
      final first = DateTime(now.year, now.month, now.day - days + 1);
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      final rows = [
        session(first.subtract(const Duration(microseconds: 1)), id: 'outside'),
        session(first, id: 'first'),
        session(
          tomorrow.subtract(const Duration(microseconds: 1)),
          id: 'today',
        ),
        session(tomorrow, id: 'future'),
      ];
      expect(
        filterHistoryByRangeSorted(rows, range, now: now).map((w) => w.id),
        ['today', 'first'],
      );
    });
  }
  for (final date in [DateTime(2026, 3, 12), DateTime(2026, 11, 5)]) {
    test('S2-12 analytics includes first calendar day $date', () {
      final first = DateTime(date.year, date.month, date.day - 6);
      expect(
        filterAnalyticsWorkouts([session(first)], TimePeriod.week, now: date),
        hasLength(1),
      );
    });
  }
  for (final status in [
    MetricAvailabilityStatus.available,
    MetricAvailabilityStatus.unavailable,
  ]) {
    test('S2-03 ${status.name} retains accurate scope', () {
      final m = metrics(0, AppLanguage.en, status);
      expect(
        m.caloriesDisplay,
        status == MetricAvailabilityStatus.available ? '0 kcal' : '—',
      );
      expect(m.hasPartialCalories, isFalse);
      final caption = formatShareCaptionFromMetrics(
        m,
        currentLang: AppLanguage.en,
      );
      expect(caption, isNot(contains('GPS portion')));
      expect(
        caption.contains('kcal'),
        status == MetricAvailabilityStatus.available,
      );
    });
  }
  for (final lang in [AppLanguage.en, AppLanguage.vi]) {
    for (final aspect in ShareCardAspect.values) {
      testWidgets('S2-03 partial label PNG ${aspect.name} ${lang.name}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(480, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.lightTheme,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 360,
                  child: ShareCardCanvas(
                    captureKey: key,
                    metrics: metrics(
                      0,
                      lang,
                      MetricAvailabilityStatus.partialEstimate,
                    ),
                    theme: ShareCardTheme.aetronBlue,
                    aspect: aspect,
                    isVi: lang == AppLanguage.vi,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('<1 kcal'), findsOneWidget);
        expect(
          find.text(
            lang == AppLanguage.vi
                ? 'Chỉ phần GPS đủ dữ liệu'
                : 'Supported GPS portion only',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final png = await captureShareCardPng(key, isMounted: () => true);
          final codec = await ui.instantiateImageCodec(png!);
          final image = (await codec.getNextFrame()).image;
          expect(image.width, 1080);
          expect(image.height, switch (aspect) {
            ShareCardAspect.square => 1080,
            ShareCardAspect.portrait => 1350,
            ShareCardAspect.story => 1920,
          });
          image.dispose();
          codec.dispose();
        });
      });
    }
  }
  for (final cached in [false, true]) {
    testWidgets(
      'S2-04 Summary Share preserves workout start before midnight cached=$cached',
      (tester) async {
        final started = DateTime(2026, 12, 13, 23, 58);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWithValue('owner'),
              appLanguageProvider.overrideWith((ref) => English()),
              metricUnitsPreferenceProvider.overrideWith((ref) async => true),
              workoutListProvider.overrideWith(
                () => Rows([session(started, id: 'summary')]),
              ),
            ],
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              home: WorkoutSummaryScreen(
                expectedUserId: 'owner',
                sessionId: 'summary',
                activityType: 'walking',
                trackingMode: 'outdoor',
                durationSeconds: 600,
                movingTimeSeconds: 600,
                distanceMeters: 2000,
                avgSpeedKmh: 12,
                calories: 50,
                startedAt: cached ? null : started,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final container = ProviderScope.containerOf(
          tester.element(find.byType(WorkoutSummaryScreen)),
        );
        final subscription = container.listen(workoutListProvider, (a, b) {});
        addTearDown(subscription.close);
        await container.read(workoutListProvider.future);
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Share workout').first);
        await tester.pumpAndSettle();
        final sheet = tester.widget<WorkoutShareCardSheet>(
          find.byType(WorkoutShareCardSheet),
        );
        expect(sheet.startedAt, started);
        expect(find.text('13.12.2026'), findsOneWidget);
      },
    );
  }
  for (final today in [DateTime(2026, 3, 10), DateTime(2026, 11, 3)]) {
    test('S2-12 streak current and longest cross DST $today', () async {
      final container = ProviderContainer(
        overrides: [
          localDateClockProvider.overrideWithValue(() => today),
          workoutListProvider.overrideWith(
            () => Rows([
              for (var n = 0; n < 4; n++)
                session(
                  DateTime(today.year, today.month, today.day - n),
                  id: '$n',
                ),
            ]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(workoutListProvider.future);
      final streak = container.read(streakProvider);
      expect(streak.currentStreak, 4);
      expect(streak.longestStreak, 4);
    });
    for (final period in [TimePeriod.week, TimePeriod.month]) {
      test('S2-12 comparison/subtitle calendar ${period.name} $today', () {
        final days = period == TimePeriod.week ? 7 : 30;
        final first = DateTime(today.year, today.month, today.day - days + 1);
        final previous = DateTime(
          today.year,
          today.month,
          today.day - days - days + 1,
        );
        final rows = [
          session(first, id: 'first'),
          session(previous, id: 'previous', km: 3),
        ];
        final current = filterAnalyticsWorkouts(rows, period, now: today);
        expect(current.map((w) => w.id), ['first']);
        expect(
          computeAnalyticsComparison(
            rows,
            current,
            period,
            now: today,
          ).previousDistanceKm,
          3,
        );
        expect(
          period.dateRangeSubtitle(today, false),
          startsWith(
            '${first.day.toString().padLeft(2, '0')}/${first.month.toString().padLeft(2, '0')}',
          ),
        );
      });
    }
  }
  testWidgets(
    'S2-13 midnight updates Home week, streak and Analytics without a workout change',
    (tester) async {
      var now = DateTime(2026, 12, 13, 23, 59, 59);
      final container = ProviderContainer(
        overrides: [
          localDateClockProvider.overrideWithValue(() => now),
          currentUserIdProvider.overrideWithValue('owner'),
          workoutListProvider.overrideWith(
            () => Rows([
              session(DateTime(2026, 12, 7), id: 'monday'),
              session(DateTime(2026, 12, 12), id: 'saturday'),
            ]),
          ),
        ],
      );
      await container.read(workoutListProvider.future);
      final subscription = container.listen(
        analyticsPeriodSnapshotProvider(TimePeriod.week),
        (a, b) {},
      );
      expect(container.read(homeWeeklyStatsProvider).workoutCount, 2);
      expect(container.read(streakProvider).currentStreak, 1);
      expect(subscription.read().filtered, hasLength(2));
      expect(container.read(localDateProvider), DateTime(2026, 12, 13));
      now = DateTime(2026, 12, 14);
      await tester.pump(const Duration(seconds: 1));
      expect(container.read(localDateProvider), now);
      expect(container.read(homeWeeklyStatsProvider).workoutCount, 0);
      expect(container.read(streakProvider).currentStreak, 0);
      expect(subscription.read().filtered, hasLength(1));
      subscription.close();
      container.dispose();
      await tester.pump(const Duration(days: 2));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'S2-13 manual refresh handles skipped days and cancels timer on dispose',
    (tester) async {
      var now = DateTime(2026, 12, 13, 12);
      final container = ProviderContainer(
        overrides: [localDateClockProvider.overrideWithValue(() => now)],
      );
      expect(container.read(localDateProvider), DateTime(2026, 12, 13));
      now = DateTime(2026, 12, 16, 9);
      container.read(localDateProvider.notifier).refresh();
      expect(container.read(localDateProvider), DateTime(2026, 12, 16));
      container.dispose();
      await tester.pump(const Duration(days: 4));
      expect(tester.takeException(), isNull);
    },
  );
  for (final base in [DateTime(2026, 3, 8), DateTime(2026, 11, 1)]) {
    testWidgets(
      'S2-13 rollover timer follows local midnight across DST $base',
      (tester) async {
        var now = base;
        final container = ProviderContainer(
          overrides: [localDateClockProvider.overrideWithValue(() => now)],
        );
        expect(container.read(localDateProvider), base);
        final next = DateTime(base.year, base.month, base.day + 1);
        final wait = next.difference(base);
        now = next.subtract(const Duration(milliseconds: 1));
        await tester.pump(wait - const Duration(milliseconds: 1));
        expect(container.read(localDateProvider), base);
        now = next;
        await tester.pump(const Duration(milliseconds: 1));
        expect(container.read(localDateProvider), next);
        container.dispose();
        await tester.pump(const Duration(days: 2));
        expect(tester.takeException(), isNull);
      },
    );
  }
  test('S3-10 workout goals deduplicate and exclude pending/invalid', () async {
    final log = DeliveryLog();
    final one = session(monday, id: 'one');
    await schedule(
      log,
      activeGoal: goal(GoalType.workouts, target: 5),
      rows: [
        one,
        one,
        session(monday, id: 'pending', status: 'pending'),
        session(monday, id: 'invalid', status: 'invalid'),
      ],
    );
    expect(log.bodies[102], contains('4.0 workouts'));
  });
  test(
    'S3-10 unavailable canonical calories suppress fabricated goal progress',
    () async {
      final unavailable = session(monday, id: 'unavailable', kcal: 999)
          .copyWith(
            routeMatchMetricsJson: jsonEncode({
              'achievement_eligibility': {
                'version': 1,
                'authority': 'server',
                'status': 'legacy',
              },
              'coverage': coverage(
                MetricAvailabilityStatus.unavailable,
              ).toJson(),
            }),
          );
      final log = DeliveryLog();
      await schedule(
        log,
        activeGoal: goal(GoalType.calories, target: 1000),
        rows: [unavailable],
      );
      expect(log.bodies.containsKey(102), isFalse);
      expect(log.cancelled, contains(102));
      expect(log.bodies.containsKey(103), isFalse);
    },
  );
  test('S3-10 canonical calories exclude pending sessions', () async {
    final log = DeliveryLog();
    await schedule(
      log,
      activeGoal: goal(GoalType.calories, target: 100),
      rows: [
        session(monday),
        session(monday, id: 'pending', status: 'pending', kcal: 999),
      ],
    );
    expect(log.bodies[102], contains('50.0 kcal'));
  });
  test('S3-12 disabled/completed paths cancel evening ID 103', () async {
    for (final enabled in [false, true]) {
      final log = DeliveryLog();
      log.bodies[103] = 'stale';
      await schedule(
        log,
        rows: [session(monday)],
        evening: enabled,
        streakEnabled: true,
        streak: 3,
      );
      expect(log.cancelled, contains(103));
      expect(log.bodies.containsKey(103), isFalse);
    }
  });
  test(
    'S3-12 independent streak reminder stays eligible without a goal',
    () async {
      final log = DeliveryLog();
      await schedule(log, streakEnabled: true, streak: 3);
      expect(log.bodies[103], isNotNull);
    },
  );
  test(
    'S3-13 all date/cooldown state survives A-B-A without leaking',
    () async {
      final store = NotificationStateStore();
      await store.init();
      store.setUser('A');
      await store.markWorkoutReminderSentToday();
      await store.markGoalProgressSentToday();
      await store.markEveningNotificationSentToday();
      await store.markAchievementSentToday();
      await store.markInactivityNotificationSent();
      List<bool> states() => [
        store.isWorkoutReminderSentToday(),
        store.isGoalProgressSentToday(),
        store.isEveningNotificationSentToday(),
        store.isAchievementSentToday(),
        store.isInactivityCooldownActive(),
      ];
      expect(states(), everyElement(isTrue));
      store.setUser('B');
      expect(states(), everyElement(isFalse));
      await store.markAchievementSentToday();
      store.setUser('A');
      expect(states(), everyElement(isTrue));
      await store.clearForUser('A');
      expect(states(), everyElement(isFalse));
      store.setUser('B');
      expect(store.isAchievementSentToday(), isTrue);
    },
  );
  test(
    'S3-13 explicit scopes and unscoped legacy keys remain isolated',
    () async {
      final store = NotificationStateStore();
      await store.markAchievementSentToday();
      expect(store.isAchievementSentToday(), isTrue);
      expect(store.isAchievementSentToday(userId: 'A'), isFalse);
      await store.markAchievementSentToday(userId: 'A');
      expect(store.isAchievementSentToday(userId: 'A'), isTrue);
      expect(store.isAchievementSentToday(userId: 'B'), isFalse);
      final reloaded = NotificationStateStore(userId: 'A');
      await reloaded.init();
      expect(reloaded.isAchievementSentToday(), isTrue);
    },
  );
  test(
    'S3-13 unauthenticated refresh cancels all and schedules nothing',
    () async {
      final log = DeliveryLog();
      log.bodies[103] = 'stale';
      await schedule(
        log,
        activeGoal: goal(GoalType.distance),
        authenticated: false,
      );
      expect(log.cancelAllCount, 1);
      expect(log.bodies, isEmpty);
    },
  );
  test('S3-13 scheduler scopes achievement deduplication by user', () async {
    final store = NotificationStateStore();
    final a = DeliveryLog();
    await schedule(
      a,
      activeGoal: goal(GoalType.distance, target: 1),
      rows: [session(monday)],
      achievements: true,
      userId: 'owner',
      store: store,
    );
    expect(a.bodies.containsKey(105), isTrue);
    final b = DeliveryLog();
    await schedule(
      b,
      activeGoal: goal(GoalType.distance, target: 1),
      rows: [session(monday).copyWith(userId: 'B')],
      achievements: true,
      userId: 'B',
      store: store,
    );
    expect(b.bodies.containsKey(105), isTrue);
    final again = DeliveryLog();
    await schedule(
      again,
      activeGoal: goal(GoalType.distance, target: 1),
      rows: [session(monday)],
      achievements: true,
      userId: 'owner',
      store: store,
    );
    expect(again.bodies.containsKey(105), isFalse);
  });
  test('timezone harness verifies actual DST or +07 local date semantics', () {
    final zone = Platform.environment['TZ'];
    final spring = DateTime(
      2026,
      3,
      9,
    ).difference(DateTime(2026, 3, 8)).inHours;
    final fall = DateTime(
      2026,
      11,
      2,
    ).difference(DateTime(2026, 11, 1)).inHours;
    if (zone == 'America/New_York') {
      expect(spring, 23);
      expect(fall, 25);
    }
    if (zone == 'Asia/Ho_Chi_Minh') {
      expect(spring, 24);
      expect(fall, 24);
      expect(DateTime(2026).timeZoneOffset, const Duration(hours: 7));
    }
  });
  test('S3-10 includes exactly Monday midnight', () async {
    final log = DeliveryLog();
    await schedule(
      log,
      rows: [session(monday)],
      activeGoal: goal(GoalType.distance),
    );
    expect(log.bodies[102], contains('8.0 km'));
  });
  for (final type in GoalType.values) {
    test('S3-10 per-metric server contract ${type.name}', () async {
      final valid = session(monday, id: 'valid', kcal: 99).copyWith(
        routeMatchMetricsJson: jsonEncode({
          'achievement_eligibility': {
            'version': 1,
            'authority': 'server',
            'status': 'valid',
            'evidence': {
              'credit_contract': {
                'version': 1,
                'distance': true,
                'duration': true,
                'steps': false,
                'calories': false,
                'workout': true,
                'personal_records': false,
                'distance_km': 2,
                'duration_sec': 600,
                'steps_count': null,
                'calories_kcal': null,
              },
            },
          },
        }),
      );
      final log = DeliveryLog();
      await schedule(
        log,
        activeGoal: goal(type, target: 100),
        rows: [
          valid,
          session(monday, id: 'legacy', km: 3, kcal: 30),
        ],
      );
      expect(
        log.bodies[102],
        contains(switch (type) {
          GoalType.distance => '95.0 km',
          GoalType.workouts => '98.0 workouts',
          GoalType.calories => '70.0 kcal',
        }),
      );
    });
  }
  test(
    'S3-12 a completed workout cancels evening reminder even with an incomplete goal',
    () async {
      final log = DeliveryLog();
      log.bodies[103] = 'stale';
      await schedule(
        log,
        rows: [session(monday)],
        activeGoal: goal(GoalType.distance),
      );
      expect(log.cancelled, contains(103));
      expect(log.bodies.containsKey(103), isFalse);
    },
  );
  test(
    'S3-13 switching scheduler owner cancels previous account schedules',
    () async {
      await schedule(DeliveryLog(), userId: 'switch-A');
      final b = DeliveryLog();
      b.bodies[104] = 'previous account schedule';
      await schedule(b, userId: 'switch-B');
      expect(b.cancelAllCount, 1);
      expect(b.bodies, isEmpty);
    },
  );
  test(
    'S3-13 a user switch cannot redirect an in-flight state write',
    () async {
      final store = NotificationStateStore(userId: 'write-A');
      final pending = store.markAchievementSentToday();
      store.setUser('write-B');
      await pending;
      expect(store.isAchievementSentToday(), isFalse);
      store.setUser('write-A');
      expect(store.isAchievementSentToday(), isTrue);
    },
  );
  testWidgets('S2-13 existing cached consumers observe the next calendar day', (
    tester,
  ) async {
    final actual = DateTime.now();
    var now = DateTime(actual.year, actual.month, actual.day, 23, 59, 59);
    final first = DateTime(now.year, now.month, now.day - 6);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final next = DateTime(now.year, now.month, now.day + 1);
    final container = ProviderContainer(
      overrides: [
        localDateClockProvider.overrideWithValue(() => now),
        currentUserIdProvider.overrideWithValue('owner'),
        workoutListProvider.overrideWith(
          () => Rows([
            session(first, id: 'first'),
            session(yesterday, id: 'yesterday'),
          ]),
        ),
      ],
    );
    await container.read(workoutListProvider.future);
    final subscription = container.listen(
      analyticsPeriodSnapshotProvider(TimePeriod.week),
      (a, b) {},
    );
    expect(subscription.read().filtered, hasLength(2));
    expect(container.read(streakProvider).currentStreak, 1);
    now = next;
    await tester.pump(const Duration(seconds: 1));
    expect(subscription.read().filtered, hasLength(1));
    expect(container.read(streakProvider).currentStreak, 0);
    subscription.close();
    container.dispose();
    await tester.pump(const Duration(milliseconds: 1));
  });
}

class _HeldNotificationStore extends NotificationStateStore {
  _HeldNotificationStore(this.entered, this.release);
  final Completer<void> entered;
  final Completer<void> release;
  @override
  Future<void> init() async {
    entered.complete();
    await release.future;
    await super.init();
  }
}

class _CountingAchievementStore extends NotificationStateStore {
  final marks = <String?, int>{};

  @override
  Future<void> markAchievementSentToday({String? userId}) async {
    marks.update(userId, (count) => count + 1, ifAbsent: () => 1);
    await super.markAchievementSentToday(userId: userId);
  }
}

class _AchievementRaceDelivery {
  final contents = <int, ({String title, String body, String payload})>{};
  final shown = <({String title, String body, String payload})>[];
  Future<void> Function(int)? beforeSchedule;
  Future<void> Function()? beforeShow;
  Future<void> Function()? afterShow;
  Future<void> Function()? beforeClear;
  Future<void> Function()? afterClear;
  Future<void> Function(int)? beforeCancel;

  late final delivery = NotificationDelivery(
    scheduleZoned:
        ({
          required id,
          required title,
          required body,
          required scheduledDate,
          required payload,
          bool isAchievement = false,
        }) async {
          await beforeSchedule?.call(id);
          contents[id] = (title: title, body: body, payload: payload);
        },
    showInstant:
        ({required id, required title, required body, required payload}) async {
          await beforeShow?.call();
          final content = (title: title, body: body, payload: payload);
          shown.add(content);
          contents[id] = content;
          await afterShow?.call();
        },
    cancel: (id) async {
      await beforeCancel?.call(id);
      contents.remove(id);
    },
    cancelAll: () async {
      await beforeClear?.call();
      contents.clear();
      await afterClear?.call();
    },
  );
}

class _HeldAchievementMarkStore extends _CountingAchievementStore {
  _HeldAchievementMarkStore(this.entered, this.release);
  final Completer<void> entered;
  final Completer<void> release;

  @override
  Future<void> markAchievementSentToday({String? userId}) async {
    if (userId == 'B') {
      entered.complete();
      await release.future;
    }
    await super.markAchievementSentToday(userId: userId);
  }
}

Future<void> _refreshAchievementOwner(
  _AchievementRaceDelivery log,
  NotificationStateStore store,
  String owner, {
  bool enabled = false,
  bool morning = false,
  bool authenticated = true,
  bool notifications = true,
}) => NotificationScheduler.refreshSchedules(
  userId: owner,
  isAuthenticated: authenticated,
  notificationsEnabled: notifications,
  workoutRemindersEnabled: morning,
  morningReminderTime: '08:00',
  goalProgressEnabled: false,
  eveningCheckInEnabled: false,
  eveningCheckInTime: '20:00',
  achievementEnabled: enabled,
  streakRemindersEnabled: false,
  inactivityRemindersEnabled: false,
  quietHoursEnabled: false,
  quietHoursStart: '22:00',
  quietHoursEnd: '07:00',
  lang: owner == 'A' ? AppLanguage.vi : AppLanguage.en,
  workouts: morning ? [] : [session(monday).copyWith(userId: owner)],
  activeGoal: goal(GoalType.distance, target: 1),
  currentStreak: 0,
  useMetricUnits: true,
  referenceTime: monday.add(const Duration(hours: 12)),
  delivery: log.delivery,
  stateStore: store,
);
