// The Supabase transport is mocked; these tests never contact a real account.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  String? userId = 'account-a';
  int signOuts = 0;

  @override
  Future<void> signOut({SignOutScope scope = SignOutScope.global}) async {
    signOuts++;
    userId = null;
  }

  @override
  User? get currentUser => userId == null
      ? null
      : User(
          id: userId!,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: '2026-12-08T00:00:00Z',
        );

  @override
  Session? get currentSession => currentUser == null
      ? null
      : Session(
          accessToken: 'token-$userId',
          tokenType: 'bearer',
          user: currentUser!,
        );
}

class _Client extends SupabaseClient {
  final fakeAuth = _Auth();
  _Client(MockClient transport, {Future<String?> Function()? token})
    : super(
        'https://example.invalid',
        'test-anon',
        httpClient: transport,
        accessToken: token ?? () async => null,
      );
  @override
  GoTrueClient get auth => fakeAuth;
}

http.Response _json(http.Request request, Object? value, [int status = 200]) =>
    http.Response(
      jsonEncode(value),
      status,
      headers: {'content-type': 'application/json'},
      request: request,
    );

void main() {
  test(
    'deletion rejects an owner different from the active account before I/O',
    () async {
      final requests = <http.Request>[];
      final client = _Client(
        MockClient((request) async {
          requests.add(request);
          return _json(
            request,
            request.url.path.contains('/storage/') ? [] : null,
          );
        }),
      );
      addTearDown(client.dispose);
      client.fakeAuth.userId = 'account-b';
      await expectLater(
        UserProfileRemoteDataSource(client).deleteAllUserData('account-a'),
        throwsStateError,
      );
      expect(requests, isEmpty);
    },
  );

  test(
    'account switch during storage cleanup cannot delete the new account',
    () async {
      final entered = Completer<void>();
      final release = Completer<void>();
      final rpcOwners = <String?>[];
      late _Client client;
      client = _Client(
        MockClient((request) async {
          if (request.url.path.contains('/storage/v1/object/list/')) {
            entered.complete();
            await release.future;
            return _json(request, []);
          }
          rpcOwners.add(client.fakeAuth.userId);
          return _json(request, null);
        }),
      );
      addTearDown(client.dispose);
      final operation = UserProfileRemoteDataSource(
        client,
      ).deleteAllUserData('account-a');
      final failure = expectLater(operation, throwsStateError);
      await entered.future;
      client.fakeAuth.userId = 'account-b';
      release.complete();
      await failure;
      expect(rpcOwners, isEmpty);
    },
  );

  test('missing canonical RPC fails without partial table deletion', () async {
    final deletes = <String>[];
    final client = _Client(
      MockClient((request) async {
        if (request.url.path.contains('/storage/')) return _json(request, []);
        if (request.url.path.endsWith('/rpc/delete_user_account')) {
          return _json(request, {
            'code': 'PGRST202',
            'message': 'missing RPC',
          }, 404);
        }
        if (request.method == 'DELETE') deletes.add(request.url.path);
        return _json(request, null);
      }),
    );
    addTearDown(client.dispose);
    await expectLater(
      UserProfileRemoteDataSource(client).deleteAllUserData('account-a'),
      throwsA(isA<PostgrestException>()),
    );
    expect(deletes, isEmpty);
  });

  test('successful deletion pins the initiating session credential', () async {
    String? rpcAuthorization;
    final client = _Client(
      MockClient((request) async {
        if (request.url.path.contains('/storage/')) return _json(request, []);
        rpcAuthorization = request.headers['authorization'];
        return _json(request, null);
      }),
    );
    addTearDown(client.dispose);
    await UserProfileRemoteDataSource(client).deleteAllUserData('account-a');
    expect(rpcAuthorization, 'Bearer token-account-a');
  });
  test('token acquisition cannot replace the deletion owner', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    var tokenCalls = 0;
    String? rpcAuthorization;
    late _Client client;
    client = _Client(
      MockClient((request) async {
        if (request.url.path.contains('/storage/')) return _json(request, []);
        rpcAuthorization = request.headers['authorization'];
        return _json(request, null);
      }),
      token: () async {
        if (++tokenCalls == 2) {
          entered.complete();
          await release.future;
        }
        return 'token-${client.fakeAuth.userId}';
      },
    );
    addTearDown(client.dispose);
    final operation = UserProfileRemoteDataSource(
      client,
    ).deleteAllUserData('account-a');
    await entered.future;
    client.fakeAuth.userId = 'account-b';
    release.complete();
    await operation;
    expect(rpcAuthorization, 'Bearer token-account-a');
  });

  test(
    'late deletion completion cannot sign out a different account',
    () async {
      final client = _Client(
        MockClient((request) async => _json(request, null)),
      );
      addTearDown(client.dispose);
      final remote = UserProfileRemoteDataSource(client);
      client.fakeAuth.userId = 'account-b';
      await remote.signOutIfCurrentUser('account-a');
      expect(client.fakeAuth.signOuts, 0);
      await remote.signOutIfCurrentUser('account-b');
      expect(client.fakeAuth.signOuts, 1);
    },
  );
}
