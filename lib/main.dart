import 'package:fitness_exercise_application/app/notification_navigation.dart';
import 'package:fitness_exercise_application/app/app.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerForestOakLicenses();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );
  debugPrint('[Startup] begin');

  const supabaseUrl = FieldBenchmarkConfig.supabaseUrl;
  const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  debugPrint(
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
        // Browser localStorage is readable by injected JavaScript. Keep the
        // web session in memory only; native platforms use Keychain/Keystore.
        // Web users must sign in again after a full page reload.
        localStorage: kIsWeb
            ? const EmptyLocalStorage()
            : SecureLocalStorage(persistSessionKey: persistSessionKey),
      ),
    );
    debugPrint('[Startup] supabase initialized');

    if (!kIsWeb) {
      await LocalDB.init();
      debugPrint('[Startup] local db initialized');
    }

    await NotificationService.instance.initialize(
      onNavigate: navigateFromNotification,
    );
    await NotificationStateStore.instance.init();
    debugPrint('[Startup] notification service & state store initialized');

    await NativeLiquidGlass.initialize();
    runApp(const ProviderScope(child: MyApp()));
    debugPrint('[Startup] runApp');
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
    return MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Khởi động ứng dụng thất bại / App startup failed',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Vui lòng cấu hình các dart-defines cần thiết trước khi khởi chạy.\n'
                  'If you launched from Xcode, add the required dart-defines before running.',
                  style: TextStyle(fontSize: 14, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
