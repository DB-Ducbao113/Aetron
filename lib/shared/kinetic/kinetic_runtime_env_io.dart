import 'dart:io';

bool get isFlutterTest =>
    Platform.environment.containsKey('FLUTTER_TEST') ||
    const bool.fromEnvironment('FLUTTER_TEST');
