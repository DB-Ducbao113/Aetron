import 'dart:io';

/// The Field RC health check runs only on supported native mobile builds.
Future<bool> checkBackendHealth(Uri origin, {required Duration timeout}) async {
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
