// Trace output is intentional in this characterization.
// ignore_for_file: avoid_print

import 'dart:async';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_draw_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/force_password_upgrade_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_globe_orbit_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/athlete_setup_flow.dart';
import 'dart:convert';

import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/features/onboarding/data/welcome_preference_store.dart' as store;
import 'package:flutter/material.dart';
import 'package:fitness_exercise_application/app/bootstrap.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:flutter_test/flutter_test.dart';

import 'welcome_four_page_flow_test.dart' as fixture;

class _NoopBootstrap extends AppBootstrapService {
  _NoopBootstrap(super.ref);
  @override
  Future<void> hydrateUser(String userId) async {}
}

class _ReadStore extends InMemorySharedPreferencesStore {
  _ReadStore(this.value, {this.fail = false, this.pending, this.error}) : super.withData({});
  final Object? value;
  final bool fail;
  final Object? error;
  final Completer<Map<String, Object>>? pending;
  int reads = 0;
  @override
  Future<Map<String, Object>> getAll() {
    reads++;
    if (fail) return Future.error(error ?? StateError('injected acquisition'));
    if (pending != null) return pending!.future;
    return Future.value(value == null ? {} : {'flutter.$kWelcomeSeenPrefKey': value!});
  }
}

class _WriteStore extends InMemorySharedPreferencesStore {
  _WriteStore(this.mode, {this.pending}) : super.withData({});
  final Completer<bool>? pending;
  final String mode;
  int attempts = 0;
  @override
  Future<bool> setValue(String type, String key, Object value) {
    if (key == 'flutter.$kWelcomeSeenPrefKey') {
      attempts++;
      if (pending != null) return pending!.future;
      if (mode == 'throw') throw StateError('injected gate write');
      if (mode == 'false') return Future.value(false);
    }
    return super.setValue(type, key, value);
  }
}

class _DirectPrefs extends Fake implements SharedPreferences {
  _DirectPrefs(this.result, {this.readValue, this.readError, this.writeError});
  final Future<bool> result;
  final bool? readValue;
  final Object? readError;
  final Object? writeError;
  String? readKey;
  String? writeKey;
  bool? writeValue;
  @override
  bool? getBool(String key) {
    readKey = key;
    if (readError != null) throw readError!;
    return readValue;
  }
  @override
  Future<bool> setBool(String key, bool value) {
    writeKey = key;
    writeValue = value;
    if (writeError != null) throw writeError!;
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('helper returns the original write Future without an async hop', () async {
    final pending = Completer<bool>();
    final prefs = _DirectPrefs(pending.future);
    final result = store.writeWelcomeSeen(prefs);
    expect(identical(result, pending.future), isTrue);
    expect(prefs.writeKey, kWelcomeSeenPrefKey);
    expect(prefs.writeValue, isTrue);
    pending.complete(false);
    expect(await result, isFalse);
    final error = StateError('direct helper setter sentinel');
    final throws = _DirectPrefs(Future.value(true), writeError: error);
    expect(() => store.writeWelcomeSeen(throws), throwsA(same(error)));
  });
  test('helper reads nullable values synchronously without wrapping errors', () {
    final error = StateError('direct helper getter sentinel');
    for (final value in <bool?>[null, false, true]) {
      final prefs = _DirectPrefs(Future.value(true), readValue: value);
      expect(store.readWelcomeSeen(prefs), value);
      expect(prefs.readKey, kWelcomeSeenPrefKey);
    }
    final prefs = _DirectPrefs(Future.value(true), readError: error);
    expect(() => store.readWelcomeSeen(prefs), throwsA(same(error)));
  });
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'http://127.0.0.1:9', publishableKey: 'qa-placeholder', authOptions: const FlutterAuthClientOptions(localStorage: EmptyLocalStorage()));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  for (final mode in ['acquisition', 'wrong-type']) {
    testWidgets('R1 Gate future error $mode identity and scheduling', (tester) async {
      SharedPreferences.setMockInitialValues({}); final sentinel=StateError('gate acquisition sentinel');
      final pending=Completer<Map<String,Object>>();
      final store=_ReadStore(null, pending:pending); SharedPreferencesStorePlatform.instance=store;
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      await tester.pumpWidget(const ProviderScope(child:MaterialApp(home:WelcomeGate())));
      final future=tester.widget<FutureBuilder<bool>>(find.byType(FutureBuilder<bool>)).future!;
      Object? error; Object? otherError; StackTrace? stack;
      future.then<void>((_) {}, onError:(Object e, StackTrace _) { otherError=e; });
      future.then<void>((_) { fail('Expected error'); }, onError:(Object e, StackTrace s) { error=e; stack=s; });
      expect(error,isNull); expect(find.byType(CircularProgressIndicator),findsOneWidget);
      if (mode=='acquisition') { pending.completeError(sentinel); }
      else { pending.complete({'flutter.$kWelcomeSeenPrefKey':'wrong-type-token'}); }
      await tester.pump(); await tester.pump();
      expect(error,isNotNull); expect(identical(error,otherError),isTrue); expect(find.byType(CircularProgressIndicator),findsOneWidget);
      expect(tester.takeException(),isNull);
      if (mode=='acquisition') { expect(identical(error,sentinel),isTrue); }
      else { expect(error, isA<TypeError>()); expect(error.toString(), "type 'String' is not a subtype of type 'bool?' in type cast"); expect(stack.toString(),contains('getBool')); }
      print('TRACE R1 gate-$mode pending | release | future-error:${error.runtimeType} | sentinel-identity:${mode == "acquisition" ? identical(error,sentinel) : "not-injected"} | loading | framework-error:none');
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final first in ['Skip','Get started']) {
    testWidgets('R1 Gate cross action pending $first', (tester) async {
      SharedPreferences.setMockInitialValues({}); final pending=Completer<bool>();
      final store=_WriteStore('delayed',pending:pending); SharedPreferencesStorePlatform.instance=store;
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      await tester.pumpWidget(const ProviderScope(child:MaterialApp(home:WelcomeGate())));
      await tester.pump(); await tester.pump(const Duration(milliseconds:500));
      for (var i=0;i<3;i++) { await fixture.press(tester,find.text('Next')); }
      await tester.tap(find.text(first)); await tester.pump();
      await tester.tap(find.text(first=='Skip'?'Get started':'Skip'),warnIfMissed:false); await tester.pump();
      expect(store.attempts,1); expect(find.byType(WelcomeScreen),findsOneWidget);
      await tester.pumpWidget(const SizedBox()); pending.complete(true); await tester.pump();
      expect(tester.takeException(),isNull);
      print('TRACE R1 gate-cross first:$first | other | writes:1 | disposed | release');
    });
  }

  testWidgets('R1 startup precedes expired auth error Login', (tester) async {
    SharedPreferences.setMockInitialValues({});
    expect(Supabase.instance.client.auth.currentSession,isNull);
    final errors=<Object>[]; final sentinel=StateError('expired token sentinel');
    await runZonedGuarded<Future<void>>(() async {
    await tester.pumpWidget(const ProviderScope(child:MaterialApp(home:AuthWrapper())));
    expect(find.byKey(const ValueKey('startup-logo-draw')),findsOneWidget);
    // Synthetic auth-stream error; no backend is contacted.
    // ignore: invalid_use_of_internal_member
    Supabase.instance.client.auth.notifyException(sentinel);
    await tester.pump();
    expect(find.byKey(const ValueKey('startup-logo-draw')),findsOneWidget);
    tester.widget<AetronLogoDrawScreen>(find.byKey(const ValueKey('startup-logo-draw'))).onComplete!(); await tester.pump();
    expect(find.byKey(const ValueKey('startup-globe-orbit')),findsOneWidget);
    tester.widget<AetronGlobeOrbitScreen>(find.byKey(const ValueKey('startup-globe-orbit'))).onComplete!(); await tester.pump();
    final login=tester.widget<LoginScreen>(find.byType(LoginScreen));
    expect(login.initialErrorMessage, 'Password reset link has expired or is invalid. Please request a new one.');
    expect(errors,hasLength(1)); expect(identical(errors.single,sentinel),isTrue);
    print('TRACE R1 auth-error expired token | startup-logo | startup-globe | LoginScreen:expired-message');
    await tester.pumpWidget(const SizedBox());
    }, (error, stack) { errors.add(error); })!;
  });

  for (final mode in ['false', 'throw']) {
    testWidgets('WelcomeGate write $mode logs and routes as before', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _WriteStore(mode);
      SharedPreferencesStorePlatform.instance = store;
      final logs = <String>[];
      final oldPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null && message.startsWith('[WelcomeGate]')) logs.add(message);
      };
      addTearDown(() { debugPrint = oldPrint; SharedPreferences.setMockInitialValues({}); });
      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WelcomeGate())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await fixture.press(tester, find.text('Skip'));
      expect(store.attempts, 1);
      expect(find.byType(AuthWrapper), findsOneWidget);
      expect(logs, mode == 'false' ? isEmpty : ['[WelcomeGate] Could not persist welcome state: Bad state: injected gate write']);
      debugPrint = oldPrint;
      print('TRACE gate-$mode write:1 | logs:${logs.join(";")} | route:AuthWrapper');
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final mode in ['false', 'missing', 'wrong type', 'acquisition throw']) {
    testWidgets('WelcomeGate read $mode', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _ReadStore(mode == 'false' ? false : mode == 'wrong type' ? 'not-a-bool' : null, fail: mode == 'acquisition throw');
      SharedPreferencesStorePlatform.instance = store;
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WelcomeGate())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final welcome = find.byType(WelcomeScreen).evaluate().isNotEmpty;
      expect(welcome, mode == 'false' || mode == 'missing');
      if (!welcome) expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(store.reads, 1);
      print('TRACE gate-read-$mode acquire:1 | widget:${welcome ? "WelcomeScreen" : "CircularProgressIndicator"}');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('WelcomeGate delayed acquisition changes loading to Welcome', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final pending = Completer<Map<String, Object>>();
    final store = _ReadStore(null, pending: pending);
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WelcomeGate())));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(WelcomeScreen), findsNothing);
    pending.complete({});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(store.reads, 1);
    print('TRACE gate-delayed-acquisition loading | acquire:1 | release | WelcomeScreen');
    await tester.pumpWidget(const SizedBox());
  });

  for (final dispose in [false, true]) {
    testWidgets('WelcomeGate delayed write dispose=$dispose', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final pending = Completer<bool>();
      final store = _WriteStore('delayed', pending: pending);
      SharedPreferencesStorePlatform.instance = store;
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WelcomeGate())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(store.attempts, 1);
      expect(find.byType(WelcomeGate), findsOneWidget);
      if (dispose) await tester.pumpWidget(const SizedBox());
      pending.complete(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AuthWrapper), dispose ? findsNothing : findsOneWidget);
      expect(tester.takeException(), isNull);
      print('TRACE gate-delayed-write write:1 | pending | dispose:$dispose | release | auth:${!dispose}');
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final mode in ['wrong type']) {
    testWidgets('AuthWrapper read $mode preserves caller outcome', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _ReadStore(mode == 'wrong type' ? 'not-a-bool' : null, fail: mode == 'acquisition throw');
      SharedPreferencesStorePlatform.instance = store;
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
        'access_token': 'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln',
        'token_type': 'bearer',
        'user': {'id': 'welcome-test-user', 'user_metadata': {'password_upgraded_v1': true}}
      })));
      await tester.pumpWidget(ProviderScope(overrides: [
        appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
        hasUserProfileProvider('welcome-test-user').overrideWith((ref) async => false),
      ], child: const MaterialApp(home: AuthWrapper())));
      final errors = <String>[];
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        final e = tester.takeException();
        if (e != null) errors.add(e.runtimeType.toString());
      }
      if (mode == 'wrong type') {
        expect(errors, isNotEmpty);
        expect(errors.first, contains('TypeError'));
      } else {
        expect(errors, isEmpty);
        expect(find.byType(WelcomeScreen), findsOneWidget);
      }
      print('TRACE auth-read-$mode errors:${errors.join(",")} | welcome:${find.byType(WelcomeScreen).evaluate().isNotEmpty}');
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('public welcome preference key remains importable and exact', () {
    expect(kWelcomeSeenPrefKey, 'aetron_welcome_seen_v1');
  });

  testWidgets('callback throw logs, reenables and permits retry', (tester) async {
    final events = <String>[];
    final first = Completer<void>();
    var calls = 0;
    final oldPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null && message.startsWith('[WelcomeScreen]')) {
        events.add(message);
      }
    };
    addTearDown(() => debugPrint = oldPrint);
    await fixture.showWelcome(tester, complete: () {
      calls++;
      events.add('callback:$calls');
      return calls == 1 ? first.future : Future<void>.value();
    });
    await tester.tap(find.text('Skip'));
    await tester.pump();
    events.add('pending:$calls');
    await tester.tap(find.text('Skip'), warnIfMissed: false);
    await tester.pump();
    events.add('duplicate:$calls');
    first.completeError(StateError('expected failure'));
    await tester.pump();
    events.add('retry-enabled:${tester.widget<TextButton>(find.byType(TextButton)).onPressed != null}');
    await tester.tap(find.text('Skip'));
    await tester.pump();
    events.add('after-retry:$calls');
    expect(events, [
      'callback:1', 'pending:1', 'duplicate:1',
      '[WelcomeScreen] Could not finish onboarding: Bad state: expected failure',
      'retry-enabled:true', 'callback:2', 'after-retry:2',
    ]);
    debugPrint = oldPrint;
    print('TRACE retry ${events.join(" | ")}');
  });

  testWidgets('disposed pending callback may throw without setState', (tester) async {
    final events = <String>[];
    final pending = Completer<void>();
    final oldPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null && message.startsWith('[WelcomeScreen]')) events.add(message);
    };
    addTearDown(() => debugPrint = oldPrint);
    await fixture.showWelcome(tester, complete: () {
      events.add('callback');
      return pending.future;
    });
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    events.add('disposed');
    pending.completeError(StateError('late failure'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(events, ['callback', 'disposed', '[WelcomeScreen] Could not finish onboarding: Bad state: late failure']);
    debugPrint = oldPrint;
    print('TRACE dispose ${events.join(" | ")}');
  });

  for (final dispose in [false, true]) {
    testWidgets('R1 Auth delayed write dispose=$dispose', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final pending = Completer<bool>();
      final store = _WriteStore('delayed', pending: pending);
      SharedPreferencesStorePlatform.instance = store;
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
        'access_token': 'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type': 'bearer',
        'user': {'id': 'welcome-test-user', 'user_metadata': {'password_upgraded_v1': true}}
      })));
      await tester.pumpWidget(ProviderScope(overrides: [
        appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
        hasUserProfileProvider('welcome-test-user').overrideWith((ref) async => false),
      ], child: const MaterialApp(home: AuthWrapper())));
      for (var i=0; i<12; i++) { await tester.pump(const Duration(milliseconds: 500)); }
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await tester.tap(find.text('Skip')); await tester.pump();
      expect(store.attempts, 1); expect(find.byType(WelcomeScreen), findsOneWidget);
      await tester.tap(find.text('Skip'), warnIfMissed: false); await tester.pump();
      expect(store.attempts, 1);
      if (dispose) await tester.pumpWidget(const SizedBox());
      pending.complete(true); await tester.pump();
      if (!dispose) expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);
      for (var i=0; i<8; i++) { await tester.pump(const Duration(milliseconds: 500)); }
      expect(find.byType(AthleteSetupFlow), dispose ? findsNothing : findsOneWidget);
      expect(tester.takeException(), isNull);
      print('TRACE R1 auth-write pending | attempts:1 | dispose:$dispose | release | globe:${!dispose} | setup:${!dispose}');
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final mode in ['false', 'throw']) {
    testWidgets('R1 Auth exact write $mode', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _WriteStore(mode); SharedPreferencesStorePlatform.instance = store;
      final logs = <String>[]; final oldPrint = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) { if (m != null && m.startsWith('[AuthWrapper] welcome')) logs.add(m); };
      addTearDown(() { debugPrint = oldPrint; SharedPreferences.setMockInitialValues({}); });
      await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
        'access_token': 'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type':'bearer',
        'user': {'id':'welcome-test-user', 'user_metadata':{'password_upgraded_v1':true}}
      })));
      await tester.pumpWidget(ProviderScope(overrides: [
        appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
        hasUserProfileProvider('welcome-test-user').overrideWith((ref) async => false),
      ], child: const MaterialApp(home: AuthWrapper())));
      for (var i=0; i<12; i++) { await tester.pump(const Duration(milliseconds:500)); }
      await tester.tap(find.text('Skip')); await tester.pump();
      expect(store.attempts,1);
      expect(logs, [mode == 'false' ? '[AuthWrapper] welcome preference write failed' : '[AuthWrapper] welcome preference write failed: StateError']);
      expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);
      debugPrint = oldPrint;
      print('TRACE R1 auth-$mode attempts:1 | ${logs.single} | globe');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('R1 Auth delayed acquisition welcomes then setup for seen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final pending = Completer<Map<String,Object>>(); final store = _ReadStore(null, pending: pending);
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
      'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type':'bearer',
      'user': {'id':'welcome-test-user', 'user_metadata':{'password_upgraded_v1':true}}
    })));
    await tester.pumpWidget(ProviderScope(overrides: [
      appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
      hasUserProfileProvider('welcome-test-user').overrideWith((ref) async => false),
    ], child: const MaterialApp(home: AuthWrapper())));
    for (var i=0; i<12; i++) { await tester.pump(const Duration(milliseconds:500)); }
    expect(find.byType(WelcomeScreen), findsOneWidget); expect(store.reads,1);
    pending.complete({'flutter.$kWelcomeSeenPrefKey':true}); await tester.pump(); await tester.pump();
    expect(find.byType(AthleteSetupFlow), findsOneWidget);
    print('TRACE R1 auth-acquire pending | reads:1 | WelcomeScreen | release:true | AthleteSetupFlow');
    await tester.pumpWidget(const SizedBox());
  });

  for (final first in ['Skip', 'Get started']) {
    testWidgets('R1 cross action $first then other', (tester) async {
      final pending = Completer<void>(); var calls=0;
      await fixture.showWelcome(tester, complete: () { calls++; return pending.future; });
      for (var i=0; i<3; i++) { await fixture.press(tester, find.text('Next')); }
      await tester.tap(find.text(first)); await tester.pump();
      await tester.tap(find.text(first == 'Skip' ? 'Get started' : 'Skip'), warnIfMissed:false); await tester.pump();
      expect(calls,1); pending.complete(); await tester.pump();
      print('TRACE R1 cross-action first:$first | pending | other | callbacks:1 | release');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('R1 current session bypasses Gate preference read', (tester) async {
    SharedPreferences.setMockInitialValues({}); final store = _ReadStore(null);
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
      'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type':'bearer',
      'user': {'id':'welcome-test-user', 'user_metadata':{'password_upgraded_v1':true}}
    })));
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WelcomeGate())));
    expect(store.reads,0);
    final future = tester.widget<FutureBuilder<bool>>(find.byType(FutureBuilder<bool>)).future!;
    bool? result; future.then((v) => result=v); await tester.pump();
    expect(result,false); expect(store.reads,0);
    print('TRACE R1 gate-session | acquire:0 | future:false | resource route');
    await tester.pumpWidget(const SizedBox());
  });

  for (final recovery in [false,true]) {
    testWidgets('R1 startup and password precedence recovery=$recovery', (tester) async {
      SharedPreferences.setMockInitialValues({}); var profileReads=0;
      await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
        'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type':'bearer',
        'user': {'id':'welcome-test-user', 'user_metadata':{}}
      })));
      await tester.pumpWidget(ProviderScope(overrides: [
        appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
        hasUserProfileProvider('welcome-test-user').overrideWith((ref) async { profileReads++; return false; }),
      ], child: const MaterialApp(home: AuthWrapper())));
      expect(find.byKey(const ValueKey('startup-logo-draw')), findsOneWidget);
      if (recovery) {
        // Synthetic recovery event for this caller-only test.
        // ignore: invalid_use_of_internal_member
        Supabase.instance.client.auth.notifyAllSubscribers(AuthChangeEvent.passwordRecovery);
      }
      await tester.pump();
      tester.widget<AetronLogoDrawScreen>(find.byKey(const ValueKey('startup-logo-draw'))).onComplete!();
      await tester.pump();
      expect(find.byKey(const ValueKey('startup-globe-orbit')), findsOneWidget);
      tester.widget<AetronGlobeOrbitScreen>(find.byKey(const ValueKey('startup-globe-orbit'))).onComplete!();
      await tester.pump();
      expect(find.byType(recovery ? ResetPasswordScreen : ForcePasswordUpgradeScreen), findsOneWidget);
      expect(profileReads,0); expect(find.byType(WelcomeScreen), findsNothing);
      print('TRACE R1 startup logo | globe | ${recovery ? "reset-password" : "force-upgrade"} | profile-reads:0 | welcome:false');
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final kind in ['loading','error']) {
    testWidgets('R1 profile $kind precedes Welcome', (tester) async {
      SharedPreferences.setMockInitialValues({}); final pending=Completer<bool>();
      await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
        'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type':'bearer',
        'user': {'id':'welcome-test-user', 'user_metadata':{'password_upgraded_v1':true}}
      })));
      await tester.pumpWidget(ProviderScope(overrides: [
        appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
        hasUserProfileProvider('welcome-test-user').overrideWith((ref) => pending.future),
      ], child: const MaterialApp(home: AuthWrapper())));
      for (var i=0; i<12; i++) { await tester.pump(const Duration(milliseconds:500)); }
      expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget); expect(find.byType(WelcomeScreen), findsNothing);
      if (kind == 'error') { pending.completeError(StateError('profile sentinel')); await tester.pump(); await tester.pump();
        expect(find.text('Profile sync error'), findsOneWidget); expect(find.byType(WelcomeScreen), findsNothing); }
      print('TRACE R1 profile-loading | ${kind == "error" ? "error:StateError profile sentinel" : "pending"} | welcome:false');
      await tester.pumpWidget(const SizedBox());
      if (!pending.isCompleted) pending.complete(false);
    });
  }

  testWidgets('R1 global acquisition failure captures original language error', (tester) async {
    SharedPreferences.setMockInitialValues({}); final sentinel=StateError('injected acquisition');
    final store = _ReadStore(null, fail:true, error:sentinel);
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
      'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type':'bearer',
      'user': {'id':'welcome-test-user', 'user_metadata':{'password_upgraded_v1':true}}
    })));
    final errors=<Object>[]; final stacks=<StackTrace>[];
    await runZonedGuarded<Future<void>>(() async {
      await tester.pumpWidget(ProviderScope(overrides: [
        appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
        hasUserProfileProvider('welcome-test-user').overrideWith((ref) async => false),
      ], child: const MaterialApp(home: AuthWrapper())));
      for (var i=0; i<12; i++) { await tester.pump(const Duration(milliseconds:500)); }
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(errors, hasLength(1)); expect(identical(errors.single,sentinel),isTrue);
      expect(stacks.single.toString(), contains('AppLanguageNotifier._loadLanguage'));
      print('TRACE R1 global-acquisition reads:${store.reads} | uncaught:StateError:injected acquisition | identity:true | stack:AppLanguageNotifier._loadLanguage | WelcomeScreen');
      await tester.pumpWidget(const SizedBox());
    }, (error, stack) { errors.add(error); stacks.add(stack); })!;
  });
  testWidgets('R1 Auth wrong-type getter after delayed acquisition', (tester) async {
    SharedPreferences.setMockInitialValues({}); final pending=Completer<Map<String,Object>>();
    final store=_ReadStore(null,pending:pending); SharedPreferencesStorePlatform.instance=store;
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
      'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type':'bearer',
      'user': {'id':'welcome-test-user', 'user_metadata':{'password_upgraded_v1':true}}
    })));
    await tester.pumpWidget(ProviderScope(overrides: [
      appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
      hasUserProfileProvider('welcome-test-user').overrideWith((ref) async => false),
    ], child: const MaterialApp(home:AuthWrapper())));
    for (var i=0;i<12;i++) { await tester.pump(const Duration(milliseconds:500)); }
    expect(find.byType(WelcomeScreen),findsOneWidget); expect(tester.takeException(),isNull);
    final previousErrorHandler=FlutterError.onError; Object? reported;
    FlutterError.onError=(details) { reported=details.exception; previousErrorHandler!(details); };
    pending.complete({'flutter.$kWelcomeSeenPrefKey':'wrong-type-token'});
    await tester.pump(); final error=tester.takeException(); FlutterError.onError=previousErrorHandler;
    expect(identical(error,reported),isTrue); expect(error.toString(), "type 'String' is not a subtype of type 'bool?' in type cast");
    expect(error,isA<TypeError>()); expect(find.byType(WelcomeScreen),findsNothing);
    print('TRACE R1 auth-wrong-type pending | WelcomeScreen | release | builder-error:${error.runtimeType} | message:$error');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('R1 profile true bypasses welcome preference', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = _ReadStore('wrong-type-token'); SharedPreferencesStorePlatform.instance=store;
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
      'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln', 'token_type':'bearer',
      'user': {'id':'welcome-test-user', 'user_metadata':{'password_upgraded_v1':true}}
    })));
    await tester.pumpWidget(ProviderScope(overrides: [
      appBootstrapServiceProvider.overrideWith((ref) => _NoopBootstrap(ref)),
      hasUserProfileProvider('welcome-test-user').overrideWith((ref) async => true),
      appConnectionProvider.overrideWith((ref) => Stream<bool>.value(false)),
    ], child: const MaterialApp(home:AuthWrapper())));
    for (var i=0;i<12;i++) { await tester.pump(const Duration(milliseconds:500)); }
    expect(find.byType(MainShell),findsOneWidget); expect(find.byType(WelcomeScreen),findsNothing);
    expect(tester.takeException(),isNull);
    print('TRACE R1 profile:true | invalid-welcome-pref | MainShell | getter-error:none');
    await tester.pumpWidget(const SizedBox());
  });
  for (final first in ['Skip','Get started']) {
    testWidgets('R1 Auth cross action pending $first', (tester) async {
      SharedPreferences.setMockInitialValues({}); final pending=Completer<bool>();
      final store=_WriteStore('delayed',pending:pending); SharedPreferencesStorePlatform.instance=store;
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
        'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln','token_type':'bearer',
        'user': {'id':'welcome-test-user','user_metadata':{'password_upgraded_v1':true}}
      })));
      await tester.pumpWidget(ProviderScope(overrides:[
        appBootstrapServiceProvider.overrideWith((ref)=>_NoopBootstrap(ref)),
        hasUserProfileProvider('welcome-test-user').overrideWith((ref) async=>false),
      ],child:const MaterialApp(home:AuthWrapper())));
      for(var i=0;i<12;i++) { await tester.pump(const Duration(milliseconds:500)); }
      for(var i=0;i<3;i++) { await fixture.press(tester,find.text('Next')); }
      await tester.tap(find.text(first)); await tester.pump();
      await tester.tap(find.text(first=='Skip'?'Get started':'Skip'),warnIfMissed:false); await tester.pump();
      expect(store.attempts,1); expect(find.byType(WelcomeScreen),findsOneWidget);
      await tester.pumpWidget(const SizedBox()); pending.complete(true); await tester.pump();
      expect(tester.takeException(),isNull);
      print('TRACE R1 auth-cross first:$first | other | writes:1 | disposed | release');
    });
  }

  testWidgets('R1 Auth dispose pending acquisition', (tester) async {
    SharedPreferences.setMockInitialValues({}); final pending=Completer<Map<String,Object>>();
    final store=_ReadStore(null,pending:pending); SharedPreferencesStorePlatform.instance=store;
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await tester.runAsync(() => Supabase.instance.client.auth.setInitialSession(jsonEncode({
      'access_token':'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln','token_type':'bearer',
      'user':{'id':'welcome-test-user','user_metadata':{'password_upgraded_v1':true}}
    })));
    await tester.pumpWidget(ProviderScope(overrides:[
      appBootstrapServiceProvider.overrideWith((ref)=>_NoopBootstrap(ref)),
      hasUserProfileProvider('welcome-test-user').overrideWith((ref) async=>false),
    ],child:const MaterialApp(home:AuthWrapper())));
    for(var i=0;i<12;i++) { await tester.pump(const Duration(milliseconds:500)); }
    expect(find.byType(WelcomeScreen),findsOneWidget); expect(store.reads,1);
    await tester.pumpWidget(const SizedBox()); pending.complete({'flutter.$kWelcomeSeenPrefKey':true}); await tester.pump();
    expect(tester.takeException(),isNull); expect(find.byType(AthleteSetupFlow),findsNothing);
    print('TRACE R1 auth-acquire pending | WelcomeScreen | disposed | release | setup:false | error:none');
  });
}
