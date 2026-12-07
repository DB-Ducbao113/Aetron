# Final motion gate: software validation and device recording

Baseline: `80f3e88e` and `e772b4ac`. Periodicity correction: `ca794c78`.
Controlled replay implementation: `48cc2dda`.
All measurements below use synthetic observations, not physical phone trials.
Production's null-default policy is unchanged. The correction applies only to
the explicitly selected experimental policy.

## Defect and correction

The old normalized lag correlation already removed the window mean. Removing
the mean again cannot fix the ramp. A 71-sample linear ramp has correlation
**0.9661399548532731 at lag 5** (250 ms at 20 Hz), above the inherited 0.5
condition. Its short-lag similarity decreases without returning to a periodic
peak. Maximizing that similarity confuses a trend with repetition.

`StepMotionGate._periodicRhythm` now subtracts the least-squares line, including
the mean, and selects positive local correlation maxima in the existing gait
band. A candidate lag must still fit at least two periods in the 3.5 s window.
Numerically flat residuals return zero; the bound `scale * N * double epsilon`
only protects floating-point cancellation, and is not a sensor noise threshold.
The slow-band boundary includes its straddling discrete bin: 0.65 Hz at 20 Hz
is 30.77 samples, whose sampled peak is at lag 31.

[NIST's stationarity guidance](https://www.itl.nist.gov/div898/handbook/pmc/section6/pmc622.htm)
supports removing a fitted trend before analyzing residual correlation.
The local-peak/two-cycle check is an Aetron engineering adaptation of the existing
correlation feature. It is not SLAC's classifier or a separate step detector.
Requiring additional complete cycles or two separate long-lag correlation peaks
was not adopted: a 3.5 s window contains only 2.275 cycles at the supported slow
edge. No new sensor threshold, classifier, fitted coefficient or parameter
search was introduced. Correlations are cached once per window.

SLAC Eq. 6 mean and population variances still use the original magnitudes,
before detrending. Multi-sensor rules, missing-sensor semantics, indivisible
delayed batches, bounded pending accounting, rejected-increment isolation,
exclusive ledger ownership, treadmill support and production decisions remain
covered by regression tests. GPS filters, native pedometer processing, IOD,
step-length models, source arbitration and workout persistence retain their
previous behavior. Native reports and IMU vectors have optional observation taps.

## Paired results against e772b4ac

The same 17 raw traces and native reports are checked against the existing
`test/fixtures/motion_gate_refinement/comparison.json.gz`. A = native-only,
B = production, C = experimental without magnetometer, D = experimental with
magnetometer. The table shows D; distances are credited metres, rounded for
display only. Exact values and host replay timings are in
`test/fixtures/final_motion_gate/comparison.json.gz`.

| Trace | Accepted steps before → after | Credited m before → after |
|---|---:|---:|
| irregular_shaking | 0 → 0 | 0 → 0 |
| rhythmic_shaking_flat_field | 12 → 12 | 8.4 → 8.4 |
| rhythmic_shaking_varying_field | 12 → 12 | 8.4 → 8.4 |
| rhythmic_shaking_stationary_gps | 0 → 0 | 0 → 0 |
| rotation | 0 → 0 | 0 → 0 |
| screen_tapping | 0 → 0 | 0 → 0 |
| monotonic_non_gait_ramp | **12 → 0** | **8.4 → 0** |
| slow_walking | 4 → 4 | 2.8 → 2.8 |
| normal_walking | 12 → 12 | 8.4 → 8.4 |
| running | 21 → 21 | 14.7 → 14.7 |
| treadmill | 14 → 14 | 9.8 → 9.8 |
| walking_rotating_phone | 12 → 12 | 8.4 → 8.4 |
| delayed_native_batch | 12 → 12 | 8.4 → 8.4 |
| streaming_slow_walking | 4 → 4 | 2.8 → 2.8 |
| streaming_normal_walking | 12 → 12 | 8.4 → 8.4 |
| streaming_running | 21 → 21 | 14.7 → 14.7 |
| shaking_then_walking | 24 → 24 | 8.4 → 8.4 |

D retains **136/136 supplied genuine steps**, unchanged from the baseline.
The final transition trace still conservatively loses its first genuine distance
increment after rejection; this is the existing reanchor policy. C changes the
ramp from accepted to **12 uncertain steps / 0 m**, because missing magnetic
evidence cannot authorize rejection. D rejects all 12 ramp steps. A and B retain
their baseline results, including the known ramp false positive. The magnetic
controls and missing-sensor controls also retain their intended outcomes.

`test/motion_gate_periodicity_test.dart` additionally covers constant signals,
rising/falling/curved trends, deterministic irregular motion, and genuine gait
with positive/negative linear drift at 0.65, 1.8, 2 and 3 Hz. The ramp regression
was observed failing with the legacy correlation path and passing with the fix.

The focused regression suite passes 208 tests. Static analysis and the debug
Dart bundle build pass. A clean index snapshot excludes unrelated uncommitted
GPS/Record work; exact checks and their scope are in `validation.json` alongside
the comparison. The JSONL replay command was exercised with a 326-event synthetic
control and one synthetic reference annotation. It is not a recorded phone trial.

## Record a real-device trial

This is a separate developer entry point, using existing shared IOD sensor
acquisition, the native step adapter and `StepTrackingService`. It never opens
the workout database, workout repository, authentication or sync. It reuses
`IodExperimentStorage` for local observation files. The ordinary application
does not import this entry point and keeps its experimental provider null.

From the repository root, list physical devices and launch:

```sh
flutter devices
flutter run --debug -d DEVICE_ID -t lib/dev/main_motion_trial.dart \
  --dart-define=AETRON_MOTION_TRIAL=true \
  --dart-define=AETRON_BUILD_COMMIT="$(git rev-parse HEAD)"
```

The entry point refuses release/profile builds or a missing opt-in flag. No
backend credentials are needed. Physical trials remain an owner-controlled
stage; this change has not launched or measured a phone trial.

1. Enter a trial ID using 1–80 letters, digits, underscores or hyphens, such as
   `phoneA_treadmill_pocket_01`. Select walking/running. Optional measured height
   and gender feed the unchanged step-length model when native distance is absent.
   With unsupported/missing profile or cadence, model distance stays unavailable.
2. Tap **Start trial**, grant motion permission, and grant location if GPS context
   is wanted. Remain still during permission prompts and until Recording appears.
   Keep this foreground screen open. Watch for a native status/report;
   missing native hardware or permission is shown as a failed start. IMU streams
   with no observations remain missing, with no synthesized zero samples.
3. An independent observer counts every actual step from Start through Stop.
   Record phone model, OS, placement, scene, activity and any measuring-wheel or
   other independent distance reference in the notes. Initial native baselining
   can lose a first increment; include it in the reference count so the loss
   remains visible. Do not subtract it to improve the measured result.
4. For a quiet or shaking trial the actual reference count is normally zero.
   Include normal/slow gait, running and treadmill observations as relevant;
   do not use only shaking trials. Keep ambiguous rhythmic trials labeled by
   the observer. Do not tune thresholds to the synthetic rhythmic-shaking trace.
5. Tap **Stop trial**. Enter the manually counted cumulative step total and notes,
   then tap **Save manual annotation**. An annotation covers trial start through
   the recorded stop time. Intermediate annotations during recording cover the
   prefix ending at annotation time. Further annotations append without changing
   observations. Reference counts never enter any policy.
6. Tap **Stop and export JSONL**, and use the system share sheet to save/copy the
   file to the analysis computer. Retain the original file. **Start trial** creates
   a new file even when reusing an ID; annotations remain attached to the trial
   that created their file.

Files are under application Documents:
`iod_experiments/motion_trials/<trial-id>_<creation-us>.jsonl`. They flush every
second and on stop/export. Storage failures are displayed and prevent a success
export; crash recovery/lossless background recording is not claimed.

Android debug fallback export (replace SERIAL and FILE):

```sh
adb -s SERIAL shell run-as com.aetron.app ls app_flutter/iod_experiments/motion_trials
adb -s SERIAL exec-out run-as com.aetron.app cat \
  app_flutter/iod_experiments/motion_trials/FILE.jsonl > trial.jsonl
```

On iOS use the share sheet, or Xcode → Window → Devices and Simulators → select
the device/application → Download Container. The file is in the downloaded
container's `AppData/Documents/iod_experiments/motion_trials/` directory.

## Replay and interpret an exported file

```sh
AETRON_MOTION_TRIAL_INPUT=/absolute/path/trial.jsonl \
AETRON_MOTION_TRIAL_OUTPUT=/absolute/path/replayed.jsonl \
flutter test test/motion_trial_replay_test.dart \
  --plain-name 'replay recorded JSONL in original receipt order through all policies' \
  --reporter expanded
```

The runner checks the schema, contiguous input sequence and stop marker. It uses
file order, preserving separate capture and receipt timestamps, and ignores
stored policy outputs and reference annotations as policy inputs. The same
recorded IMU/native-update events feed native-only, production and refined paths.
Raw cumulative native samples are also preserved as evidence; native updates
retain the actual service preprocessing used during recording. Replay does not
rerun native hardware or invent per-step timestamps within a cumulative batch.

The file contains timestamped acceleration (gravity removed, m/s²), gyro (rad/s)
and magnetometer (µT) x/y/z; original native platform reports before validation
or rebasing, cumulative counts and session cumulative native distance when
supplied; processed native updates; available raw GPS;
policy decisions and reasons; original SLAC features and corrected correlation;
pending steps/metres; offered, settled and credited increments; and authoritative
ledger distance. Unavailable native distance is null, distinct from zero. Native
platform payloads remain verbatim, including `timestampMs` in UTC milliseconds;
the outer capture/receipt fields use UTC microseconds. A capture test verifies
that duplicate reports and unreduced native cumulative distance are retained as
evidence while the existing adapter still rejects duplicates and rebases distance.
Native activity recognition is explicitly `unavailable_in_current_runtime`; requesting
Android motion permission does not imply a native activity classifier exists.

The existing authority and exclusive ledger hold the **controlled step-fallback
lane** fixed, matching the existing motion audit's isolation strategy. GPS is
recorded context, not a new GPS evidence or source-switching algorithm. These
distances are the trial ledger's authoritative totals, not persisted workouts.
The new replay is checked against the existing audit on its 16 non-GPS-veto
traces; all 17 traces including the stationary-GPS veto remain covered by the
original paired ablation. Complete GPS/IOD/source-transition workout validation
is outside this isolated motion-gate trial.

Exploratory seeds remain 0.35 m/s² acceleration mean, 1 (rad/s)² gyro variance,
1 µT² magnetic variance, and correlation 0.5, exactly as in the reference commits.
They are uncalibrated engineering policy, not published physical guarantees.
Stationary rhythmic shaking with matching available observations still accepts
12/12 synthetic steps and 8.4 m, including a uniform field. Genuine treadmill
motion must remain supported. Observationally matched signals remain ambiguous;
no physical effectiveness or real-device accuracy is claimed until independent,
manually counted phone observations exist.
