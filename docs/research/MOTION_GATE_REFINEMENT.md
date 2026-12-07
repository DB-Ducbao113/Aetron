Implemented on `research/final-refinement`, using production `759781f9` and the unchanged raw observations from audit `5a5e8fc4`. Core implementation: `80f3e88e`. The Record integration and this evidence are in the following refinement commit. The default provider remains null: experimental decisions require an explicit `ExperimentalMotionPolicy`. No calibrated experimental configuration is enabled for users.

**Implementation and parameter provenance**

[SLAC §3.3, Eqs. 6–7 and Figs. 4/10](https://www.cse.ust.hk/~gchan/papers/TMC18_SLAC.pdf) supplies the feature rationale. For magnitude sequences a, r and m, the printed Eq. 6 is:

```
ha = sum(a[i])/Na                         [m/s²]
hr = sum((r[i] - mean(r))²)/Nr             [(rad/s)²]
hm = sum((m[i] - mean(m))²)/Nm             [µT² in Aetron]
```

The paper's prose calls hr/hm standard deviations; this implementation follows its printed population-variance expressions, as requested. Its indoor magnetic-diversity assumption and reported walk-detection experiments do not establish treadmill, running, or Aetron anti-shake accuracy. We transfer no published accuracy numbers or datasets.

`lib/features/workout/domain/services/step_motion_gate.dart` computes these features in `_features`, evaluates `_experimentalWindow`, and aggregates capture windows in `_experimentalDecision`. The existing `_rhythm` remains a NAC-inspired feature, not SLAC's step-counting implementation: it uses one window mean and maximizes `sum((x[i]-mean)*(x[i-lag]-mean))/sqrt(sum(left²)*sum(right²))` over existing 0.65–4.5 Hz lags, capped below half the window. It does not create steps. A high correlation alone no longer accepts the experimental path.

Acquisition stays in `lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart`: gravity-compensated user acceleration in m/s² and gyro in rad/s request the existing 50 ms sampling; magnetometer retains its existing default sampling and µT magnitude. Event capture timestamps feed `motionStream`. Record subscribes to this stream; each sensor is independently selected into the same capture-time bounds, without interpolation. Completeness remains a 3.5 s window, ≥35 IMU samples or ≥3 magnetic samples, and ≤250 ms edge/inter-sample gaps. The gate retains the existing ≥40 ms throttle and 30 s history. Nonfinite inputs/features and missing windows stay unavailable, distinct from observed zero variance. Completeness does not establish magnetic calibration or immunity to environmental interference. Compass and native activity recognition remain unavailable in this runtime.

Experimental decision policy (Aetron engineering rules, not published SLAC rules):

- Preserve existing hard checks: >4.5 supplied steps/s or an implausible distance interval rejects; reliable outdoor stationary GPS rejects, while full-interval ledger GPS movement supports acceptance. Existing activity constraints and ledger validation still apply.
- Gait support requires mean acceleration ≥ configured floor AND acceleration NAC ≥ configured correlation. It also needs complete gyro with variance ≤ configured quiet budget or gyro NAC ≥ correlation; alternatively, reliable magnetic variance > its quiet budget can corroborate conflicting/missing gyro evidence.
- With conflicting handling in a quiet or unavailable field, a second complete, nonoverlapping 3.5 s window of acceleration energy/rhythm can support sustained gait. It must already have been captured by receipt. Rotation speed and low magnetic variation alone never reject.
- Reject a sensor window only when complete acceleration and rotation are both nonperiodic and observed magnetic variance is quiet. Otherwise keep it uncertain. Missing magnetic data cannot supply this negative evidence.
- Every window in an indivisible long native batch must agree to accept/reject the batch. Mixed or incomplete evidence remains uncertain; no per-window count allocation is invented.

Test-only policy values are fixed exploratory seeds: acceleration mean floor **0.35 m/s²**, gyro quiet variance **1 (rad/s)²**, magnetic quiet variance **1 µT²**, correlation **0.5**. The acceleration seed borrows the existing Oxford peak-floor number, which is a different statistic and does not calibrate this mean. Gyro/magnetic seeds are uncalibrated unit-scale noise budgets. Correlation 0.5 is inherited from `759781f9`. No parameter search was performed. Production requires callers to supply noise budgets explicitly, and uses the unchanged legacy gate unless opted in.

`lib/features/workout/presentation/screens/record/record_providers.dart` adds the null-default provider and explicit resolution before pause/checkpoint/final freeze, on native reports, and on the existing 1 Hz ticker. Startup reports can wait for the first complete 3.5 s window. `StepMotionGate` stores original capture intervals, never revisits accepted/rejected decisions, suppresses duplicate/older/overlapping reports, and closes unresolved observations at pause/stop or after 30 s. Capacity is 750 intervals, derived from the existing history/throttle. Unknown counts remain recorded as uncertain, including expiry; they are not promoted or fabricated.

`NativeStepDistanceAuthority` in `lib/features/workout/presentation/screens/record/workout_motion_accounting.dart` now holds each already-consumed original delta with capture support, ownership generation and native/model provenance. It drains accepted decisions in capture order through the unchanged `AdaptiveDistanceLedger`; unknown deltas stay outside the ledger. Rejected/expired intervals, producer/lane changes, source generations and pause/resume cannot backfill distance. After rejection, the first native capture reanchors, so legitimate distance can be conservatively lost rather than bridged. Cycling still has no pedestrian distance authority. No GPS filters, P01/EKF/P02, IOD, native pedometer or step-length model changed.

**Paired synthetic measurements**

A = supplied native-report baseline; B = unchanged production motion decisions; C = refined without magnetic observations; D = refined with them. All 17 raw traces/native reports are identical to `5a5e8fc4`. These are designed synthetic vectors and supplied iOS-style native deltas, not real native-pedometer trials. Every supplied step has 0.7 m of synthetic native distance. Source ownership is fixed to pedestrian fallback to isolate motion; the stationary-GPS condition is supplied evidence, not an end-to-end GPS experiment.

Each false-result cell is `false confirmed steps / false credited metres`.

| Synthetic trace | A | B | C | D |
|---|---|---|---|---|
| irregular_shaking | 12 / 8.4 | 0 / 0.0 | 0 / 0.0 | 0 / 0.0 |
| rhythmic_shaking_flat_field | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 |
| rhythmic_shaking_varying_field | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 |
| rhythmic_shaking_stationary_gps | 12 / 8.4 | 0 / 0.0 | 0 / 0.0 | 0 / 0.0 |
| rotation | 12 / 8.4 | 0 / 0.0 | 0 / 0.0 | 0 / 0.0 |
| screen_tapping | 12 / 8.4 | 0 / 0.0 | 0 / 0.0 | 0 / 0.0 |
| monotonic_non_gait_ramp | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 | 12 / 8.4 |
| shaking_then_walking | 12 / 8.4 | 0 / 0.0 | 0 / 0.0 | 0 / 0.0 |

Each genuine-result cell is `confirmed / supplied genuine steps`; this is conditional retention of supplied native reports, not physical step-count accuracy.

| Synthetic trace | A | B | C | D |
|---|---|---|---|---|
| slow_walking | 4 / 4 | 4 / 4 | 4 / 4 | 4 / 4 |
| normal_walking | 12 / 12 | 12 / 12 | 12 / 12 | 12 / 12 |
| running | 21 / 21 | 21 / 21 | 21 / 21 | 21 / 21 |
| treadmill | 14 / 14 | 14 / 14 | 14 / 14 | 14 / 14 |
| walking_rotating_phone | 12 / 12 | 12 / 12 | 12 / 12 | 12 / 12 |
| delayed_native_batch | 12 / 12 | 12 / 12 | 12 / 12 | 12 / 12 |
| streaming_slow_walking | 4 / 4 | 3 / 4 | 4 / 4 | 4 / 4 |
| streaming_normal_walking | 12 / 12 | 7 / 12 | 12 / 12 | 12 / 12 |
| streaming_running | 21 / 21 | 12 / 21 | 21 / 21 | 21 / 21 |
| shaking_then_walking | 24 / 24 | 24 / 24 | 24 / 24 | 24 / 24 |

Startup first confirmation remains 4 s for all motion gates in the 1 Hz streaming traces (A: 2 s slow, 1 s normal/running). B leaves 1/5/9 steps uncertain for streaming slow/normal/running; C/D resolve all of them, retaining 100% confirmed supplied steps. Long batches first confirm at receipt 7 s, or 9 s with the 2 s native delay; original capture support is used.

C ends with 12 unresolved uncertain increments for irregular shaking, rotation, tapping, and the shaking portion of `shaking_then_walking`; D rejects those and has none unresolved on the original 17 traces. There are no open pending increments at completion, because unresolved entries close as uncertain. All raw observations remain available. On `shaking_then_walking`, genuine distance is A/C 16.8 m and B/D 8.4 m: B/D's rejection resets the native anchor, conservatively losing the next genuine batch's distance. All variants confirm the subsequent 24 supplied genuine steps; rejected shaking is never recovered.

Controlled additional observations preserve identical acceleration, gyro and native reports while changing only magnetic magnitude. At 3.5 s, acceleration mean is 2.03843 m/s² and gyro variance 4.58608 (rad/s)². The quiet field has measured variance 0; the varying field has 47.88024 µT². C stays uncertain for both. D holds 6 steps / 4.2 m uncertain in the quiet field but accepts/credits them in the varying field. The original 7 s rotating-walk trace remains fully accepted even without magnetic variation through sustained gait support. With all IMU missing, B confirms 0/12 steps but credits 8.4 unsupported metres; C/D retain 12 uncertain steps and credit **0 m**. A mixed delayed report spanning shaking and walking remains entirely uncertain with no distance allocation, rather than rejecting its legitimate component.

Rhythmic stationary shaking still confirms **12/12** and credits **8.4 m** in B/C/D, both with flat and varying magnetic fields. The monotonic non-gait ramp also remains accepted 12/12: existing NAC can score smooth drift highly. This refinement does not establish physical anti-shake effectiveness or solve observation-identical gait/shake ambiguity. It avoids forcing rejection by rejecting legitimate treadmill or phone-handling signals.

CPU timings below are median/p95 microseconds per whole replay, including gate, native-distance authority, ledger and result bookkeeping. They exclude sensor acquisition, OS pedometer, device power and phone scheduling. Host: Apple M5, macOS arm64, Flutter 3.47.1 / Dart 3.13.1 debug test runtime. Each trace/config has 20 warmups and 101 measured replays with rotated configuration order. Timing samples are preserved; these small desktop observations are not a mobile performance guarantee.

| Replay workload | A | B | C | D |
|---|---|---|---|---|
| normal_walking | 2 / 3 | 40 / 68 | 42 / 55 | 45 / 66 |
| streaming_normal_walking | 3 / 5 | 60 / 92 | 86 / 113 | 94 / 129 |

**Executed validation and preserved evidence**

- Focused regression/integration command in `test/fixtures/motion_gate_refinement/validation.json`: 185 tests passed across 26 files, covering motion, native counters, acquisition/lifecycle, distance ownership, finalization, permission scope, recording durability and summary consistency. After final finite-feature protection, the focused unit + real Record integration rerun passed 11 tests.
- The 8-file rerun against a snapshot of only the committed/indexed source passed 55 tests. This excludes pre-existing, unrelated dirty GPS work. Initial snapshot checks needed the repository fonts and tooling copied/linked before they could run; no production fix resulted from those setup failures.
- Real Record notifier integration (fake sensor/GPS/native acquisition, controlled capture/receipt clock and fake repository; real gate, authority, ledger and finalizer): steps/distance remain 0 during seconds 1–3, then resolve once to 8 steps / 5.6 m at second 4. A repeated native report adds neither. Saved session, adaptive snapshot and native-distance provenance agree. No hardware or Supabase was exercised.
- `deno test --allow-read --allow-env backend/supabase/functions/deterministic-finalize-worker/adaptive_canonical_test.ts backend/supabase/functions/deterministic-finalize-worker/index_test.ts`: **89 passed**.
- `dart analyze lib test`: no issues, in workspace and isolated snapshot. `flutter build bundle --debug --no-pub`: passed on the isolated source snapshot. `git diff --check`: passed. The widget regression emitted external ArcGIS tile HTTP 400 diagnostics without failing tests.
- Independent read-only review approved the experimental scope and reran its focused tests, including the mixed delayed-batch reproduction. There is no full-suite, native-device build or field accuracy claim.

Reproduce the paired experiment with `AETRON_MOTION_REFINEMENT_OUTPUT=/tmp/aetron-motion-comparison.json flutter test test/motion_gate_refinement_ablation_test.dart --reporter expanded`. The output includes all decisions, capture/receipt/resolution times, supplied/confirmed/uncertain counts, distance, feature diagnostics and every timing sample. The adjacent generated `.controls.raw.json.gz` preserves the controlled vectors/reports. New archived results are `test/fixtures/motion_gate_refinement/comparison.json.gz` and `controls.raw.json.gz`; gzip decoding yields JSON. Their hashes and commands are in `validation.json`.

The original raw archive `test/fixtures/motion_gate_audit/ablation.json.raw.json.gz` remains byte-identical, SHA-256 `b034387c67eda165342a5ba3980ee3bd773f9c85d3121740ec133ad7eab6fae6`. No suitable real-device recordings are available (confirmed by owner); **0 recorded/manually counted phone trials** were performed. Reliable sensor-noise calibration, shorter-than-window workouts, magnetic disturbances, background/device timestamp behavior, longer mixed native batches, mobile CPU/battery cost and physical step retention remain unvalidated. Physical anti-shake claims require phones and manually counted ground truth; the production fallback stays enabled pending that evidence.
