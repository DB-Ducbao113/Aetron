> **Current authority:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) supersedes conflicting historical activation/planning statements below. Android Walking now uses the approved Pratama path, Android Running requires measured calibration, and the selected environment rule requires independent corroboration even for strong light. This artifact retains its original evidence and protocol scope.

# Android walking/running distance: calibration-gated implementation

Date: 2026-12-05. **No validated Android pedestrian distance model was
available in the current real-device data. No Android step-derived metres
are enabled in Record.** The optional algorithm and boundary estimator
below are implemented and unit-tested to be used only after actual
measured development and validation trials are supplied.

## Scientific and platform sources

- Adamakis (2021), *Criterion Validity of iOS and Android Applications to Measure Steps and Distance in Adults*, [DOI 10.3390/technologies9030055](https://doi.org/10.3390/technologies9030055), Section 2.3: measure the distance over 20 normal steps, then repeat the procedure separately for jogging. The study used both mobile platforms; its distance errors remained substantial. This supplies a concrete per-gait measurement procedure, not a transferable numerical coefficient or an Aetron accuracy result.
- Johnston et al. (2021), *Recommendations for determining the validity of consumer wearable and smartphone step count: expert statement and checklist of the INTERLIVE network*, [DOI 10.1136/bjsports-2020-103147](https://doi.org/10.1136/bjsports-2020-103147): supports independent video/manual references, explicit synchronization, carry-position coverage and honest reporting. The small personal calibration procedure below is not a full population validation under that protocol.
- Renaudin, Susi and Lachapelle (2012), *Step Length Estimation Using
  Handheld Inertial Sensors*, DOI
  [10.3390/s120708507](https://doi.org/10.3390/s120708507): individual
  calibration is needed because gait-dependent step-length coefficients
  do not universally transfer. Their original accelerometer-frequency
  step model is **not** reproduced here.
- [Android TYPE_STEP_COUNTER](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER):
  hardware provides a cumulative step count since boot and timestamps
  the **last step** of a reported event. It does not return a measured
  distance, nor individual timestamps of steps batched by the OS.
- This implementation's simple constant **metres per independently counted
  step** is an AETRON development calibration rule derived from measured
  route length, not a claimed author formula or source default.

## Exact nullable calibration contract

The calibrator resides in
lib/features/workout/domain/services/adaptive/android_step_distance_calibration.dart.

Inputs require **separate measured DEV and validation groups**, each with a
unique trial ID, source evidence ID, device key, participant key, phone
placement, Walking or Running mode, reference method (measuring wheel or
independently surveyed track), independent reference steps (manual count
or independently reviewed video), positive reference metres and Android
hardware counted steps. DEV and validation group identities may not overlap.
All trials must match the same mode/device/person/placement; Walking
coefficients cannot transfer to Running or another device or placement.

The caller must **predeclare**, before inspecting measurement results,
maxNativeCountRelativeError and maxValidationDistanceRelativeError.
Neither has a default threshold. The fitted coefficient is exactly

    metres_per_step = sum(DEV measured reference metres) /
                      sum(DEV Android native counter increments).

This is an Aetron effective metres-per-native-count adaptation, as required by
the owner's final implementation brief. Manual/video counts validate the native
counter separately; they are not the fitting denominator. The earlier
manual-reference ratio is superseded before any physical profile is installed.

Every DEV and validation trial must satisfy the preregistered relative
native-step count error. Every **independent development-validation**
trial must satisfy

    abs(Android steps * calibrated metres_per_step - measured metres) /
    measured metres <= maxValidationDistanceRelativeError.

On absent measurements, invalid provenance, overlapping groups, mixed
placement, wrong gait/device/person, bad counter agreement or failed
validation, the calibration is **null** with an explicit rejection status.

No estimate is emitted merely because height, cadence or gender is known.
Synthetic unit tests verify the algebra and reject incorrect populations;
synthetic values are **never registered** as device calibrations.

## Interval authority and source handover

AndroidCalibratedStepDistanceAuthority takes an optional verified calibration.
Without it, **every update returns null**.

For a qualifying TYPE_STEP_COUNTER observation it requires session and
source-epoch identity; epoch start; matching mode, device, participant
and placement; motion authority selected; ordered capture/receipt clocks;
and a cumulative hardware counter with no reset. The first packet of a
session or after source switch, pause/resume, interruption or counter
reset is **anchor only**. Only a subsequent consecutive positive counter
delta produces the interval
[previous_capture, current_capture) with delta_steps * calibrated_m_per_step.
Zero delta and absent counter evidence cannot prove supported zero distance.
An interval spanning previous GPS ownership cannot be assigned retroactively.

Each generated interval must **also** be accepted by the existing
AdaptiveDistanceLedger.credit(DistanceSource.motion), which enforces
single-owner epochs, no overlap and no GPS/native double counting.
Cycling is not a supported AndroidStepGait and is excluded.

**Not yet connected to Record:** The app has no authenticated measured
Android calibration profile and no independently validated
device/person/placement/gait protocol. Android indoor distance remains
unavailable. Future activation requires immutable verified profile storage,
source-epoch identity, matching worker provenance and hardware field
verification. Do not wire an arbitrary scalar, legacy November stride fit
or height fallback into canonical distance.

## Verification and remaining limits

test/adaptive_android_step_calibration_test.dart checks per-mode measured
ratio, missing or overlapping data, validation failure, device/placement
exclusion, no-profile unavailability, duplicate/out-of-order captures,
counter reset, source switching, GPS-owned interval and non-overlap in
the real distance ledger. These are deterministic unit tests, **not**
device-accuracy results. No independent System Benchmark or Field Evaluation
was performed. Benchmark-owned dataset adapters were not modified.

## Ready-to-collect physical packet

[The measured collection procedure](ANDROID_STEP_LENGTH_FIELD_PROTOCOL.md) now supplies the source-backed separate Walking/Running procedure, pre-registration fields, empty JSON and CSV forms, and a runner that invokes the **existing Dart calibrator**. It validates role, units, timestamps, no counter reset within a trial, unique/disjoint custody, explicit error budgets and measured references. The report includes step MAPE, distance MAE/MAPE/bias and rejected fits, with `runtime_enabled:false` throughout. No physical measurements or fitted app profile were created.
