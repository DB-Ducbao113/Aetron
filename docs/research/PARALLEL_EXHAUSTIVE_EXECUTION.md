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

The scheduler admits at most two live replay processes. It budgets 9 GiB per Walking job, 14 GiB per Running job and 8 GiB per Cycling job, leaving at least 8 GiB for the host. Cycling and Running A initially started with a combined 19 GiB budget. The first Cycling batch took 68.31 s for 12 configurations and reached 6.98 GiB resident across its process tree. The scheduler charged that measured peak against the live budget. The Cycling reservation is 8 GiB for subsequent admissions, up from the initial 5 GiB. After Walking A reached 7.94 GiB resident, its reservation increased from 6.5 to 9 GiB. It checks measured available memory, CPU load, process-tree residency, swap growth and free disk before each admission. It drains at batch boundaries under pressure. Measured batch sizes remain at four Walking, two Running and twelve Cycling configurations. Each worker verifies receipts before skipping work. Once Cycling accounts for its complete range, the coordinator removes it from the queue and offers its capacity to unfinished Walking or Running partitions. Thirty-minute scheduling turns rotate unfinished ranges without accuracy-based filtering.

The published snapshot contains 378 verified configurations and 13,984 completed workout replays. Independent rescoring matched every aggregate and per-session result. The audit found zero duplicate IDs, zero missing expected activation witnesses and zero terminal execution failures. The final drained Running A and Cycling batches exited normally. After applying both updated reservations, the coordinator resumed with Cycling and Walking A, budgeting 17 GiB across their process trees. The first new Walking A batch replayed all 812 workouts in 214.63 s. The independent census matched all 39 batch receipts to their registered configuration IDs and checksums. [Verification snapshot](exhaustive_parallel_verification.json) · [Progress ledger](EXHAUSTIVE_CONFIGURATION_PROGRESS.json)

The shared local study root holds immutable input files, worker logs, hashed receipts and `parallel/scheduler-status.json`. The dependency cache is shared. A batch reuses one compiled harness across its configurations. This checkpoint selects no winner and makes no production change. Full mode-level comparison is still pending, and independent validation and physical-device release gates remain open. [Release gates](PRODUCTION_RELEASE_VALIDATION.md)
