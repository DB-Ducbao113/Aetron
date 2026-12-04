# Integrated application parity after Auto-Pause

**4 December 2026 · Exposed development replay · Runtime `e8eb18d469ffb484a0cfee693d06d176070f05cb`.** The clean detached runtime used the ordinary application defaults with mock location and playback overrides disabled. The observation-only harness ran Record, persisted the result to Isar, read back the original row and ran the selected offline Deno worker. The input and reference hashes match the prior mixed-cohort registration. [Runtime and result receipt](system_verification_evidence/integrated-benchmark-parity-20261204.json) · [Frozen application benchmark](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md)

## Mixed cohort

| Activity | Sessions | Exact persisted client and worker metric parity | Workouts with a changed live Auto-Pause entry count |
|---|---:|---:|---:|
| Walking | 1,044 | 1,044 | 298 |
| Running | 680 | 680 | 0 |
| Cycling | 28 | 28 | 0 |
| **Total** | **1,752** | **1,752** | **298** |

The direct comparison to the archived `b2f2a97` control used exact value equality for the registered client and worker fields. The comparison covered distance, elapsed and moving time, steps, calories, average speed, offered and accepted raw-input evidence, coverage, step sources and worker reconciliation. The selected routes remained admissible across all 1,752 sessions. Walking Auto-Pause entries fell from 4,516 to 1,339, with fewer entries in 284 sessions and more in 14. Eighteen sessions also differed in their sampled live state. Across their 2,166 changed samples, the only changed value was `isAutoPaused`. Counts describe the timing behavior on these inputs. Stop-detection accuracy needs independently supported stop labels. [Capture-time regression](AUTO_PAUSE_CAPTURE_TIME_CLOSURE.md)

## Frozen primary comparison

| Profile | Fully equal under the original strict comparator | Difference |
|---|---:|---|
| Walking `ex-w-15552` | 170/203 | `auto_pause_entries` in 33 |
| Running `ex-r-00108` | 88/88 | None |
| Cycling `ex-c-00162` | 28/28 | None |

The original strict comparator returned exit **1** because it includes the old Walking timing diagnostic. Its selection IDs, tiers’ scored metrics, coverage, paired losses, and custody outputs matched the published `43f769a` report. Host wall-clock timings varied across executions and were excluded from the endpoint comparison. These results retain the six historical Caramaschi custody discrepancies in the frozen offline evidence. A separate disposable transport run verified their current database round trips. [Original comparator](../../tooling/verification/integrated_benchmark/architecture_factorial_application.py) · [Disposable transport](DISPOSABLE_SUPABASE_ROLLOUT.md)

## Reproduction

Use the registered mixed-cohort artifacts and a detached checkout at the runtime above. `final_replay.py run` consumes the label-free `sensor-input.jsonl` and `input_manifest.json` in a private output directory. `final_score.py` reads the recorded result and the frozen reference and confirmation directories. `architecture_factorial_application.py` accepts the same replay, the frozen primary directory and selected configuration report, the retained RTK reference and the archived application directory. The receipt pins the full output and source digests. [Replay commands and input registration](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md)

The latest LocalDB initialization looks up the app documents directory before choosing the build’s storage subdirectory. The replay harness now injects its private Isar directory at that lookup. The frozen component and factorial adapter retains its original bytes and selection. This run establishes exposed engineering parity for persisted metrics. G08, hosted verification, independent Z3/G06 and physical measurement retain their open gates. [Release criteria](PRODUCTION_RELEASE_VALIDATION.md)
