import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Per-evaluation calendar clock for personal/period display providers only.
/// Never use for sensor capture, workout lifecycle, sync, or proof validation.
typedef CalendarNow = DateTime Function();

final calendarNowProvider = Provider<CalendarNow>((ref) => DateTime.now);
