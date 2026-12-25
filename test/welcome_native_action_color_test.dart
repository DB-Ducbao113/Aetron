import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const capabilities = MethodChannel('aetron/liquid_glass');
  Future<void> withNative(Future<void> Function() run) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      messenger.setMockMethodCallHandler(capabilities, (call) async => true);
      messenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        (call) async => null,
      );
      await NativeLiquidGlass.initialize();
      expect(NativeLiquidGlass.available, isTrue);
      await run();
    } finally {
      messenger.setMockMethodCallHandler(capabilities, (call) async => false);
      await NativeLiquidGlass.initialize();
      messenger.setMockMethodCallHandler(capabilities, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
      debugDefaultTargetPlatformOverride = null;
    }
  }

  for (final dark in [false, true]) {
    testWidgets('initialized real Welcome normal action dark=$dark', (
      tester,
    ) async {
      await withNative(() async {
        SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: (dark ? KineticTheme.darkTheme : KineticTheme.lightTheme)
                  .copyWith(platform: TargetPlatform.iOS),
              home: WelcomeScreen(onNext: () async {}),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        final action = find.byType(KineticButton);
        expect(action, findsOneWidget);
        final native = find.descendant(
          of: action,
          matching: find.byType(NativeGlassControl),
        );
        expect(
          native,
          findsOneWidget,
          reason: 'both themes retain initialized UIKit branch',
        );
        final control = tester.widget<NativeGlassControl>(native);
        expect(control.properties['accent'], dark ? 0xFF276CC5 : 0xFF1166DB);
        expect(tester.widget<KineticButton>(action).label, 'Next');
      });
    });
  }
}
