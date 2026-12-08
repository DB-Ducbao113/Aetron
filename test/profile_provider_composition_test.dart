// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'profile datasource uses the injected authenticated backend client',
    () async {
      final requests = <http.Request>[];
      final client = SupabaseClient(
        'https://profile-test.invalid',
        'synthetic-key',
        accessToken: () async => 'synthetic-owner-token',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode(<Object>[]),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      final container = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(client)],
      );
      addTearDown(container.dispose);

      // Deliberately no Supabase.initialize(): composition must use the override.
      final datasource = container.read(userProfileRemoteDataSourceProvider);
      expect(await datasource.getProfile('owner-a'), isNull);
      expect(requests, hasLength(1));
      expect(requests.single.url.host, 'profile-test.invalid');
      expect(requests.single.url.queryParameters['user_id'], 'eq.owner-a');
      expect(
        requests.single.headers['Authorization'],
        'Bearer synthetic-owner-token',
      );
    },
  );
}
