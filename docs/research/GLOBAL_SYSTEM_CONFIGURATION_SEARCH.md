# Global system configuration search

Development starts at `f2db2a27c4b6933df24b97175075600168bd1669`. The existing 34 configurations and scoped comparisons are the starting evidence. Evaluation stays on exposed development cohorts. Record, persistence and the worker run under temporary instrumentation in detached worktrees. Reserved cohorts and independent validation are outside this checkpoint. [Initial study](SYSTEM_FACTORIAL_EXPERIMENT_RESULTS.md) · [Development and holdout gates](MASTER_RESEARCH_PLAN.md)

## Walking pedestrian cross

Freeze the full Forest Oak/Oxford × Renaudin/fallback × source/window cadence × GNSS-first/environment-first Cartesian product before inspecting the six missing configurations. The ten matching cells from the previous study can be reused on the 203 empirical tracks only if the exact archived input lines match the new input. Profile diagnostics from that study are outside this stage. The six new cells use the original 203-track Caramaschi stream without profile substitution. Complete-input and partial-input results are scored separately. Report all four main effects and all crossed contrasts on paired participant groups. Compare archived Timed Walk outcomes on matched tracks with the existing acquisition-window caveat. [Registered matrix and input digest](global_walking_closure_matrix.json) · [Source protocol](INTEGRATED_SYSTEM_BENCHMARK_PROTOCOL_20261203.md)

## Global screen registration

The [candidate registry](global_system_candidates.tsv) indexes current, executable, component-only and incompatible alternatives from the reachable algorithm history, work-package reports, published method reproductions, and stored benchmark evidence. The [compatibility matrix](global_system_compatibility_matrix.json) gives the ordered exclusion reasons, compatible counts and every scheduled configuration. It separates mathematical and execution dependencies from a dataset's empirical limitations.

The full technically compatible space is 69,120 Walking, 34,560 Running and 1,440 Cycling configurations. At several minutes for a complete multi-dataset Record evaluation this exceeds the available host budget. Freeze a control, each executable one-factor substitution, six baseline-anchored pairs and seeded greedy pair coverage for the remaining screen budget. The one-factor substitutions that require a different correction API are joint state/observation-model changes. Running pedestrian ownership, cadence and length axes are kept at the control on the empirical screen because the development Running recordings lack genuine native step input. The matrix still counts their technically possible combinations. Compare pair interactions only where all four cells exist on the same data. Screened-out configurations have no new scores.

The [input manifest](global_system_screen_input_manifest.json) freezes sensor-only input and separately hashed reference files. It contains only previously exposed data.

| Mode | Dataset support for the screen |
| --- | --- |
| Walking | Caramaschi seven complete-input and three partial tracks, one per participant within each tier where available. Ten TU Wien Walking phase-reference windows, four PedROAM traces as position stress evidence, three Hervanta 60-second tripod windows, six ULISS windows using the first previously registered gap setup with the GNSS retained, twelve ShakeUnlock stationary trials from six distinct people per posture, and twelve Oxford WPD validation paths with author-labelled steps. ULISS position is in a local foot frame, so the scoring endpoint is its 1 Hz foot-reference path length. |
| Running | Six entire SHL windows selected by shortest label-bearing support within each participant, plus the shortest available window regardless of labels within participant. Duplicate window choices collapse. Two shortest OxIOD IMU-only windows and the twelve paired ShakeUnlock sensor-only windows are availability and nuisance checks. The sensor driver receives no native Running step events or reference positions. |
| Cycling | The fourteen native and fourteen previously imposed TU Wien windows. Phase-only and phase-plus-code remain separate. Live position, speed and the final display reconstruction are distinct outputs. |

Use fixed outcome scales and equal dataset votes for development comparison, with participant/ride grouping where the reference provides it. Record unknown measurement support separately. A candidate with new custody failures or new false steps above the current stationary control is ineligible for promotion. Among the remaining screen Pareto candidates, take the control and at most one candidate per mode, ordered by worst relative measured endpoint degradation, then average relative measured loss, then configuration ID. Any shortlist comparison on a disjoint sample stays development. A missing definition of a required endpoint prevents a universal claim. Wheel-distance results compare to the matched archived Timed Walk outputs where the app outcome is available. Use the published aggregates and earlier scoped assays as separate evidence.

The compatibility matrix counts configurations that would require a new physical input source even when their software interfaces are valid. For each dataset report any blocked endpoint, plus the prior component evidence for relevant unintegrated cohorts. CiTIUS protected records are excluded from all data access. Candidate selection uses no independent validation data.

All six missing Walking combinations completed 203/203 terminal client and worker results apiece. Exact input-line comparison verified the ten reused cells. Across all 16 cells, Oak and GNSS-first remained on the Caramaschi front. Client MAE was 44.72 m for the current complete-input cohort and 45.82 m for Oxford plus environment preference. All eight Oxford cells introduced the same five extra worker distance rejections on the partial-input cohort. The participant-weighted Oxford × environment interaction was +0.033 m on complete inputs, with 95% group-bootstrap interval [−0.316, 0.505] m. Frequency dependence and direct length accuracy remain unavailable without measured height, provider support and step-length truth. [Complete results and all four-factor contrasts](global_walking_closure_aggregate.json) · [3,248 per-session rows](global_walking_closure_sessions.csv)

## Auxiliary step and cadence registration

Cross four Walking detector authorities with the two existing cadence choices on Oxford WPD, Cambridge, PedEval and all exposed ShakeUnlock standing/seated phone trials. Pass genuine cumulative hardware observations only where Oxford's archive column 7 supplies them. The independent label counter in column 6 supplies counts and trailing-six-second reference cadence only to the scorer. Cadence is sampled from the live Record state at each one-second turn, with unsupported output retained as unavailable. Compute cadence MAE and valid-output coverage per configuration on the same offered Oxford epochs. A conditional cadence MAE does not erase missed epochs. For native-only configurations, count accuracy is unavailable on the archives without a genuine hardware counter. Cambridge/PedEval prepared trace mappings are historical development artifacts with the restrictions in their source audit. ShakeUnlock provides no genuine locomotor steps. [Auxiliary registry and digests](global_system_aux_registration.json) · [Oxford, Cambridge and PedEval calibration/exposure records](P0_RESEARCH_REGISTRY_20261130.md)

## Executed global screen

| Mode | Theoretical | Runtime-compatible | Incompatible | Previously exercised¹ | Screened | Feasible level pairs covered² | Remaining¹ |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Walking | 33,592,320 | 69,120 | 33,523,200 | 16 | 36 | 519/585 | 69,073 |
| Running | 16,796,160 | 34,560 | 16,761,600 | 4 | 27 | 328/365 | 34,533 |
| Cycling | 138,240 | 1,440 | 136,800 | 20 | 28 | 251/281 | 1,401 |

¹ A configuration exercised on an earlier cohort does not receive a cross-dataset score from that run. These are distinct configurations from the initial study and Walking closure, with duplicates subtracted when counting the remaining space. ² Pair coverage is measured after fixing Running's unidentifiable pedestrian axes. Of the 34,560 compatible Running configurations, 33,120 vary a pedestrian choice that cannot be identified on the current empirical inputs. The remaining 1,440 are eligible for a partial search. Running accuracy of moving distance, position, speed, steps and cadence is unavailable throughout. Walking has no matched profile and independent step-length truth to isolate the Renaudin length term.

All 91 screen configurations completed on their registered inputs, totaling 3,376 recordings: 2,052 Walking, 540 Running and 784 Cycling. Eleven Walking cells failed at least one measurement-integrity guard. Nine configurations increased false steps in the stationary screen. The Walking detector results do not extrapolate to Running, where the native authority remained in force. Cycling reconstruction-disabled cells lost all display-point coverage at artificially withheld epochs. A null or lower-coverage endpoint cannot be read as zero error. [Per-configuration × cohort × metric matrix, guards, runtime witnesses and effects](global_system_cross_dataset_results.json) · [Per-recording scores](global_system_per_session.csv) · [Dataset scope and exclusions](global_system_dataset_coverage.tsv)

The preregistered promotion rule advances Walking **w10**, using accepted GNSS fixes for position output; Running **r01**, with legacy preprocessing and otherwise current ownership; and Cycling **c05**, using Cartesian CV with its native observation update. These comparisons changed specific outputs. On the Walking screen, w10 reduced phase-RTK position RMSE from 3.355 to 2.997 m and the PedROAM stress endpoint from 17.103 to 16.720 m. On the Cycling screen, c05 reduced native-support position RMSE from 5.959 to 4.942 m on phase-only and from 7.854 to 6.292 m on phase-plus-code. Those estimator substitutions did not change the registered distance or speed scalar on these inputs. The JSON retains every null and adverse result, cohort coverage and the eligible Pareto IDs.

## Registered expanded development comparison

Rerun each control with its promoted configuration on all available registered episodes. Include the previously exercised Cartesian CV plus monotone PCHIP configuration as a Cycling joint finalist since the same withheld-time display endpoint supports it. The Cycling inputs are unchanged and the matching control and CV/S2 receipts can be reused by exact hashes. Walking expands to 818 cases per configuration and Running to 675. The expansion reuses overlapping screen inputs and is still a development check. Select from these development models only after comparing matched outcomes, support, nuisance and saved-workout safeguards. Reserve the independent cohorts. [Registered configurations, input scope and SHA-256 digests](global_system_confirmation_registry.json)

## Step, cadence and IOD evidence outside the main screen

The Walking auxiliary cross completed all 6,392 Record saves and worker outputs. On Cambridge and PedEval, Oxford-based counters reduced terminal count error compared with Oak. On both ShakeUnlock postures the same Oxford choices caused approximately six times the total false steps and substantially more client–worker disagreements. No detector substitution advances on the strength of these lower count errors. The current detector also produced 1,961 false steps across 155 of 580 nuisance recordings, with 472/580 client–worker agreements. Native-only input support was missing on all ShakeUnlock, Cambridge and PedEval trials, so no false-step or labelled count error is claimed for those configurations.

| Walking detector and cadence | Oxford count MAE (steps) | Cambridge / PedEval count MAE | Oxford cadence MAE (steps/min) and coverage | ShakeUnlock false steps, standing / seated |
| --- | ---: | ---: | ---: | ---: |
| Forest Oak, source cadence | 24.00 | 18.45 / 77.40 | 19.58 at 100% | 975 / 986 |
| Forest Oak, count-window cadence | 24.00 | 18.45 / 77.40 | 88.56 at 100% | 975 / 986 |
| Oxford author branch, either cadence setting | 23.58 | 13.90 / 76.86 | 11.67 at 100% | 6,049 / 5,889 |
| Oxford streaming branch, either cadence setting | 23.67 | 13.27 / 72.43 | 11.61 at 100% | 6,156 / 5,971 |
| Native-only, either cadence setting | 170.25 | — / — | 10.86 at 52.81% | — / — |

Provider-owned cadence makes the window substitution a null in the Oxford and native projections. Twelve Oxford recordings contributed 2,335 eligible trailing-six-second epochs, from two people. Forest Oak's prior isolated nuisance thresholds and field gates cannot be replaced with these absolute Record timing/counts. The secondary cohorts are reported separately from Caramaschi. See the [configurations, custody and support](global_system_step_cadence_results.json) and [all per-recording results](global_system_step_cadence_sessions.csv).

The approved platform-profile IOD benchmark reran CIOD, HAR-PMD and ADVIO with the matched archived inputs. Results below concern environment classification on those input projections and are separate from SHL workout scores. Applying the approximate iOS light-free capture contract gives mixed results for CAP-ALSTM. In particular the comparison reverses when GPS and pressure are removed jointly from ADVIO. The projected sensor availability differs from deployed capture; those metrics do not establish a better Record configuration.

| Dataset/profile | Labelled epochs | Current Macro-F1 | CAP-ALSTM Macro-F1 | Scope |
| --- | ---: | ---: | ---: | --- |
| CIOD, light-free iOS | 201,731 | 76.36% | 75.56% | Matched exposed projection |
| HAR-PMD, light-free iOS | 31,250 | 48.46% | 36.71% | Matched exposed projection |
| ADVIO, iOS with GPS and pressure jointly withheld | 1,619 | 19.95% | 42.60% | Matched exposed projection |
| ADVIO, iOS full app | 1,619 | 85.79% | 42.60% | Different input support |

The four public IOD tests passed. The archived estimates, platform variants, sensor availability, actual input digests and cluster intervals appear in the [fresh repeat](global_system_iod_component_results.json) and the [original protocol](WP13_RESULTS_20261201.md). The available CiTIUS reference is the exposed historical step assay, scoring 52 annotated bouts with Forest Oak MAE 2.60 steps, SVM 4.64 and RF 4.67. The scoped source fetch returned empty directory listings and the archive requests returned HTTP 404, and the prepared file was absent. Its protected split was left unopened. [CiTIUS development evidence](v2_locomotion/walking_oak_results_20261202.json)

## Expanded development results and candidate freeze

All seven registered configuration evaluations completed. They supplied 3,070 paired-development rows with 3,070 Isar readbacks, including 56 Cycling rows reused by exact receipt. Each finalist used the same inputs as its control. Across the Walking closure, screen, auxiliary cross and finalist expansion, this study reports 16,086 observations, including 14,000 new Record replays and 2,086 verified reused observations. A recording replayed under multiple settings contributes one row per configuration. [Expanded configuration-by-dataset matrix](global_system_confirmation_results.json) · [Expanded per-session outcomes](global_system_confirmation_sessions.csv) · [Frozen candidate configurations and evidence hashes](global_system_development_selection.json)

| Mode | Endpoint and support | Current control | Development candidate | Decision |
| --- | --- | ---: | ---: | --- |
| Walking | TU Wien phase-only position RMSE, 1,535 epochs | 3.355 m | **2.997 m** | Freeze w10. Accepted fixes bypass the display estimator. |
| Walking | PedROAM position stress RMSE, 2,753 epochs | 17.103 m | **16.720 m** | One connected route group. |
| Walking | Caramaschi client MAE / MAPE, 146 complete-input tracks | 44.72 m / 12.69% | 44.72 m / 12.69% | Same saved distance. Both had 704/818 worker distance agreements within 1 mm across all Walking datasets. |
| Running | SHL still F1 / coverage, 88 windows | 17.20% / 99.10% | 17.03% / 99.62% for r01 | Retain r00. Legacy preprocessing increased still false positives from 1,562 to 1,581, with recall fixed at 90.61%. |
| Running | SHL indoor F1, 2,195 epochs | 0% | 0% for r01 | Both missed all 169 labelled indoor epochs. |
| Cycling | TU Wien phase-only / phase-plus-code live position RMSE, 793 / 2,113 epochs | 5.959 / 7.854 m | **4.942 / 6.292 m** | Freeze Cartesian CV with its own observation update and monotone PCHIP. |
| Cycling | Reconstruction RMSE at 8 / 20 withheld reference epochs | 3.562 / 5.655 m | 3.561 / **5.572 m** | Same reconstruction coverage, with complete client–worker agreement on all 28 windows. |
| Cycling | Native phase-only / phase-plus-code distance MAE | 2.47 / 24.48 m | 2.47 / 24.48 m | HUD speed MAE held at 0.122 / 0.501 m/s on the registered nominal chord-speed support. |

Running r01 also improved terminal moving F1 from 99.38% to 99.59% and reduced the unknown active-time fraction. Its loss of still precision over the full exposed SHL roster reverses the slight screen gain, so the freeze keeps the current preprocessing. There were no Auto-Pause entries on SHL and no qualifying boundary windows under the registered 10-second before / 30-second after rule. Transition delay and physical Auto-Pause accuracy are **—**. OxIOD supplied seven IMU-only workouts with no GPS-position truth join and 100% unknown active state. Genuine native steps, cadence, step-adjusted arbitration and moving distance, speed and position accuracy remain **—** for Running. The full Moving F1 is mostly driven by locomotion intervals and does not establish reliable stop recognition.

The phase-only estimator benefit for Cycling has two independent ride groups. The phase-plus-code estimates have four groups and a noisier reference. Host replay/save timing rose from 123 to 162 ms at the phase-only median and from 69 to 88 ms in phase-plus-code for the CV+PCHIP arm. Walking complete-input host medians were 198 and 187 ms. These instrumented runs share the local host and include replay plus Isar save. They do not establish phone processing latency, energy or the isolated cost of PCHIP. Timing and guard outcomes remain available per cell and recording for a dedicated budget check.

## Main effects, interactions and Pareto fronts

The screen's anchored effects compare one setting at the control context, with correction and estimator treated jointly when their interfaces require it. Planned interaction estimates are the difference of paired differences. The Walking closure instead averages each contrast across the other crossed levels. The scorer uses the same valid reference epochs within each comparison, aggregates within physical participant or route groups, and reports seeded 95% cluster intervals only where at least five groups are represented. A single PedROAM group, two phase-only Cycling rides and three SHL participant groups cannot support those intervals in this protocol.

| Paired contrast | Outcome | Effect | Group uncertainty |
| --- | --- | ---: | --- |
| Walking, raw accepted-fix display vs Heading AEKF | TU Wien position MSE | −2.291 m² | Five groups, 95% [−3.962, −0.825] m² |
| Walking, legacy P01 × Oxford | Complete-input wheel absolute error, screen | 0.000 m | Seven groups, 95% [0, 0] m |
| Walking, Oxford × environment preference | Complete-input wheel absolute error, full cross | +0.033 m | Fourteen groups, 95% [−0.316, 0.505] m |
| Running, IMM × MagIO | SHL still / indoor F1, screen | 0.000 / 0.000 | Three groups / one group, interval — |
| Cycling, legacy preprocessing × Cartesian CV | Live position MSE, phase-only / phase-plus-code | +3.254 / +16.552 m² | Two / four groups, interval — |
| Cycling, adaptive quality × P02 adaptations off | Live position MSE, phase-only / phase-plus-code | +2.887 / −56.964 m² | Two / four groups, interval — |
| Cycling, state estimator × reconstruction | Saved display and distance, prior complete crossed block | 0 at reported precision | Separate live and saved routing paths |

The position effects and correction interaction show why single-component rankings do not transfer reliably. On the phase-plus-code screen, plain CV and IGG-III had equal scores, while the IAE-only variant degraded live position. Bypassing reconstruction loses withheld display coverage. Following guard exclusions, the screen accuracy-and-coverage fronts are Walking **w01, w02, w10, w20, w24, w28**, Running **r01, r02, r16, r19, r20, r21, r22, r24**, and Cycling **c05, c06, c09, c10, c14, c18, c21, c25, c27**. The expanded fronts are **w10**, **r00 / r01**, and **c-confirm-pchip**. Pareto attributes and all comparisons are in the JSON. These fronts cover the measured candidates and supported objectives. Runtime timing is reported separately because these runs did not hold host load or deployment hardware constant. [Earlier Cycling state × route block](SYSTEM_FACTORIAL_EXPERIMENT_RESULTS.md#cycling)

## Scientific comparisons and remaining limitations

| Comparator | Published or reproduced outcome | Interpretation for the frozen candidates |
| --- | --- | --- |
| Archived Timed Walk | 36.94 m MAE and 10.80% MAPE on 131 tracks | w10 reproduces control's 47.20 m / 13.88% on the same tracks and wheel totals. The archive's acquisition window and signal gate differ. |
| Offline Caramaschi QSS | 10.37% MAPE on 198 GNSS tracks | External aggregate, with different filtering and support. |
| Magsi–Díez KF / batch FGO | 9.77 / 9.34 m mean horizontal position error in Running | External. The phone/RTK source is available by author request and the paper's mean error is a different statistic from RMSE. |
| TU Wien raw phone replay | 3.70 / 5.14 m live-position RMSE on corresponding native phase-only / phase-plus-code support | Same-data reproduced diagnostic. CV+PCHIP improves the current engine but the raw comparator has lower error. |
| Oxford WPD, Cambridge and PedEval | Author counts or archive-derived annotations | The auxiliary Record projection uses the indicated archive rosters. Different published subsets, acquisition conditions and Oxford's two-person cadence coverage limit transfer. |
| SHL locomotion recognition | Author transportation and locomotion classification | External task. Eight-class activity recognition does not provide a matched stationary, Auto-Pause or IOD score. |

[Caramaschi data and wheel protocol](https://datadryad.org/dataset/doi:10.5061/dryad.n2z34tn5q) · [Walking comparator audit](INTEGRATED_SYSTEM_BENCHMARK_20261203.md#archived-timed-walk-comparison) · [Magsi–Díez methods and tables](https://www.mdpi.com/1424-8220/26/2/431) · [Cycling raw comparison](INTEGRATED_CYCLING_BENCHMARK_20261203.md) · [SHL protocol audit](INTEGRATED_RUNNING_BENCHMARK_20261203.md)

ULISS uses short foot-reference lengths, including near-zero totals that make MAPE large. Keep the six individual errors and MAE as scoped evidence. Independent step length, step-owned timing during realistic Running GNSS gaps, true exercise stop/resume, physical device timing and the unavailable CiTIUS Record inputs remain open. Comparator-only methods in the registry stay outside the configuration product and point to their prior results and incompatible measurement contracts. The authoritative matrix enumerates the compatible runtime levels and exclusion classes. The search sampled the registered product and leaves every unscreened combination without a score. Independent validation is blocked by the empty approved holdout membership and outstanding G04 protocol/margin approval. This candidate freeze concerns development only. [Coverage ledger](global_system_dataset_coverage.tsv) · [Holdout status](RESEARCH_EXECUTION_STATUS.md) · [Replay commands](../../tooling/verification/integrated_benchmark/README.md#global-development-search)

The Flutter regression suite passed 1,001 tests with six skipped. The optional public IOD repeat passed four tests. Flutter analysis reported no issues, the Deno suite passed 148 tests, and the Python benchmark suite passed 20. The application and worker source trees match the starting checkpoint.
