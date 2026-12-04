# Benchmark 1A — Paired source-fidelity replay

**Pre-registration T4a · 2026-12-04 · Descriptive development evaluation.** Candidate status is **DEVELOPMENT CANDIDATE — NOT FROZEN**. The paired results and weakness register for this comparison are pending T4b. Prior replays remain historical evidence. [Research plan](MASTER_RESEARCH_PLAN.md#6-evidence-and-benchmark-protocol) · [Existing replay evidence](RESEARCH_EXECUTION_STATUS.md#benchmark-1a-after-incremental-algorithm-selection--2026-12-04)

## Paired design

- PRE is `406d701f449913e56cd2f76d2ded38057671e0d3`. POST is the first pinned clean runtime with the published D1 (T2) and D2 (T3) changes. Verify their ancestry and disclose any other executable deltas before attributing effects.
- Prepare the exposed input once with `final_replay.py prepare`. Verify the input digest `a54e3668b2ccc08591a2025292ab676b2cabbe685be832b333b126352aa33aac`, reference digest `1ba807774baa64d649e76da5e0c2bfeba4eed38b24aa3e57427bb307f5f111ff`, and all 1,752 IDs (1,044 Walking, 680 Running, 28 Cycling). Feed identical ordered, label-free events to `final_replay.py run` in separate clean detached worktrees. The host harness exercises Record → Core Engine → Finalizer → Isar → local deterministic Deno worker. Only the evaluator joins reference labels via `final_score.py`. Record exact commands, runtime hashes, profile, terminal save and readback counts and any harness instrumentation.
- Report each mode and cohort, reference-eligible support, finite available output in each arm, common-support paired metrics, exclusions and failures. Preserve finite supported zero measurements. Treat unavailable estimates and their stored zero representation according to coverage; a missing distance lane cannot supply an accuracy result. Preserve adverse tails and report changed support even when common-support error improves. Report composition and grouping limitations (sessions may share participants, devices or routes).
- The host roster has no Apple native cumulative distance. D2 therefore predicts lost Running step-distance support where that lane was previously credited. Measure the loss and preserve the missingness. Benchmark 1B access for this comparison is zero. [Pinned exposed manifest](final_integrated_system_input_manifest.json) · [Harness instructions](../../tooling/verification/integrated_benchmark/README.md) · [Exposure ledger](INDEPENDENT_EVALUATION_REPORT.md)

## Dataset coverage matrix

W = Walking, R = Running, C = Cycling. A roster count denotes replay inputs. Accuracy support is filtered by the registered reference and mask. Component rows do not add sessions to the 1,752-pair comparison.

| Dataset | Mode | Sensors or input | Ground truth | Supported metrics | Exposure |
|---|---|---|---|---|---|
| TU Wien Walking | W | Smartphone GNSS | Matched survey-grade RTK trajectory | Position error and matched trajectory/distance diagnostics | Exposed · 10 pairs |
| TU Wien Cycling | C | Smartphone GNSS, phase/code receiver strata | Matched survey-grade RTK trajectory | Position error, reference-path distance, support by RTK stratum | Exposed · 28 pairs |
| PedROAM | W | Smartphone GNSS | Timestamp-matched reference trajectory and derived speed | Position, path distance, speed | Exposed · 4 pairs |
| Caramaschi / Dryad v6 | W | Smartphone GNSS, IMU and cumulative OS count where present | Published per-track measuring-wheel total | Terminal distance, coverage, client/worker parity. Device counts are inputs | Exposed · 203 pairs |
| Hervanta | W | Static smartphone GNSS | Static/tripod condition | False distance and stationary drift where supported | Exposed · 3 pairs |
| ULISS | W | Position and inertial channels by registered subset | Reference trajectory and separate stride annotations | Integrated path distance. Scoped position/gap and stride checks use separate component protocols | Exposed · 6 pairs |
| Oxford WPD | W | Accelerometer | Annotated step events/counts | Step MAE and matched cadence error | Exposed · 12 pairs |
| Cambridge | W | Accelerometer and available sensor streams | Reference session step counts | Step MAE, saved distance availability and reconciliation diagnostics | Exposed · 117 pairs |
| PedEval | W | Accelerometer | Step annotation for regular/irregular bouts | Step MAE and supported placement strata | Exposed · 90 pairs |
| ShakeUnlock | W/R dispatch | Accelerometer from seated and standing phone shakes | Stationary protocol with zero true steps and route distance | False-positive trials and counts, false meters, availability. R is a negative control | Exposed · 580 replay cases per dispatch |
| SHL | R dispatch | Phone inertial and available auxiliary streams | Registered activity and indoor/outdoor labels on supported epochs | Stop/move F1, environmental confusion/coverage. No matched Running position truth | Exposed · 88 pairs |
| OxIOD | R dispatch | Phone inertial trajectory recordings | Indoor evaluation context. Local trajectory lacks the required matched GNSS comparison | Observation and availability diagnostics | Exposed · 7 pairs |
| HAPT | W dispatch | Phone accelerometer and gyro | Scripted activity/postural transitions | Supported movement classification and unknown rate | Exposed · 19 pairs |
| Xu flat Running | R | Author accelerometer traces | Author reported count by trial | Xu observer count comparison. No synthetic native counts for the recorder | Exposed · 5 pairs |
| SLEDataset2 | W | Phone linear acceleration and anthropometry | Optotrak stride reference | Scoped step-length MAE/RMSE and input coverage | Exposed component · includes historical fit cohort |
| RBDS | R | Instrumented treadmill/force-plate and participant metadata | Force/contact-derived stride reference | Scoped stride/step-length error with explicit conversion/support | Exposed component · includes historical fit cohort |
| STAGA | Motion context | Author batch trajectory inputs | Registered STOP/TRIP annotations | Scoped stop/move precision, recall, F1. Batch and causal timing differ | Scoped method evidence |
| CIOD | Environment | Source-specific sensor features | Indoor/outdoor labels and source split | Scoped classification sensitivity, F1 and input coverage | Scoped method evidence, no integrated pairs |
| SnapperGPS | C lead | Receiver-specific GNSS | Candidate reference trajectory and timing | Pending protocol and receiver-domain eligibility | Registry lead, outside this roster |
| HAR-PMD | Environment lead | Phone sensor channels, channel compatibility open | Candidate context labels | Pending compatible input and reference review | Registry lead, outside this roster |
| ADVIO | Environment/position lead | Smartphone visual-inertial streams | Candidate aligned trajectory/context | Pending target availability and doorway-label review | Registry lead, outside this roster |
| Seattle | Map-matching lead | GNSS tracks and road graph | Candidate reference route | Optional offline matching under a separate protocol | Registry lead, outside this roster |

[Dataset registry](MASTER_RESEARCH_PLAN.md#b08-dataset-registry) · [Historical cohort support](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md) · [Caramaschi alignment](INTEGRATED_SYSTEM_BENCHMARK_PROTOCOL_20261203.md) · [SHL masks](INTEGRATED_RUNNING_SHL_PROTOCOL_20261203.md) · [Step-length evidence](WP11_METHOD_SELECTION.md)

## Endpoint criteria

Contract checks retain fixed P0 tolerances and reference resolution. Descriptive metrics use the original masks and frozen cohort definitions. Scientific superiority, equivalence, adoption and device performance retain their separate approval gates. An endpoint with no matched reference or registered margin records support and observed behavior without an acceptance verdict. [P0-C02 tolerances and decision rules](P0_ACCEPTANCE_TOLERANCES_20261201.md)

| Endpoint | Scoring and acceptance basis |
|---|---|
| Display position (WP-02–04/06) | Matched-epoch horizontal error in m, MAE/RMSE/P95/max and coverage, by cohort/mode and reference stratum. Compare paired support and report adverse tails. Preserve ordered accepted epochs and display-only reconstruction ownership. |
| Canonical distance (WP-05/11/14) | Per-session MAE/RMSE/bias in m; MAPE only when the reference is nonzero, with the nonzero denominator count and near-zero sensitivity. Report zero-reference false meters separately. Check stored-precision conservation, valid availability and no Cycling step meters. |
| Step count and nuisance (WP-07–09) | Session Step MAE/signed count error on labeled records, percentage error only for nonzero reference, and zero-reference false steps and positive trial counts. Retain missing-GNSS nuisance and true-step evidence as separate G08 inputs. |
| Cadence and step length (WP-10/11) | Matched cadence MAE/RMSE/bias in spm and step-length MAE/RMSE in m per supported reference unit, with support totals. Compare source arithmetic and units against the pinned contract. Report unavailable when cadence, stride reference or overlap is absent. |
| Stillness and environment (WP-12/13) | Report confusion counts, precision, recall, F1, unknown/abstained coverage and macro/per-class F1 where labels support it. Score transition latency only on aligned labeled transitions. Report deterministic timer and advisory-only checks separately. |
| Moving time and recovery (WP-12/14) | Time error in s where reference supports it. In other cohorts report output, ownership transitions and availability as diagnostics. Check exactly-once edge/step ownership, pause boundaries and recovery continuity. |
| Performance (WP-01/04/08–14/16) | Report host p50/p95/max of available processing and save timings with sample counts and load. End-to-end acquisition, queue and device delay limits remain provisional under P0 G08; host timings are descriptive. |
| Data integrity (WP-16) | Compare terminal Save/Isar/worker custody for every pair. Check step and times at contract precision, distance equality at 1 mm via the existing scorer, mismatch reasons, and guard G-d. |
| Energy and derived metrics (WP-15) | Check elapsed/moving-time denominator, units and availability. Profile mass/code/formula parity comes from scoped fixtures. The replay has no calorimetry reference. |

## Predeclared regression guards

All guards require matched IDs and complete terminal/readback evidence. Missing observability yields **UNVERIFIED** with its reason. Report the affected support, exact mismatch counts and a reproducible diagnostic for any failure.

| Guard | Pass condition |
|---|---|
| G-a · Step count | Client PRE/POST and worker PRE/POST totals are exactly equal on each of 1,752 pairs. |
| G-b · GNSS ownership | On sessions without step-lane contribution in either arm, GNSS-owned edge distance and corresponding canonical GNSS-only distance agree exactly at their stored precision. When a session lacks an attributable GNSS edge, mark that edge check inapplicable and retain the session in other guards. |
| G-c · Change boundary | Differences are confined to display position/derived display geometry and step-lane distance/source availability. Trace any mechanical propagation into total distance, pace, speed, coverage or reconciliation to the changed lane. Independent count, time, source custody and measurement-policy changes fail this guard. Runtime identity and host timing are reported separately. |
| G-d · Worker parity | Walking client/worker distance mismatch count at 1 mm does not exceed the historical 117 cases with the same host contract. Report both arms, reasons and new/resolved membership. Keep the separate 111-case PostgreSQL-key-projection diagnosis labeled. |

[Historical mismatch custody receipt](walking_worker_gps_custody_20261204.json)
