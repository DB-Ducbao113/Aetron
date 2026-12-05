import 'dart:convert';
import 'package:fitness_exercise_application/features/workout/domain/services/motion_activity_evidence_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_stillness_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 12, 5);
  Map<String, Object> event({
    bool stationary = false,
    bool walking = false,
    bool running = false,
    bool cycling = false,
    bool automotive = false,
    bool unknown = false,
    int confidence = 1,
    int capture = 0,
    int receipt = 1,
  }) => {
    'available': true,
    'stationary': stationary,
    'walking': walking,
    'running': running,
    'cycling': cycling,
    'automotive': automotive,
    'unknown': unknown,
    'confidence': confidence,
    'start_time_us': start.microsecondsSinceEpoch + capture,
    'received_time_us': start.microsecondsSinceEpoch + receipt,
  };
  test(
    'native flags remain overlapping; all-false does not imply stillness',
    () {
      expect(
        MotionActivityObservation.parse(event())!.evidence,
        GnssStillnessEvidence.unavailable,
      );
      expect(
        MotionActivityObservation.parse(
          event(stationary: true, automotive: true),
        )!.evidence,
        GnssStillnessEvidence.stationary,
      );
      expect(
        MotionActivityObservation.parse(
          event(stationary: true, walking: true),
        )!.evidence,
        GnssStillnessEvidence.unavailable,
      );
      expect(
        MotionActivityObservation.parse(
          event(unknown: true, stationary: true),
        )!.evidence,
        GnssStillnessEvidence.unavailable,
      );
      for (final confidence in [0, 1, 2]) {
        expect(
          MotionActivityObservation.parse(
            event(stationary: true, confidence: confidence),
          )!.evidence,
          GnssStillnessEvidence.stationary,
        );
      }
    },
  );
  test(
    'boundary rejects missing fields, bad confidence and reversed source time',
    () {
      expect(
        MotionActivityObservation.parse(event()..remove('walking')),
        isNull,
      );
      expect(MotionActivityObservation.parse(event(confidence: 3)), isNull);
      expect(
        MotionActivityObservation.parse(event(capture: 3, receipt: 2)),
        isNull,
      );
    },
  );
  test(
    'change-driven cue is prospective, ordered and invalidated on lifecycle loss',
    () async {
      final service = MotionActivityEvidenceService(now: () => start);
      service.acceptEvent(event(stationary: true));
      expect(service.evidenceAt(start), GnssStillnessEvidence.unavailable);
      expect(
        service.evidenceAt(start.add(const Duration(seconds: 30))),
        GnssStillnessEvidence.stationary,
      );
      service.acceptEvent(event(walking: true, capture: 2, receipt: 3));
      expect(
        service.evidenceAt(start.add(const Duration(seconds: 30))),
        GnssStillnessEvidence.nonStationary,
      );
      service.acceptEvent(
        event(stationary: true),
      ); // out of order must not replace motion
      expect(
        service.evidenceAt(start.add(const Duration(seconds: 30))),
        GnssStillnessEvidence.nonStationary,
      );
      service.acceptEvent({'available': false, 'reason': 'inactive'});
      expect(
        service.evidenceAt(start.add(const Duration(seconds: 30))),
        GnssStillnessEvidence.unavailable,
      );
      service.acceptEvent(event(stationary: true, capture: 4, receipt: 5));
      await service.stop();
      expect(
        service.evidenceAt(start.add(const Duration(seconds: 30))),
        GnssStillnessEvidence.unavailable,
      );
    },
  );
  test(
    'native cue covers the entire contiguous edge and abstains at recovery',
    () {
      final service = MotionActivityEvidenceService(now: () => start);
      service.acceptEvent(event(stationary: true, receipt: 1000000));
      final end = start.add(const Duration(seconds: 5));
      for (final gap in [false, true]) {
        expect(
          service.evidenceForEdge(start: start, end: end, hasGap: gap),
          GnssStillnessEvidence.unavailable,
        );
        expect(
          service.evidenceForEdge(start: null, end: end, hasGap: gap),
          GnssStillnessEvidence.unavailable,
        );
      }
      final anchor = start.add(const Duration(seconds: 1));
      expect(
        service.evidenceForEdge(start: anchor, end: end, hasGap: true),
        GnssStillnessEvidence.unavailable,
      );
      expect(
        service.evidenceForEdge(start: anchor, end: end, hasGap: false),
        GnssStillnessEvidence.stationary,
      );
    },
  );
  test('malformed or extra codec values cannot poison archived JSON', () {
    final observed = <Map<Object?, Object?>>[];
    final service = MotionActivityEvidenceService(
      now: () => start,
      onObservation: observed.add,
    );
    service.acceptEvent({...event(), 'confidence': double.nan});
    expect(observed.last['reason'], 'malformed_native_event');
    expect(() => jsonEncode(observed), returnsNormally);
    service.acceptEvent({
      ...event(stationary: true),
      'extra': {1: double.nan},
    });
    expect(observed.last.containsKey('extra'), false);
    expect(observed.last['stationary'], true);
    expect(() => jsonEncode(observed), returnsNormally);
  });
}
