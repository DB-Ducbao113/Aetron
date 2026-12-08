# Canonical research and archive index

`research/final-refinement` is the sole scientific branch. Runtime at `370a4314` is retained. Existing uncommitted P01/P02/Record refinements remain unchanged and unevaluated. This consolidation restores documentation, not historical source implementations.

## Active material

- [Thesis](../thesis/README.md), [defense](../defense/) and [scientific presentation](../scientific_presentation/README.md): authored source, review records, evidence registries and published research artifacts from the former thesis checkout (base `c6ab9143`). The exact thesis snapshot including PDF, Overleaf package and task logs is privately archived. No new physical result is claimed.
- [Motion gate validation](FINAL_MOTION_GATE_VALIDATION.md): synthetic controls and opt-in experimental policy. Physical effectiveness remains unverified.
- [Dataset selection](FINAL_DATASET_SELECTION.json), [system preparation](SYSTEM_DATASET_PREPARATION.json) and [compatibility](global_system_compatibility_matrix.json): existing contracts and evidence.
- `tooling/benchmark/`, `aetron-benchmark/`, `test/fixtures/`: current reproducibility assets. Use pinned historical code for old benchmarks; do not infer cross-version equivalence.

## Restored historical reference documents

Exact previously public documents; historical findings, not newly run experiments.

| Document | Source commit | SHA-256 |
| --- | --- | --- |
| [PAPERS.md](../plans/PAPERS.md) | `84a1c67614e8` | `a8a35289c8e3688f62e3562b69d87224b955ce75809323dd4220336d0984a123` |
| [ALGORITHM_PROVENANCE_TABLE.md](../plans/ALGORITHM_PROVENANCE_TABLE.md) | `84a1c67614e8` | `f609b46a4ca6ea18353d1dec52cfe8a700532217da014fae56a66903d2a12001` |
| [FINAL_TRACKING_ARCHITECTURE.md](FINAL_TRACKING_ARCHITECTURE.md) | `84a1c67614e8` | `d666108613b86ccd27f4924802386067f17ef7c2bc9684d51218150b97b2860b` |
| [ALGORITHM_AND_CODE_MAP.md](ALGORITHM_AND_CODE_MAP.md) | `84a1c67614e8` | `73eeba33517dda0ff757c49cb1affdffd9889ece2898f7b6933e54327330285f` |
| [ALGORITHM_PARAMETER_REGISTRY.md](ALGORITHM_PARAMETER_REGISTRY.md) | `84a1c67614e8` | `685620733e8277c3bb9ed95b674920d2db828105807faef04001f871e6c435f2` |
| [FINAL_SELECTED_ALGORITHMS.md](FINAL_SELECTED_ALGORITHMS.md) | `84a1c67614e8` | `f968984a346d05a31b94b40e38c98f8318f9e6a04ef8dfc9d3a4393ffa92582e` |
| [ADAPTIVE_GPS_KALMAN_SELECTION.md](ADAPTIVE_GPS_KALMAN_SELECTION.md) | `1aff6754b6fc` | `949ee7f55cfd6f2cee088cc0ebc2935fd2b30abc6273cf49ab1d754ec7228fdf` |
| [ADAPTIVE_BENCHMARK_INPUT_CONTRACT.md](ADAPTIVE_BENCHMARK_INPUT_CONTRACT.md) | `1aff6754b6fc` | `c359b43b2d13753e2a764e06c54bfbd6d8dcae9d3d141f0fd2209135dde4375a` |
| [GNSS_CORRECTION_PHASE2_REPORT.md](GNSS_CORRECTION_PHASE2_REPORT.md) | `8725b672a24b` | `3242ea08117fe26c743458e3636fe2c64f3c7f6752ce425a92a1ea925552e048` |
| [DEEPIOD_METHOD_REPRODUCTION_REPORT.md](DEEPIOD_METHOD_REPRODUCTION_REPORT.md) | `8725b672a24b` | `f04d85551b57c374cf827c1a95b0f1c817dab65ce28c8ce1f59239a6f05df675` |
| [CAP_ALSTM_IOD_BENCHMARK_REPORT.md](CAP_ALSTM_IOD_BENCHMARK_REPORT.md) | `8725b672a24b` | `1ae8acbf795e60c8325a43127fae8165d4621c96e5424d46e7bfe68285ac7171` |
| [P02_FINAL_VALIDATION.md](P02_FINAL_VALIDATION.md) | `2469d381c3d9` | `33a499ceee26f91895191dd93e801ebd2290fe667e5be46d9b70d084e6a48e9f` |
| [PAPER_TO_CODE_TRACEABILITY.md](literature_review/PAPER_TO_CODE_TRACEABILITY.md) | `2469d381c3d9` | `8aeec34b1e91764f8d14d117458b86546f3224a5085fbbade8bf6a60c872155f` |

## Historical evidence and private recovery

See [repository layout](../../REPOSITORY_LAYOUT.md) for exact archive tags and previous tips. Full historical source, benchmark implementations, papers, dataset manifests and provenance remain in their pinned trees. The private archive preserves the seven original stashes, all retired dirty checkout states, local fixture blobs and the research dirty snapshot. No private raw GPS/Isar data has been published. Product-side fixture manifest: `docs/integration/FINAL_SYSTEM_RC_FIXTURES.json` on the product branch. Keep actual physical results separate from synthetic tests and public dataset benchmarks.
