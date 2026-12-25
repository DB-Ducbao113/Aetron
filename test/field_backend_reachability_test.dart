import 'dart:io';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('field-compiled provider checks the pinned backend origin', () async {
    if (!kFieldBenchmarkMode) {
      // The regular app is deliberately unchanged. This same test is also
      // executed with FIELD_BENCHMARK and a reachable isolated QA origin.
      expect(kFieldBenchmarkMode, isFalse);
      return;
    }
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final connected = await container
        .read(appConnectionProvider.future)
        .timeout(const Duration(seconds: 6));
    expect(connected, isTrue);
  });

  test(
    'field connectivity probes the actual backend health endpoint',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requests = <String>[];
      server.listen((request) async {
        requests.add(request.uri.path);
        request.response.statusCode = request.uri.path == '/auth/v1/health'
            ? HttpStatus.ok
            : HttpStatus.notFound;
        await request.response.close();
      });
      final origin = Uri.parse('http://127.0.0.1:${server.port}');
      expect(await isBackendOriginReachable(origin), isTrue);
      expect(requests, ['/auth/v1/health']);
      await server.close(force: true);

      // Public Internet connectivity is irrelevant when the pinned LAN service
      // is unreachable.
      expect(
        await isBackendOriginReachable(
          origin,
          timeout: const Duration(milliseconds: 250),
        ),
        isFalse,
      );
    },
  );

  test('HTTP non-success and malformed origins fail closed', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
    });
    expect(
      await isBackendOriginReachable(
        Uri.parse('http://127.0.0.1:${server.port}'),
      ),
      isFalse,
    );
    expect(await isBackendOriginReachable(Uri()), isFalse);
    await server.close(force: true);
  });

  test(
    'backend reachability emits transitions, not duplicate reconnects',
    () async {
      final states = <bool>[false, false, true, true, false];
      var calls = 0;
      Future<bool> check(Uri _) async =>
          states[calls++ < states.length ? calls - 1 : states.length - 1];

      final values = await backendReachabilityStream(
        Uri.parse('http://127.0.0.1:57321'),
        interval: const Duration(milliseconds: 8),
        checker: check,
      ).take(3).timeout(const Duration(seconds: 2)).toList();
      expect(values, [false, true, false]);
      expect(calls, greaterThanOrEqualTo(5));
    },
  );
}
