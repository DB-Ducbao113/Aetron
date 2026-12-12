import 'package:supabase_flutter/supabase_flutter.dart';

final RegExp _kTechnicalErrorPattern = RegExp(
  r'(exception|socket|postgrest|postgres|sql|statuscode|status code|stack|<html|errno|failed host|#\d+\s|package:|\.dart:|https?:\x2f\x2f|eyJ[A-Za-z0-9_-]+|\b(?:token|access_token|refresh_token|bearer|jwt|apikey|api_key|secret|authorization)\b)',
  caseSensitive: false,
);

final RegExp _kLineBreakPattern = RegExp(r'[\r\n]');

User? getSafeProfileUser() {
  try {
    return Supabase.instance.client.auth.currentUser;
  } catch (_) {
    return null;
  }
}

String resolveProfileFallbackName(String? email) {
  if (email == null || email.isEmpty) {
    return 'Athlete';
  }
  final raw = email.split('@').first.trim();
  if (raw.isEmpty) {
    return 'Athlete';
  }
  return raw[0].toUpperCase() + raw.substring(1);
}

String resolveProfileAccountUsername(User? user) {
  final username = user?.userMetadata?['username']?.toString();
  if (username != null && username.trim().isNotEmpty) {
    return username.trim();
  }
  return resolveProfileFallbackName(user?.email);
}

String sanitizeProfileAuthError(String raw, String fallback) {
  if (_kLineBreakPattern.hasMatch(raw)) {
    return fallback;
  }
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > 140) {
    return fallback;
  }
  return _kTechnicalErrorPattern.hasMatch(trimmed) ? fallback : trimmed;
}
