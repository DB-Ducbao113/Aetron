# SV-09 Auto-Pause capture-time verification

**Fixed for the reproduced Forest Oak publication gap on `ekf`.** The failing Record assertion on `732789d` reproduced false Auto-Pause at 2 s and 13 s while the same synthetic person kept walking. Both the fallback ticker and the startup/stall watchdog treated elapsed time since a cumulative count reached Record as lack of movement. Oak delivers the count for a ten-second bout, so no new count is expected during much of a valid bout. [Baseline evidence](WALKING_MOTION_TARGETED_CLOSURE_20261203.md#exposed-replay-and-fixed-controls)

The adapter now publishes an advisory observation after the capture clock closes each one-second window. This uses Oak's existing activity screen over the same resampled observations. The activity stream has no cumulative count, distance or cadence authority. The published step stream and the selected bout computation retain their existing contracts. Record enters Auto-Pause when three contiguous captured seconds show low activity and the last capture window is still fresh. A missing window interrupts accumulation. An established pause persists through capture loss and expires only with fresh activity or a GPS handoff. Late or overlapping observations cannot overwrite newer evidence, and a delayed count can update totals while the current pause flag remains tied to capture evidence. [Sensor adapter](../../lib/core/services/sensor/research_walking_step_sensor_adapter.dart) · [Record timing](../../lib/features/workout/presentation/screens/record/record_providers.dart)

## Observed controls

| Synthetic capture | Step delivery | Live Auto-Pause and recovery | Saved steps | Elapsed / moving | Distance |
|---|---|---|---:|---:|---:|
| Continuous Walking | Immediate and batched | No pause in either | 40 | 21 s / 19 s | 30.162656 m |
| Walk, stop at 6 s, restart at 14 s | Immediate and batched | Paused at 10 s and resumed at 16 s in both | 24 | 21 s / 11 s | 18.097593 m |
| Slow Walking, 93 steps/min input after two quiet onset seconds | Immediate and batched | No pause in either | 28 | 21 s / 17 s | 21.113859 m |
| Same true stop with quiet observations delivered six seconds late | Batched | No stale pause | 24 | 21 s / 11 s | 18.097593 m |

The fast and slow test pairs use the same sampled acceleration and supported motion intervals. The immediate arm redistributes the same final integer counts over their corresponding intervals. Paired distances agree to the displayed precision, with a last-bit rounding difference in the slow pair. The comparison across all 17 existing WP12 cases had exactly equal persisted checkpoint and terminal step, time, distance and energy fields against `732789d`. A separate adapter test verified that quiet and active capture windows reach the service before the first count, without inventing evidence over a raw-capture gap.

Independent review reproduced two additional failures on the first correction. Capture loss after a confirmed stop resumed the live indicator at 17 s, and a GPS seed could inherit the step-fallback pause. The follow-up retained the pause through signal loss and stale activity, then released it on a fresh active window or first accepted GPS fix. The two independent assertions passed against the follow-up.

## Affected regression

| Check | Result |
|---|---:|
| Capture-time replay and scoped Walking/Running controls | 12 passed |
| Independent dropout, delayed recovery and GPS seed assertions | 2 passed |
| Existing WP12 replay, baseline and corrected runtime | 20 passed each |
| Strict WP14 custody replay | 26 passed |
| Strict WP14 step-service ingress | 5 passed |
| Adapter, sensor contract, tracking upload lifecycle and scientific result integration | 32 passed |
| Static analysis of changed Dart files | 0 issues |

The test changes are in the existing [Record replay](../../test/wp12_record_causal_replay_test.dart) and [adapter suite](../../test/research_walking_step_sensor_adapter_test.dart). Use `AETRON_WP12_CAPTURE_CONTROL=true` with `flutter test --no-pub test/wp12_record_causal_replay_test.dart` for the timed controls. Use the same test file without the flag for the 17-case replay and with `AETRON_WP14_CONTRACT=true AETRON_WP14_STRICT=true` or `AETRON_WP14_STEP_SERVICE=true AETRON_WP14_STRICT=true` for the other focused paths.

Low variation at the phone is an advisory signal. Very gentle movement can fall below the screen and movement of a stationary phone can exceed it. The controls include known synthetic stops and a slow supported gait. They do not establish physical-device latency, low-amplitude gait coverage or independent stationarity truth. **G08 remains FAIL** with 77/290 seated and 78/290 standing nuisance trials credited in the existing missing-GNSS repeat. The rejected classifier experiments and the supported Walking measurements remain the basis of that limitation. [Walking integrity](WALKING_MOTION_TARGETED_CLOSURE_20261203.md)
