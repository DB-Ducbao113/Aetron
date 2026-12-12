import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const capability = MethodChannel('aetron/liquid_glass');
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  tearDown(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    NativeLiquidGlass.accessibilityNotifier.value =
        const NativeAccessibilityState();
    messenger.setMockMethodCallHandler(capability, (_) async => false);
    await NativeLiquidGlass.initialize();
    messenger.setMockMethodCallHandler(capability, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'requires native runtime capability, including unsupported OS',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      messenger.setMockMethodCallHandler(capability, (call) async {
        expect(call.method, 'isAvailable');
        return true;
      });
      await NativeLiquidGlass.initialize();
      expect(NativeLiquidGlass.available, isTrue);
      messenger.setMockMethodCallHandler(capability, (_) async => false);
      await NativeLiquidGlass.initialize();
      expect(NativeLiquidGlass.available, isFalse);
    },
  );

  test('missing iOS registration falls back without startup failure', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockMethodCallHandler(capability, null);
    await NativeLiquidGlass.initialize();
    expect(NativeLiquidGlass.available, isFalse);
  });

  testWidgets('native glass capability is gated by theme and high contrast', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockMethodCallHandler(capability, (_) async => true);
    await NativeLiquidGlass.initialize();
    bool? enabled;
    for (final (platform, contrast, expected) in [
      (TargetPlatform.iOS, false, true),
      (TargetPlatform.iOS, true, false),
      (TargetPlatform.android, false, false),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey((platform, contrast)),
          theme: ThemeData(platform: platform),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(highContrast: contrast),
              child: Builder(
                builder: (context) {
                  enabled = NativeLiquidGlass.enabledOf(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(enabled, expected, reason: "$platform contrast=$contrast");
    }
    await tester.pumpWidget(const SizedBox());
    // Reset override inside the test because Flutter checks it at test exit.
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('NativeLiquidGlassScope disables native glass in subtree', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockMethodCallHandler(capability, (_) async => true);
    await NativeLiquidGlass.initialize();
    bool? scopedEnabled;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: NativeLiquidGlassScope(
          enabled: false,
          child: Builder(
            builder: (context) {
              scopedEnabled = NativeLiquidGlass.enabledOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(scopedEnabled, isFalse);

    bool? nestedGlassEnabled;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: GlassSurfaceScope(
          insideGlass: true,
          child: Builder(
            builder: (context) {
              nestedGlassEnabled = NativeLiquidGlass.enabledOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(nestedGlassEnabled, isFalse);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'accessibilityChanged push updates enabledOf and rebuilds scope listeners',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      messenger.setMockMethodCallHandler(capability, (_) async => true);
      await NativeLiquidGlass.initialize();
      var builds = 0;
      bool? latestEnabled;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          builder: (context, child) => NativeAccessibilityScope(
            notifier: NativeLiquidGlass.accessibilityNotifier,
            child: child!,
          ),
          home: Builder(
            builder: (context) {
              builds++;
              latestEnabled = NativeLiquidGlass.enabledOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(latestEnabled, isTrue);
      final initialBuilds = builds;

      const codec = StandardMethodCodec();
      await messenger.handlePlatformMessage(
        'aetron/liquid_glass',
        codec.encodeMethodCall(
          const MethodCall('accessibilityChanged', {
            'reduceTransparency': true,
            'darkerSystemColors': false,
          }),
        ),
        (_) {},
      );
      await tester.pump();
      expect(latestEnabled, isFalse);
      expect(builds, greaterThan(initialBuilds));

      await messenger.handlePlatformMessage(
        'aetron/liquid_glass',
        codec.encodeMethodCall(
          const MethodCall('accessibilityChanged', {
            'reduceTransparency': false,
            'darkerSystemColors': false,
          }),
        ),
        (_) {},
      );
      await tester.pump();
      expect(latestEnabled, isTrue);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'NativeGlassSegmentedControl passes labelList preserving pipe characters',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: SizedBox(
            width: 240,
            height: 36,
            child: NativeGlassSegmentedControl(
              labels: const ['A|B', 'C'],
              selectedIndex: 0,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final control = tester.widget<NativeGlassControl>(
        find.byType(NativeGlassControl),
      );
      expect(control.properties['labelList'], equals(['A|B', 'C']));
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'NativeGlassControl delivers dock reselect tap without duplicate initial update',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      const viewId = 42;
      const controlChannel = MethodChannel('aetron/liquid_glass/$viewId');
      final recordedUpdates = <MethodCall>[];
      messenger.setMockMethodCallHandler(controlChannel, (call) async {
        recordedUpdates.add(call);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(controlChannel, null),
      );

      final tapped = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: SizedBox(
            width: 320,
            height: 60,
            child: NativeGlassControl(
              properties: const {'kind': 'dock', 'selected': 2},
              onTap: tapped.add,
            ),
          ),
        ),
      );

      final uiKitView = tester.widget<UiKitView>(find.byType(UiKitView));
      uiKitView.onPlatformViewCreated?.call(viewId);
      await tester.pump();
      expect(recordedUpdates, isEmpty);

      const codec = StandardMethodCodec();
      await messenger.handlePlatformMessage(
        'aetron/liquid_glass/$viewId',
        codec.encodeMethodCall(const MethodCall('tap', 2)),
        (_) {},
      );
      expect(tapped, equals([2]));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: SizedBox(
            width: 320,
            height: 60,
            child: NativeGlassControl(
              properties: const {'kind': 'dock', 'selected': 3},
              onTap: tapped.add,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(recordedUpdates, hasLength(1));
      expect(recordedUpdates.single.method, equals('update'));

      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
