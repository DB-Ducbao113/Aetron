import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:supabase_flutter/supabase_flutter.dart';

final RegExp _kSettingsControlCharPattern = RegExp(
  r'[\x00-\x1F\x7F\u0085\u2028\u2029]',
);

final RegExp _kTechnicalSettingsErrorPattern = RegExp(
  r'(?:exception|socket|postgrest|postgres|sql|statuscode|status code|stack|<html|errno|failed host|#\d+\s|package:|\.dart:|(?:[a-z][a-z0-9+.-]*:\x2f\x2f|mailto:)|eyJ[A-Za-z0-9_-]+|access_token|refresh_token|token|bearer|jwt|apikey|api_key|api-key|secret|authorization|password|credential|aetron\.local)',
  caseSensitive: false,
);

final RegExp _kWhitespaceSplitPattern = RegExp(r'\s+');

class _InstantSwipeBackCupertinoRoute<T> extends CupertinoPageRoute<T> {
  _InstantSwipeBackCupertinoRoute({required super.builder});

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;
}

Route<T> buildSettingsPageRoute<T>(
  BuildContext context,
  WidgetBuilder builder,
) {
  if (NativeLiquidGlass.reduceMotionOf(context)) {
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return _InstantSwipeBackCupertinoRoute<T>(builder: builder);
    }
    return PageRouteBuilder<T>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (ctx, _, _) => builder(ctx),
    );
  }
  return buildKineticAdaptiveRoute<T>(context, builder);
}

double estimateSettingsHeaderInset(
  BuildContext context, {
  bool hasEyebrow = false,
}) {
  final topSafe = MediaQuery.paddingOf(context).top;
  final scaler = MediaQuery.textScalerOf(context);
  final rawTitle = scaler.scale(18.0) * 1.3;
  final titleHeight = rawTitle.isFinite ? rawTitle : 24.0;
  final rawEyebrow = hasEyebrow ? scaler.scale(11.0) * 1.2 + 2.0 : 0.0;
  final eyebrowHeight = rawEyebrow.isFinite ? rawEyebrow : 0.0;
  final chromeHeight = math.max(
    KineticTokens.minTouchTarget,
    titleHeight + eyebrowHeight,
  );
  return topSafe + chromeHeight + 16.0;
}

Future<T?> pushSettingsScreen<T>(BuildContext context, Widget screen) {
  return Navigator.of(
    context,
  ).push<T>(buildSettingsPageRoute<T>(context, (_) => screen));
}

bool safePopSettingsRoute<T>(BuildContext context, [T? result]) {
  final navigator = Navigator.maybeOf(context);
  final route = ModalRoute.of(context);
  if (navigator == null || !navigator.mounted) {
    return false;
  }
  if (!(route?.isCurrent ?? false) || !navigator.canPop()) {
    return false;
  }
  navigator.pop<T>(result);
  return true;
}

User? getSafeSettingsUser() {
  try {
    return Supabase.instance.client.auth.currentUser;
  } catch (_) {
    return null;
  }
}

String? _readMetadataString(Map<String, dynamic>? meta, String key) {
  final value = meta?[key];
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
  }
  return null;
}

String resolveSettingsDisplayName(User? user) {
  final meta = user?.userMetadata;
  final rawName =
      _readMetadataString(meta, 'display_name') ??
      _readMetadataString(meta, 'full_name') ??
      _readMetadataString(meta, 'name');
  if (rawName != null) {
    return rawName;
  }
  final email = user?.email;
  if (email != null && email.contains('@')) {
    final prefix = email.split('@').first.trim();
    if (prefix.isNotEmpty) {
      return prefix;
    }
  }
  return 'Athlete';
}

String resolveSettingsAccountUsername(User? user) {
  final username = _readMetadataString(user?.userMetadata, 'username');
  return username ?? resolveSettingsDisplayName(user);
}

String extractSettingsInitials(String displayName) {
  final parts = displayName
      .trim()
      .split(_kWhitespaceSplitPattern)
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) {
    return '?';
  }
  final first = parts.first.characters.first;
  if (parts.length == 1) {
    return first.toUpperCase();
  }
  final last = parts.last.characters.first;
  return '$first$last'.toUpperCase();
}

String sanitizeSettingsError(String raw, String fallback) {
  if (_kSettingsControlCharPattern.hasMatch(raw)) {
    return fallback;
  }
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > 140) {
    return fallback;
  }
  return _kTechnicalSettingsErrorPattern.hasMatch(trimmed) ? fallback : trimmed;
}

double readSingleScrollOffset(ScrollController controller) {
  if (controller.positions.length != 1) {
    return 0.0;
  }
  final offset = controller.offset;
  return offset.isFinite ? offset : 0.0;
}

class SettingsScrollEdgePair {
  SettingsScrollEdgePair({required this.isMounted, required this.onChanged}) {
    primary = ScrollController(onAttach: _scheduleSync, onDetach: _scheduleSync)
      ..addListener(_syncNow);
    secondary = ScrollController(
      onAttach: _scheduleSync,
      onDetach: _scheduleSync,
    )..addListener(_syncNow);
  }

  final bool Function() isMounted;
  final ValueChanged<bool> onChanged;
  late final ScrollController primary;
  late final ScrollController secondary;
  bool _pending = false;
  bool _disposed = false;
  bool _scrolled = false;

  void _scheduleSync(ScrollPosition _) {
    if (_pending || _disposed) {
      return;
    }
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!_disposed && isMounted()) {
        _syncNow();
      }
    });
  }

  void _syncNow() {
    final p = readSingleScrollOffset(primary);
    final s = readSingleScrollOffset(secondary);
    final next = p > 4.0 || s > 4.0;
    if (!_disposed && isMounted() && next != _scrolled) {
      _scrolled = next;
      onChanged(next);
    }
  }

  void dispose() {
    _disposed = true;
    primary
      ..removeListener(_syncNow)
      ..dispose();
    secondary
      ..removeListener(_syncNow)
      ..dispose();
  }
}
