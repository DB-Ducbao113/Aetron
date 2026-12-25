import 'package:fitness_exercise_application/app/notification_navigation.dart';
import 'package:fitness_exercise_application/app/app.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/core/services/notification_state_store.dart';
import 'package:fitness_exercise_application/core/services/sensor/forest_oak_license.dart';
import 'package:fitness_exercise_application/core/storage/secure_local_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void _logStartup(String message) {
  if (kDebugMode) {
    debugPrint(message);
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerForestOakLicenses();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }
  _logStartup('[Startup] begin');

  const supabaseUrl = FieldBenchmarkConfig.supabaseUrl;
  const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  _logStartup(
    '[Startup] supabase config present=${supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty}',
  );

  try {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw const _AppStartupException(
        'Missing Supabase config. Run with SUPABASE_URL and SUPABASE_ANON_KEY.',
      );
    }

    var backendOrigin = supabaseUrl;
    var persistSessionKey = 'supabasePersistSessionKey';
    if (kFieldBenchmarkMode) {
      if (kIsWeb) throw StateError('Field benchmark requires a native app.');
      backendOrigin = FieldBenchmarkConfig.validateOrigin(supabaseUrl);
      FieldBenchmarkConfig.requireRecordingBuild();
      persistSessionKey =
          'fieldBenchmarkSession:${Uri.parse(backendOrigin).authority}';
    }
    await Supabase.initialize(
      url: backendOrigin,
      publishableKey: supabaseAnonKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: kIsWeb
            ? const EmptyLocalStorage()
            : SecureLocalStorage(persistSessionKey: persistSessionKey),
      ),
    );
    _logStartup('[Startup] supabase initialized');

    if (!kIsWeb) {
      await LocalDB.init();
      _logStartup('[Startup] local db initialized');
    }

    final container = ProviderContainer();
    await NotificationService.instance.initialize(
      onNavigate: (payload) =>
          navigateFromNotification(payload, container: container),
    );
    await NotificationStateStore.instance.init();
    _logStartup('[Startup] notification service & state store initialized');

    await NativeLiquidGlass.initialize();
    runApp(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
    _logStartup('[Startup] runApp');
  } catch (error) {
    runApp(_StartupErrorApp(message: error.toString()));
  }
}

class _AppStartupException implements Exception {
  const _AppStartupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final isVi =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'vi';
    final title = isVi
        ? 'Không thể khởi động ứng dụng'
        : 'Unable to start the app';
    final description = isVi
        ? 'Đã xảy ra sự cố cấu hình khi mở Aetron. Vui lòng đóng và thử mở lại ứng dụng sau.'
        : 'A configuration issue occurred while opening Aetron. Please close the app and try again later.';

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: KineticTheme.lightTheme,
      darkTheme: KineticTheme.darkTheme,
      highContrastTheme: KineticTheme.highContrastLightTheme,
      highContrastDarkTheme: KineticTheme.highContrastDarkTheme,
      themeMode: ThemeMode.system,
      home: Builder(
        builder: (context) {
          final colors = context.kinetic;
          return Scaffold(
            backgroundColor: colors.background,
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(KineticTokens.spaceXL),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: KineticTypography.headlineLarge.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: KineticTokens.spaceMD),
                    Text(
                      description,
                      style: KineticTypography.bodyLarge.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(height: KineticTokens.spaceMD),
                      Text(
                        message,
                        style: KineticTypography.bodySmall.copyWith(
                          color: colors.dangerText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
