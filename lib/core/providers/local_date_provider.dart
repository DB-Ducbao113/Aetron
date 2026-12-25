import 'dart:async';

import 'package:fitness_exercise_application/core/providers/current_date_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Override the clock together with fake timers for deterministic date tests.
final localDateClockProvider = Provider<DateTime Function()>(
  (ref) => ref.watch(calendarNowProvider),
);

final localDateProvider = NotifierProvider<LocalDateNotifier, DateTime>(
  LocalDateNotifier.new,
);

class LocalDateNotifier extends Notifier<DateTime> {
  Timer? _midnightTimer;

  @override
  DateTime build() {
    final now = ref.watch(localDateClockProvider)().toLocal();
    ref.onDispose(() => _midnightTimer?.cancel());
    _scheduleMidnight(now);
    return DateTime(now.year, now.month, now.day);
  }

  /// Refresh on foreground resume or after a device clock/timezone change.
  void refresh() {
    final now = ref.read(localDateClockProvider)().toLocal();
    state = DateTime(now.year, now.month, now.day);
    _scheduleMidnight(now);
  }

  void _scheduleMidnight(DateTime now) {
    _midnightTimer?.cancel();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(tomorrow.difference(now), refresh);
  }
}
