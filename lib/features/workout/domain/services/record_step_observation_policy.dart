/// Preflight decisions for cumulative native step observations.
///
/// Raw samples must still be archived according to their individual custody
/// rules; these decisions do not grant steps or distance ownership.
abstract interface class RecordStepObservationPolicy {
  bool isOutdatedTotal({required int observed, required int lastObserved});

  bool capturedBeforeResume({
    required DateTime? resumedAt,
    required DateTime? capturedAt,
  });

  bool hasPlausibleCapture({
    required DateTime capture,
    required DateTime receipt,
    required DateTime? resumedAt,
  });
}

final class DefaultRecordStepObservationPolicy
    implements RecordStepObservationPolicy {
  const DefaultRecordStepObservationPolicy();

  @override
  bool isOutdatedTotal({required int observed, required int lastObserved}) =>
      observed < lastObserved;

  @override
  bool capturedBeforeResume({
    required DateTime? resumedAt,
    required DateTime? capturedAt,
  }) =>
      resumedAt != null && capturedAt != null && capturedAt.isBefore(resumedAt);

  @override
  bool hasPlausibleCapture({
    required DateTime capture,
    required DateTime receipt,
    required DateTime? resumedAt,
  }) =>
      !capture.isAfter(receipt) &&
      (resumedAt == null || !capture.isBefore(resumedAt));
}
