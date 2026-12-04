import 'package:flutter/foundation.dart';

String accountAuthCallbackUrl() => kIsWeb
    ? Uri.base.resolve('/app').toString()
    : 'io.supabase.flutter://callback';
