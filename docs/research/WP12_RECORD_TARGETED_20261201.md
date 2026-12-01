# WP-12 causal Record host results

**Submitted 2026-12-01.** The final replay completed **18/18** tests, including 17 synthetic cases and fixture identity. It ran the actual Record provider, ticker, fallback watchdog, coordinator and local finalizer. Platform streams and persistence were simulated. [Frozen protocol](WP12_RECORD_EXECUTION_MANIFEST_20261201.md) · [Timer order, saves and prior attempts](wp12_record_targeted_results_20261201.json)

## Oak reporting and Record Auto-Pause

C01 kept the source identifier, startup state and unavailable cadence identical. Both arms delivered 20 steps at 9.9 s and 40 by 19.9 s. Between those times the batch arm delivered zero-delta heartbeats then 20 steps. The control spread the same sum across ten positive updates.

| C01 observation | Batched | Immediate delivery |
|---|---:|---:|
| Auto-Pause at 12.999 s | false | false |
| Auto-Pause at 13.001 s | true | false |
| Auto-Pause just after 18 s watchdog | true | false |
| Moving time at 19.901 s | 0 s | 9 s |
| Final moving time | 2 s | 11 s |
| Final distance | 30.162656 m | 30.162656 m |
| Final duration / steps / kcal | 21 s / 40 / 0 | 21 s / 40 / 2 |

The first post-report Auto-Pause transition was the 13 s ticker callback. The watchdog also reached its 8 s stall branch at t=18 s. The batch cleared the flag at 19.9 s. Both arms had the same startup stall before the first positive update. C02 genuine-stop has no independent precisely timed movement interval. Until a positive report arrives, pending work and stopped movement can produce the same input to Record. A timing-policy change needs distinguishable motion evidence and a reviewed true-stop guard. [Timer and step implementation](../../lib/features/workout/presentation/screens/record/record_providers.dart#L1745-L2148)

## Lifecycle and consumers

- **Manual pause.** Seven flushed steps made the paused count 27. The report delivered during pause added zero. Four steps with capture 17.4 s and receipt 17.9 s were allocated to the active phase after resume at 17.5 s. Final count was 36, including the two-step stop flush. This is Record behavior for an injected update. Whether the upstream service emits and how the batch spans resume remain open.
- **Running.** C03 Xu and plugin consumer cases each committed five delivered steps and 6.067 m. The plugin DTO projection and fixture Xu reports exercise consumer behavior. Native permission and actual Xu terminal drain are outside these observations.
- **GPS.** C04 archived both equal-stamp orders and the 9 s capture offered at 2.970 s. IOD was unavailable at the 7 s snapshot and considered that cached future fix usable at 9 s. With repeated stationary fixes, Walking remained GPS-healthy at 12 s and weakened at 13 s after delivery stopped. Early genuine fixture motion accounted for 2.226 m. [Following-edge and raw-worker evidence](WP05_RECORD_WORKER_TARGETED_20261201.md)
- **Conditional recovery.** C05 selected step fallback at 2 s. Record returned to GPS at 35.9 s. The 8-step late batch at 38.9 s increased steps from 12 to 20 without changing distance at receipt. The following GPS fix added distance. Physical overlap is unavailable.
- **IOD pressure.** X01 retained 1012.5 hPa after invalid NaN delivery. The evaluator's capture age was 2.801, 4.801 and 9.801 s at the three checkpoints. The app snapshot carried the value without captured age. [WP-13](WP13_CACHE_TARGETED_20261201.md)

Earlier runs exposed harness problems involving root-zone cancellation, unavailable optional mock channels and GPS resubscription. The final test drains root-zone continuations without advancing virtual time, sets non-Android optional channel availability and logs actual timer registration and callbacks. Prior failures are preserved with their hashes. The 91 scoped existing Flutter regressions passed with one optional skip, and Flutter analysis found no issues.

The injected clock was initially resolved lazily. An idle Record provider then tried to resolve it after container disposal, failing the new lifecycle regression. Resolve the clock at notifier construction. The regression and eight related host assertions then passed with one optional skip. A pinned C01-batch check preserved all checkpoint and terminal data after that fix. [Clock fix and regression](https://github.com/DB-Ducbao113/Aetron/commit/26bda8d164e8ef70f34fbe44c7c2e70ff4ae5b59)

**DEFER a timing-policy change.** A nine-second moving-time and two-kcal discrepancy is confirmed for identical delivered C01 totals. Native delivery and protected exercise evaluation remain blocked.
