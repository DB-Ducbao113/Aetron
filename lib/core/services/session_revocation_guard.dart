import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A terminal session failure. Expired credentials do not imply data deletion.
class SessionRevokedException implements Exception {
  const SessionRevokedException(this.userId, {required this.userDeleted});

  final String userId;
  final bool userDeleted;
}

/// The remote account is gone, but one or more local stores need another purge.
class AccountCleanupException implements Exception {
  const AccountCleanupException(this.failures);

  final Map<String, Object> failures;
}

/// The server accepted a profile update but returned no matching owner row.
class ProfileUpdateRowMissingError extends StateError {
  ProfileUpdateRowMissingError(super.message);
}

class SessionRevocationGuard {
  SessionRevocationGuard(this._auth, {this.onDeleted});

  final GoTrueClient _auth;
  final Future<void> Function(String userId)? onDeleted;
  static const verificationTimeout = Duration(seconds: 4);

  String? _sessionToken() {
    try {
      return _auth.currentSession?.accessToken;
    } on UnimplementedError {
      return null;
    } on StateError {
      return null;
    }
  }

  static bool _deleted(Object error) {
    if (error is! AuthException) return false;
    final code = error.code?.toLowerCase();
    final message = error.message.toLowerCase();
    return code == 'user_not_found' ||
        message.contains('user from sub claim in jwt does not exist');
  }

  static Object _restoreSqlState(Object error) {
    // The pinned SDK's maybeSingle catch can wrap a SQLSTATE as HTTP 409/403.
    if (error is! PostgrestException ||
        !const {'409', '403'}.contains(error.code)) {
      return error;
    }
    try {
      final body = jsonDecode(error.message);
      if (body is Map<String, dynamic> &&
          const {
            '23503',
            '42501',
            'PGRST301',
            'user_not_found',
          }.contains(body['code'])) {
        return PostgrestException.fromJson(body);
      }
    } on FormatException {
      // Plain permission messages remain ordinary permission errors.
    }
    return error;
  }

  static bool _terminal(Object error) {
    if (error is AuthRetryableFetchException) return false;
    if (_deleted(error)) return true;
    final String? code;
    final String message;
    if (error is AuthException) {
      code = error.code;
      message = error.message.toLowerCase();
      if (error.statusCode == '401') return true;
    } else if (error is PostgrestException) {
      code = error.code;
      message = error.message.toLowerCase();
    } else {
      return false;
    }
    return const {
          '401',
          'PGRST301',
          'bad_jwt',
          'user_not_found',
          'session_not_found',
          'refresh_token_not_found',
        }.contains(code) ||
        (message.contains('jwt') &&
            (message.contains('invalid') || message.contains('expired')));
  }

  /// Server responses require verification; transport failures never do.
  Future<void> rethrowIfRevoked(Object error, String userId) async {
    if (error is SessionRevokedException) throw error;
    if (error is AuthRetryableFetchException) return;
    if (_auth.currentUser?.id != userId) return;
    error = _restoreSqlState(error);
    var terminal = _terminal(error);
    var deleted = _deleted(error);
    final needsVerification =
        terminal ||
        error is PostgrestException ||
        error is ProfileUpdateRowMissingError ||
        (error is AuthException &&
            (error.statusCode == '403' || error.statusCode == '401'));
    if (!needsVerification) return;
    final accessToken = _sessionToken();
    bool isOriginalSession() =>
        _auth.currentUser?.id == userId && _sessionToken() == accessToken;
    try {
      final result = await _auth
          .getUser(accessToken)
          .timeout(verificationTimeout);
      // If the active credential verifies as this user, a stale error from an
      // older token/request must never sign out or purge the live session.
      if (result.user?.id == userId) return;
    } catch (verificationError) {
      deleted = deleted || _deleted(verificationError);
      terminal = terminal || _terminal(verificationError);
    }
    if (!terminal || !isOriginalSession()) return;
    try {
      if (deleted) await onDeleted?.call(userId);
    } finally {
      // Never let an older owner's request sign out a newly signed-in account.
      if (isOriginalSession()) {
        await _auth.signOut(scope: SignOutScope.local);
      }
    }
    throw SessionRevokedException(userId, userDeleted: deleted);
  }

  /// An empty profile is also valid for new accounts; verify with GoTrue first.
  Future<void> verifyActiveSession(String userId) async {
    if (_auth.currentUser?.id != userId) return;
    final accessToken = _sessionToken();
    bool isOriginalSession() =>
        _auth.currentUser?.id == userId && _sessionToken() == accessToken;
    try {
      final result = await _auth
          .getUser(accessToken)
          .timeout(verificationTimeout);
      if (result.user?.id == userId) return;
    } catch (error) {
      final deleted = _deleted(error);
      if (!_terminal(error) || !isOriginalSession()) return;
      try {
        if (deleted) await onDeleted?.call(userId);
      } finally {
        if (isOriginalSession()) {
          await _auth.signOut(scope: SignOutScope.local);
        }
      }
      throw SessionRevokedException(userId, userDeleted: deleted);
    }
  }
}
