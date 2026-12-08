import 'package:flutter/foundation.dart';

const _androidFieldIdentity = bool.fromEnvironment(
  'AETRON_ANDROID_FIELD_IDENTITY',
);

String accountAuthCallbackUrl() => kIsWeb
    ? Uri.base.resolve('/app').toString()
    : _androidFieldIdentity && defaultTargetPlatform == TargetPlatform.android
    ? 'com.aetron.app.fieldrc://callback'
    : 'io.supabase.flutter://callback';
