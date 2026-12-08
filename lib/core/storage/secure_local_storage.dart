import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A secure storage implementation for Supabase auth sessions.
/// Uses [FlutterSecureStorage] with Android Keystore and iOS Keychain.
/// Automatically migrates existing unencrypted sessions from [SharedPreferences] to ensure
/// existing users remain logged in seamlessly without losing their session.
class SecureLocalStorage extends LocalStorage {
  SecureLocalStorage({
    FlutterSecureStorage? storage,
    this.persistSessionKey = 'supabasePersistSessionKey',
  }) : _storage =
           storage ??
           const FlutterSecureStorage(
             iOptions: IOSOptions(
               accessibility: KeychainAccessibility.first_unlock,
             ),
             mOptions: MacOsOptions(usesDataProtectionKeychain: false),
           );

  final FlutterSecureStorage _storage;
  final String persistSessionKey;
  SharedPreferences? _prefs;
  Future<void> _pending = Future<void>.value();

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final next = _pending.then((_) => operation());
    // Each caller receives its failure; the barrier still admits later events.
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  String get _invalidatedKey => '$persistSessionKey.invalidated';

  Future<void> _markInvalidated(bool value) async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    if (!await prefs.setBool(_invalidatedKey, value)) {
      throw StateError('Could not persist session invalidation');
    }
  }

  @override
  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
  }

  @override
  Future<bool> hasAccessToken() async {
    final token = await accessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<String?> accessToken() => _serialize(_readSession);

  Future<String?> _readSession() async {
    if (_prefs?.getBool(_invalidatedKey) == true) return null;
    final secureVal = await _storage.read(key: persistSessionKey);
    if (secureVal != null && secureVal.isNotEmpty) {
      await _prefs?.remove(persistSessionKey);
      return secureVal;
    }

    // Retain legacy data until migration succeeds. A locked/unavailable secure
    // store must not authenticate an old account from plaintext preferences.
    final legacyVal = _prefs?.getString(persistSessionKey);
    if (legacyVal != null && legacyVal.isNotEmpty) {
      await _persistSession(legacyVal);
      return legacyVal;
    }
    return null;
  }

  @override
  Future<void> persistSession(String persistSessionString) =>
      _serialize(() => _persistSession(persistSessionString));

  Future<void> _persistSession(String persistSessionString) async {
    // Supabase handles storage exceptions asynchronously. Persist a nonsecret
    // tombstone first so a failed write cannot restore a previous account.
    await _markInvalidated(true);
    await _storage.write(key: persistSessionKey, value: persistSessionString);
    await _prefs?.remove(persistSessionKey);
    await _markInvalidated(false);
  }

  @override
  Future<void> removePersistedSession() => _serialize(_removeSession);

  Future<void> _removeSession() async {
    await _markInvalidated(true);
    try {
      await _storage.delete(key: persistSessionKey);
    } finally {
      await _prefs?.remove(persistSessionKey);
    }
  }
}
