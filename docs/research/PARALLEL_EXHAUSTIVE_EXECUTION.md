# Parallel exhaustive replay on the shared host

The experimental runtime, adapter and scorer remain the ones used at `bad5157`. The same 105,120 configurations and 17,112,960 planned evaluations remain in scope. Each configuration still receives all 203 Caramaschi Walking tracks, all 88 SHL Running windows, or all 28 TU Wien Cycling windows. [Frozen protocol](EXHAUSTIVE_CONFIGURATION_SEARCH_PROTOCOL.md) · [Live evidence checkpoint](EXHAUSTIVE_CONFIGURATION_PROGRESS.json)

## Repartitioning and custody

The legacy coordinator jobs were allowed to publish their in-flight batch receipts before repartitioning. The previous launcher had no drain switch. Its existing source-checksum preflight stopped new batches at the next boundary. The temporarily changed checksum source was restored byte for byte after all three legacy mode locks were released. The detached runtime sources and prior receipts retained their original hashes. The final drained assignments were Walking `00004–00007`, Running `00004–00005` and Cycling `00254–00265`.

| Logical worker | Inclusive IDs | Registered | Verified before restart |
| --- | --- | ---: | ---: |
| Walking A | 00000–23039 | 23,040 | 11 |
| Walking B | 23040–46079 | 23,040 | 0 |
| Walking C | 46080–69119 | 23,040 | 1 |
| Running A | 00000–17279 | 17,280 | 7 |
| Running B | 17280–34559 | 17,280 | 1 |
| Cycling | 00000–01439 | 1,440 | 268 |
| Total | | 105,120 | 288 |

Each logical worker has a clean detached checkout at the frozen experimental runtime. The independent audit verified the eligible partition IDs are unique and contiguous and the 288 prior configurations account for 10,644 complete workout rows. Legacy mixed-range receipts are preserved, with already completed IDs matched to their individual partitions. The recovered open-file failure attempts remain in the local logs. Runtime, input and output checksums, whole-cohort membership and witness availability are verified without moving the frozen scoring protocol. Running has no native step input, so an exercised adapter does not establish the unidentifiable pedestrian endpoints. [Auditable runner commands](../../tooling/verification/integrated_benchmark/README.md#exhaustive-primary-study)

## Measured host capacity

The local host has 10 logical CPUs and 32 GiB physical RAM. At admission it reported 24.96 GiB effective available memory, approximately 12.36 GiB already used swap, and more than 540 GiB free disk. The Running replay reached about 11.75 GiB resident in the preflight observation. Settled batch throughput before repartitioning was about 79 s per Walking configuration, 103–130 s per Running configuration, and 3.1–3.3 s per Cycling configuration.

The first coordinator used a two-process ceiling and reserved 8 GiB for the host. Its measured per-mode reservations were 9 GiB per Walking job, 14 GiB per Running job and 8 GiB per Cycling job. Cycling and Running A initially started with a combined 19 GiB budget. The first Cycling batch took 68.31 s for 12 configurations and reached 6.98 GiB resident across its process tree. The scheduler charged that measured peak against the live budget. The Cycling reservation is 8 GiB for subsequent admissions, up from the initial 5 GiB. After Walking A reached 7.94 GiB resident, its reservation increased from 6.5 to 9 GiB. It checks measured available memory, CPU load, process-tree residency, swap growth and free disk before each admission. It drains at batch boundaries under pressure. Measured batch sizes remain at four Walking, two Running and twelve Cycling configurations. Each worker verifies receipts before skipping work. Once Cycling accounts for its complete range, the coordinator removes it from the queue and offers its capacity to unfinished Walking or Running partitions. Thirty-minute scheduling turns rotate unfinished ranges without accuracy-based filtering.

The current coordinator derives concurrency from the 30 GiB aggregate memory budget, 2 GiB system reserve, available memory, logical CPU capacity and measured host load. It charges each process tree at its observed RSS or mode reservation, whichever is higher. It samples every five seconds and reports recent throughput, pressure level, swap growth and cumulative swap-outs. Over its two-minute monitoring window, more than 0.25 GiB of swap growth or swap-outs blocks additional admissions. At 0.5 GiB it requests a drain at the current batch boundary. Memory pressure or an exceeded RSS budget can also reduce concurrency. The earlier launcher drained both active partitions before the replacement acquired the lease.

The replacement coordinator admitted Cycling, Walking A and Walking B with a combined 26 GiB reservation. All three used their existing detached checkouts. The previous launchd job retried its old command after the drain and exited on the retired worker-limit flag before attempting replay. The replacement acquired the lease with the new command. Walking B completed its first 812 workouts for IDs `23040–23043` in 206.69 s. At the following host sample the three workers had 13.57 GiB combined RSS, with zero growth in both swap usage and swap-outs over the monitoring window. At the first 30 GiB checkpoint, 486 configurations and 19,108 workouts reconcile to 50 batches. Full rescoring matched the frozen results, with zero duplicate IDs and zero terminal execution failures. [Verification snapshot](exhaustive_parallel_verification.json) · [Progress ledger](EXHAUSTIVE_CONFIGURATION_PROGRESS.json)

The continuing campaign verified 686 configurations and 30,308 workout replays across 72 batches without a duplicate ID or terminal execution failure. During this interval the macOS memory pressure signal caused Walking B to drain after committing its in-flight batch. Walking C started when capacity returned. The equivalence census classifies potential reuse separately. The scoring ledger records zero exact reused evaluations. [Current verified progress](EXHAUSTIVE_CONFIGURATION_PROGRESS.json) · [Equivalence audit](EXHAUSTIVE_CONFIGURATION_EQUIVALENCE.md)

The scheduler now reserves the next admission for a runnable partition that has waited a full scheduling turn. Under the 30 GiB budget, two remaining 8–9 GiB jobs can block a 14 GiB Running job while still admitting another Walking or Cycling job. To prevent repeated bypass, the coordinator requests the minimum necessary releases at batch boundaries and confirms actual host headroom before admission. After all in-flight batches drained for the scheduler update, Running A resumed at its next uncompleted pair alongside Cycling. The new handoff verified 746 configurations and 34,088 workouts across 79 batches, with zero duplicates or terminal failures. [Current verification evidence](exhaustive_parallel_verification.json) · [Runtime profile and prototype](EXHAUSTIVE_THROUGHPUT_VALIDATION.md)

The first verified batches after the scheduler migration added 176 Running workouts and 1,344 Cycling workouts. The checkpoint contains 796 physical configurations and 35,608 workouts across 84 batches, with exact rescoring and no duplicate configuration IDs or terminal execution failures. Running A and Cycling remained admitted at a combined 22 GiB reservation. [Current evidence](exhaustive_parallel_verification.json)

Running B completed IDs `17280–17281`, producing 176 workout replays. Both Running workers left at batch boundaries under memory pressure and retained their receipts. Cycling continued, and Walking A and B were admitted when headroom returned. The verification cutoff contains 884 physical configurations and 38,312 workout replays across 93 batches. Rescoring matched the saved scores and the audit found zero duplicate IDs or terminal execution failures. [Verification cutoff](exhaustive_parallel_verification.json)

## Algorithm activation at the first 30 GiB checkpoint

| Component | Observed evidence |
| --- | --- |
| Cadence | Walking selected source cadence in 21 of 25 source configurations. Four used the count-window path with no source cadence available. The three count-window configurations exercised the count-window path. The 10 SHL Running configurations had no native cadence witness. |
| Step length | Walking exercised fallback length in 20 configurations. No Renaudin length was observed. The Caramaschi cohort lacks measured participant height, and SHL lacks native step observations. |
| Reconstruction | All 375 enabled configurations exercised reconstruction and persisted a result for at least one workout. The 111 disabled configurations had zero reconstruction calls. The saved route status uses the same PCHIP label for Fritsch–Carlson S2 and Monotone PCHIP, so the method attribution also uses the frozen adapter and registry. |
| Indoor/outdoor detection | All 486 configurations emitted a model-version witness. On Cycling, the live configuration emitted the DeepIOD GPS fallback. The iOS HMM and MagIO research configurations emitted their own model versions. |
| Source arbitration | Caramaschi exercised the environment-only transition in all nine configurations that requested it. The eight GNSS-only configurations saved no step-fallback source. All 880 SHL workouts recorded GPS as the available source. |

The shared local study root holds immutable input files, worker logs, hashed receipts and `parallel/scheduler-status.json`. The dependency cache is shared. A batch reuses one compiled harness across its configurations. This checkpoint selects no winner and makes no production change. Full mode-level comparison is still pending, and independent validation and physical-device release gates remain open. [Release gates](PRODUCTION_RELEASE_VALIDATION.md)
