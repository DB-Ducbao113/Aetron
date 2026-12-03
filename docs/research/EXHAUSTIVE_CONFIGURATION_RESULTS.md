# Exhaustive integrated configuration search results

The register contains **105,120** configurations and **17,112,960** planned configuration–session evaluations. This checkpoint publishes a partial execution snapshot. The ranking file lists every registered ID and leaves the rank blank for unfinished modes. No configuration has been selected by this search. [Frozen protocol](EXHAUSTIVE_CONFIGURATION_SEARCH_PROTOCOL.md) · [Exact execution snapshot](EXHAUSTIVE_CONFIGURATION_PROGRESS.json) · [Complete register status CSV](COMPLETE_CONFIGURATION_RANKING.csv) · [Immutable registry shard index](exhaustive_registry_index.json)

| Mode | Verified configurations | Logical replays complete | Remaining unexecuted |
| --- | ---: | ---: | ---: |
| Walking | 72 | 14,616 | 14,016,744 |
| Running | 16 | 1,408 | 3,039,872 |
| Cycling | 796 | 22,288 | 18,032 |
| Total | 884 | 38,312 | 17,074,648 |

## Completed runtime evidence

The controls reproduced 44.72 m complete-input and 93.76 m partial-input Walking distance MAE, 17.20% SHL still F1, 99.38% SHL moving F1 and 0% SHL indoor F1. Cycling Cartesian constant-velocity Kalman filtering with Monotone PCHIP reproduced native position RMSE of 4.942 m (phase-only) and 6.292 m (phase-plus-code), distance MAE of 2.47 and 24.48 m and masked reconstruction RMSE of 3.561 and 5.572 m. Persisted Record and Isar outputs and deterministic worker reconciliation supplied those results. [Frozen application results](FINAL_INTEGRATED_SYSTEM_BENCHMARK.md) · [Executed configurations and witnesses](exhaustive_configuration_benchmarks.json) · [Per-session metrics](exhaustive_configuration_sessions.csv)

### Cycling speed clock correction

The independent time grid revealed that the earlier global scorer screened one-second intervals using matched phone times, and withheld the previous reference along with masked phone fixes. The exhaustive score uses consecutive original RTK epochs and their actual elapsed time. It uses the preceding reference fix even when the corresponding private runtime phone observation was withheld. Both the adopted Cycling control and earlier heading AEKF baseline were replayed with the registered native and masked cohorts. Their native speed MAE was 0.130 and 0.478 m/s by phase tier, compared with 0.122 and 0.501 m/s in the prior report under the older support. The protocol changed, so those figures are not a speed improvement claim. [Source RTK timing and phase/code distinctions](https://researchdata.tuwien.ac.at/records/0g1we-dm372) · [Pairwise matched support](exhaustive_cycling_matched_support.jsonl)

The integrated accepted-GNSS display comparator exercised the same admission and custody policies and returned 4.940 m / 6.217 m native position RMSE. This comparator has its own frozen reconstructed output. The separately reproduced raw phone numbers in the earlier Cycling report are a different output and remain there. Caramaschi Timed Walk remains the matched archived wheel reference estimate where present, with different acquisition windows. [Cycling comparison definitions](INTEGRATED_CYCLING_BENCHMARK_20261203.md) · [Caramaschi source](https://datadryad.org/dataset/doi:10.5061/dryad.n2z34tn5q)

The Running native-only adapter was exercised on all 88 SHL windows as part of switch verification. The registered count-window, step-length and source variants remain visible. No native step observations exist to establish their accuracy on SHL. The native detector selection is witnessed independently of downstream activation, and unavailable branches stay explicitly identified in each result. The same restriction applies to profile-dependent length accuracy in Walking. [SHL recording and label audit](INTEGRATED_RUNNING_BENCHMARK_20261203.md)

## Execution and remaining work

Each of the six disjoint partitions uses a detached checkout of the frozen runtime. The coordinator sets concurrency from measured resources within a 30 GiB benchmark memory budget. The independent audit checked all 884 scored configurations against their receipts, session membership and runtime activation witnesses. It found zero duplicate configuration IDs or terminal execution failures. Batched Record execution shares immutable inputs and streams results to the local receipt store. The scheduler advances within each partition in registry order and resumes from verified IDs. [Partition and capacity evidence](PARALLEL_EXHAUSTIVE_EXECUTION.md) · [Independent verification snapshot](exhaustive_parallel_verification.json)

| Engineering batch | Configurations | Host time | Peak RSS | Compressed full output |
| --- | ---: | ---: | ---: | ---: |
| Walking | 4 | 165.5 s | 4.33 GB | 1.94 MB |
| Running | 2 | 168.5 s | 7.57 GB | 8.40 MB |
| Cycling | 12 | 57.6 s | — | 2.07 MB |

The system was running multiple jobs. At those rates the serial host estimate for one worker each is around 33 days for Walking, 34 days for Running and 1.9 hours for Cycling. Those are capacity estimates from short runs, with no guaranteed completion time. The raw compressed output forecast is about 179 GB for all modes before summaries and other local artifacts. A first background attempt inherited a 256-file process limit and failed during the second Walking cell. The launcher now raises its own limit and restarts from receipts in clean detached worktrees, retaining the failed attempt log.

Two registered Cycling contrasts have all four inputs. Disabling the Heading corrections changed native live position MSE by **−5.369 m²** on phase-only and **+56.663 m²** on phase-plus-code. Its interaction with the covariance update was zero on those endpoints at the reported precision. The Cartesian CV vs Heading AEKF and PCHIP vs S2 contrast reproduced zero interaction on the scored endpoint pairs, with a separate route reconstruction main effect. The phase-only and phase-plus-code tiers supply two and four physical ride groups. Bootstrap intervals are unavailable under the five-group rule. The estimates are limited to the crossed settings.

[Paired main effects and interactions](exhaustive_interactions.json) list the cells required for each registered contrast and report estimates only when all cells ran. Comparisons depend on shared input/reference support and physical groups. The partial snapshot publishes no mode-level rank or Pareto conclusion. The approved Walking false-step, independent validation and iPhone gates remain open. [Production validation](PRODUCTION_RELEASE_VALIDATION.md)
