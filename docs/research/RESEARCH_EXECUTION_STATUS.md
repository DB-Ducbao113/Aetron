# AETRON — Research Execution Status

**Direction:** Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking  
**Master plan:** [MASTER_RESEARCH_PLAN.md](MASTER_RESEARCH_PLAN.md)  
**Thesis:** A Mobile Fitness Tracking Application for Indoor and Outdoor Activities  
**Baseline:** f06a8a39d031115b739c81f4ad3d3da1efeff6df  
**Plan version and commit:** v1.1, `8cc0fa51a98c42ea180c1042a21acdde9ea717c9`

**Last updated:** 2026-12-01

**Active phase:** P2 / P3 / P4 — source audit and per-WP G04 submissions

**Overall status:** P0 ACCEPTED; P1 / WP-01 ACCEPTED WITH RESTRICTIONS for acquisition audit and host verification. G04 scoped contract protocol approved; global G08 and device restrictions persist. P2–P4 per-WP G04 protocols are submitted. Protected empirical evaluation remains BLOCKED. See §5.3 for the supervisor verdict and §5.4 for review submissions.
**P0 tested checkout:** `149dfb8c34e1a288cbb020846d408cd783fefe0b` (clean at start, runtime identical to the research baseline).
**Review packet:** [Audit and gaps](P0_CORE_ENGINE_SCIENTIFIC_AUDIT_20261130.md) · [Registry](P0_RESEARCH_REGISTRY_20261130.md) · [Replay record](P0_BASELINE_REPLAY_20261130.md) · [Machine-readable evidence](p0_evidence_20261130.json)

**Closure packet:** [Holdout protocol](P0_HOLDOUT_PROTOCOL_20261201.md) · [Exposure and membership manifest](p0_holdout_membership_20261201.json) · [Acceptance tolerance matrix](P0_ACCEPTANCE_TOLERANCES_20261201.md)

**WP-01 submission:** [Sensor contracts, replay and gates](WP01_SENSOR_INPUT_CONTRACT_20261201.md) · [Citation application matrix](SCIENTIFIC_CITATION_APPLICATION_MATRIX.md#31-wp-01-input-contract-traces)

## 1. Scope lock

- iOS only; Walking, Running, Cycling.
- Scientific evaluation: original published benchmark reproduction, labeled public datasets, independent comparative replay, ablation and actual-runtime replay.
- Field validation: one iPhone, three records, 14 distributed scenarios; no large-scale primary data collection.
- Preserve existing UI/UX and validated algorithms. Evidence before any production-default change.
- No Android device claims or population-level physiological accuracy claims.

## 2. Phase status

| Phase | Work | Dependency | Status | Evidence / next action |
|---|---|---|---|---|
| P0 | Baseline, audit, registries and protocol | None | ACCEPTED | Reviewed 27eedcd; C01–C03 closed as protocol/evidence submissions, not algorithm validation. See §5.2. |
| P1 | Sensor input contract | P0 accepted | ACCEPTED WITH RESTRICTIONS | Scoped contract and host evidence reviewed at 0157115. Global G08 FAIL and device checks remain open; see §5.3. |
| P2 | GNSS | P1 | G04 PROTOCOLS SUBMITTED | WP-02–06; per-WP G04, affected input gates and citation traceability |
| P3 | Step and motion | P1 | G04 PROTOCOLS SUBMITTED | WP-07–12; coordinate stop/move with P2; per-WP G04 and input gates |
| P4 | iOS IOD | P1 | G04 PROTOCOLS SUBMITTED | WP-13; channel validity, timing, proxy restrictions and G04 |
| P5 | Fusion/orchestration | P2–P4 | NOT STARTED | WP-14 |
| P6 | Metrics/persistence | P5 | NOT STARTED | WP-15–16 |
| P7 | Final scientific regression | P6 | NOT STARTED | Freeze config; final held-out replay |
| P8 | iPhone functional validation | P7 | NOT STARTED | R01–R03, F01–F14 |
| P9 | Thesis closure | P7–P8 | NOT STARTED | Final claims/evidence mapping |

## 3. Work package ledger

P0 audited the baseline of every WP. WP execution under the new gates begins after the corresponding phase dependency. Proposed executor for bench work is Codex for WP-01–16. The project owner confirms assignments, reviews and approves claims, and owns iPhone access. Each row links by WP number to the [evidence gap matrix](P0_CORE_ENGINE_SCIENTIFIC_AUDIT_20261130.md#4-evidence-gap-matrix-and-proposed-evaluation), including evidence scope, remaining gates and proposed acceptance rationale.

| WP | Topic | P0 evidence and first action | Priority | New status |
|---|---|---|---|---|
| 01 | Sensor contract | Actual iOS acquisition/data-flow trace, three-mode matrix, seven new Dart and two Python contracts. Full Flutter 858 pass / 21 skip / 3 known failures. G04 approved for contract fixtures; G08 global FAIL and device checks pending. | High and prerequisite | ACCEPTED WITH RESTRICTIONS |
| 02 | GPS preprocessing | P01 changes zero accepted fixes in the matched TU Wien ablation. Justify thresholds and replay streaming/batch separately. | High | [G04 SUBMITTED](WP02_G04_20261201.md) |
| 03 | GNSS correction | Reuse NIS numerical parity on 20k vectors. Full Piché reproduction remains unresolved. Resolve simulation discrepancies and ablate Q/R, course, gating and re-anchor. | High | [G04 SUBMITTED](WP03_G04_20261201.md) |
| 04 | State estimation | Raw gives lower position RMSE on all three current cohorts. Compare matched complete-input estimators for H1 and report coverage. | High | [G04 SUBMITTED](WP04_G04_20261201.md) |
| 05 | GPS distance | Pinned 1.14/7.63/14.43% MAPE and residual stationary distances. Establish running ground truth and paired route-level comparison. | Critical | [G04 SUBMITTED](WP05_G04_20261201.md) |
| 06 | Reconstruction | Reuse scoped S2 parity. Compare linear/S2/Hermite by gap lengths/turns and verify exact metric isolation. | Medium | [G04 SUBMITTED](WP06_G04_20261201.md) |
| 07 | Walking steps | Oak 504/509 exact author parity. Resolve PedEval preparation and compare adapter latency and carry-mode errors. | High | [G04 SUBMITTED](WP07_G04_20261201.md) |
| 08 | Running steps | Xu free-hand reproduction unresolved in both the offline reference (85.13% on repository labels) and Aetron (86.24%) versus the paper (98.35%). Stationary-noise behavioral failure confirmed. Diagnose preprocessing, disputed labels and causal adaptation. | Critical | [G04 SUBMITTED](WP08_G04_20261201.md) |
| 09 | False motion | Standing shakes cause steps in 97/290 Oak and 289/290 Xu trials. Evaluate false steps/meters with genuine slow motion and recovery. | Critical | [G04 SUBMITTED](WP09_G04_20261201.md) |
| 10 | Cadence | ULISS reproduces the older window/spectral result. Benchmark actual Oak, Core Motion and window branches with timestamps and latency. | High | [G04 SUBMITTED](WP10_G04_20261201.md) |
| 11 | Step length | Height fallback beats app-window adaptive length on ULISS. Evaluate current fallback total distance and person-held-out comparators. | High | [G04 SUBMITTED](WP11_G04_20261201.md) |
| 12 | Auto-Pause | Check Oak 10 s vs fallback 3 s in causal Record replay. Acquire labels capable of testing onset, recovery and moving time (H2). | Critical | [G04 SUBMITTED](WP12_G04_20261201.md) |
| 13 | iOS IOD | Reproduce missing-channel sensitivity. Keep current advisory scope and validate independent transition events before gating GNSS. | High | [G04 SUBMITTED](WP13_G04_20261201.md) |
| 14 | Fusion/fallback | ULISS PDR displacement improvement accompanies worse distance. Evaluate actual source switching and no duplicate meters with synchronized input (H3/H4). | High | NOT STARTED |
| 15 | Metrics/MET | Reuse Compendium/specification and unit parity. Verify end-to-end active/time/energy semantics, laps and all modes. | Medium | NOT STARTED |
| 16 | Finalization | Reuse 24/24 distance preservation and codec parity. Verify transport, queue retries, Verified calibration and production scope. Two unavailable iPhone database fixture checks remain BLOCKED. | Medium | NOT STARTED |

Historical sources: [Inventory](AETRON_ALGORITHM_INVENTORY_20261130.md), [Automated validation](AUTOMATED_ALGORITHM_VALIDATION_20261130.md), [Paper audit](APP_PAPER_REPRODUCTION_AUDIT_20261129.md), [Published benchmark](PUBLISHED_METHOD_BENCHMARK_20261128.md), [GPS to saved result](GPS_FROM_SENSOR_TO_SAVED_RESULT.md).

## 4. Initial blockers and research risks

| ID | Issue | Required resolution |
|---|---|---|
| RISK-01 | Historical configs and local-only artifacts vary | P0 baseline rerun and manifest available. Retain independent source-to-cache checks for future runs. |
| RISK-02 | Xu free-hand regression and false steps | Diagnose reference/port/runtime differences; compare candidates without test-set tuning |
| RISK-03 | Oak delayed step reporting and Auto-Pause timeout may conflict | Confirm through causal replay and integration regression |
| RISK-04 | Running GNSS reference dataset and synchronized GNSS/IMU labels not confirmed | Search public alternatives; mark unavailable claims explicitly |
| RISK-05 | IOD channel mismatch and cross-dataset generalization | Verify actual iOS profile; keep advisory where evidence inadequate |
| RISK-06 | P0 full suite with historical CSVs has 851 pass, 21 skipped, 3 failed | `isar_device_verification_test.dart` and `inspect_live_iphone_test.dart` are BLOCKED on their missing iPhone fixtures (WP-16). Xu stationary behavior fails reproducibly (WP-08/09). |
| RISK-07 | Unified Bayesian model differs from current live pipeline | Trace actual runtime; test H1–H4; do not claim full integration prematurely |
| RISK-08 | Dataset license/label quality and paper artifacts vary | Check source, license, ground truth, split and checksum |
| RISK-09 | Verified calibration is open despite 24/24 distance preservation | Evaluate audit decisions, consistency and ground-truth accuracy as distinct outcomes. |
| RISK-10 | No eligible unseen groups have been registered for protected empirical evaluation | Protect listed exposures and maintain claim restrictions. G04 requires exact reviewer-approved membership or a documented BLOCKED finding before candidate comparisons. |
| RISK-11 | Some WP margins and device budgets lack reference or repeatability evidence | G04 requires a justified final threshold before evidentiary evaluation. Use PROVISIONAL or BLOCKED as recorded in the matrix. |

## 5. P0 acceptance checklist

- [x] Record HEAD, working-tree state, platform/tool versions and effective defaults. [Audit §1](P0_CORE_ENGINE_SCIENTIFIC_AUDIT_20261130.md#1-baseline-and-precedence)
- [x] Map actual data flow for Walking, Running and Cycling, including supported indoor and outdoor paths. [Audit §2](P0_CORE_ENGINE_SCIENTIFIC_AUDIT_20261130.md#2-actual-data-flow)
- [x] Inventory measurement-affecting functions, equations, constants, rule branches and call sites with provenance and fidelity. [Audit §3](P0_CORE_ENGINE_SCIENTIFIC_AUDIT_20261130.md#3-measurement-rules-and-parameter-provenance)
- [x] Audit the paper/protocol map and distinguish Y, Y′, Z1, Z2 and Z3. The registry identifies which original protocols are mapped, partially mapped or blocked, including unconfirmed counts. [Paper index](P0_RESEARCH_REGISTRY_20261130.md#paper-and-protocol-index)
- [x] Audit access, rights, versions/hashes, label/channel fit, independence and split coverage for the 18 listed sources, with both TU Wien releases tracked. Evidence gaps and unconfirmed terms are recorded. [Dataset registry](P0_RESEARCH_REGISTRY_20261130.md#dataset-registry)
- [x] Identify historical config and evidence gaps and run priority baseline/regression cases. [Replay record](P0_BASELINE_REPLAY_20261130.md)
- [x] Submit benchmark roles, exact known memberships, exclusion groups and claim restrictions for the final holdout. Protected empirical membership is empty. Affected benchmarks remain BLOCKED. [Holdout protocol](P0_HOLDOUT_PROTOCOL_20261201.md) · [Membership manifest](p0_holdout_membership_20261201.json)
- [x] Submit acceptance criteria and applicable gates for WP-01–16. Final approval of provisional tolerances, runtime budgets and membership is mandatory at G04 before evaluation. [Acceptance matrix](P0_ACCEPTANCE_TOLERANCES_20261201.md)
- [x] Submit the complete P0 packet for review on GitHub `ekf`, including the gap matrix, assigned WPs, preserved negative results and revised limitations. [Audit](P0_CORE_ENGINE_SCIENTIFIC_AUDIT_20261130.md#6-scientific-review-submission)

## 5.1 Closure report for the scientific supervisor

| Request | Submitted evidence | Remaining limitation |
|---|---|---|
| P0-C01 — Final Holdout Protocol | Registry freezes disclosed exposures, known historical membership and derivative grouping. Candidate development and protected scoring use distinct pools. | Zero protected empirical groups are registered. Affected benchmark claims have explicit BLOCKED status. |
| P0-C02 — Per-WP Acceptance Tolerances | All 16 WPs have separate numerical parity, original reproduction, independent adoption, engineering and latency criteria, with explicit G04 approval. | Task-specific margins and runtime budgets labeled PROVISIONAL or BLOCKED await evidence and approval. |
| P0-C03 — Complete Evidence Submission | Published files include the audit, registry, replay, pinned evidence JSON, holdout protocol/JSON and tolerance matrix. Master Plan v1.1 is preserved at the upstream revision. | Supervisor verdict pending. P1 remains NOT STARTED. |

The P0 findings remain the basis for later work. WP-03 owns full Piché reproduction beyond passing NIS parity. WP-04/05 own the raw-versus-AEKF and recorded-distance questions as separate outcomes. WP-07 owns the scoped Forest Oak port and adapter evidence. WP-08/09 own Xu's offline/streaming differences and confirmed stationary failure. WP-12 owns the Oak batch and Auto-Pause timing conflict. WP-16 owns the two blocked iPhone database checks. Baseline results and test definitions remain at the pinned revision. [Replay record](P0_BASELINE_REPLAY_20261130.md)

## 5.2 Scientific supervisor verdict — 2026-12-01

**ACCEPTED — P0 audit/protocol closure only. P1 / WP-01 is authorized, not yet started.**

Reviewed immutable submission [27eedcd](https://github.com/DB-Ducbao113/Aetron/commit/27eedcd23cf368a62f94ec1b4e0fbb74f1bd62d4). Comparison with plan commit 8cc0fa5 shows eight changed research-document/evidence files only; Master Plan blob identity is unchanged. Reviewed the holdout protocol, membership manifest, all 16 tolerance rows, registry, audit, execution ledger and machine-readable baseline evidence. No benchmark was independently rerun by the supervisor and local dataset hashes were not independently regenerated.

- C01 PASS for the protocol and explicit exposure/claim restrictions: 25 exposure/quarantine entries and zero eligible protected members. This is not a PASS for independent empirical evaluation. Protected evaluation and independent adoption claims remain BLOCKED for affected WPs. Do not relabel historical or exposed observations as independent final evidence. New public-data eligibility and any task-specific grouping amendment must be reviewed before scoring; a narrower claim must be explicit.
- C02 PASS for submission of per-WP criteria and pre-evaluation approval process. PROVISIONAL margins and runtime budgets are not approved numerical thresholds yet. G04 must approve the specific protocol, membership, primary outcome, comparator, tolerance and guardrails before the applicable candidate evaluation. Where data or evidence remain unavailable, keep BLOCKED rather than invent a threshold.
- C03 PASS for published evidence and preservation of the plan and prior negative findings.
- Known Xu stationary failure (WP-08/09), Piché reproduction discrepancy (WP-03), Oak reporting/Auto-Pause conflict (WP-12), positional versus distance evaluation (WP-04/05), and two missing iPhone database fixtures (WP-16) retain their prior dispositions. They are not accepted as resolved.
- P1 scope: audit actual iOS Core Location/Core Motion and Dart/native bridges for all three modes, define per-consumer sensor contracts (units, timebase, sample rate, validity, unavailable channels, batching, reset/flush), validate dataset adapters, reference separation and deterministic replay. Include exact tests for conversions, missing/duplicate/out-of-order samples, resampling, event timing and mode routing. Separate desktop/fixture results from observed iPhone behavior. Device-only checks that need the final iPhone outing remain pending, not PASS. Do not replace scientific algorithm defaults, change UI or require large-scale new collection. Submit WP-01/G01–G09 review packet, scoped limitations, test results and changed-file diff before P2/P3/P4. Any blocked input contract affecting a downstream method gates that method.

This verdict approves phase entry only; it is not independent algorithm adoption, a release approval, or an approval of the final protected benchmark.

## 5.3 Scientific supervisor verdict — P1 / WP-01, 2026-12-01

**ACCEPTED WITH RESTRICTIONS — sensor input contract audit and scoped host verification. P2, P3, P4 research entry authorized; no production default change or algorithm adoption authorized.**

Reviewed [0157115](https://github.com/DB-Ducbao113/Aetron/commit/01571156f5f887cfe0e9016d8679e1180418166a), the [WP-01 packet](WP01_SENSOR_INPUT_CONTRACT_20261201.md), [evidence manifest](wp01_sensor_evidence_20261201.json), tests, citation matrix CT-WP01-002–032, and sampled production paths (Record GPS fan-out, native step Swift/Dart bridge, IOD pressure acquisition). Seven changed files are documentation/tests only. The reviewer spot-checked Apple CMLogItem timestamp, CMPedometerData cadence, CLLocation speed/course accuracy and the Forest Oak preprocessing source; the full source corpus, third-party native dependencies, local data hashes and execution results were not independently reverified or rerun.

- G01–G03 PASS within the documented acquisition/input-mapping scope. G09 PASS for packet assembly and citation traceability. All later WPs must expand the citation/application matrix at claim level, checking original sections/equations, exact code locators, version, parameter provenance and thesis citation keys. Missing keys/old thesis descriptions must be reconciled when the corresponding method is selected.
- G04 APPROVED for the specified deterministic synthetic fixtures and exposed regression protocol, exact field/time/availability and grid expectations, and fixture-specific absolute numerical tolerances (1e-12 where specified). Tests already performed are retrospective contract evidence, not prospectively preregistered evaluations. No empirical candidate scoring or independent adoption is authorized by this approval. Each future WP must submit its own G04 before candidate evaluation. Device latency budgets remain PROVISIONAL.
- G05 N/A for acquisition itself; prior method reproduction gaps remain open. G06 BLOCKED for protected independent empirical evaluation (zero eligible members); G07 NOT RUN. No new population-level or device accuracy claims.
- G08 PASS only for reported host boundaries and scoped integration. FAIL for global ordering/validity; hardware permission, timing, background, final deliveries and fixture-dependent checks remain PENDING/BLOCKED. Reported scoped Flutter 122 pass/1 skip; full 858 pass/21 skip/3 known failures; Python 2 pass. Xu stationary defect and unavailable device DB fixtures retain their original dispositions.

### Mandatory downstream entry conditions

| Issue | Owner / condition before affected scientific decision |
|---|---|
| GPS duplicate/reversed fixes reach raw capture, IOD and legacy environment before route admission; paused marker also follows a separate path | WP-02/05/13/14/16: establish per-consumer event-time/receipt-time and admission contracts. Preserve raw observations for audit, including rejection reason; do not equate raw logging with accepted measurement. Test duplicate/reversed/invalid fix behavior at actual metric, classifier and worker consumers before declaring those paths valid. No blanket dedup that destroys evidence. |
| Invalid or absent speed/course/altitude metadata may become zero; platform accuracy is an estimate | WP-02–05: preserve validity semantics and test missing versus genuine zero, stale age and heading/uncertainty handling before scoring affected methods. |
| Native Dart requestPermission has no matching Swift method; absent rawSteps/time default to zero/receipt | WP-07–12/14: verify fallback/permission error path, missing/invalid packets and source baselines; distinguish confirmed source mismatch from device-observed behavior. Resolve affected measurement paths or restrict them before adoption. Native integer-to-Double historical query compatibility needs verification, not assumed failure. |
| Oak 10 s batch versus 3 s Auto-Pause and 8 s indoor watchdog; Xu/no final drain, native batching | WP-07–12/14: causal replay with actual delivery timing, separate heartbeat from movement/step event, test reset/handoff/flush and no duplicate/lost accounting; no arbitrary timeout fix. |
| IOD arrival-time buckets, unordered/invalid IMU and stale pressure; unsupported iOS channels and proxy fields in CIOD/Mimir | WP-13/14: per-channel validity, age and availability; distinguish arrival from capture time, exclude or explicitly evaluate proxies and missing channels. Do not claim full-input reproduction or activate unsupported routing. |
| GNSS replay curation uses truth-valid spans, snapping and datum/time assumptions | WP-02–06: preserve raw/unfiltered input vs reference role, characterize selection/coverage, timestamp quantization, time zone and reference frame assumptions. No inference-time use of reference labels. Do not present retrospective curated replay as field-rate performance. |
| Device clocks, requested vs delivered rates, permissions, background and late final events | P8: use existing one-iPhone/three-Record/14-scenario outing and existing logs where feasible, not another campaign; report only measured timing where comparable clocks exist. |

P2 WP-02–06, P3 WP-07–12 and P4 WP-13 may begin research, paper/source verification, dataset feasibility and G04 proposals in parallel with separate file ownership. WP-12 coordinates with GNSS results; WP-11 depends on step/cadence decisions. Prioritize WP-05/08/09/12 risks without bypassing dependencies. Do not tune protected data, weaken tests, change UI/production defaults or start P5 before reviewed P2–P4 decisions. An affected unresolved input contract gates that particular candidate/claim, not unrelated literature or development work. Preserve all P0 blockers and negative results. Submit each WP's review packet, citation entries and pinned evidence before adoption.

## 5.4 P2–P4 protocol review submissions

**Audit pin:** `5982ddfdd3d9a10970c7301502139972ea9628a8`. §5.3 was read before starting. App and benchmark code match reviewed WP-01 commit `01571156f5f887cfe0e9016d8679e1180418166a`. Refer each submitted protocol to the scientific supervisor individually. Approval may cover a bounded deterministic, reproduction or exposed comparison row while another remains blocked. Record the approved packet commit, precise rows, dated reviewer decision and any restrictions before a new run.

Membership is anchored to the [P0 exposure index](p0_holdout_membership_20261201.json) SHA-256 `553ff8e7232c6815fbbed8a377a36f9e4155fd4056c0539348488e3b94615a53` and [P0 baseline evidence](p0_evidence_20261130.json) SHA-256 `ea9bcec7d92b2a97097ec2e9e21ecef9d74a6756fa8163aa3e984b0da8021612`. Check exact groups, manifest roles and digests before any authorized replay. Retain raw arrival order for runtime input and a separate evaluator reference join. Synthetic traces carry fixture IDs and frozen expected outcomes. All protected memberships remain empty. The 2 pp / 5% screens are provisional. Device and empirical margins require outcome-specific justification and approval. [P0 tolerance matrix](P0_ACCEPTANCE_TOLERANCES_20261201.md)

| WP | Submitted packet | Gate or limiting result for review |
|---|---|---|
| WP-08 | [P3 packet](WP08_G04_20261201.md) | Approval pending. Table 5 label sensitivity and matched free-hand diagnosis. Stationary failure remains open. Independent adoption blocked. |
| WP-05 | [P2 packet](WP05_G04_20261201.md) | Approval pending. Recorded distance and audit accounting are separate from position error. Original 6MWT, protected routes and Running truth remain blocked. |
| WP-09 | [P3 packet](WP09_G04_20261201.md) | Approval pending. Exposed nuisance and activity proxies, zero-motion guards and true-motion trade-off. DePedo artifacts and independent paired truth remain blocked. |
| WP-12 | [P3 packet](WP12_G04_20261201.md) | Approval pending. The Oak reporting and Auto-Pause timing conflict requires actual causal Record replay. Protected high-rate exercise labels absent. |
| WP-02 | [P2 packet](WP02_G04_20261201.md) | Approval pending. Per-consumer validity, P01 on/off and rule ablations. Protected trajectories and exact convex-hull artifacts unresolved. |
| WP-06 | [P2 packet](WP06_G04_20261201.md) | Approval pending. Fixed scalar example and exposed matched mask. Display-only scope and metric isolation required; original wearable replay blocked. |
| WP-13 | [P4 packet](WP13_G04_20261201.md) | Approval pending. Proxy-free iOS scopes, arrival/pressure checks and advisory isolation. Exact model reproduction and protected iOS doorway evaluation blocked. |
| WP-03 | [P2 packet](WP03_G04_20261201.md) | Approval pending. Preserve NIS parity; original Piché tail and Table 2 discrepancies; review correction, Q/R, heading and re-anchor ablations. |
| WP-04 | [P2 packet](WP04_G04_20261201.md) | Approval pending. Raw positional advantage preserved; live covariance uses simplified update, and original INS/GNSS observations remain unavailable. |


| WP-07 | [P3 packet](WP07_G04_20261201.md) | Approval pending. Scoped Oak port evidence reusable; complete study cohorts, PedEval mapping and actual latency unresolved. |
| WP-10 | [P3 packet](WP10_G04_20261201.md) | Approval pending. Live scalar and window cadence versus historical proxy. Native replay and physical timing remain open. |
| WP-11 | [P3 packet](WP11_G04_20261201.md) | Approval pending. Step-length transfer and distance accounting. Runtime comparison depends on WP-07/08/10; original NavCube and protected inputs blocked. |

All 12 protocols are separately submitted. G04 approval is pending per WP. Candidate reproduction/comparison/ablation and new adoption verdicts remain unrun. P5 requires review of the P2–P4 decisions. Original and protected evidence limitations in each packet still apply.

Byte-identity preflight recomputed all 12 registered local input-tree digests, matching P0 (including prepared TU Wien Walking/Cycling, PedROAM, SnapperGPS, Oxford, PedEval, both Xu conditions, ULISS input/PVT, SLEDataset2 and RBDS). SHA-256 also matched for the three selected GNSS archives: TU Wien Cycling, PedROAM and Hervanta. This checks recorded cache identity, with source-to-cache provenance and rights separately assessed in each packet. [P0 digests and digest construction](p0_evidence_20261130.json)

### Shared carry-forward checks

| Boundary | Pinned source finding | Required before the affected scientific claim |
|---|---|---|
| Record route versus raw capture | `_onPosition` updates receipt-health and sends IOD the fix before status and event-time ordering. An active fix goes to the raw buffer and legacy environment window before `GpsRawSignalContinuity.observe` can reject equal or reversed time. A paused fix instead resets continuity and updates the marker/anchor. | WP-02/05/13/14/16 must distinguish receipt, accepted event and distance-authority clocks. Demonstrate equal-stamp conflicting coordinates, reversed callback, invalid/stale measurement, and pause/resume at each relevant consumer. Preserve raw evidence and capture rejection reasons in replay. [Record fan-out](../../lib/features/workout/presentation/screens/record/record_providers.dart#L1344-L1417) |
| Raw upload and worker audit | Raw payload includes source and selected values, without receipt time, admission reason, speed/course accuracy or validity flags. Cloud inserts deduplicate on workout/time/coordinates. Worker sorts by event time and suppresses adjacent exact stamp/coordinate repetitions; a same-stamp position conflict can survive. Dropping a nonpositive-duration edge leaves the immediately previous point in play for the next edge. Route corroboration keys accuracy by timestamp. | WP-05/16 must check both conflict orderings, provenance/ack lengths, accepted/audit edges, and unchanged client-authority rules. A sorted audit cannot reproduce causal Record admission by assumption. [Buffer](../../lib/features/workout/presentation/screens/record/workout_recording_coordinator.dart#L174-L216) · [Cloud key](../../lib/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart#L84-L90) · [Audit/corroboration](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L1078-L1118) · [Audit edges](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L1245-L1396) |
| Timestamp and metadata contracts | iOS invalid metadata can be omitted and then defaulted to zero by geolocator. Signed accuracy, true zero with positive measurement accuracy, missing speed/course/altitude and fresh receipt are distinct. The IOD cache replaces its last position by arrival before applying the capture-age test. The legacy environment window resets silence and appends each arrival without the route ordering test. | Build per-consumer missing-vs-zero and order fixtures. Record both timestamps, validity and source. Compare simultaneously available compatible data only. [WP-01 mapping](WP01_SENSOR_INPUT_CONTRACT_20261201.md#31-time-units-and-quality-boundaries) · [IOD input and age](../../lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart#L183-L304) · [Legacy environment](../../lib/core/services/environment_detector.dart#L63-L85) |
| Step reporting versus motion time | The native permission method called by Dart is missing in the Swift switch. Callback totals can be delayed and handoff starts a new baseline. Oak emits zero-delta heartbeats and batches positive counts; Xu has pending confirmations without a final drain. Record returns at zero delta and sets `_lastStepTime` on an indoor contribution with the app wall clock. Its 3 s fallback ticker and 8 s watchdog are separate checks; the latter also observes GNSS recovery. | WP-07–12/14 must model acquisition/arrival/report and pause/stop/handoff clocks separately, with continuous motion, true stop, lost GNSS and late packets. Record callback controls moving time. Device authorization/codec/deliveries remain pending. [Step handling](../../lib/features/workout/presentation/screens/record/record_providers.dart#L1603-L1779) · [Watchdog and ticker](../../lib/features/workout/presentation/screens/record/record_providers.dart#L2000-L2160) · [Swift bridge](../../ios/Runner/AetronStepSensorPlugin.swift#L26-L98) |
| Label and frame roles | PedROAM truth validity trims reference spans retrospectively. TU Wien UTC snapping, local time, source frame, RTK solution role and datum assumptions matter. IOD annotates a record after the classifier predicts from its snapshot. CIOD/Mimir contain proxy inputs and historical clock adaptations. | Keep a separate versioned raw index, exclusion log and evaluator reference. Test relabeling invariance at the inference boundary, including any feature/window selection. Eligible data–derived gates require approved group, membership and truth provenance. [WP-01 adapter report](WP01_SENSOR_INPUT_CONTRACT_20261201.md#5-dataset-adapter-validation-and-ground-truth-isolation) · [IOD prediction/storage](../../lib/features/iod/presentation/providers/iod_controller.dart#L173-L193) |

Approved WP-01 regression was repeated at the audit pin. Flutter analysis reported no issues, the same scoped suite finished **122 passed / 1 skipped**, and the same two Python adapter fixtures passed. It is host regression evidence. No new candidate evaluation or device trial was included. The original Xu failure and two blocked iPhone fixtures in the preserved full-suite run retain their dispositions. [Approved replay commands](WP01_SENSOR_INPUT_CONTRACT_20261201.md#6-regression-results-and-reproduction-commands)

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
| 2026-11-30 | Master Plan and scope | Plan recorded | Scope approved. Scientific acceptance gates begin at P0. |
| 2026-11-30 | P0 baseline and audit, tested at `149dfb8` | Submitted for review | 20 public-data tests passed, 24/24 recorded distances preserved, Xu behavioral failure confirmed. Final holdout eligibility, several original protocols and iOS device evidence are open. P1 has not begun. |
| 2026-12-01 | Scientific supervisor review of P0 | CHANGES REQUIRED | Preserve audit and baseline. Submit explicit exposure/holdout protocol, all 16 WP tolerance criteria and a verified GitHub publication. |
| 2026-12-01 | P0-C01–C03 targeted closure | Revised submission for review | Holdout eligibility is blocked for affected claims, G04 criterion approval is required, and pinned evidence and master plan are included. Await supervisor verdict. |
| 2026-12-01 | Scientific supervisor final review, `27eedcd` | ACCEPTED (P0 only) | P1 authorized; zero protected eligible members and provisional G04 criteria remain restricted; known failures stay open. No independent rerun. |
| 2026-12-01 | P1 / WP-01, `WP01-9e48dbe-20261201` | SUBMITTED FOR REVIEW | Scope, citation traces and desktop regression published. Timing, first/last step deliveries, strict ordering gaps and protected data remain open. No P2/P3/P4 execution. |
| 2026-12-01 | Scientific supervisor review of WP-01, `0157115` | ACCEPTED WITH RESTRICTIONS | Scoped G04 approved; global ordering/validity FAIL and device/protected gates remain open. P2–P4 research authorized; no adoption/default change. |
| 2026-12-01 | P2–P4 / WP-02–13 | G04 SUBMITTED INDIVIDUALLY | Runtime and paper evidence reviewed at the stated scope, per-WP protocols await scientific review. Protected evaluation remains blocked. |

Review on demand using the current branch and the evidence ledger. No automated monitoring is activated by this document.
