import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:flutter/foundation.dart';

const kFieldBenchmarkMode =
    !kReleaseMode && bool.fromEnvironment('FLOWFIT_FIELD_BENCHMARK');

const kIodGroundTruthControlsEnabled = !kReleaseMode;

/// The field build uses separate local storage and an isolated Supabase stack.
class FieldBenchmarkConfig {
  const FieldBenchmarkConfig._();

  static const directoryName = 'field-benchmark';
  static const archiveDirectoryName = 'client-results';
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static String validateOrigin(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.port < 1 ||
        uri.port > 65535 ||
        !_isPrivateIpv4(uri.host)) {
      throw StateError(
        'Field benchmark requires a loopback or private IPv4 Supabase origin.',
      );
    }
    return uri.origin;
  }

  static bool _isPrivateIpv4(String host) {
    if (!RegExp(r'^(0|[1-9]\d{0,2})(\.(0|[1-9]\d{0,2})){3}$').hasMatch(host)) {
      return false;
    }
    final octets = host.split('.').map(int.parse).toList();
    if (octets.any((octet) => octet > 255)) return false;
    return octets[0] == 127 ||
        octets[0] == 10 ||
        (octets[0] == 172 && octets[1] >= 16 && octets[1] <= 31) ||
        (octets[0] == 192 && octets[1] == 168);
  }

  static void requireRecordingBuild() {
    final revision = RegExp(r'^[a-f0-9]{40}$');
    final fingerprint = RegExp(r'^[a-f0-9]{40}([a-f0-9]{24})?$');
    if (kDebugLocationMode ||
        kDebugMockPlaybackMode ||
        kDebugBypassAuth ||
        !revision.hasMatch(kGitRevision) ||
        !fingerprint.hasMatch(kSourceFingerprint)) {
      throw StateError(
        'Field benchmark requires real sensor and auth settings and source pins.',
      );
    }
  }
}
