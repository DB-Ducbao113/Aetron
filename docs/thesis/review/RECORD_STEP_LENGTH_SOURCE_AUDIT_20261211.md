# Aetron Record step-length and distance provenance — source audit

**Date:** 2026-12-11  
**Baseline:** `research/final-refinement` at `cf1d73179dfa9df2054e4762beb297c45809e009`  
**Scope:** selected production Record path, model attribution, fallback precedence, and thesis claims.  
**Method:** inspected call sites, Git history, original publication metadata, source contracts, and host regression tests. This is **not** a physical-device accuracy evaluation.

## Verified active paths

| Mode | Eligible fallback calculation | Required evidence | Actual attribution |
| --- | --- | --- | --- |
| Walking | `L = 0.415 H` for profile `male`, or `0.413 H` for profile `female` | Positive finite profile height `H` in metres, recognized category, eligible native step observations | Pratama et al. (2012), population estimate; not a personal measurement |
| Running | `L = H (0.3210564550962659 f + 0.7252540911327735) - 1.680950042382748` | Finite profile height 162.7–187.2 cm, native cadence 143–223 steps/min (`f = cadence/60` in Hz), valid step observations | **Aetron-fitted** RBDS coefficients in the *form* of Renaudin et al. (2012), using Fukuchi et al. (2017) treadmill data; **not** original Renaudin coefficients |
| Running with valid personal calibration | `L = calibrated metres/native step` | Matching Android native-counter source and calibration profile for person/device/placement/gait | Personal calibration, **not** the RBDS model |
| iOS native distance | Accepted CMPedometer interval metres, without multiplying by model step length | Valid native distance span/capture and exclusive `step_fallback` ownership | Native Core Motion estimate; **not** Pratama or Renaudin |
| Cycling | No pedestrian step-length model | GPS distance support or unavailable | No step-length attribution |

Trace from active runtime:

1. `record_screen.dart:158–181` obtains the user's saved profile and calls `setUserProfile`; `record_providers.dart:565–573` forwards height/category to `RecordAthleteProfile`. Profile values are **user-provided**, not independently verified body measurements.
2. `record_athlete_profile.dart:43–64` selects **Pratama** for Walking; for Running it selects an eligible calibrated step length first and otherwise `ResearchRunningStepLength.estimateMeters`. All other activities return unavailable. `record_providers.dart:436–459` permits personal calibration only for an eligible Android source and matching calibration profile.
3. `research_walking_step_length.dart:9–16` implements the two fixed height ratios and returns `null` for unsupported category/height. The separate `estimateMeters` function in that same file is an older SLEDataset2 research fit; the selected production `RecordAthleteProfile` **does not call it**.
4. `research_running_step_length.dart:14–35` contains the Aetron-specific coefficients and observed input-domain guards; unsupported inputs return `null`.
5. `workout_motion_accounting.dart:191–259` gates accepted distance by lane, activity, native source, capture time, counter continuity, pause state, and evidence. For iOS, a valid native distance delta is chosen **before** `stepDelta × metresPerStep`. Without either eligible source of metres, the interval is not credited as distance.
6. `record_motion_feature.dart:424–470` invokes the authority only for eligible pedestrian fallback, then applies distance through the canonical ledger. `record_motion_feature.dart:550–594` records each positive distance source, distinguishing iOS-native, Pratama, personal Running calibration, and RBDS Running estimate. `workout_session_finalizer.dart:113–150,240–267` saves the live canonical distance and passes the source totals to `WorkoutRouteAuditBuilder`.

The code supports the distinction **Walking = Pratama** and **Running = Aetron's Renaudin-form RBDS fit unless valid personal calibration or native iOS distance has precedence**. Neither estimator owns the full activity's distance unconditionally: valid GPS intervals can own distance, and unavailable evidence can produce no estimate.

## Git and attribution discrepancies

- Commit `ab2d7c30` (2026-12-05 22:02:01 +07:00), `feat(tracking): complete selected activity engine and scoped dataset adapters`, added `pratamaMeters` and routed Walking Record through it. The repository baseline retains both algorithms in distinct roles.
- **Confirmed defect 1:** `research_walking_step_length.dart` introduced itself only as Renaudin, despite its active Pratama method. **Corrected:** concise header distinguishes active Record Pratama from retained research-only Renaudin-form fit; no estimator was removed.
- **Confirmed defect 2:** `workout_route_audit_builder.dart` inferred a Renaudin label for every non-Running activity whenever `adaptiveStepCount > 0`. This could falsely label Pratama Walking or native iOS intervals. **Corrected:** `step_length_model` derives only from positive, explicit `step_distance_sources_m` model evidence. `adaptive_step_count` remains independent. Pratama source reports `pratama2012_height_ratio`; RBDS Running retains the existing `renaudin2012_rbds_fit` compatibility value; personal calibration is labeled separately. Native-only/unknown/Cycling/multiple distinct models omit the **singular** label rather than assert a model not uniquely evidenced. Mixed native+one model keeps the model label and preserves source-level metre totals.
- **Confirmed thesis precision issue:** `docs/thesis/chapters/ch3_system_design.tex` previously called the profile height a “measured height” and did not explicitly limit the Renaudin-form paragraph to Running. **Corrected:** the text specifies user-profile height, Walking coefficient category, iOS precedence, and Running scope.
- `RecordAthleteProfile.calorieProfile()` may use `170 cm` and `male` as **calorie-profile defaults** (`record_athlete_profile.dart:66–75`); these values are **not** fed into `pedestrianStepMetres` as fallback height/category. Do not generalize the thesis claim beyond step-distance estimation.
- Already archived workouts containing old `step_length_model` values are **not retroactively relabeled** by this source change. The new metadata rule applies to newly finalized sessions.

## Regression evidence

| Check | Result | Coverage |
| --- | --- | --- |
| Focused Flutter tests | PASS — 21 tests | Profile model selection, Running formula, Walking attribution, iOS precedence, canonical distance accounting |
| Record/causal/system Flutter tests | PASS (host/synthetic) | Record motion, source switching, saved scientific result; no phone hardware |
| Combined seven-file Flutter suite | **PASS — 107/107 tests, 0 error events, exit 0** | Fresh run after final source changes; includes all focused and Record/causal/system tests above |
| Targeted Dart analyzer | **PASS — No issues found** | Five edited Dart sources/tests, including null-aware model metadata |
| `dart format --set-exit-if-changed` | **PASS — 0 changed** | All five edited Dart source/test files |
| `git diff --check` | **PASS — exit 0** | No unintended whitespace changes |

Key tests: `test/record_step_length_provenance_test.dart`, `test/research_walking_step_length_test.dart`, `test/research_running_step_length_test.dart`, `test/adaptive_distance_accounting_test.dart`, `test/motion_gate_record_integration_test.dart`, `test/wp12_record_causal_replay_test.dart`, and `test/scientific_result_integration_test.dart`.

## Limits of the evidence

- Unit and replay tests verify **code behavior and provenance**, not outdoor/indoor distance accuracy, portability across body types, or native Core Motion/Android callback timing on physical phones.
- The RBDS fit is developed on treadmill measurements from **28 participants**; transporting its cadence-length relation to arbitrary phone placements, terrain and pace needs an independent field protocol. The Renaudin paper originally addressed handheld-sensor walking and extracted gait frequency from inertial measurements, not Aetron's exact phone-native cadence path.
- Pratama's fixed ratios are published population heuristics; they are not evidence that each user's actual step length equals `0.415H` or `0.413H`. Missing profile values are not evidence of zero distance.
- Static code inspection cannot prove the truth of a user-entered height or category. This should not be described as a physically measured anthropometric value in the thesis.
- The retained research/benchmark `ResearchWalkingStepLength.estimateMeters` and `ResearchStepLengthFallback` are separate from the selected production Record call path. Their continued presence is **not** evidence of live use.

## Source references

- Pratama, Widyawan & Hidayat (2012), *Smartphone-based Pedestrian Dead Reckoning as an Indoor Positioning System*, DOI: https://doi.org/10.1109/ICSEngT.2012.6339316.
- Renaudin, Susi & Lachapelle (2012), *Step Length Estimation Using Handheld Inertial Sensors*, Eq. (8), DOI: https://doi.org/10.3390/s120708507.
- Fukuchi, Fukuchi & Duarte (2017), *A Public Dataset of Running Biomechanics and the Effects of Running Speed on Lower Extremity Kinematics and Kinetics*, DOI: https://doi.org/10.7717/peerj.3298.

**Decision:** Retain the selected algorithms and distance-authority policy unchanged. Correct only misattribution, explanatory comments, thesis scope and regression coverage. No benchmark score or field accuracy claim is inferred from these changes.
