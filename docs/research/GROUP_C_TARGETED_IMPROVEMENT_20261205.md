# Group C bounded targeted improvement — 2026-12-05

**Decision: retain executable `5ce3e8404de5d2a4ab85b13097134c138ec90552`; close this bounded Group C pass. Group D is next.** No screened replacement has a complete, compatible, verified source procedure and artifact at the required scope. Scientific stillness and indoor/outdoor classification remain unresolved; their weak results are not accepted as scientific accuracy. No shipping runtime, threshold, weight, model or source authority changes.

The owner brief authorizes WP-12 stillness review, primary WP-13 failure diagnosis and original-publication screening, and conditional WP-14 review only after classifier verification. Work starts from synchronized `2374e6a`, including required `250ed2f`; Groups A/B retain their selected configuration. [Master plan](MASTER_RESEARCH_PLAN.md) · [Component locks](COMPONENT_SELECTION_LOCKS_20261205.md) · [Initial selection and all sixteen historical rows](INITIAL_ALGORITHM_SELECTION.md#owner-selection-closure-and-round-history--2026-12-05)

## Protocol and evidence boundaries

Eligibility requires the original method, equations/parameters, actual iOS inputs, causal operation, missing-input behavior and permitted executable/model use. Reproduction, component verification and matched development comparison precede eligible integration. No training, fitting, threshold search, synthetic sensor substitution or target F1 is authorized. Distance MAPE bands do not apply to classification.

The new diagnostic observes the existing classifier on all 88 frozen SHL sessions in the Round 1 archive. `prepare` selects solely by the existing dataset registry, preserves sensor rows/order and UTC origins, and keeps labels in a separate reference file. The observer records actual acquisition snapshots, existing MLP outputs, fused emissions and HMM posteriors. It changes no prediction or measurement branch. The summary binds the subset directly to the hash-verified parent inputs, checks source/receipt hashes and exact roster, and requires equality with archived states, display epochs, client/worker measurements, source lanes, Auto-Pause entries, motion intervals, cadence, distance and reconstruction outputs. Host timings and added observations are excluded from equality.

This is an observation-only diagnostic of the retained configuration, not an integrated comparison of a new candidate. The initial execution reproduced archive values but independent review found inherited pre-observer probe hashes and insufficient direct parent-subset binding. Both guards were corrected and the observation run repeated. The initial local artifacts remain available; only the corrected receipt is published. Raw snapshots, coordinates and sensor streams stay outside Git. [Aggregate diagnosis](group_c_targeted_diagnosis_20261205.json) · [Source screens and comparison decisions](group_c_candidate_screen_20261205.json)

## Six-function selection history

The six rows separate the established functions within the combined WP-12/13/14 registry entries: scientific motion and lifecycle; environmental classification and solar context; measurement ownership and recovery. The original sixteen-row registry and historical selection/benchmark records retain their membership and round columns. No new function or measurement authority is introduced.

| WP | Function | Initial Selection | Improvement Round | Current Status |
|---|---|---|---|---|
| WP-12 | Scientific stillness and short-stop classification | Accepted-fix GNSS stillness; conditional Apple activity cue | Reuse Group A screens; retain `5ce3e84`, SHL F1 16.71% | `PARTIALLY_LOCKED`; Apple prospective foreground-edge scope `LOCKED_SELECTION`; scientific `12.01` `OPEN_SELECTION`, current rule selected-interim |
| WP-12 | Auto-Pause and pause/resume/stop lifecycle | Existing step-support/timer workflow | Retain; delivered-input and lifecycle contracts verified | Engineering lifecycle locked; scientific stop confirmation/resume efficacy unresolved |
| WP-13 | Indoor/outdoor advisory classification | Guarded CIOD-derived GNB/MLP and causal HMM | New SHL attribution and original-source screens; retain | `PARTIALLY_LOCKED`; `13.02–.05` selected-interim, eligible original replacement `BLOCKED` |
| WP-13 | Solar/daytime context | NOAA/USNO geometric elevation and −6° civil twilight | Retain; source fixtures rerun | `LOCKED_SELECTION` at numerical/context scope; not independent I/O evidence |
| WP-14 | GNSS-first and exclusive step-fallback distance ownership | Single canonical owner; Cycling excludes pedestrian meters | Retain; no eligible classifier-driven candidate | Locked engineering scope; classifier-driven arbitration unresolved |
| WP-14 | Source recovery and continuity | `78ed461` recovery-edge suppression; native handover continuity | Retain; dependency and lifecycle contracts rerun | Locked recovery/continuity scope; physical transitions `NOT TESTED` |

## WP-13 failure diagnosis

The retained Round 1 result is indoor TP=0, FN=169, FP=0, TN=2,026, with zero unknown labeled epochs. Indoor recall/F1 are 0%; indoor precision is **undefined**, because the classifier predicts no indoor positive on this labeled support. Outdoor precision/recall/F1 are 92.3007% / 100% / 95.9962%; macro-F1 is 47.9981%. Coverage is 2,195/2,195. This does not mean every epoch in every session is predicted outdoor: across 88,961 post-warm-up epochs, 568 predictions are indoor, all outside the I/O-labeled support.

| Actual labeled support | Indoor, n=169 | Outdoor, n=2,026 |
|---|---:|---:|
| Magnetic and acceleration available | 169 | 2,026 |
| Pressure available | 169 | 2,026 |
| Fresh GNSS/daytime context | 152 | 2,026 |
| GNSS accuracy ≤12 m / >12 to ≤25 m / >25 to <42 m | 92 / 60 / 0 | 1,627 / 373 / 26 |
| Native speed available / positive step delta | 0 / 0 | 0 / 0 |
| Raw MLP outdoor at its existing 0.700 boundary | 145/152 | 1,900/2,026 |
| Fused emission outdoor at existing 0.5 boundary | 168/169 | 2,026/2,026 |
| Final HMM outdoor at existing 0.5 boundary | 169/169 | 2,026/2,026 |
| Activated barometric / blackout-step cue | 0 / 0 | 0 / 0 |

**Available channels do not identify the environment by themselves.** All indoor labels in this registered support are authored Walking-inside labels. All have magnetic/acceleration/pressure data. Light, cellular and raw GNSS-status channels are absent, which blocks full-sensor alternatives, but does not by itself explain failure of the dispatched light-free model. There are no native step/speed observations; absent speed remains null and missing steps are not fabricated to activate the blackout rule. Seventeen indoor epochs have no fresh GNSS/daytime and use the existing magnetic-only emission branch.

**The observed error already exists before temporal smoothing.** On 152 indoor epochs with daytime input, mean raw MLP outdoor probability is 0.93481. The existing fusion combines calibrated magnetic/IMU emissions with GNSS-accuracy cues. All 152 fresh indoor fixes fall in the two outdoor-favoring GNSS tiers. Mean fused outdoor emission over all 169 is 0.86090; only one is below 0.5. The HMM keeps even that observation outdoor: posterior outdoor probability ranges 0.93548–0.99968 on indoor labels. Persistence contributes, but the observations do not support attributing failure solely to HMM delay, a missing model file or unavailable lux. No causal ablation or unique parameter-level contribution is claimed.

**Feature and model fidelity are separate blockers.** Runtime executes the embedded Aetron CIOD-trained GNB/MLP successfully. It uses ten per-second magnetic means and a changed feature vector, not the original MagIO sampling/features/ensemble. In particular MagIO's coefficient uses SD/median; the current extractor uses SD/floored absolute mean. This mismatch is already documented in [WP-13 G04](WP13_G04_20261201.md#wp13-ma--magio). The recorded outputs establish failure of this transferred adaptation on SHL, not which training feature or dataset property caused it. Source-trained missing-channel inference artifacts remain unverified.

**Implementation and availability:** the deployed scientific defaults retain the existing 10-epoch feature buffer, calibration boundaries, weighted emission and asymmetric HMM probabilities. Existing B5 ordering, pressure validity and unavailable-speed guards pass. There is no new evidence of a dropped input, wrong inference dispatch or non-executing model on the 169 positive epochs. Across all post-warm-up epochs, 88,960 use the light-free fusion model and one uses the existing Android-only GPS fallback in the Flutter host target. Acquisition is explicitly iOS-profile; this single host-platform fallback is disclosed and is outside the 2,195 I/O-labeled epochs. It does not change the zero indoor F1 or establish physical iPhone behavior.

## Candidate comparison

| WP | Current Method | Candidate | Original Source | Compatibility | Component Result | Integrated Result | Decision |
|---|---|---|---|---|---|---|---|
| WP-12 | Interim GNSS stillness; conditional Apple cue | StopFinder, STAGA, POSMIT, Biljecki, IMM | Existing pinned Group A and WP-12 sources | Dwell/lookahead, slow-motion and blackout conflicts; IMM workout parameters absent | Reuse previous negative/component evidence; no repeated experiment | Retained Round 1 stillness F1 16.71% | Retain selected-interim; no new applicability evidence |
| WP-13 | Interim light-free GNB/MLP + HMM | MagIO original ensemble | [Ashraf et al. 2018](https://doi.org/10.3390/mi9100534), §4/Table 1, §6.2/Eq. 7 | Magnetic channel compatible; 20 samples/2 s at 10 Hz and 16 source features differ; original trained ensemble unverified | Prior feature screen plus current-path diagnosis; no original-model reproduction | No replacement run | BLOCKED on source artifact/preprocessing, not lack of lux |
| WP-13 | Same | Full IODetector / magnetic sub-detector | [Zhou et al. 2012](https://zhoupf.github.io/assets/papers/SenSys12_IODetector.pdf), §3.4–.5 | Full lux/cellular absent; magnetic sub-detector needs movement gate and merges indoor/semi-outdoor | Source α=18, τ=10 s, confidence τ/10 verified; source movement-gate implementation not established | No replacement run | Full method BLOCKED; magnetic-only concept DIAGNOSTIC_ONLY, no active selection |
| WP-13 | Same | DeepIOD | [Dastagir et al. 2024](https://doi.org/10.3390/s24165125), §4.5–.6 | Full lux/model prerequisites absent; 5 m GPS rule stated for Android | Reuse local parity/adaptation evidence; no trained source-equivalence claim | No replacement run | BLOCKED full iOS replacement; preserve Android advisory scope |
| WP-13 | Same | CAP-ALSTM / CIOD | [Bakirtzis et al. 2022](https://www.repository.cam.ac.uk/bitstreams/b524fd65-e551-466b-8811-2c5f2106ce19/download), §§III–IV | Original eight-channel 1 Hz/w=6 model differs from reduced-channel adaptation | Reuse matched CIOD/HAR-PMD/ADVIO diagnostics | No replacement run | BLOCKED original iOS replacement; lab adaptation DIAGNOSTIC_ONLY |
| WP-13 | Same | Bui GPS classifier | [Bui et al. 2020](https://doi.org/10.3390/app10020500), §§4.1.1, 5.3 | Requires nine sorted per-satellite strengths, not CLLocation uncertainty | New source/input screen; no compatible inference artifact established | NOT RUN | BLOCKED inputs/artifact; no accuracy-threshold substitution |
| WP-13 | Same | Kelishomi physical-activity RF/AdaBoost | [Kelishomi et al. 2019](https://doi.org/10.3390/s19030511), §§4–5 | Source 100 Hz acceleration/gyro axes, trained activity models; live gyro magnitude path differs | New screen: 20 Hz third-order Butterworth, N=3 median, 2 s/50% windows verified; trained artifact unestablished | NOT RUN | BLOCKED inputs/artifact/causal protocol; no retraining |
| WP-13 | Same | Iwata sparse-position RF | [Iwata et al. 2019](https://doi.org/10.1587/transfun.E102.A.860) | Position features plausible; exact procedure/causal clusters unverified | Publisher/abstract checked; full PDF redirects to subscription; no supplementary model | NOT RUN | BLOCKED source and artifact verification |
| WP-13 | Same | Zhu / Yoo transition frameworks | [Zhu 2019](https://doi.org/10.3390/s19040786), existing Yoo screen | Raw satellite features or surveyed maps/doorways absent | Reuse exact channel/clock/artifact screens and synthetic-only limits | No replacement run | Retain blockers; no fabricated doorway labels |
| WP-14 | Exclusive GNSS/step source ownership | Classifier-driven arbitration | Existing ownership and SC-A4 contracts | No newly verified eligible classifier | Locked dependency contracts pass | Reuse Round 1 integrated evidence | Not evaluated for authority; retain engineering |

The [machine-readable screen](group_c_candidate_screen_20261205.json) records equations, parameters, conditions, missing observations, source locators and artifact/license blockers. No candidate is rejected solely for lower F1. Paper access and licenses do not establish rights or fidelity of an absent trained executable. iPhone memory, battery and latency measurements are not claimed for a method that never passed source/input screening.

Historical source reconciliation remains explicit. The [DeepIOD reproduction report](DEEPIOD_METHOD_REPRODUCTION_REPORT.md) preserves its original results and wording; its local AMV weights (0.345367/0.320728/0.333905), reduced-channel networks and numerical parity are Aetron adaptation evidence. The original weighted-vote equation is §4.6 **Eq. 35**, and Android GPS accuracy is §4.5 **Eq. 34/Table 4**, not the historical report's Eq. 9/Eq. 8 attribution. No author-trained artifact equivalence is established by local PyTorch/Dart parity. Bui uses satellite signals rather than the current CLLocation accuracy tiers. Kelishomi uses acceleration/gyro, and does not supply Aetron's pressure emission. These literature citations do not validate the current fusion weights.

## WP-12, transitions and cross-group guards

Reuse the [Group A Round 2 decision](GROUP_A_TARGETED_IMPROVEMENT_ROUND2_20261205.md), [SC-A4](SC_A4_SHARED_MOTION_DEPENDENCY_20261205.md) and [Apple motion contract](WP12_PLATFORM_MOTION_CONTRACT_20261205.md). No new evidence changes StopFinder/STAGA/POSMIT/Biljecki eligibility. The stillness rule remains selected-interim: TP=163, FP=1,607, FN=18, TN=78,476, unknown positives=0, unknown negatives=730; precision 9.2090%, recall 90.0552%, F1 16.7094%, coverage 80,264/80,994. False stillness on moving labels remains substantial.

No eligible authored stop/resume or I/O boundaries satisfy the existing transition scorer's reference-support requirement. Transition latency, short-stop confirmation/resumption and physical doorway behavior remain **unavailable**, not zero latency. No new labels are inferred from GNSS loss, hints, phone handling or timestamps. The 88 SHL sessions stay in the GPS lane and have zero Auto-Pause entries; that is not proof of correct pause intent. Existing controlled capture-time/lifecycle replays verify their own scenarios. Delayed pedestrian batches never acquire a retrospective foreground stationary veto.

Apple motion remains limited to prospective contiguous foreground GNSS edges supported after both receipts. Group B steps/cadence/distance and Auto-Pause do not use it as a suppression authority. NOAA/USNO remains a verified astronomical calculation; civil twilight alone supplies no independent evidence that a user is inside or outside. GNSS-first ownership, exclusive fallback, Cycling exclusion and first-fix recovery suppression remain intact. No unverified classifier acquires canonical distance authority.

## Verification, termination and handoff

The corrected observation diagnostic passes all **14** guards and verifies exact agreement with all archived SHL measurement/state outputs and the published metrics. Independent read-only review recomputed the summary exactly, verified log hashes/counts and selection/source preservation, and returned **APPROVE** after both receipt findings were resolved. Protected contracts pass **43**, with one missing external solar-fixture skip; lifecycle/orchestration contracts pass **39**, with one optional CIOD original-data skip. A separate data-enabled solar invocation passes **11/11**, including all 240 NOAA cells and 24 USNO boundary labels, resolving the solar skip. The optional CIOD source-label integration check remains skipped; historical approved comparisons are reused. Fixture repositories log unimplemented remote-save/pending-sync methods; these are offline host checks and provide no hosted-backend evidence.

Retain `5ce3e84` and the original [1,752-session Round 1 Benchmark 1A receipt](benchmark_1a_group_a_round1_20261205.json). No affected **candidate** Benchmark 1A or full integrated Benchmark 1A is needed because the runtime configuration is unchanged. The observation rerun supplies attribution and guards, not a new scientific selection result. Source/hash/roster checks and the command evidence are in the aggregate receipt. Groups A/B selections, G08 FAIL and existing scientific limitations remain intact. Group C research terminates at the exact prerequisites above, rather than opening another indefinite round. **Proceed to Group D under the master plan.**

Benchmark 1B remains **SEALED**, zero protected payloads opened. Benchmark 2 remains **NOT TESTED**. This pass grants no final freeze, scientific acceptance, `main` merge or production deployment.

Reproduce with the repository Flutter/Dart/Deno toolchain and Python standard library, a clean detached `5ce3e84` checkout with dependencies resolved, and retained local Round 1 data. No new dependency is added:

```sh
python3 tooling/verification/integrated_benchmark/group_c_diagnosis.py prepare \
  /private/tmp/aetron-group-a-r1/full /private/tmp/aetron-group-c-trace
python3 tooling/verification/integrated_benchmark/group_c_diagnosis.py trace \
  /private/tmp/aetron-group-c-trace /private/tmp/aetron-group-a-r1-final
python3 tooling/verification/integrated_benchmark/group_c_diagnosis.py summarize \
  /private/tmp/aetron-group-a-r1/full /private/tmp/aetron-group-c-trace \
  /private/tmp/aetron-group-c-diagnosis.json
```
