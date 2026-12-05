import 'package:fitness_exercise_application/features/workout/domain/services/gnss_stillness_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/motion_activity_evidence_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'motion channel invalidates on errors, loss, completion, and stop',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('com.aetron.app/motion_activity');
      const codec = StandardMethodCodec();
      final calls = <String>[];
      final observed = <Map<Object?, Object?>>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return null;
      });
      final capture = DateTime.utc(2026, 12, 5);
      final service = MotionActivityEvidenceService(
        onObservation: observed.add,
        now: () => capture,
      );
      final observation = {
        'available': true,
        'stationary': true,
        'walking': false,
        'running': false,
        'cycling': false,
        'automotive': false,
        'unknown': false,
        'confidence': 0,
        'start_time_us': capture.microsecondsSinceEpoch,
        'received_time_us': capture.microsecondsSinceEpoch,
      };
      Future<void> send(ByteData? event) =>
          messenger.handlePlatformMessage(channel.name, event, null);
      try {
        await service.start();
        await Future<void>.delayed(Duration.zero);
        expect(calls, ['listen']);
        await send(codec.encodeSuccessEnvelope(observation));
        expect(service.evidenceAt(capture), GnssStillnessEvidence.stationary);
        await send(codec.encodeErrorEnvelope(code: 'motion_stream_error'));
        expect(service.evidenceAt(capture), GnssStillnessEvidence.unavailable);
        await send(codec.encodeSuccessEnvelope(observation));
        await send(
          codec.encodeSuccessEnvelope({
            'available': false,
            'reason': 'inactive',
          }),
        );
        expect(service.evidenceAt(capture), GnssStillnessEvidence.unavailable);
        await send(codec.encodeSuccessEnvelope(observation));
        await send(null);
        expect(service.evidenceAt(capture), GnssStillnessEvidence.unavailable);
        expect(observed, hasLength(6));
        expect(observed.first['stationary'], true);
        expect(
          observed.every(
            (row) =>
                row['app_received_time_us'] == capture.microsecondsSinceEpoch,
          ),
          true,
        );
        await service.stop();
        await Future<void>.delayed(Duration.zero);
        expect(calls, ['listen', 'cancel']);
      } finally {
        await service.stop();
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
