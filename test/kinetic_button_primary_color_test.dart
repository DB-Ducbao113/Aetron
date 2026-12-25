import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native default override disabled and variants retain expected behavior',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      const channel = MethodChannel('aetron/liquid_glass');
      try {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (_) async => true);
        await NativeLiquidGlass.initialize();
        var taps = 0;
        Widget make({
          Color? color,
          bool disabled = false,
          KineticButtonVariant variant = KineticButtonVariant.primary,
          bool loading = false,
        }) => MaterialApp(
          theme: KineticTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
          home: Scaffold(
            body: KineticButton(
              label: 'Action',
              onPressed: disabled ? null : () => taps++,
              variant: variant,
              isLoading: loading,
              primaryBackgroundColor: color,
            ),
          ),
        );
        await t.pumpWidget(make());
        var native = t.widget<NativeGlassControl>(
          find.byType(NativeGlassControl),
        );
        expect(native.properties['accent'], const Color(0xff1166db).toARGB32());
        native.onTap(0);
        expect(taps, 1);
        await t.pumpWidget(make(color: Colors.red));
        native = t.widget<NativeGlassControl>(find.byType(NativeGlassControl));
        expect(native.properties['accent'], Colors.red.toARGB32());
        native.onTap(0);
        expect(taps, 2);
        await t.pumpWidget(make(color: Colors.red, disabled: true));
        native = t.widget<NativeGlassControl>(find.byType(NativeGlassControl));
        expect(native.properties['accent'], const Color(0xff1166db).toARGB32());
        expect(native.properties['enabled'], false);
        native.onTap(0);
        expect(taps, 2);
        await t.pumpWidget(
          make(color: Colors.red, variant: KineticButtonVariant.secondary),
        );
        native = t.widget<NativeGlassControl>(find.byType(NativeGlassControl));
        expect(native.properties['accent'], const Color(0xff1166db).toARGB32());
        await t.pumpWidget(make(color: Colors.red, loading: true));
        expect(find.byType(NativeGlassControl), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await t.tap(find.text('Action'));
        await t.pump();
        expect(taps, 2);
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (_) async => false);
        await NativeLiquidGlass.initialize();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
  testWidgets('fallback default gradient, override, disabled and loading', (
    t,
  ) async {
    var taps = 0;
    Widget make({Color? color, bool disabled = false, bool loading = false}) =>
        MaterialApp(
          theme: KineticTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
          home: Scaffold(
            body: KineticButton(
              label: 'Action',
              onPressed: disabled ? null : () => taps++,
              isLoading: loading,
              primaryBackgroundColor: color,
            ),
          ),
        );
    BoxDecoration decoration() => t
        .widgetList<Container>(
          find.descendant(
            of: find.byType(KineticButton),
            matching: find.byType(Container),
          ),
        )
        .map((x) => x.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((x) => x.gradient != null || x.color != null);
    await t.pumpWidget(make());
    expect(decoration().gradient, isNotNull);
    await t.tap(find.text('Action'));
    await t.pump();
    expect(taps, 1);
    await t.pumpWidget(make(color: Colors.red));
    expect(decoration().gradient, isNull);
    expect(decoration().color, Colors.red);
    await t.tap(find.text('Action'));
    await t.pump();
    expect(taps, 2);
    await t.pumpWidget(make(color: Colors.red, disabled: true));
    expect(decoration().color, isNot(Colors.red));
    await t.tap(find.text('Action'));
    await t.pump();
    expect(taps, 2);
    await t.pumpWidget(make(color: Colors.red, loading: true));
    expect(decoration().color, isNot(Colors.red));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.tap(find.text('Action'));
    await t.pump();
    expect(taps, 2);
  });
}
