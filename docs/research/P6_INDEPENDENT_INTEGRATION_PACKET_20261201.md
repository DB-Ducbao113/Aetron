# Independent P6 integration verification

**Scientific review submission · 2026-12-01. P6 integration changes required.** Tested exact implementation `0991a8cbbc7175ea598e04c773e14585e4874247` under supervisor `cf651ffdeb4216d568c899cc586958823477673f` §5.19. Functional runtime is `4b523f0ecfc1387ca7fe60d7d574590d32917eb3`; `285143701cd29782e0cbc54ab0112b00d58ec0ee` refreshes the separate D1 patch. All engineering replays used disposable pinned checkouts. The publication branch carries separate executable test and review artifacts. [Tested implementation](https://github.com/DB-Ducbao113/Aetron/commit/0991a8cbbc7175ea598e04c773e14585e4874247) · [Supervisor verdict](https://github.com/DB-Ducbao113/Aetron/blob/cf651ffdeb4216d568c899cc586958823477673f/docs/research/RESEARCH_EXECUTION_STATUS.md#519-scientific-supervisor-verdict--p6-implementation-review-and-independent-verification-2026-12-01)

## Frozen before and after

| Frozen scope | Before `7185a35` | After `0991a8c` |
|---|---|---|
| S2-01 unsorted success | Only one submitted ID acknowledged | Both submitted IDs acknowledged. |
| S2-02 older row arrives in-flight | Wrongly acknowledged, absent from upload after restart | Correctly left pending and uploaded after coordinator recreation. The unchanged assertion still fails because its mock key uses Dart `DateTime` representation equality. A separate instant-normalized mock keeps the same assertions and goes from the same three behavioral failures to **4/4** for the S2 suite. |
| S2-03 distinct coordinates at equal timestamp | Wrongly acknowledged the unsent point | Correctly retained the conflicting point and the other workout as pending. |
| M1 terminal energy, Walking / Running / Cycling | 17 kcal stored for each | **133 / 385 / 420 kcal**, all three original assertions pass. These are legacy scalar fixtures. Versioned unavailable-support paths still require correction. |
| D2 plain future marker | One 6.67 m raw audit leg | Two 2.22 m legs, raw count 5, canonical 0.007 km exact. Six associated historical custody cases still pass. |
| PB01–PB04 | First-write source affects audits. Missing unique row defers. | **4/4** Dart transport. **2/4** old Deno assertions remain as recorded. PB02/03 diagnostics change from approved D2 filter ordering, with the same split and canonical amount. The prospective both-orders equality invariant fails. |
| Historical v1 reconciliation | Time/count 23/23, distance 20/23 | Same **23/23** and **20/23**. The three uncorroborated pure step-only claims still select zero canonical distance and retain their original archived estimates and rejection reasons. |

[Original independent red evidence](P6_INDEPENDENT_BASELINE_VERIFICATION_20261201.md) · [Integrated A/D results, exact cases and test recipes](P6_INDEPENDENT_INTEGRATION_AD_20261201.md)

## Open integration defects

| Defect | Integrated verification finding | Review disposition |
|---|---|---|
| **EC-P6-01 · Millisecond consumers** | Coverage and snapshotted weight survive real temporary Isar, Dart serialization/readback and TypeScript parsing. Integer-second consumers remain. Walking at 1,900 ms displays **5:32/km** versus independently computed **10:30/km**. Cycling displays **52.0** versus **27.4 km/h** and saves **0** versus **1 kcal** after a MET band shift. Both mixed and indoor controls carry 1 kcal with unavailable metadata. Three 999 ms client distance claims are refused using a zero-second bound. | **FAIL.** Use exact active/support ms on the owned numerator for rates, energy and plausibility. Preserve compatibility fields and honest availability. The static analyzer and broad suite do not cover these values. [Fixture and results](P6_INDEPENDENT_MS_CONSUMERS_20261201.md) |
| **EC-P6-02 · Measurement ownership** | A stale GPS speed held from two fixes generates 6,000 ms of moving credit through later ticks. A terminal 4.050 m accepted edge extends beyond the last supported tick yet is labelled aligned. One ambiguous 400 ms Oak span maps into two overlapping clock epochs and contributes 800 ms. Both omitted-snapshot paths invent 6,000 ms of support and a compatible clock from scalar fields. The emitted source-generation value mirrors the GPS algorithm even for Oak-only evidence. | **FAIL.** Require distance and time shared event/epoch ownership, explicit unavailable or unaligned support, and no synthetic historical provenance. Moving support remains distinct from matched moving distance and preserved raw custody. Eight red cases and one passing distance control use actual Record/Finalizer and DTO paths. [Fixture and results](P6_INDEPENDENT_COVERAGE_ALIGNMENT_20261201.md) |
| **EC-P6-03 · Upload provenance** | Exact local acknowledgement and visible-marker exclusion pass within their scopes. Exact-key first-write drops conflicting receipt/admission metadata. Ordinary-first and flagged-first remain **6.67 m** versus **2.22 + 2.22 m** raw audit, even though both preserve canonical 0.007 km. Distinct coordinates preserve separate keys, and a missing unique row defers. | **FAIL.** Additive event provenance proposal and test-only red/green are submitted for review. It preserves raw identity and first-write history while making contradictory admission evidence durable. Full deployed database behavior and schema atomicity require a separate approved local integration. [Wire behavior and correction specification](P6_INDEPENDENT_INTEGRATION_AD_20261201.md#ec-p6-03--same-physical-key-conflicting-admission-metadata) |

## D1 and regression scope

D1 remains **prototype-only**. The isolated strict hook passes its original 12 controls, while the independent harness exposes an ambiguous modern envelope. Removing both coverage copies from a newly serialized outer v1 envelope allows prototype legacy passthrough of 6 m under a case whose original modern-covered shape is rejected. The replay retains `unverified`. Genuine historical v1 results and the three existing rejection locks retain their own evidence. Promotion requires explicit modern/legacy discrimination and actual matched epoch/interval ownership before any speed check can justify step-only selection. [D1 review and fixture reconciliation](P6_INDEPENDENT_D1_AND_FLUTTER_20261201.md)

| Check at `0991a8c` | Observed result |
|---|---|
| Flutter analysis | **0 issues**. `flutter analyze --no-pub`. |
| Full Deno backend | **147 pass / 0 fail**. `cd backend && deno test --cached-only --allow-env --allow-read supabase/functions/`. |
| Full Flutter with restored exposed inputs | **1,008 pass / 24 skip / 3 fail**. The remaining cases are shipping Xu stationary and two missing live iPhone database fixtures. The restored old archive diagnostic opened all 34 selected objects. Nine named CSV-dependent failures were reproduced without the registered CSVs and passed after restoration. The old report lacks per-test skip names, leaving one aggregate pass/skip difference unattributed. Historical source CSVs, local benchmark dependencies and archive objects are recorded in the fixture report. [Flutter fixture inventory](P6_INDEPENDENT_D1_AND_FLUTTER_20261201.md) |

Machine receipts for the full Deno log and analyzer log are respectively SHA-256 `56715bcef145d8ea7a243f7fd7ea977a92d69a87d2cc6dcd8008bd7c0fbab375` and `79975528a0ede7aa9fcdd163c0f9131a2b66c3d0b472490922133a98eb408075`. The independent red diagnostic tests are outside the default Flutter/Deno suites.

## Remaining decisions and blockers

- Antigravity retains the implementation work on EC-P6-01/02/03. Pin and review corrected behavior against the independent failing fixtures, with coverage and custody from each actual consumer. The additive provenance model and any modern-envelope discriminator need targeted policy review and local end-to-end evidence.
- Full Supabase-stack SQL verification, native iPhone clocks and delivery, two live iPhone DB exports and calibrated Verified semantics remain blocked or pending under §5.19. The preserved archive diagnostic has its own scope.
- Shipping Xu still fails its registered stationary check. The accepted independent exposed-scope Xu decision is deferred adoption. The owner-reviewed Running restriction and device evidence remain pending. P7 stays **GATED**, global G08 stays **FAIL** and protected Z3 stays **BLOCKED**. [Previous independent closure](INDEPENDENT_CLOSURE_REVIEW_20261201.md)

## Changed-file inventory

The publication contains test-only fixtures, machine evidence and scoped reports. The appendix enumerates the exact paths relative to the prior independent review. [Independent branch diff](https://github.com/DB-Ducbao113/Aetron/compare/ecfe95259283c1ce796ca60cd3f111c8d8b27767...research/codex-independent-verification)

| Scope | Added files |
|---|---|
| Packet | `docs/research/P6_INDEPENDENT_INTEGRATION_PACKET_20261201.md` |
| A and D | `docs/research/P6_INDEPENDENT_INTEGRATION_AD_20261201.md`, `docs/research/p6_independent_integration_ad_20261201.json`, `tooling/verification/p6_ad/README.md`, `tooling/verification/p6_ad/raw_gps_ack_instant_seam_test.dart`, `tooling/verification/p6_ad/provenance_correction_test.ts` |
| B | `docs/research/P6_INDEPENDENT_MS_CONSUMERS_20261201.md`, `docs/research/p6_independent_ms_consumers_20261201.json`, `tooling/verification/p6_ms/README.md`, `tooling/verification/p6_ms/consumer_test.dart`, `tooling/verification/p6_ms/worker_consumer_test.ts` |
| C | `docs/research/P6_INDEPENDENT_COVERAGE_ALIGNMENT_20261201.md`, `docs/research/p6_alignment_independent_results_20261201.json`, `docs/research/p6_alignment_independent_fixture_20261201.patch`, `tooling/benchmark/p6_alignment_independent_worker.ts` |
| E | `docs/research/P6_INDEPENDENT_D1_AND_FLUTTER_20261201.md`, `docs/research/p6_independent_d1_flutter_evidence_20261201.json`, `tooling/verification/p6/d1_current_envelope_test.dart`, `tooling/verification/p6/d1_independent_contract_test.ts` |
