# P6 final independent check — Record ownership and worker locks

**Scoped confirmation at `6579d87ca5a98b16307905926d09b44c44c75d19`.** The independent timeline calculation agrees with all nine corrected Record/finalizer cases and the strict terminal replay. All 23 client cases preserve distance, steps and both raw observation counts. The worker retains its historical 20/23 distance lock. Corrected inputs match 19/23 because the terminal Walking step-only estimate now has two eligible moving seconds. P6 closure remains subject to the supervisor’s combined review. [Supervisor §5.22](https://github.com/DB-Ducbao113/Aetron/blob/9d2e559/docs/research/RESEARCH_EXECUTION_STATUS.md#522-scientific-supervisor-verdict--targeted-p6-correction-acceptance-and-final-independent-check-2026-12-01) · [Machine evidence](p6_final_b_ownership_evidence_20261201.json)

## Derivation from frozen inputs

Times are half-open intervals on the active monotonic axis unless marked wall-clock. The [original Dart fixture](p6_alignment_independent_fixture_20261201.patch) and registered strict JSON were read before comparing output. The first two GPS captures come from advancing 50 ms from start and then 450 ms. The ticker first runs at 1,000 ms. The positive control requires an admitted edge, approximately 1.500 m of retained distance, zero steps and unavailable cadence. [Strict event fixture](https://github.com/DB-Ducbao113/Aetron/blob/6579d87/docs/research/wp14_contract_fixture_20261201.json)

| Case | Independently derived support | Confirmed on 6579d87 |
|---|---|---|
| Outside positive tick | First admitted edge [50,500) and final edge [500,1800), intersected with the positive tick [0,1000), contribute 450 + 500 = **950 ms**. The t=1,050 ms intermediate point must remain in raw custody and contribute zero distance. | **950 moving, 850 unknown**, unaligned. All four captures present. The intermediate fix is rejected and the final edge really adds 4.050 m, of which the last 800 ms falls outside the positive ticks. The saved client total stays 5.550 m. |
| Stale speed | Only the accepted [50,500) edge exists. Extra ticks and the 5,500 ms extra duration cannot extend moving support. | **450 moving, 6,050 unknown**. Same 1.500 m as the positive control and zero stationary support. |
| Positive GPS | The full 450 ms edge fits in the positive tick. At the 1,000 ms stop the remainder is 550 ms. | **450 moving, 550 unknown**, bounded GPS alignment. Two raw rows, zero steps, unavailable cadence. The worker keeps exact distance and independently withholds the qualified calorie estimate because approximately 1.500 m / 0.450 s exceeds its Walking support ceiling. |
| Delayed partial Oak | The owned report covers [250,4650), length **4,400 ms**. Delivery at 7,000 ms contributes no extra duration. At 7,300 ms, 2,900 remain unknown. The publication gives 20 accumulated steps and an unavailable cadence flag. | **4,400 moving, 2,900 unknown**. Twenty steps and 15.020 m retained. Moving rates, cadence and energy unavailable, with a zero kcal serialization scalar. |
| Complete Oak | [0,3000) supplies estimated time. The eight counts have no per-step distance/time attribution. | **3,000 moving, zero unknown**, with 6.033 m unaligned and moving rates, cadence and energy unavailable. The worker’s legacy selection echoes 6.033 m under `client_reported_segmented_distance_unverified`. |
| Overlapping wall epochs | The [2400,2800) wall span belongs equally to [0,3000) and [2000,3800) wall epochs, yielding active [2400,2800) and [3400,3800). Neither has a distinguishing epoch identity. | **Zero supported, 4,800 unknown, 1,000 paused**, zero stationary, explicit wall reversal. Four counts and 3.016 m remain archived. |
| Mixed handoff | The GPS lane closes at 1,000. Its actual [50,500) edge contributes 450 ms. The first eligible Oak span [1350,3150) contributes 1,800 ms, disjoint from GPS. | **2,250 moving, 1,250 unknown**. Positive meters from both sources sum to the same saved 7.508 m. Unaligned rates, cadence and energy unavailable. |
| GPS and step with omitted snapshots | Historical duration 10 s and moving 6 s supply no event interval or mapping. | **Legacy absent** in the local entity and remote claim on both paths, with 12 m and 17 kcal retained. The respective counts stay 0 and 16. |

The frozen strict terminal Walking case supplies early Oak [0,2000) before the pause at wall 3,100 ms. It resumes at 5,000 ms, excluding 1,900 ms from active duration. The two late pre-resume counts arrive at 5,200 ms and add neither steps nor support. The fallback source is plugin from its observation at wall 6,500 ms. The delivered Oak flush at wall 8,600 ms includes a purported wall span [7000,8500), which would map to active [5100,6600) in the plugin-owned epoch. Its three counts are accepted and its scope provides zero extra movement support. The observed projection is therefore **2,000 ms supported, 4,700 unknown, 1,900 paused**, with 11 steps from raw intervals 5 + 3 + 3, no geographic path, no available cadence or energy and 8.294730286725695 m archived. The worker keeps the two-second projection and steps, selecting zero canonical meters under the existing corroboration rule. A canonical rejection carries no finding of physical zero movement.

## Frozen and adapted evidence

| Test scope | Original reviewed assertions | Limited reviewed adapter |
|---|---:|---:|
| Nine ownership cases | **7 pass / 2 fail**, exit 1 | **9 pass**, exit 0 |
| Strict Record, fixture membership and estimator witness | **24 pass / 1 fail**, exit 1 | **25 pass**, exit 0 |

The unchanged ownership failures compare old expectations of 1,000 and 2,800 ms to new 950 and 2,250 ms. The strict failure retains the original four-second terminal expectation. Both adapted arms change only those assertions and add the exact complements for the two ownership cases. Observed values, input bytes and count/distance controls agree across original and adapted arms. All 23 corrected client records match prior saved meters, steps, raw GPS counts and raw step-interval counts. Seventeen corrected compatibility moving-second projections decrease. The frozen historical worker input replays to the exact reviewed output digest, retaining **20/23** canonical distances and **23/23** steps and time. The fresh corrected worker replay retains **19/23** canonical distances and **23/23** steps and time, with the same three exclusions plus the terminal case. [Limited adapters and reported reference](https://github.com/DB-Ducbao113/Aetron/blob/6b28356/docs/research/P6_EC02_OWNERSHIP_CORRECTION_20261201.md) · [Worker qualification](https://github.com/DB-Ducbao113/Aetron/blob/6579d87/backend/supabase/functions/deterministic-finalize-worker/index.ts#L1163-L1264)

## Reproducibility and boundaries

The disposable checkouts share the exact runtime pin. The original ownership suite starts with the test file from `0991a8c`, then applies the immutable patch from `71f553a` using `git apply --unidiff-zero`. The resulting SHA-256 is `0ffdbf6868b8c142b6cdeaf42af5948fed8afebc36a69d43097aa1c9357d67e0`. The second checkout applies only the two published adapters after that initialization. The strict runner and fixture preserve their exact original digests in the original arm. Raw logs and traces remain in `/tmp/aetron-final-p6-b`. The machine record preserves hashes, explicit exits, restricted case summaries and failure names.

```sh
flutter test --no-pub --concurrency=1 --reporter expanded \
  --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  --plain-name 'independent EC-P6-02' test/p6_m1_m3_m4_metrics_contract_test.dart

AETRON_WP14_CONTRACT=true AETRON_WP14_STRICT=true \
AETRON_WP12_RECORD_OUTPUT=/tmp/strict-record.json flutter test --no-pub \
  --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  test/wp12_record_causal_replay_test.dart test/wp14_estimator_state_contract_test.dart

deno run --cached-only --allow-read=docs/research/wp14_contract_fixture_20261201.json,/tmp/strict-record.json \
  tooling/benchmark/wp14_record_worker_replay.ts /tmp/strict-record.json \
  docs/research/wp14_contract_fixture_20261201.json
```

The nine ownership cases use synthetic boundary streams, the real Record/finalizer, a memory persistence sink, local entity mapping, the actual client serializer, and isolated production worker replay. Coverage partition evidence survives the client serialization. Canonical metadata can tighten availability under its own qualified selection. The host evidence covers these fixed paths and claims. Native timing, physical step attribution, complete persisted source generation, hosted durability and independent accuracy remain open. Global G08 stays failed, protected evaluation blocked and P7 gated.
