**Motion gate audit and synthetic ablation — 759781f9**

Audited implementation: `759781f982daab40d2cbdbc60d5ae122b29e0315`, local `research/final-refinement`, 2026-12-07. The active gate, acquisition service, native distance authority and ledger match that commit. The working copy also contains unfinished GPS edits; this audit does not change or assess those algorithms. No production source or threshold was changed.

The result is narrower than “SLAC motion validation”: magnetic variance is diagnostic in this gate, C and D have identical decisions on all 17 traces, and the original 12/12 rhythmic-shaking failure is reproduced. Synthetic batch gait retention is complete, but one-second delivery reveals incomplete confirmed step retention during startup. Physical effectiveness has not been validated.

**Active runtime trace**

| Stage | Actual source and behavior |
|---|---|
| Startup | [Record](../../lib/features/workout/presentation/screens/record/record_providers.dart) `startWorkout` subscribes to `motionStream`; [IodController](../../lib/features/iod/presentation/providers/iod_controller.dart#L133) calls `startWorkoutMotion`. |
| Acquisition | [IodSensorAcquisitionService](../../lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart#L63) reuses existing subscriptions: user acceleration and gyro request 50 ms; magnetometer uses the `sensors_plus` 6.1.2 default 200 ms. Requested rates are not measured phone delivery rates. |
| Inputs | Linear acceleration excludes gravity in m/s²; gyro is rad/s; magnetic field is µT. Each vector becomes `sqrt(x²+y²+z²)` via [IodSensorSnapshot](../../lib/features/iod/domain/models/iod_sensor_snapshot.dart#L137). Native gravity compensation comes from Android `TYPE_LINEAR_ACCELERATION` or iOS `CMDeviceMotion.userAcceleration`; the pinned iOS plugin converts g to m/s² with 9.81. |
| Capture clocks | `_emitMotion` uses `event.timestamp`, rejects future/non-finite observations and never substitutes receipt time. Pinned plugin sources convert boot-relative sensor clocks into epoch microseconds. [Android pedometer](../../android/app/src/main/kotlin/com/aetron/app/StepSensorHandler.kt#L110) separately converts sensor nanoseconds into epoch milliseconds; [iOS pedometer](../../ios/Runner/AetronStepSensorPlugin.swift#L170) uses `CMPedometerData.endDate`. [NativeStepSensorAdapter](../../lib/core/services/sensor/native_step_sensor_adapter.dart#L123) preserves the capture and receipt clocks; StepTrackingService carries `capturedAt` into `WorkoutStepUpdate`. These conversions were inspected; physical cross-sensor clock alignment was not measured. |
| Alignment | [StepMotionGate.observe](../../lib/features/workout/domain/services/step_motion_gate.dart#L54) keeps separate monotonic sensor queues, discards samples less than 40 ms apart, and retains 30 s. `validateInterval` queries common capture-time windows; it does not resample, pair samples or correlate phase across sensors. `_rhythm` assumes sample-index spacing through an average sample rate. |
| Decisions | [validateInterval](../../lib/features/workout/domain/services/step_motion_gate.dart#L99) rejects implausible supplied intervals or >4.5 steps/s; missing capture support is uncertain; outdoor stationary GPS rejects; fully covering accepted GPS movement accepts. Otherwise acceleration rhythm >=0.5 accepts regardless of gyro/magnetometer. Acceleration rhythm <0.5 AND gyro rhythm <0.5 rejects. Other cases are uncertain. |
| Native accounting | Record consumes cumulative raw deltas before rejection and resets [NativeStepDistanceAuthority](../../lib/features/workout/presentation/screens/record/workout_motion_accounting.dart#L73) on rejection. Uncertain native observations remain internally retained and can credit plausible estimated distance through [AdaptiveDistanceLedger](../../lib/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart#L149) with `supported:false`. They are not confirmed locomotion. |
| Completion | [WorkoutSessionFinalizer](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart#L260) presents `accepted_steps`; uncertain counts remain in the audit. `_motionValidationSnapshot` can reconcile uncertain intervals using later GPS support covering their entire capture interval. Pause/resume/source changes clear IMU windows. The old `evaluate` bout API is retained for comparative tests; active Record uses `validateInterval`. |

The timestamp/unit expectations agree with the [Android SensorEvent documentation](https://developer.android.com/reference/android/hardware/SensorEvent#timestamp). The installed `sensors_plus-6.1.2` sources inspected were `android/.../StreamHandlerImpl.kt` and `ios/sensors_plus/Sources/sensors_plus/FPPStreamHandlerPlus.swift`. Boot-to-wall conversions do not establish measured clock drift, scheduling order or phone sampling quality.

**Research representation**

[SLAC Section 3.3, printed Equation 6](https://www.cse.ust.hk/~gchan/papers/TMC18_SLAC.pdf#page=5) defines:

\[
h_a=W^{-1}\sum a_t,\qquad
h_r=W^{-1}\sum(r_t-\bar r)^2,\qquad
h_m=W^{-1}\sum(m_t-\bar m)^2.
\]

Its prose calls the latter two standard deviations; the printed expressions are variances. The publication combines thresholded features for walk recognition. Numeric feature thresholds and the 3.5 s Aetron window are not specified in Section 3.3.

Aetron has the magnitude inputs and the population-variance expression for magnetic magnitude. However, acceleration mean is used only to center the autocorrelation calculation, gyro variance is absent from the active decision, and magnetic variance is never referenced in a motion branch. Therefore the Equation 6 three-feature decision mechanism is not implemented.

SLAC Equation 7 compares adjacent W-sample segments using their own means and standard deviations. Aetron instead computes an adapted, overlapping lag correlation:

\[
R(k)=\frac{\sum_{i=k}^{N-1}(x_i-\bar x)(x_{i-k}-\bar x)}
{\sqrt{\sum_{i=k}^{N-1}(x_i-\bar x)^2\sum_{i=k}^{N-1}(x_{i-k}-\bar x)^2}},\quad
S=\max(0,\max_k R(k)).
\]

This is a real periodicity-related mechanism, but not an exact Equation 7 port. It corroborates supplied counts and generates no step events. A maximum positive lag correlation is also not sufficient to establish a repeating gait cycle: the monotonic ramp trace is accepted.

| Active condition | Value | Provenance |
|---|---|---|
| Analysis lookback | 3.5 s | Existing Aetron `kActiveBoutTimeout` reused as a motion window, not SLAC W. |
| Sensor edge/inter-sample gap | <=250 ms | Existing Oxford continuity guard adapted to this window. |
| Required samples | >=35 accel/gyro; >=3 magnetometer | Aetron support conditions. |
| Observation throttle/history | 40 ms / 30 s | Aetron transport/resource policy. |
| Correlation decision | 0.5 | Explicitly documented engineering condition awaiting device validation. |
| Lag band | `ceil(fs/4.5)` through `floor(fs/0.65)`, also `<N~/2` | Existing gait band reused; `fs=(N-1)/3.5`. Not a SLAC coefficient. |
| Native interval step-rate limit | 4.5 steps/s | Existing application plausibility bound, separate from proof of gait. |
| Magnetic gate threshold | None | `_variation` is written only to `_lastMagneticVariation`/diagnostics. |

Magnetometer information **does** enter a separate scene pathway: one-second epoch means feed [TemporalEnvironmentClassifier](../../lib/features/iod/domain/services/temporal_environment_classifier.dart#L101), which computes variance across ten means. [RuleBasedEnvironmentClassifier](../../lib/core/services/environment_detector.dart#L381) supplies its existing development threshold `5.586760182306787 µT²` with a 10 m GPS-quality threshold. This is not the gate's short-window variance or a SLAC anti-shake threshold. The executed probe held good GPS fixed: constant magnetic means produced `outdoor`; alternating 40/60 µT means produced `detecting`. Scene can consequently affect Record's outdoor stationary veto, so direct-gate C/D equivalence must not be generalized to the entire IOD/source pipeline.

**Experiment and raw evidence**

[Replayer](../../test/helpers/motion_audit/replay.dart) and [tests](../../test/motion_gate_ablation_test.dart) use the existing gate, native distance authority and exclusive ledger. A bypasses the gate; B passes acceleration only; C passes acceleration+gyro; D passes all three sensors. Native batches, raw vectors, timestamps, labels, scene, GPS flags and source ownership are identical across variants; only gate sensor inputs are masked. Source ownership is deliberately held in the pedestrian fallback lane to isolate gate accounting, including the stationary-GPS probe. This is not an end-to-end GPS/source-arbiter comparison.

All 17 traces are synthetic. Most request 20 Hz accel/gyro and 5 Hz magnetic samples. Seed 42 defines irregular inputs. Gait magnitudes are `2+sin(2πft)` at 0.65, 1.8, 2 or 3 Hz; rotating-phone traces rotate vectors and vary gyro magnitude. Flat fields are 45 µT; varying-field traces use `45+10 sin(πt)` µT. Native reports and true/false labels are explicitly supplied by the fixture. Their distance inputs use 0.7 m per supplied step as synthetic iOS-style native metre deltas; this is not a fitted or production step-length model. No Android/iOS hardware step detector was executed. The original 50 Hz fixture in `motion_validation_test.dart` was separately replayed unchanged to reproduce 12/12.

[Results](../../test/fixtures/motion_gate_audit/ablation.json) retain every interval decision, distance credit, timing and IOD probe. [Raw observations](../../test/fixtures/motion_gate_audit/ablation.json.raw.json.gz) preserve every generated vector, capture time and native report. Regression checks compare the archive with immutable generated inputs. Raw archive SHA-256: `b034387c67eda165342a5ba3980ee3bd773f9c85d3121740ec133ad7eab6fae6`.

Cells below are **false confirmed steps / false credited metres**. Every false trace supplies 12 native increments, with zero reference locomotion by synthetic construction.

| Synthetic non-gait condition | A | B | C | D |
|---|---:|---:|---:|---:|
| irregular shaking | 12 / 8.4 | 0 / 8.4 | 0 / 0.0 | 0 / 0.0 |
| rhythmic shaking flat field | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 |
| rhythmic shaking varying field | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 |
| rhythmic shaking stationary gps | 12 / 8.4 | 0 / 0.0 | 0 / 0.0 | 0 / 0.0 |
| rotation | 12 / 8.4 | 0 / 8.4 | 0 / 0.0 | 0 / 0.0 |
| screen tapping | 12 / 8.4 | 0 / 8.4 | 0 / 0.0 | 0 / 0.0 |
| monotonic non gait ramp | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 |

B leaves the irregular/rotation/tap counts uncertain: confirmed steps are zero, but all 12 remain internally retained and 8.4 m is credited as an unsupported estimate. C/D reject those intervals. For rhythmic shaking, acceleration passes first; neither gyro nor magnetic variance can veto it. Flat and varying fields change the diagnostic value but not any decision. C and D are exactly equal on steps, reasons, latency and distance for all 17 traces after excluding magnetic diagnostics and processing times.

| Synthetic gait, one seven-second batch | Supplied steps | Confirmed steps A / B / C / D |
|---|---:|---|
| slow walking | 4 | 4 / 4 / 4 / 4 |
| normal walking | 12 | 12 / 12 / 12 / 12 |
| running | 21 | 21 / 21 / 21 / 21 |
| treadmill | 14 | 14 / 14 / 14 / 14 |
| walking rotating phone | 12 | 12 / 12 / 12 / 12 |

Those batches retain all supplied steps in all variants. This does not establish genuine human step retention. One-second native delivery exposes the startup behavior below; B/C/D are equal. All supplied steps remain internally retained and their estimated distance is preserved, but startup counts stay uncertain and are omitted from confirmed completion Steps when GPS cannot resolve them.

| One-second native delivery | Supplied | Confirmed B/C/D | First accept A (s) | First accept B/C/D (s) |
|---|---:|---:|---:|---:|
| slow walking | 4 | 3 (75.0%) | 2.0 | 4.0 |
| normal walking | 12 | 7 (58.3%) | 1.0 | 4.0 |
| running | 21 | 12 (57.1%) | 1.0 | 4.0 |

For seven-second batches, decisions arrive at 7 s because the native report itself arrives then. Rejection of irregular shaking/rotation/tapping first occurs at that report in C/D; A never rejects, B abstains. A batch captured at 7 s and delivered at 9 s is accepted at 9 s, with no extra simulated delay from B/C/D. These are simulated receipt-time latencies from onset, not measured phone delivery latencies or CPU execution times.

In shaking-then-walking, C/D reject the first 12 false increments and confirm all 24 subsequent supplied walking steps. No false distance is revived. The reset makes the first subsequent walking batch an anchor: only 8.4 m of its 16.8 m genuine distance input is credited. This is an observed conservative distance-recovery cost, not evidence of complete distance retention.

**Processing measurements**

Apple M5/arm64, macOS, Flutter 3.47.1 / Dart 3.13.1, desktop Flutter-test JIT. Each trace/variant received 20 warmup and 101 timed fresh-object replays, with variant order rotated. Normal seven-second walking replay:

| Variant | Median µs | p95 µs |
|---|---:|---:|
| A | 2 | 3 |
| B | 19 | 46 |
| C | 35 | 75 |
| D | 39 | 74 |

The measured median C-to-D increment is 4 µs for that trace, with no decision change. This measures input filtering, magnitude conversion, gate work and the common native-authority/ledger path; A also scans the same synthetic input. It excludes hardware acquisition, platform transport, actual native detection, device CPU load and battery use. A is not a physical native-only power baseline. Tail timing is noisy under desktop test scheduling; no phone resource conclusion follows.

**Published and device results**

SLAC reports 92.45% versus 80.12% classification accuracy and 88.58% versus 60.65% TNR when adding magnetic evidence in its own 3,788-reading evaluation ([Figure 10 discussion](https://www.cse.ust.hk/~gchan/papers/TMC18_SLAC.pdf#page=10)). These are published research results, not measurements reproduced here and not Aetron accuracy estimates.

Recorded real-device observations: **none**. The owner confirmed no suitable recordings with paired native counts and manually counted reference steps were available. No physical false-step rate, genuine human retention, native batching latency or battery overhead was measured. Uniform-field treadmill motion can be observationally identical to rhythmic shaking in the available magnitude signals. A universal low-magnetic-variance veto would sacrifice that preservation condition; this audit supplies no calibrated alternative threshold.

**Executed verification and scope**

- Baseline motion/acquisition/accounting/ledger selection: 40 passed.
- Ablation export run: 7 passed, with 101 timed replays per variant/trace after warmup.
- Final selection below, including archive preservation: 59 passed, 1 skipped because `AETRON_CIOD_CSV` was unavailable.
- `flutter analyze --no-pub`: no issues.
- The pre-existing tracked working-copy diff was byte-identical before/after the audit. Production code, GPS parameters and dependencies were not modified.

```sh
AETRON_MOTION_ABLATION_OUTPUT=/tmp/aetron-motion-audit/ablation.json \
  flutter test test/motion_gate_ablation_test.dart

flutter test test/motion_gate_ablation_test.dart \
  test/motion_validation_test.dart test/wp01_sensor_contract_test.dart \
  test/workout_motion_accounting_test.dart test/adaptive_distance_ledger_test.dart \
  test/adaptive_temporal_environment_test.dart test/iod_workout_integration_test.dart

flutter analyze --no-pub
```

The demonstrated gaps are documented rather than hidden with new thresholds. The existing gate is not experimentally established as SLAC's three-sensor rejection mechanism, nor as a physically validated anti-shake solution. No new detector or framework was introduced.
