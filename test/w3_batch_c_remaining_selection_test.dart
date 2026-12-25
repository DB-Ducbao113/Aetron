import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_language_toggle.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_time_input_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/settings_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_share_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_route_full_map_screen.dart';
import 'package:latlong2/latlong.dart';
import 'selection_test_actions.dart';

class _CountingPreferenceStore extends InMemorySharedPreferencesStore {
  _CountingPreferenceStore()
    : super.withData({'flutter.$kAppLanguagePrefKey': 'en'});

  final writes = <String, List<Object>>{};

  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    writes.putIfAbsent(key, () => []).add(value);
    return super.setValue(valueType, key, value);
  }
}

class _CountingMapNotifier extends AppMapTypeNotifier {
  final calls = <AppMapType>[];
  @override
  Future<void> setMapType(AppMapType type) {
    calls.add(type);
    return super.setMapType(type);
  }
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'}),
  );

  for (final family in [
    'auth',
    'time',
    'map',
    'share',
    'settings-language',
    'settings-units',
    'settings-theme',
  ]) {
    testWidgets('light 390x844 actual $family selector has targets and focus', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget body;
      if (family == 'auth') {
        body = const Scaffold(body: Center(child: AuthLanguageToggle()));
      } else if (family == 'time') {
        body = const Scaffold(
          body: KineticTimeInputSheet(initialTime: '08:30', isVi: false),
        );
      } else if (family == 'map') {
        body = Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAetronMapStylePicker(
                context: context,
                currentType: AppMapType.satellite,
                currentLang: AppLanguage.en,
              ),
              child: const Text('Open map'),
            ),
          ),
        );
      } else if (family == 'share') {
        body = const Scaffold(
          body: WorkoutShareCardSheet(
            activityType: 'running',
            distanceKm: 1,
            durationSeconds: 600,
            avgSpeedKmh: 6,
            calories: 30,
            steps: 1000,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        );
      } else {
        body = const SettingsScreen();
      }
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: KineticTheme.lightTheme, home: body),
        ),
      );
      await tester.pumpAndSettle();
      if (family == 'map') {
        await tester.tap(find.text('Open map'));
        await tester.pumpAndSettle();
      }
      if (family.startsWith('settings-')) {
        final label = family == 'settings-language'
            ? 'App language'
            : family == 'settings-units'
            ? 'Units'
            : 'Appearance';
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).hitTestable());
        await tester.pumpAndSettle();
      }
      final group = family == 'auth'
          ? find.byType(KineticDragSelection<AppLanguage>)
          : family == 'time'
          ? find.byType(KineticDragSelection<String>)
          : family == 'map'
          ? find.byType(KineticDragSelection<AppMapType>)
          : family == 'share'
          ? find.byType(KineticDragSelection<ShareCardTheme>)
          : family == 'settings-language'
          ? find.byType(KineticDragSelection<AppLanguage>)
          : family == 'settings-units'
          ? find.byType(KineticDragSelection<bool>)
          : find.byType(KineticDragSelection<ThemeMode>);
      expect(group, findsOneWidget);
      await checkSelectionTargetsAndFocus(tester, group);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('auth keeps same choice and commits changed choice only', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const Scaffold(body: Center(child: AuthLanguageToggle())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final finder = find.byType(KineticDragSelection<AppLanguage>);
    expect(finder, findsOneWidget);
    expect(
      tester
          .widget<KineticDragSelection<AppLanguage>>(finder)
          .snapshot
          .visualMatchIds,
      {AppLanguage.en},
    );
    final vi = find.descendant(of: finder, matching: find.text('VI'));
    final en = find.descendant(of: finder, matching: find.text('EN'));
    final preview = await tester.startGesture(tester.getCenter(en));
    await preview.moveTo(tester.getCenter(vi));
    await tester.pump();
    expect(
      (await SharedPreferences.getInstance()).getString(kAppLanguagePrefKey),
      'en',
    );
    await preview.cancel();
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getString(kAppLanguagePrefKey),
      'en',
    );
    await tester.tapAt(tester.getCenter(vi));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getString(kAppLanguagePrefKey),
      'vi',
    );
    expect(
      tester
          .widget<KineticDragSelection<AppLanguage>>(finder)
          .snapshot
          .visualMatchIds,
      {AppLanguage.vi},
    );
  });

  testWidgets(
    'time no match keeps controllers until release, confirm independent',
    (tester) async {
      String? result = 'pending';
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showKineticTimeInputSheet(
                    context,
                    initialTime: '08:30',
                    isVi: false,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final finder = find.byType(KineticDragSelection<String>);
      expect(finder, findsOneWidget);
      expect(
        tester
            .widget<KineticDragSelection<String>>(finder)
            .snapshot
            .visualMatchIds,
        isEmpty,
      );
      expect(
        tester
            .widget<KineticDragSelection<String>>(finder)
            .snapshot
            .lensAnchorId,
        isNull,
      );
      final first = find.descendant(of: finder, matching: find.text('06:00'));
      final gesture = await tester.startGesture(tester.getCenter(first));
      await tester.pump(const Duration(milliseconds: 600));
      expect(result, 'pending');
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .map((x) => x.controller!.text)
            .toList(),
        ['08', '30'],
      );
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(result, 'pending');
      await tester.tapAt(tester.getCenter(first));
      await tester.pumpAndSettle();
      expect(result, 'pending');
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .map((x) => x.controller!.text)
            .toList(),
        ['06', '00'],
      );
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(result, '06:00');
    },
  );
  testWidgets('map sheet previews without selecting and commits on release', (
    tester,
  ) async {
    final selected = <AppMapType>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAetronMapStylePicker(
                context: context,
                currentType: AppMapType.satellite,
                currentLang: AppLanguage.en,
                onFallbackSelect: selected.add,
              ),
              child: const Text('Open map'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open map'));
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<AppMapType>);
    expect(picker, findsOneWidget);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('3D satellite imagery')),
    );
    await gesture.moveTo(tester.getCenter(find.text('Clean street map')));
    await tester.pump();
    expect(selected, isEmpty);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
    await tester.tapAt(tester.getCenter(find.text('Clean street map')));
    await tester.pumpAndSettle();
    expect(selected, [AppMapType.streets]);
  });

  testWidgets('share theme is local and changes only on release', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: const Scaffold(
          body: WorkoutShareCardSheet(
            activityType: 'running',
            distanceKm: 1,
            durationSeconds: 600,
            avgSpeedKmh: 6,
            calories: 30,
            steps: 1000,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<ShareCardTheme>);
    expect(picker, findsOneWidget);
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(picker)
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.aetronBlue},
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Aetron Blue')),
    );
    await gesture.moveTo(tester.getCenter(find.text('Clean White')));
    await tester.pump();
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(picker)
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.aetronBlue},
    );
    await gesture.cancel();
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Clean White')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(picker)
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.cleanWhite},
    );
  });

  testWidgets('settings theme selection uses vertical drag selector', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Appearance')));
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<ThemeMode>);
    expect(picker, findsOneWidget);
    expect(
      tester.widget<KineticDragSelection<ThemeMode>>(picker).axis,
      Axis.vertical,
    );
    expect(
      tester.widget<KineticDragSelection<ThemeMode>>(picker).commitFeedback,
      isFalse,
    );
  });
  testWidgets('selected map row drag commits on release', (tester) async {
    final selected = <AppMapType>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAetronMapStylePicker(
                context: context,
                currentType: AppMapType.satellite,
                currentLang: AppLanguage.en,
                onFallbackSelect: selected.add,
              ),
              child: const Text('Open map'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open map'));
    await tester.pumpAndSettle();
    final start = tester.getCenter(find.text('3D satellite imagery'));
    final end = tester.getCenter(find.text('Clean street map'));
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(start + const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(end);
    await tester.pump();
    expect(selected, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(selected, [AppMapType.streets]);
  });

  testWidgets(
    'auth and time measured targets remain 44 points across layouts',
    (tester) async {
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        debugPrint(details.toString());
        oldHandler?.call(details);
      };
      addTearDown(() => FlutterError.onError = oldHandler);
      for (final width in [320.0, 390.0]) {
        for (final direction in TextDirection.values) {
          for (final scale in [1.0, 2.0]) {
            tester.view.physicalSize = Size(width, 1200);
            tester.view.devicePixelRatio = 1;
            await tester.pumpWidget(
              ProviderScope(
                child: MaterialApp(
                  theme: KineticTheme.darkTheme,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(scale),
                      disableAnimations: true,
                    ),
                    child: Directionality(
                      textDirection: direction,
                      child: child!,
                    ),
                  ),
                  home: const Scaffold(
                    body: Column(
                      children: [
                        AuthLanguageToggle(),
                        Expanded(
                          child: KineticTimeInputSheet(
                            initialTime: '08:00',
                            isVi: false,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final error = tester.takeException();
            if (error is FlutterError) debugPrint(error.toStringDeep());
            expect(error, isNull, reason: '$width $direction $scale');
            for (final group in [
              find.byType(KineticDragSelection<AppLanguage>),
              find.byType(KineticDragSelection<String>),
            ]) {
              expect(group, findsOneWidget);
              final receivers = find.descendant(
                of: group,
                matching: find.byType(FocusableActionDetector),
              );
              expect(receivers, findsWidgets);
              for (final element in receivers.evaluate()) {
                final size = tester.getSize(
                  find.byElementPredicate(
                    (candidate) => identical(candidate, element),
                  ),
                );
                expect(
                  size.width,
                  greaterThanOrEqualTo(44),
                  reason: '$width $direction $scale',
                );
                expect(
                  size.height,
                  greaterThanOrEqualTo(44),
                  reason: '$width $direction $scale',
                );
              }
            }
            await tester.pumpWidget(const SizedBox());
          }
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
  testWidgets(
    'settings choices cancel safely and retain same or changed persistence',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final haptics = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add(call.arguments);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> open(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(find.text(label)));
        await tester.pumpAndSettle();
      }

      await open('Units');
      var picker = find.byType(KineticDragSelection<bool>);
      expect(picker, findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Metric System, Kilometers (km), Meters (m), Speed (km/h), Pace (min/km)',
        ),
        findsOneWidget,
      );
      semantics.dispose();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Metric System')),
      );
      await gesture.moveTo(tester.getCenter(find.text('Imperial System')));
      await tester.pump();
      expect(
        (await SharedPreferences.getInstance()).getBool(kMetricUnitsPrefKey),
        isNull,
      );
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(find.byType(KineticDragSelection<bool>), findsOneWidget);
      haptics.clear();
      await tester.tapAt(tester.getCenter(find.text('Metric System')));
      await tester.pumpAndSettle();
      expect(find.byType(KineticDragSelection<bool>), findsNothing);
      expect(
        (await SharedPreferences.getInstance()).getBool(kMetricUnitsPrefKey),
        isNull,
      );
      expect(haptics, ['HapticFeedbackType.lightImpact']);
      await open('Units');
      haptics.clear();
      await tester.tapAt(tester.getCenter(find.text('Imperial System')));
      await tester.pumpAndSettle();
      expect(
        (await SharedPreferences.getInstance()).getBool(kMetricUnitsPrefKey),
        false,
      );
      expect(haptics, ['HapticFeedbackType.lightImpact']);
      await open('App language');
      final language = find.byType(KineticDragSelection<AppLanguage>);
      expect(language, findsOneWidget);
      haptics.clear();
      await tester.tapAt(
        tester.getCenter(
          find.descendant(of: language, matching: find.text('Tiếng Việt')),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        (await SharedPreferences.getInstance()).getString(kAppLanguagePrefKey),
        'vi',
      );
      expect(haptics, ['HapticFeedbackType.lightImpact']);
    },
  );

  testWidgets('auth and map taps preserve same and changed haptic policy', (
    tester,
  ) async {
    final haptics = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const Scaffold(body: Center(child: AuthLanguageToggle())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('EN')));
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);
    await tester.tapAt(tester.getCenter(find.text('VI')));
    await tester.pumpAndSettle();
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    final selected = <AppMapType>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAetronMapStylePicker(
                context: context,
                currentType: AppMapType.satellite,
                currentLang: AppLanguage.en,
                onFallbackSelect: selected.add,
              ),
              child: const Text('Open map'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open map'));
    await tester.pumpAndSettle();
    haptics.clear();
    await tester.tapAt(tester.getCenter(find.text('3D satellite imagery')));
    await tester.pumpAndSettle();
    expect(selected, [AppMapType.satellite]);
    expect(haptics, ['HapticFeedbackType.selectionClick']);
  });
  testWidgets('share and map targets across width direction and text scale', (
    tester,
  ) async {
    final oldHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      debugPrint(details.toString());
      oldHandler?.call(details);
    };
    addTearDown(() => FlutterError.onError = oldHandler);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final width in [320.0, 390.0]) {
      for (final direction in TextDirection.values) {
        for (final scale in [1.0, 2.0]) {
          tester.view.physicalSize = Size(width, 1200);
          tester.view.devicePixelRatio = 1;
          Widget frame(Widget child) => MaterialApp(
            theme: KineticTheme.darkTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: Directionality(textDirection: direction, child: child!),
            ),
            home: Scaffold(body: child),
          );
          void check(Finder group) {
            expect(group, findsOneWidget);
            final receivers = find.descendant(
              of: group,
              matching: find.byType(FocusableActionDetector),
            );
            expect(receivers, findsWidgets);
            for (final element in receivers.evaluate()) {
              final size = tester.getSize(
                find.byElementPredicate(
                  (candidate) => identical(candidate, element),
                ),
              );
              expect(
                size.width,
                greaterThanOrEqualTo(44),
                reason: '$width $direction $scale',
              );
              expect(
                size.height,
                greaterThanOrEqualTo(44),
                reason: '$width $direction $scale',
              );
            }
          }

          await tester.pumpWidget(
            frame(
              const WorkoutShareCardSheet(
                activityType: 'running',
                distanceKm: 1,
                durationSeconds: 600,
                avgSpeedKmh: 6,
                calories: 30,
                steps: 1000,
                useMetricUnits: true,
                currentLang: AppLanguage.en,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'share $width $direction $scale',
          );
          check(find.byType(KineticDragSelection<ShareCardTheme>));
          for (final action in ['Save Image', 'Copy Text', 'More']) {
            final label = find.text(action);
            if (label.evaluate().isNotEmpty) {
              expect(tester.widget<Text>(label.first).maxLines, isNull);
            }
          }
          await tester.pumpWidget(
            frame(
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showAetronMapStylePicker(
                    context: context,
                    currentType: AppMapType.satellite,
                    currentLang: AppLanguage.en,
                  ),
                  child: const Text('Open map'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open map'));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'map $width $direction $scale',
          );
          check(find.byType(KineticDragSelection<AppMapType>));
          await tester.pumpWidget(const SizedBox());
        }
      }
    }
  });
  testWidgets('settings targets at both widths, directions and text sizes', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final width in [320.0, 390.0]) {
      for (final direction in TextDirection.values) {
        for (final scale in [1.0, 2.0]) {
          SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
          tester.view.physicalSize = Size(width, 1200);
          tester.view.devicePixelRatio = 1;
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: KineticTheme.darkTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                    disableAnimations: true,
                  ),
                  child: Directionality(
                    textDirection: direction,
                    child: child!,
                  ),
                ),
                home: const SettingsScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          for (final entry in [
            ('App language', 'English'),
            ('Units', 'Metric System'),
            ('Appearance', 'System Default'),
          ]) {
            await tester.ensureVisible(find.text(entry.$1));
            await tester.pumpAndSettle();
            await tester.tapAt(tester.getCenter(find.text(entry.$1)));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '${entry.$1} $width $direction $scale',
            );
            final group = entry.$1 == 'App language'
                ? find.byType(KineticDragSelection<AppLanguage>)
                : entry.$1 == 'Units'
                ? find.byType(KineticDragSelection<bool>)
                : find.byType(KineticDragSelection<ThemeMode>);
            expect(group, findsOneWidget);
            for (final element
                in find
                    .descendant(
                      of: group,
                      matching: find.byType(FocusableActionDetector),
                    )
                    .evaluate()) {
              final size = tester.getSize(
                find.byElementPredicate(
                  (candidate) => identical(candidate, element),
                ),
              );
              expect(size.width, greaterThanOrEqualTo(44));
              expect(size.height, greaterThanOrEqualTo(44));
            }
            await tester.ensureVisible(
              find.descendant(of: group, matching: find.text(entry.$2)),
            );
            await tester.pumpAndSettle();
            await tester.tapAt(
              tester.getCenter(
                find.descendant(of: group, matching: find.text(entry.$2)),
              ),
            );
            await tester.pumpAndSettle();
          }
          await tester.pumpWidget(const SizedBox());
        }
      }
    }
  });

  testWidgets('auth keyboard focus paints and enter selects', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const Scaffold(body: Center(child: AuthLanguageToggle())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('kinetic-selection-focus')),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getString(kAppLanguagePrefKey),
      'vi',
    );
  });
  testWidgets(
    'share selected drag reverses crossings and commits without extra tick',
    (tester) async {
      final ticks = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              ticks.add(call.arguments);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const Scaffold(
            body: WorkoutShareCardSheet(
              activityType: 'running',
              distanceKm: 1,
              durationSeconds: 600,
              avgSpeedKmh: 6,
              calories: 30,
              steps: 1000,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final picker = find.byType(KineticDragSelection<ShareCardTheme>);
      final start = tester.getCenter(find.text('Aetron Blue'));
      final second = tester.getCenter(find.text('Clean White'));
      final third = tester.getCenter(find.text('Obsidian'));
      final gesture = await tester.startGesture(start);
      await gesture.moveTo(start + const Offset(20, 0));
      await tester.pump();
      await gesture.moveTo(third);
      await tester.pump();
      await gesture.moveTo(second);
      await tester.pump();
      expect(
        tester
            .widget<KineticDragSelection<ShareCardTheme>>(picker)
            .snapshot
            .visualMatchIds,
        {ShareCardTheme.aetronBlue},
      );
      expect(ticks, List.filled(3, 'HapticFeedbackType.selectionClick'));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<KineticDragSelection<ShareCardTheme>>(picker)
            .snapshot
            .visualMatchIds,
        {ShareCardTheme.cleanWhite},
      );
      expect(ticks, List.filled(3, 'HapticFeedbackType.selectionClick'));
    },
  );

  testWidgets(
    'time unselected drag scrolls, hold captures, confirm remains separate',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? result = 'pending';
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showKineticTimeInputSheet(
                    context,
                    initialTime: '08:30',
                    isVi: false,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final picker = find.byType(KineticDragSelection<String>);
      final scrollable = find.descendant(
        of: picker,
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.pixels, 0);
      await tester.dragFrom(
        tester.getCenter(find.text('07:00')),
        const Offset(-90, 0),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));
      expect(result, 'pending');
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .map((x) => x.controller!.text)
            .toList(),
        ['08', '30'],
      );
      position.jumpTo(0);
      await tester.pumpAndSettle();
      final first = tester.getCenter(find.text('06:00'));
      final second = tester.getCenter(find.text('07:00'));
      final gesture = await tester.startGesture(first);
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveTo(second);
      await tester.pump();
      expect(result, 'pending');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .map((x) => x.controller!.text)
            .toList(),
        ['07', '00'],
      );
      expect(result, 'pending');
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(result, '07:00');
    },
  );
  testWidgets('repeated time preset ticks once and confirm alone returns', (
    tester,
  ) async {
    final ticks = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            ticks.add(call.arguments);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    String? result = 'pending';
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showKineticTimeInputSheet(
                  context,
                  initialTime: '08:00',
                  isVi: false,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<String>);
    expect(
      tester
          .widget<KineticDragSelection<String>>(picker)
          .snapshot
          .visualMatchIds,
      {'08:00'},
    );
    ticks.clear();
    await tester.tapAt(tester.getCenter(find.text('08:00')));
    await tester.pumpAndSettle();
    expect(ticks, ['HapticFeedbackType.selectionClick']);
    expect(result, 'pending');
    ticks.clear();
    await tester.tapAt(tester.getCenter(find.text('07:00')));
    await tester.pumpAndSettle();
    expect(ticks, ['HapticFeedbackType.selectionClick']);
    expect(result, 'pending');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(result, '07:00');
  });

  testWidgets('share same and changed taps add no commit haptic', (
    tester,
  ) async {
    final ticks = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            ticks.add(call.arguments);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: const Scaffold(
          body: WorkoutShareCardSheet(
            activityType: 'running',
            distanceKm: 1,
            durationSeconds: 600,
            avgSpeedKmh: 6,
            calories: 30,
            steps: 1000,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Aetron Blue')));
    await tester.pumpAndSettle();
    expect(ticks, isEmpty);
    await tester.tapAt(tester.getCenter(find.text('Clean White')));
    await tester.pumpAndSettle();
    expect(ticks, isEmpty);
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(
            find.byType(KineticDragSelection<ShareCardTheme>),
          )
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.cleanWhite},
    );
  });
  testWidgets('Record map same and changed selection persists and dismisses', (
    tester,
  ) async {
    final store = _CountingPreferenceStore();
    SharedPreferencesStorePlatform.instance = store;
    final notifier = _CountingMapNotifier();
    final container = ProviderContainer(
      overrides: [appMapTypeProvider.overrideWith((ref) => notifier)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const Scaffold(
            body: TrackingMapWidget(
              routePoints: [],
              activityType: 'running',
              currentLang: AppLanguage.en,
              showMapTiles: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('map-layer-picker-btn'));
    await tester.tapAt(tester.getCenter(button));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('3D satellite imagery')));
    await tester.pumpAndSettle();
    expect(notifier.calls, [AppMapType.satellite]);
    expect(store.writes['flutter.$kAetronMapTypePrefKey'], [
      'satellite',
      'satellite',
    ]);
    expect(
      (await SharedPreferences.getInstance()).getString(kAetronMapTypePrefKey),
      'satellite',
    );
    expect(find.byType(KineticDragSelection<AppMapType>), findsNothing);
    await tester.tapAt(tester.getCenter(button));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Clean street map')));
    await tester.pumpAndSettle();
    expect(notifier.calls, [AppMapType.satellite, AppMapType.streets]);
    expect(store.writes['flutter.$kAetronMapTypePrefKey'], [
      'satellite',
      'satellite',
      'streets',
      'streets',
    ]);
    expect(
      (await SharedPreferences.getInstance()).getString(kAetronMapTypePrefKey),
      'streets',
    );
    expect(find.byType(KineticDragSelection<AppMapType>), findsNothing);
  });
  testWidgets('standalone Record map fallback writes once per choice', (
    tester,
  ) async {
    final store = _CountingPreferenceStore();
    SharedPreferencesStorePlatform.instance = store;
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.lightTheme,
        home: const Scaffold(
          body: TrackingMapWidget(
            routePoints: [],
            activityType: 'running',
            currentLang: AppLanguage.en,
            showMapTiles: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final option in ['3D satellite imagery', 'Clean street map']) {
      await tester.tap(
        find.byKey(const Key('map-layer-picker-btn')).hitTestable(),
      );
      await tester.pumpAndSettle();
      await tapSelectionItem(tester, find.text(option));
      await tester.pumpAndSettle();
      expect(find.byType(KineticDragSelection<AppMapType>), findsNothing);
    }
    expect(store.writes['flutter.$kAetronMapTypePrefKey'], [
      'satellite',
      'streets',
    ]);
  });

  testWidgets('Activity map same and changed commits write once each', (
    tester,
  ) async {
    final store = _CountingPreferenceStore();
    SharedPreferencesStorePlatform.instance = store;
    final notifier = _CountingMapNotifier();
    final container = ProviderContainer(
      overrides: [appMapTypeProvider.overrideWith((ref) => notifier)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const ActivityScreen(showMapTiles: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final option in ['3D satellite imagery', 'Clean street map']) {
      await tester.tap(
        find.byKey(const Key('activity-map-layer-btn')).hitTestable(),
      );
      await tester.pumpAndSettle();
      await tapSelectionItem(tester, find.text(option));
      await tester.pumpAndSettle();
      expect(find.byType(KineticDragSelection<AppMapType>), findsNothing);
    }
    expect(notifier.calls, [AppMapType.satellite, AppMapType.streets]);
    expect(store.writes['flutter.$kAetronMapTypePrefKey'], [
      'satellite',
      'streets',
    ]);
  });

  testWidgets('standalone full map choices dismiss without preference writes', (
    tester,
  ) async {
    final store = _CountingPreferenceStore();
    SharedPreferencesStorePlatform.instance = store;
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.lightTheme,
        home: const WorkoutRouteFullMapScreen(
          routePoints: [LatLng(10.7769, 106.7009), LatLng(10.778, 106.702)],
          activityType: 'running',
          currentLang: AppLanguage.en,
          showMapTiles: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final option in ['3D satellite imagery', 'Clean street map']) {
      await tester.tap(
        find.byKey(const Key('full-map-layer-btn')).hitTestable(),
      );
      await tester.pumpAndSettle();
      await tapSelectionItem(tester, find.text(option));
      await tester.pumpAndSettle();
      expect(find.byType(KineticDragSelection<AppMapType>), findsNothing);
    }
    expect(store.writes['flutter.$kAetronMapTypePrefKey'], isNull);
  });

  testWidgets(
    'Settings language same choice writes zero and change writes once',
    (tester) async {
      final store = _CountingPreferenceStore();
      SharedPreferencesStorePlatform.instance = store;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final option in ['English', 'Tiếng Việt']) {
        await tester.ensureVisible(find.text('App language'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('App language').hitTestable());
        await tester.pumpAndSettle();
        await tapSelectionItem(tester, find.text(option));
        await tester.pumpAndSettle();
        expect(find.byType(KineticDragSelection<AppLanguage>), findsNothing);
        if (option == 'English') {
          expect(store.writes['flutter.$kAppLanguagePrefKey'], isNull);
        }
      }
      expect(store.writes['flutter.$kAppLanguagePrefKey'], ['vi']);
    },
  );

  testWidgets('share ordinary drag scrolls and hold captures without sharing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: const Scaffold(
          body: WorkoutShareCardSheet(
            activityType: 'running',
            distanceKm: 1,
            durationSeconds: 600,
            avgSpeedKmh: 6,
            calories: 30,
            steps: 1000,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<ShareCardTheme>);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: picker, matching: find.byType(Scrollable)),
        )
        .position;
    await tester.dragFrom(
      tester.getCenter(find.text('Clean White')),
      const Offset(-100, 0),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(picker)
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.aetronBlue},
    );
    position.jumpTo(0);
    await tester.pumpAndSettle();
    final selected = tester.getCenter(find.text('Aetron Blue'));
    final other = tester.getCenter(find.text('Clean White'));
    final gesture = await tester.startGesture(other);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(selected);
    await tester.pump();
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(picker)
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.aetronBlue},
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(picker)
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.aetronBlue},
    );
  });

  testWidgets(
    'settings theme reversals preview and same selection dismisses once',
    (tester) async {
      final ticks = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              ticks.add(call.arguments);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Appearance'));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.text('Appearance')));
      await tester.pumpAndSettle();
      final picker = find.byType(KineticDragSelection<ThemeMode>);
      expect(
        tester
            .widget<KineticDragSelection<ThemeMode>>(picker)
            .snapshot
            .lensAnchorId,
        ThemeMode.light,
      );
      final light = tester.getCenter(find.text('Light Mode'));
      final system = tester.getCenter(find.text('System Default'));
      final dark = tester.getCenter(find.text('Dark Mode'));
      ticks.clear();
      final gesture = await tester.startGesture(light);
      await gesture.moveTo(light + const Offset(0, 20));
      await tester.pump();
      await gesture.moveTo(system);
      await tester.pump();
      await gesture.moveTo(dark);
      await tester.pump();
      await gesture.moveTo(light);
      await tester.pump();
      expect(
        tester
            .widget<KineticDragSelection<ThemeMode>>(picker)
            .snapshot
            .lensAnchorId,
        ThemeMode.light,
      );
      expect(ticks, List.filled(4, 'HapticFeedbackType.selectionClick'));
      expect(
        (await SharedPreferences.getInstance()).getString(
          'settings.appearance.theme_mode',
        ),
        isNull,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byType(KineticDragSelection<ThemeMode>), findsNothing);
      expect(ticks, [
        ...List.filled(4, 'HapticFeedbackType.selectionClick'),
        'HapticFeedbackType.lightImpact',
      ]);
      expect(
        (await SharedPreferences.getInstance()).getString(
          'settings.appearance.theme_mode',
        ),
        isNull,
      );
    },
  );
  testWidgets('time hold edge scrolling is bounded and cancel has no effect', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? result = 'pending';
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showKineticTimeInputSheet(
                  context,
                  initialTime: '08:30',
                  isVi: false,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<String>);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: picker, matching: find.byType(Scrollable)),
        )
        .position;
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('06:00')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final rect = tester.getRect(picker);
    await gesture.moveTo(Offset(rect.right - 2, rect.center.dy));
    await tester.pump(const Duration(milliseconds: 400));
    expect(position.pixels, greaterThan(0));
    expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent));
    expect(result, 'pending');
    expect(
      tester
          .widgetList<TextField>(find.byType(TextField))
          .map((x) => x.controller!.text)
          .toList(),
      ['08', '30'],
    );
    await gesture.cancel();
    await tester.pumpAndSettle();
    final stopped = position.pixels;
    await tester.pump(const Duration(milliseconds: 400));
    expect(position.pixels, stopped);
    expect(result, 'pending');
  });

  testWidgets('share lens edge scrolling is bounded and cancel keeps theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: const Scaffold(
          body: WorkoutShareCardSheet(
            activityType: 'running',
            distanceKm: 1,
            durationSeconds: 600,
            avgSpeedKmh: 6,
            calories: 30,
            steps: 1000,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<ShareCardTheme>);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: picker, matching: find.byType(Scrollable)),
        )
        .position;
    final start = tester.getCenter(find.text('Aetron Blue'));
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(start + const Offset(20, 0));
    await tester.pump();
    final rect = tester.getRect(picker);
    await gesture.moveTo(Offset(rect.right - 2, rect.center.dy));
    await tester.pump(const Duration(milliseconds: 400));
    expect(position.pixels, greaterThan(0));
    expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent));
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(picker)
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.aetronBlue},
    );
    await gesture.cancel();
    await tester.pumpAndSettle();
    final stopped = position.pixels;
    await tester.pump(const Duration(milliseconds: 400));
    expect(position.pixels, stopped);
    expect(
      tester
          .widget<KineticDragSelection<ShareCardTheme>>(picker)
          .snapshot
          .visualMatchIds,
      {ShareCardTheme.aetronBlue},
    );
  });
  testWidgets('settings unselected vertical drag scrolls without committing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Appearance')));
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<ThemeMode>);
    expect(picker, findsOneWidget);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: picker, matching: find.byType(Scrollable)),
        )
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    await tester.ensureVisible(find.text('Dark Mode'));
    await tester.pumpAndSettle();
    final before = position.pixels;
    await tester.dragFrom(
      tester.getCenter(find.text('Dark Mode')),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(before));
    expect(find.byType(KineticDragSelection<ThemeMode>), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getString(
        'settings.appearance.theme_mode',
      ),
      isNull,
    );
    position.jumpTo(0);
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Dark Mode')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final rect = tester.getRect(picker);
    await gesture.moveTo(Offset(rect.center.dx, rect.bottom - 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(position.pixels, greaterThan(0));
    expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(find.byType(KineticDragSelection<ThemeMode>), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getString(
        'settings.appearance.theme_mode',
      ),
      isNull,
    );
  });

  testWidgets('map unselected vertical drag scrolls without selecting', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final selected = <AppMapType>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAetronMapStylePicker(
                context: context,
                currentType: AppMapType.streets,
                currentLang: AppLanguage.en,
                onFallbackSelect: selected.add,
              ),
              child: const Text('Open map'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open map'));
    await tester.pumpAndSettle();
    final picker = find.byType(KineticDragSelection<AppMapType>);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: picker, matching: find.byType(Scrollable)),
        )
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    await tester.ensureVisible(find.text('3D satellite imagery'));
    await tester.pumpAndSettle();
    final before = position.pixels;
    await tester.dragFrom(
      tester.getCenter(find.text('3D satellite imagery')),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(before));
    expect(selected, isEmpty);
    expect(picker, findsOneWidget);
    position.jumpTo(0);
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('3D satellite imagery')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final rect = tester.getRect(picker);
    await gesture.moveTo(Offset(rect.center.dx, rect.bottom - 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(position.pixels, greaterThan(0));
    expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
    expect(picker, findsOneWidget);
  });
  testWidgets(
    'time map share and settings offer visible keyboard focus and Enter',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> focusSelector() async {
        for (var index = 0; index < 40; index++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump(const Duration(milliseconds: 30));
          if (find
              .byKey(const ValueKey('kinetic-selection-focus'))
              .evaluate()
              .isNotEmpty) {
            return;
          }
        }
        fail('Tab did not show selector focus');
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const Scaffold(
            body: KineticTimeInputSheet(initialTime: '08:30', isVi: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await focusSelector();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<KineticDragSelection<String>>(
              find.byType(KineticDragSelection<String>),
            )
            .snapshot
            .visualMatchIds,
        isNotEmpty,
      );
      final selected = <AppMapType>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAetronMapStylePicker(
                  context: context,
                  currentType: AppMapType.satellite,
                  currentLang: AppLanguage.en,
                  onFallbackSelect: selected.add,
                ),
                child: const Text('Open map'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open map'));
      await tester.pumpAndSettle();
      await focusSelector();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(selected, hasLength(1));
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const Scaffold(
            body: WorkoutShareCardSheet(
              activityType: 'running',
              distanceKm: 1,
              durationSeconds: 600,
              avgSpeedKmh: 6,
              calories: 30,
              steps: 1000,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await focusSelector();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(KineticDragSelection<ShareCardTheme>), findsOneWidget);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Appearance'));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.text('Appearance')));
      await tester.pumpAndSettle();
      await focusSelector();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(KineticDragSelection<ThemeMode>), findsNothing);
    },
  );
}
