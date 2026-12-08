import 'dart:async';
import 'dart:io';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';

final appConnectionProvider = StreamProvider<bool>((ref) {
  // The field build has an isolated LAN backend. Cellular Internet can work
  // while this origin is unreachable, so generic connectivity is insufficient
  // for offline indicators and the pending-upload reconnect trigger.
  if (kFieldBenchmarkMode) {
    return backendReachabilityStream(
      Uri.parse(FieldBenchmarkConfig.supabaseUrl),
    );
  }

  final checker = InternetConnectionChecker.createInstance();
  final controller = StreamController<bool>();

  checker.hasConnection
      .then((connected) {
        if (!controller.isClosed) {
          controller.add(connected);
        }
      })
      .catchError((err, stack) {
        if (!controller.isClosed) {
          controller.add(false);
        }
      });

  final subscription = checker.onStatusChange
      .map((status) => status == InternetConnectionStatus.connected)
      .distinct()
      .listen(
        (connected) {
          if (!controller.isClosed) {
            controller.add(connected);
          }
        },
        onError: (err, stack) {
          if (!controller.isClosed) {
            controller.add(false);
          }
        },
      );

  ref.onDispose(() {
    subscription.cancel();
    controller.close();
  });

  return controller.stream;
});

/// Checks the service used by Field RC rather than a public Internet probe.
/// A timeout, rejected request, or unhealthy response is treated as offline.
Future<bool> isBackendOriginReachable(
  Uri origin, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  if (!(origin.scheme == 'http' || origin.scheme == 'https') ||
      origin.host.isEmpty ||
      origin.userInfo.isNotEmpty) {
    return false;
  }
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final request = await client
        .getUrl(
          origin.replace(path: '/auth/v1/health', query: null, fragment: null),
        )
        .timeout(timeout);
    request.followRedirects = false;
    final response = await request.close().timeout(timeout);
    await response.drain<void>().timeout(timeout);
    return response.statusCode == HttpStatus.ok;
  } catch (_) {
    return false;
  } finally {
    client.close(force: true);
  }
}

/// Emits initial status and every actual service reachability change.
/// Sequential probes prevent accumulating requests during network outages.
Stream<bool> backendReachabilityStream(
  Uri origin, {
  Duration interval = const Duration(seconds: 15),
  Future<bool> Function(Uri) checker = isBackendOriginReachable,
}) async* {
  var last = await checker(origin);
  yield last;
  await for (final _ in Stream.periodic(interval)) {
    final current = await checker(origin);
    if (current != last) {
      last = current;
      yield current;
    }
  }
}
