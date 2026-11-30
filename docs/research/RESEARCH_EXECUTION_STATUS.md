# AETRON — Research Execution Status

**Direction:** Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking  
**Master plan:** [MASTER_RESEARCH_PLAN.md](MASTER_RESEARCH_PLAN.md)  
**Thesis:** A Mobile Fitness Tracking Application for Indoor and Outdoor Activities  
**Baseline:** f06a8a39d031115b739c81f4ad3d3da1efeff6df  
**Plan commit:** 57ddea1cbf69d0cf98cceca54c67de08328d8402  
**Last updated:** 2026-11-30  
**Active phase:** P0 — Baseline & Full Core Engine Scientific Audit  
**Overall status:** NOT STARTED against the new gates. Historical research exists and must be reused. No new benchmark has been independently rerun for this tracker.

## 1. Scope lock

- iOS only; Walking, Running, Cycling.
- Scientific evaluation: original published benchmark reproduction, labeled public datasets, independent comparative replay, ablation and actual-runtime replay.
- Field validation: one iPhone, three records, 14 distributed scenarios; no large-scale primary data collection.
- Preserve existing UI/UX and validated algorithms. Evidence before any production-default change.
- No Android device claims or population-level physiological accuracy claims.

## 2. Phase status

| Phase | Work | Dependency | Status | Evidence / next action |
|---|---|---|---|---|
| P0 | Baseline, audit, registries and protocol | None | NOT STARTED | Inventory, effective runtime/config, data availability, reproduce decisive baseline |
| P1 | Sensor input contract | P0 | NOT STARTED | WP-01 |
| P2 | GNSS | P1 | NOT STARTED | WP-02–06 |
| P3 | Step and motion | P1 | NOT STARTED | WP-07–12; coordinate stop/move with P2 |
| P4 | iOS IOD | P1 | NOT STARTED | WP-13 |
| P5 | Fusion/orchestration | P2–P4 | NOT STARTED | WP-14 |
| P6 | Metrics/persistence | P5 | NOT STARTED | WP-15–16 |
| P7 | Final scientific regression | P6 | NOT STARTED | Freeze config; final held-out replay |
| P8 | iPhone functional validation | P7 | NOT STARTED | R01–R03, F01–F14 |
| P9 | Thesis closure | P7–P8 | NOT STARTED | Final claims/evidence mapping |

## 3. Work package ledger

Historical evidence is reported by the repository and is not a new-gate acceptance. Assign owner and evidence commit before marking IN PROGRESS. Record a scoped decision and reviewer status after each submission.

| WP | Topic | Existing evidence / immediate gap | Priority | New status |
|---|---|---|---|---|
| 01 | Sensor contract | Acquisition exists; verify actual input units/sampling/capabilities | High | NOT STARTED |
| 02 | GPS preprocessing | P01 no improvement in one on/off run; audit thresholds | High | NOT STARTED |
| 03 | GNSS correction | NIS 20k parity; simulation discrepancy and adaptive Q/R ablation | High | NOT STARTED |
| 04 | State estimation | AEKF RMSE worse than raw on three cohorts; evaluate separately from distance | High | NOT STARTED |
| 05 | GPS distance | 1.14/7.63/14.43% segment errors on reported cohorts; running GNSS coverage gap | Critical | NOT STARTED |
| 06 | Reconstruction | S2 verified numerically; linear slightly lower RMSE; display-only | Medium | NOT STARTED |
| 07 | Walking steps | Forest Oak 504/509 parity; PedEval reproduction and adapter gap | High | NOT STARTED |
| 08 | Running steps | Xu free-hand 86.24% vs 98.35% paper; stationary noise failure | Critical | NOT STARTED |
| 09 | False motion | Oak 97/290 and Xu 289/290 false-step trials; true-step trade-off | Critical | NOT STARTED |
| 10 | Cadence | Historical ULISS spectral candidate better; rerun current Oak/OS/window paths | High | NOT STARTED |
| 11 | Step length | ULISS MAE 10.95 vs 9.54 cm baseline; total distance gap | High | NOT STARTED |
| 12 | Auto-Pause | No full causal runtime F1/latency; Oak 10s vs 3s fallback condition | Critical | NOT STARTED |
| 13 | iOS IOD | Domain shift and missing-channel/doorway evidence | High | NOT STARTED |
| 14 | Fusion/fallback | Candidate PDR replay; no full synchronized evidence, no double counting | High | NOT STARTED |
| 15 | Metrics/MET | 35 MET codes checked; validate active/total kcal semantics and mode metrics | Medium | NOT STARTED |
| 16 | Finalization | 24/24 distance preservation; verify audit/Verified and QA vs production | Medium | NOT STARTED |

Historical sources: [Inventory](AETRON_ALGORITHM_INVENTORY_20261130.md), [Automated validation](AUTOMATED_ALGORITHM_VALIDATION_20261130.md), [Paper audit](APP_PAPER_REPRODUCTION_AUDIT_20261129.md), [Published benchmark](PUBLISHED_METHOD_BENCHMARK_20261128.md), [GPS to saved result](GPS_FROM_SENSOR_TO_SAVED_RESULT.md).

## 4. Initial blockers and research risks

| ID | Issue | Required resolution |
|---|---|---|
| RISK-01 | Benchmark reports may originate from a dirty working tree; some raw logs local only | Recreate decisive runs at pinned commit with manifest |
| RISK-02 | Xu free-hand regression and false steps | Diagnose reference/port/runtime differences; compare candidates without test-set tuning |
| RISK-03 | Oak delayed step reporting and Auto-Pause timeout may conflict | Confirm through causal replay and integration regression |
| RISK-04 | Running GNSS reference dataset and synchronized GNSS/IMU labels not confirmed | Search public alternatives; mark unavailable claims explicitly |
| RISK-05 | IOD channel mismatch and cross-dataset generalization | Verify actual iOS profile; keep advisory where evidence inadequate |
| RISK-06 | Existing suite reported 850 pass, 21 skipped, 4 failed | Classify all failures, resolve behavior failures; no blanket pass |
| RISK-07 | Unified Bayesian model differs from current live pipeline | Trace actual runtime; test H1–H4; do not claim full integration prematurely |
| RISK-08 | Dataset license/label quality and paper artifacts vary | Check source, license, ground truth, split and checksum |
| RISK-09 | Verified and same-value persistence do not prove measurement accuracy | Separate audit decisions, consistency and ground-truth accuracy |

## 5. P0 acceptance checklist

- [ ] Record HEAD, working-tree state, platform/tool versions and effective defaults.
- [ ] Map actual data flow for each of Walking, Running, Cycling, including indoor/outdoor where supported.
- [ ] Inventory all measurement-affecting functions, equations, constants, rule branches and call sites; classify provenance/fidelity.
- [ ] Map existing papers and all original benchmark protocols to current results, code and data; distinguish Y, Y', Z1, Z2, Z3.
- [ ] Verify dataset access, license, version/hash, sensor/label availability, independence and split; identify gaps.
- [ ] Identify stale benchmarks, missing logs and reproducible commands; run priority baseline/regression cases with current config.
- [ ] Assign applicable gates and proposed tolerance rationale to every WP; predefine final holdout before candidate comparison.
- [ ] Submit gap matrix, prioritized WP assignments and unresolved risks for review. No production algorithm changes in P0.

## 6. Per-WP review packet (copy for each submission)

```text
WP ID / owner:
Status:
Base SHA / candidate SHA / dirty state:
Business problem / modes / runtime entry points:
Paper IDs and DOI / author code SHA / license:
Original benchmark protocol count / reproduced count:
Dataset version / checksum / ground truth / split:
Frozen metrics / tolerance rationale / primary outcome:
Fidelity (L0–L4):
Y published:
Y' author or independently derived reference:
Z1 Aetron component:
Z2 actual runtime:
Z3 independent dataset:
Paired baseline and ablation:
Discrepancy / failure analysis:
Run commands / result and evidence links:
G01–G09 (PASS/FAIL/BLOCKED/N/A/NOT RUN + evidence):
Proposed decision (KEEP/ADOPT/REJECT/DEFER/BLOCKED):
Affected files and mode regression:
Limitations and claims permitted:
Reviewer verdict / required corrections:
Next action:
```

Reviewer must examine the actual diff, config, evidence and protocol; do not accept solely on agent summary. Review verdict: ACCEPTED / CHANGES REQUIRED / BLOCKED. Keep gate history and explicit owner approval for changed scientific defaults. Update this ledger on each reviewed checkpoint, not on mere code completion.

## 7. Device test ledger — one final iOS build

| Record | Scenario | Status | Evidence |
|---|---|---|---|
| R01 Walking | F01 stationary | NOT TESTED | — |
| R01 Walking | F02 shake while stationary | NOT TESTED | — |
| R01 Walking | F03 slow 100 steps | NOT TESTED | — |
| R01 Walking | F04 normal walk | NOT TESTED | — |
| R01 Walking | F05 change speed | NOT TESTED | — |
| R01 Walking | F06 walk–stop–resume | NOT TESTED | — |
| R01 Walking | F07 shake then walk | NOT TESTED | — |
| R01 Walking | F10 indoor/outdoor transition | NOT TESTED | — |
| R02 Running | F08 known-distance run | NOT TESTED | — |
| R02 Running | F11 weak GNSS if available | NOT TESTED | — |
| R02 Running | F12 background recording | NOT TESTED | — |
| R03 Cycling | F09 known-distance ride | NOT TESTED | — |
| R03 Cycling | F13 offline/reconnect | NOT TESTED | — |
| R03 Cycling | F14 continuous ride | NOT TESTED | — |

Record model, iOS version, build SHA, record IDs, scenario timestamps and observed results; verify start/pause/resume/stop/save/History/sync for each. No raw private GPS traces in public Git. These are functional/pilot tests, not a substitute for scientific ground truth.

## 8. Review history

| Date | Scope | Verdict | Notes |
|---|---|---|---|
| 2026-11-30 | Master Plan and scope | Plan recorded | No new scientific tests executed; baseline read from GitHub. P0 is next. |

Review on demand using the current branch and the evidence ledger. No automated monitoring is activated by this document.
