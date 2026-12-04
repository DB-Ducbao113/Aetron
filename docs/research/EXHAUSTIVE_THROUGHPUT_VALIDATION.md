# Exhaustive replay throughput validation

The six physical partitions continue from their existing receipts under the 30 GiB aggregate admission budget. The current runner, instrumentation and scorer retain their frozen digests. macOS reported memory pressure during three-worker execution. The coordinator let Walking B finish and commit its batch, then admitted Walking C after headroom returned. No additional benchmark host with the frozen inputs and pinned native environment was configured. The repository's hosted jobs cover CI and deployment. [Scheduling and verified progress](PARALLEL_EXHAUSTIVE_EXECUTION.md)

## Profile of the live runner

| Mode | Typical batch size | Median batch time | Median Flutter phase | Median Deno and receipt phase | Median compression phase | Decode-only time for one complete input pass |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Walking | 4 | 214.63 s | 213.41 s | 1.61 s | 0.10 s | 3.743 s |
| Running | 2 | 201.01 s | 199.48 s | 1.49 s | 0.37 s | 10.725 s |
| Cycling | 12 | 62.51 s | 61.50 s | 0.73 s | 0.07 s | 0.840 s |

Batch measurements come from the receipts and scratch-log timestamps for 11 Walking, 6 Running and 12 Cycling batches. The phase medians were calculated separately. The decode-only test used the existing native Dart JSONL parser, traversed every workout once and counted its events while the campaign was active. It omits Record, persistence and worker processing. The Flutter SDK already reuses its kernel cache, and warm compiler and tester startup took roughly 1–3 s. The `darwin-x64` cache label resolves to an ARM64 tester on this host. A native process sample saw Dart allocation, garbage collection and asynchronous stack work. The largest remaining cost is replaying the Record workload in Flutter.

## Single-decode prototype

The isolated adapter decodes each workout once, exposes it to each configuration through recursively read-only views and writes one output spool per configuration. The spools are concatenated in the frozen output order before invoking Deno. The original Record and Isar workout body stays in place. The adapter carries its own identity and writes its comparisons outside the campaign store. [Prototype runner](../../tooling/verification/integrated_benchmark/exhaustive_session_major.py)

Both adapters replayed all 28 Cycling workouts through two batches covering six distinct registered configurations. All 168 client payloads with Isar readback and all 168 Deno results matched across arms after checking linked workout and research IDs and comparing measured timing fields separately. For 112 of those outputs the comparison also matched previously verified campaign archives. The four-configuration trial ran the prototype first, exercised four estimators and reconstruction settings and covered all three IOD variants. Both trials completed inside the engineering memory reservation. [Checksums, roster and timing evidence](exhaustive_session_major_probe.json)

| Full Cycling trial | Metric | Frozen adapter | Single-decode adapter |
| --- | --- | ---: | ---: |
| Two configurations | Wall time | 8.111 s | 7.420 s |
| Two configurations | Sampled peak process-tree RSS | 1.874 GiB | 1.512 GiB |
| Two configurations | Median time inside Record and save | 68.952 ms | 73.595 ms |
| Four configurations | Wall time | 13.258 s | 10.590 s |
| Four configurations | Sampled peak process-tree RSS | 2.300 GiB | 1.600 GiB |
| Four configurations | Median time inside Record and save | 60.44 ms | 55.43 ms |

These wall times and sampled memory peaks describe the two engineering trials. Live throughput still needs repeated measurements at normal batch sizes and full Walking and Running parity checks. Changing the interleaving of workout and configuration processing also requires checks for retained process state and Isar behavior at longer batch sizes. The live scheduler continues to use the frozen adapter.

## Walking pilot under the live memory budget

The isolated single-decode adapter finished all 203 Caramaschi workouts for each of `ex-w-00000` and `ex-w-00027`. All 406 finalized worker outputs matched the frozen campaign receipts. The two cells differ only in the step-length option. Their 203 complete client and worker-input pairs and 203 finalized worker pairs matched after validating generated session identity and comparing measured latency separately.

The watchdog ended the first trial on macOS memory pressure. On retry, the candidate finished and the frozen control emitted 401 matching client payloads before pressure stopped the paired batch. A separate frozen run of the fallback cell then completed all 203 workouts within a 4 GiB engineering reservation. All its client and worker payloads matched the candidate, and all 203 normalized saved worker inputs matched the original frozen Renaudin cell. The fragmented controls establish output parity for the tested pair. They add zero campaign evaluations and supply no paired Walking throughput estimate. [Walking checksums and memory-pressure evidence](exhaustive_walking_session_major_probe.json)

## Exact reuse evidence

The exact-equivalence audit preserves all 105,120 registrations. Nine Walking length pairs match across 1,827 workouts, and seven Running source-arbitration pairs match across 616. Walking arbitration has observed counterexamples. The two supported inactivity rules project 47,520 groups, with further hypotheses awaiting physical pair evidence. Campaign accounting credits zero exact reused evaluations. An evidence path for reuse must preserve the donor and target IDs, frozen input and raw result custody, while reporting target host timing as unavailable. [Equivalence audit and scope](EXHAUSTIVE_CONFIGURATION_EQUIVALENCE.md)
