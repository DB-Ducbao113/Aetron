/// Field benchmark mode is not supported in the browser. The normal web
/// application continues using the existing Internet availability provider.
Future<bool> checkBackendHealth(
  Uri origin, {
  required Duration timeout,
}) async => false;
