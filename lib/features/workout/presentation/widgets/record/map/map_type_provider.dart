import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kAetronMapTypePrefKey = 'aetron_preferred_map_type';

enum AppMapType { satellite, streets }

AppMapType _parseMapType(String saved) {
  for (final value in AppMapType.values) {
    if (value.name == saved) {
      return value;
    }
  }
  return AppMapType.satellite;
}

Future<AppMapType?> readSavedAetronMapType() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(kAetronMapTypePrefKey);
    if (saved == null) {
      return null;
    }
    return _parseMapType(saved);
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Map preference read failed: ${error.runtimeType}');
    }
    return null;
  }
}

Future<void> persistAetronMapType(AppMapType type) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kAetronMapTypePrefKey, type.name);
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Map preference write failed: ${error.runtimeType}');
    }
  }
}

class AppMapTypeNotifier extends StateNotifier<AppMapType> {
  AppMapTypeNotifier() : super(AppMapType.satellite) {
    _initFuture = _loadPreference();
    unawaited(_initFuture);
  }

  late final Future<void> _initFuture;
  bool _hasExplicitSelection = false;

  @visibleForTesting
  Future<void> get initialized => _initFuture;

  Future<void> _loadPreference() async {
    final saved = await readSavedAetronMapType();
    if (!mounted || saved == null || _hasExplicitSelection) {
      return;
    }
    state = saved;
  }

  Future<void> setMapType(AppMapType type) async {
    _hasExplicitSelection = true;
    state = type;
    await persistAetronMapType(type);
  }
}

final appMapTypeProvider =
    StateNotifierProvider<AppMapTypeNotifier, AppMapType>((ref) {
      return AppMapTypeNotifier();
    });

bool hasAetronProviderScope(BuildContext context) {
  try {
    ProviderScope.containerOf(context, listen: false);
    return true;
  } catch (_) {
    return false;
  }
}

class AetronMapTypeBuilder extends StatelessWidget {
  const AetronMapTypeBuilder({
    super.key,
    this.fallbackType = AppMapType.satellite,
    required this.builder,
  });

  final AppMapType fallbackType;
  final Widget Function(BuildContext context, AppMapType mapType) builder;

  @override
  Widget build(BuildContext context) {
    if (!hasAetronProviderScope(context)) {
      return builder(context, fallbackType);
    }
    return Consumer(
      builder: (context, ref, _) =>
          builder(context, ref.watch(appMapTypeProvider)),
    );
  }
}
