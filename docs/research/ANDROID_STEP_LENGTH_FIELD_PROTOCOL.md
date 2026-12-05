# Android personal step-length calibration — ready-to-collect protocol

Date: 2026-12-05. Status: **no physical trials collected; Android distance remains unavailable**. This completes the practical calibration path permitted when compatible reference data are absent. It does not activate a coefficient.

## Method and evidence boundary

Use one constant measured metres/individual step for each **person × Android device × placement × gait**. Walking and Running have separate packets and coefficients. Adamakis (2021), [DOI 10.3390/technologies9030055](https://doi.org/10.3390/technologies9030055), §2.3 describes measuring distance over 20 normal steps and repeating that procedure separately for jogging. Aetron extends the measurement to multiple development trials and validates on separate acquisition groups; this pooling/validation policy is our adaptation. No height-, gender- or population-based coefficient is imported.

The [INTERLIVE statement](https://doi.org/10.1136/bjsports-2020-103147) motivates independent observers/video, synchronized trial boundaries and realistic phone placement. These personal trials do not meet a population-level validation claim. A count of one footfall is one step, not a two-step stride.

The existing Dart implementation computes:

```
L_dev = sum(development reference metres) / sum(development Android native steps)
distance_estimate = Android counted steps * L_dev
```

Reference manual/video steps validate the native counter separately and are not the fitting denominator. The effective metres-per-native-count ratio is an explicit Aetron adaptation of the measurement procedure. The caller preregisters an error budget for native-count agreement and for development-validation distance error; there is no default target in the pack. A coefficient that fails validation remains unavailable rather than being adjusted using validation/test outcomes.

## Local data audit and choice

| Available source inspected | Relevant evidence | Missing requirement for Android calibration |
|---|---|---|
| Caramaschi | Independently wheel-measured walking distance | No synchronized Android native count + independent footfalls |
| Oxford WPD | Reference-device walking steps; changing counters in some traces | No independently measured path length or TYPE_STEP_COUNTER contract |
| SHL Running | Actual phone streams and coarse activity/scene labels | No independent running distance or manual/video steps |
| SLEDataset2 | Local JSON has walking stride lengths, height and IMU | No Android native counter; Walking source cannot supply Running coefficient |
| RBDS/Fukuchi | Local force/kinematic running files | No synchronized Android phone counter or placement validation |

These files can support narrower component research; they cannot qualify a personal Android profile by combining unrelated sessions or devices. The new native-counter dataset candidate is metadata-only and does not yet establish independent distance/step references. No further bulk download or legacy coefficient refit is required for this protocol.

## Pre-registration and acquisition

1. Copy [packet_template.json](android_calibration/packet_template.json) and [trials_template.csv](android_calibration/trials_template.csv) to the private measurement directory. Fill protocol ID, a UTC registration time before any trial, device/person aliases, fixed phone placement and one gait. Enter both acceptance budgets as relative errors in `[0,1]` **before** measurement. Keep the initial packet hash and acquisition-group/split roster with the evidence.
2. Assign whole acquisition sessions to `development` or `validation` in advance. Keep a separate Field/Independent Test roster out of the fit. Use the same person/device/placement within a packet. A new placement or the other gait needs its own packet. Separate repeats should cover the intended comfortable/slower/faster pace range; document the exact repeats/range before collection rather than selecting successful trials afterward.
3. Independently measure the start/end course using a checked measuring wheel or a surveyed track. For the source-style short calibration, mark the actual travelled endpoints over 20 counted walking steps, then repeat separately for jogging. Longer repeated verification courses may be declared in the plan. Record turns, slope, surface and wheel resolution; GPS distance is not the reference.
4. Keep the Android step-counter sensor registered before, during and after the trial. While still at the start, log its cumulative baseline and actual capture/receipt timestamps. Record each native update, app/OS/sensor identity and source interruption. At completion, stop movement, collect the tail delivery and log the final cumulative count. Android timestamps the last step in an event; never infer individual footfall timing from receipt spacing. A reset/reboot inside a trial invalidates that trial.
5. Count footfalls independently of the phone. Prefer two observers reviewing the synchronized video; record both counts and resolve disagreement from video before locking the reference. Synchronize start/end cues between video and native log and retain the method. Keep the phone output hidden from reference counting. Record evidence IDs/hashes; personal video/raw logs remain in the private measurement directory.
6. Lock reference metres, reference steps, native start/end counters and acquisition group. Missing evidence is not zero. Record failed/interrupted trials and reasons; do not silently substitute another activity, source or imputed counter.

## Executable packet and report

The CSV is a collection worksheet. The JSON packet is the typed executable input: copy `trial_template` into `trials` for each measured row. Set `split` to `development` or `validation`; methods to `measuring_wheel` / `independently_surveyed_track` and `manual_count` / `independently_reviewed_video`. Enter actual positive `reference_distance_m` and integer `reference_steps`, raw integer `android_counter_start` / `android_counter_end`, evidence and group IDs, and UTC start/end. Trial intervals must not overlap. `role` must remain `development_calibration`.

The runner invokes the **existing** `AndroidStepLengthDevelopmentCalibrator`; it does not duplicate the runtime fit or install a result. It checks pre-registration, counts/units, custody, counter reset and separately measured groups, then reports native-step MAPE, distance MAE/MAPE/bias for development and validation, rejection status and packet SHA-256. `candidate_metres_per_step` is the raw development ratio; only `verified_development_metres_per_step` may be present after all gates pass. Even then `runtime_enabled` is always false.

```sh
AETRON_ANDROID_CALIBRATION_INPUT=/private/path/walking-packet.json \
AETRON_ANDROID_CALIBRATION_OUTPUT=/private/path/walking-report.json \
flutter test --no-pub test/adaptive_android_calibration_packet_test.dart \
  --plain-name 'physical packet runner' --reporter expanded
```

This uses the Flutter VM because existing domain interval types import Flutter foundation. No new dependency or platform API is required. An untouched template is intentionally rejected; no missing value becomes a coefficient. A rejected measured fit still produces its error report. All reported errors are development evidence, not independent benchmark results.

## Activation boundary

The optional estimator produces capture-owned native intervals and is integrated with the canonical ledger and worker provenance. Android Running still needs an eligible measured profile with matching device/person/placement identity and hardware handover/background evaluation. Without that profile its distance remains unavailable. Selected Android Walking uses the separate Pratama population estimate when measured height and coefficient category are available. Counts/cadence continue to work; Cycling never uses this estimator. Changing pace or placement outside the measured scope invalidates the personal constant model.

Code verification: the original six Android tests pass. Five packet tests cover actual fit/report arithmetic, no final-test fitting, timestamp/counter/schema errors, custody rejection and unavailable templates. No original-paper benchmark, real-device accuracy result or physical Field Evaluation is claimed.
