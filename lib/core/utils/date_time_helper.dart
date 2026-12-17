class DateTimeHelper {
  // Parse an ISO string into local time.
  static DateTime parseUtcToLocal(String value) {
    return DateTime.parse(value).toLocal();
  }

  // Keep only the local date part.
  static DateTime localDateOnly(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  // Convert to UTC ISO string.
  static String toUtcIso(DateTime value) {
    return value.toUtc().toIso8601String();
  }

  /// Parses an optional ISO-8601 date string safely; returns null for non-strings.
  static DateTime? tryParseIsoDate(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  /// Formats a nullable [DateTime] as a calendar date (`YYYY-MM-DD`).
  static String? toIsoDateOnly(DateTime? value) {
    if (value == null) return null;
    return value.toIso8601String().split('T').first;
  }
}
