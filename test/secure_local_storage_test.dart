import 'dart:async';
import 'package:fitness_exercise_application/core/storage/secure_local_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SecureStorage extends FlutterSecureStorage {
  String? value;
  Completer<void>? writeGate;
  Completer<void>? writeEntered;
  bool failRead = false;
  bool failWrite = false;
  bool failDelete = false;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failRead) throw PlatformException(code: 'secure-read-unavailable');
    return value;
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    final gate = writeGate;
    writeGate = null;
    if (gate != null) {
      writeEntered?.complete();
      await gate.future;
    }
    if (failWrite) throw PlatformException(code: 'secure-write-unavailable');
    this.value = value;
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failDelete) throw PlatformException(code: 'secure-delete-unavailable');
    value = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const key = 'test-session';

  test(
    'secure write failure never creates a plaintext session fallback',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = _SecureStorage()..failWrite = true;
      final local = SecureLocalStorage(
        storage: storage,
        persistSessionKey: key,
      );
      await local.initialize();
      await expectLater(
        local.persistSession('synthetic-session'),
        throwsA(isA<PlatformException>()),
      );
      expect((await SharedPreferences.getInstance()).getString(key), isNull);
    },
  );

  test(
    'legacy session migrates only after secure persistence succeeds',
    () async {
      SharedPreferences.setMockInitialValues({key: 'legacy-session'});
      final storage = _SecureStorage();
      final local = SecureLocalStorage(
        storage: storage,
        persistSessionKey: key,
      );
      await local.initialize();
      expect(await local.accessToken(), 'legacy-session');
      expect(storage.value, 'legacy-session');
      expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
    },
  );

  test(
    'failed legacy migration stays recoverable and does not authenticate from plaintext',
    () async {
      SharedPreferences.setMockInitialValues({key: 'legacy-session'});
      final storage = _SecureStorage()..failWrite = true;
      final local = SecureLocalStorage(
        storage: storage,
        persistSessionKey: key,
      );
      await local.initialize();
      await expectLater(local.accessToken(), throwsA(isA<PlatformException>()));
      expect(
        (await SharedPreferences.getInstance()).getString(key),
        'legacy-session',
      );
    },
  );

  test(
    'secure read failure never substitutes an old plaintext account',
    () async {
      SharedPreferences.setMockInitialValues({key: 'old-account'});
      final storage = _SecureStorage()..failRead = true;
      final local = SecureLocalStorage(
        storage: storage,
        persistSessionKey: key,
      );
      await local.initialize();
      await expectLater(local.accessToken(), throwsA(isA<PlatformException>()));
    },
  );

  test(
    'failed secure deletion is surfaced while legacy session is removed',
    () async {
      SharedPreferences.setMockInitialValues({key: 'legacy-session'});
      final storage = _SecureStorage()
        ..value = 'secure-session'
        ..failDelete = true;
      final local = SecureLocalStorage(
        storage: storage,
        persistSessionKey: key,
      );
      await local.initialize();
      await expectLater(
        local.removePersistedSession(),
        throwsA(isA<PlatformException>()),
      );
      expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
    },
  );

  test('successful secure read removes stale legacy credentials', () async {
    SharedPreferences.setMockInitialValues({key: 'old-account'});
    final storage = _SecureStorage()..value = 'current-account';
    final local = SecureLocalStorage(storage: storage, persistSessionKey: key);
    await local.initialize();
    expect(await local.accessToken(), 'current-account');
    expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
    await local.removePersistedSession();
    expect(storage.value, isNull);
  });
  test(
    'failed replacement cannot restore the previous secure account',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = _SecureStorage()
        ..value = 'old-account'
        ..failWrite = true;
      final local = SecureLocalStorage(
        storage: storage,
        persistSessionKey: key,
      );
      await local.initialize();
      await expectLater(
        local.persistSession('new-account'),
        throwsA(isA<PlatformException>()),
      );
      expect(await local.accessToken(), isNull);
    },
  );

  test(
    'failed logout cannot resurrect the secure session on restart',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = _SecureStorage()
        ..value = 'old-account'
        ..failDelete = true;
      final local = SecureLocalStorage(
        storage: storage,
        persistSessionKey: key,
      );
      await local.initialize();
      await expectLater(
        local.removePersistedSession(),
        throwsA(isA<PlatformException>()),
      );
      final restarted = SecureLocalStorage(
        storage: storage,
        persistSessionKey: key,
      );
      await restarted.initialize();
      expect(await restarted.accessToken(), isNull);
      storage.failWrite = false;
      await restarted.persistSession('new-account');
      expect(await restarted.accessToken(), 'new-account');
    },
  );
  for (final logout in [true, false]) {
    test(
      'slow old session cannot overwrite later ${logout ? 'logout' : 'login'}',
      () async {
        SharedPreferences.setMockInitialValues({});
        final gate = Completer<void>();
        final entered = Completer<void>();
        final storage = _SecureStorage()
          ..writeGate = gate
          ..writeEntered = entered;
        final local = SecureLocalStorage(
          storage: storage,
          persistSessionKey: key,
        );
        await local.initialize();
        final first = local.persistSession('account-a');
        await entered.future;
        final second = logout
            ? local.removePersistedSession()
            : local.persistSession('account-b');
        await Future<void>.delayed(Duration.zero);
        gate.complete();
        await Future.wait([first, second]);
        expect(await local.accessToken(), logout ? isNull : 'account-b');
      },
    );
  }
}
