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
