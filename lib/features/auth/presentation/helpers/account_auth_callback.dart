import 'package:flutter/foundation.dart';

const _androidFieldIdentity = bool.fromEnvironment(
  'AETRON_ANDROID_FIELD_IDENTITY',
);
const _iosFieldIdentity = bool.fromEnvironment('AETRON_IOS_FIELD_IDENTITY');

String accountAuthCallbackUrl() => kIsWeb
    ? Uri.base.resolve('/app').toString()
    : (_androidFieldIdentity &&
              defaultTargetPlatform == TargetPlatform.android) ||
          (_iosFieldIdentity && defaultTargetPlatform == TargetPlatform.iOS)
    ? 'com.aetron.app.fieldrc://callback'
    : 'io.supabase.flutter://callback';
