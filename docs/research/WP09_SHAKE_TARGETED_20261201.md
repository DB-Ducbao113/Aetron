# WP-09 ShakeUnlock corrected-membership execution

**Submitted 2026-12-01 · executable 261bae5f0a91ef6072256e39462cf55db6127005.** The supervisor approved the exposed corrected membership under c4c9c31. Participant IDs are 001–007 and 009–030, with ten trials per posture per person. The historical P0 registry remains a record of the earlier selector. Use the reviewed amendment for this release and its derived groups. [Membership amendment](wp09_shake_membership_20261201.json) · [Frozen manifest, durations and trial-level counts](wp09_shake_targeted_results_20261201.json)

The exact stock phone selector, order, archive, metadata, all 580 member hashes and monotonic observed spans matched before execution. The reporting-only extension exports five counters and the duration from the same loop. It retains the legacy export. Both legacy count columns agree exactly with the P0 raw export on 580/580 trials. All historical aggregate positive-trial counts match. No gate settings or detector choices changed.

| Detector output | Sitting positive trials / 290 | Sitting emissions / min | Standing positive trials / 290 | Standing emissions / min |
|---|---:|---:|---:|---:|
| Oxford reference | 290 | 124.07 | 289 | 115.30 |
| Oxford core | 290 | 62.58 | 289 | 74.58 |
| Oxford core + historical motion gate | 286 | 62.26 | 287 | 74.04 |
| Xu core | 290 | 61.46 | 289 | 71.42 |
| Xu core + historical motion gate | 288 | 60.91 | 289 | 70.68 |

The denominator sums monotonic spans of **7,064.724 s sitting** and **6,061.837 s standing**. Counts are emissions under tasks that assign zero locomotion. Foot contacts and activity transitions were not instrumented. Each detector or gate view still emitted at least one step for every one of the 29 people within each posture. The Xu motion gate removed 65/7,237 sitting emissions and 75/7,216 standing emissions. The zero-tolerance synthetic Xu stationary failure remains confirmed. [ShakeUnlock source §4/Table 1](https://doi.org/10.1145/2684103.2684122) · [Xu stationary evidence](WP08_RESULTS_20261201.md#runtime-and-negative-evidence)

**Genuine motion guards.** Keep same-record positive count strata from the accepted WP-07 evidence and the Xu constrained flat-running IDs 11–15. The latter has Table 5 mean count accuracy 98.69% for current Xu on five genuinely running traces, on different support from ShakeUnlock. The existing HAPT result records 3,807/3,895 emitted walking counts, with no reference step count. These results constrain a guard proposal and cannot isolate a retention effect of either historical motion gate. Exact same-arm genuine-motion gate retention and recovery require matched reference and a pinned input-to-output path. Oak counts from the derived 509-bout fixture stay separate from the raw archive. [Positive-bout evidence](WP07_RESULTS_20261201.md) · [Xu positive subset](WP08_RESULTS_20261201.md#reproduction-and-common-support) · [HAPT](WP09_RESULTS_20261201.md)

**Decision — DEFER replacement.** The raw benchmark and historical gate reduction both support a persistent nuisance defect. They do not identify a detector or threshold that preserves slow movement, cadence and distance. Protected Z3 remains blocked.
