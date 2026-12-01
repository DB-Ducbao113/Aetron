# Final independent P6 verification — exact metrics and availability

**PASS for the scoped EC-P6-01 consumer and availability requirements at `6579d87ca5a98b16307905926d09b44c44c75d19`.** The frozen historical positive assertions still fail without explicit distance ownership, as expected. The separate owned-input chain and the independently asserted unavailable-input chain pass. Tests used two disposable checkouts with no production, dependency or original fixture changes. [Supervisor §5.22](https://github.com/DB-Ducbao113/Aetron/blob/9d2e559c008048c80703bb9621b74fa7d7303efc/docs/research/RESEARCH_EXECUTION_STATUS.md#522-scientific-supervisor-verdict--targeted-p6-correction-acceptance-and-final-independent-check-2026-12-01) · [Machine evidence](p6_final_independent_metrics_20261201.json)

| Arm | Flutter finalizer, Isar, DTO and view checks | Deno actual worker | Separate remote DTO → view check |
|---|---:|---:|---:|
| Original bytes from `71f553a` | 19 pass / 7 fail | 48 pass / 4 fail | 1 pass |
| Published `6b28356` explicit ownership adapter | 26 pass | 52 pass | 1 pass |
| Separate assertions on both saved outputs | 13/13 paired cases | Same output checks include the worker rows | — |

All seven original Dart failures assert a positive MET-weight-time calculation under a snapshot that lacks co-owned distance evidence. Four of those cases also have a positive rounded-kcal expectation in Deno, accounting for its four original failures. No original rate, distance, storage, wall/pause, legacy, malformed-coverage or widget expectation fails. The separate saved-output checker verifies, in both client and worker rows, that all seven original positive-GPS inputs retain exact elapsed rate and accepted meters, with unavailable moving speed, moving pace and energy, null MET code/value, and a zero compatibility calorie sentinel. The same assertions cover unavailable energy for unaligned mixed and indoor claims and for missing support. Confirmed-zero follows the distinct available zero-estimate policy. The 2 s/2 s/17 kcal legacy row stays without a coverage block. The contradictory partition has zero rate and energy and remains diagnosed as malformed while independently selected GPS meters persist. [Original source](https://github.com/DB-Ducbao113/Aetron/tree/71f553a4eb4e3e3fadfa9ce0068b12dfe7cd101e/tooling/verification/p6_ms) · [Separate checker](../../tooling/verification/p6_final_a/check_saved_metrics.py)

## Ownership and arithmetic

The owned adapter supplies one admitted synthetic GPS edge from active time zero to the final sample. Requested positive ticks use one-second backward windows clipped to active time. At 999 ms the concluding tick contributes `[0,999]`. At 1,900 ms the 1,000 ms tick covers `[0,1000]` and the terminal tick covers `[900,1900]`. At 2,000 ms the corresponding windows are `[0,1000]` and `[1000,2000]`. Intersecting each union with its same-epoch edge therefore covers the entire authored edge exactly once. The Walking 1,900 ms arm also preserves 1,100 ms paused separately. These are supplied host witnesses. The adapter does not prove continuous movement or actual device timing. [Reviewed adapter](https://github.com/DB-Ducbao113/Aetron/blob/6b28356e78fcd68ea4dd2c99a3781ded1f21ec3f/docs/research/p6_ms_owned_support_test_adapter_20261201.patch)

| Fixture | Exact rate km/h | Worker km/h | Owned MET | Owned rounded kcal |
|---|---:|---:|---|---:|
| Walking 999 ms | 4.504505 | 4.50 | 17190 / 3.8 | 0 |
| Walking 1,900 ms | 5.715030 | 5.72 | 17200 / 4.8 | 0 |
| Running 999 ms | 23.063063 | 23.06 | 12135 / 23 | 1 |
| Running 1,900 ms | 11.265408 | 11.27 | 12070 / 11 | 1 |
| Cycling 999 ms | 33.873874 | 33.87 | 01060 / 16.8 | 1 |
| Cycling 1,900 ms | 27.358848 | 27.36 | 01050 / 12 | 1 |
| Walking 2,000 ms | 4.828032 | 4.83 | 17190 / 3.8 | 0 |

Decimal arithmetic independently gives Walking 3.016266 m over 1,900 ms as 629.917918 s/km, which displays as 10:30/km. Cycling 14.439392 m over 1,900 ms is exactly 17 mph under the approved mile conversion. The qualified estimate uses 12 MET × 100 kg × 1,900 ms / 3,600,000 = 0.633333 kcal, rounded once to 1 kcal. Both original and owned worker readbacks show 27.4 km/h in Summary; the mixed row hides calories in Details. All three 999 ms claims preserve client meters with elapsed compat seconds zero. Each authored distance stays inside its existing activity cap on the exact time axis. The worker qualifies selected GPS energy against the client-supported interval and records client provenance. The fixture supplies no independent server proof of interval ownership, audited raw accuracy, full hosted persistence or device behavior. [Pinned production worker](https://github.com/DB-Ducbao113/Aetron/blob/6579d87ca5a98b16307905926d09b44c44c75d19/backend/supabase/functions/deterministic-finalize-worker/index.ts#L1163-L1268)

## Reproduction

Use Flutter 3.47.1, Dart 3.13.1 and Deno 2.9.7. In each isolated checkout of `6579d87`, extract `tooling/verification/p6_ms` with `git archive 71f553a tooling/verification/p6_ms | tar -xf -`. In the owned checkout only, apply the adapter extracted from `6b28356` with `git apply --check --unidiff-zero` followed by `git apply --unidiff-zero`. The initial plain applicability probe rejected the context-free patch, and the published option applied cleanly before execution. Run the three commands in the frozen README on both arms. To reproduce the saved-output check, retain command streams as `flutter.log`, `deno.log` and `view.log` with adjacent `*.exit`, traces as `client.json` and `worker.json`, and `shasum -a 256` of Dart and Deno fixtures in that order as `inputs.sha256` under each `original` and `owned` result directory. Run `python3 tooling/verification/p6_final_a/check_saved_metrics.py <result-parent> <new-evidence.json>`. The evidence JSON stores output and fixture checksums. [Frozen command recipe](../../tooling/verification/p6_ms/README.md)
