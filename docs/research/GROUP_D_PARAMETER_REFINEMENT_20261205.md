# Group D under updated refinement requirements — 2026-12-05

**Decision: retain selected executable `5ce3e84`.** The new owner instruction permits controlled Aetron adaptation. We applied it to a real WP-16 opportunity, reproduced a component gain and then rejected integration because a dependency check admitted false spike-tail distance. WP-15 still lacks source descriptor/age context; permission to tune does not create those observations. Earlier [bounded Group D history](GROUP_D_TARGETED_IMPROVEMENT_20261205.md) and its receipts remain unchanged.

## Protocol, source and scope

The [preregistered UR-D-C1 protocol](group_d_refinement_protocol_20261205.json) was published at `5cc5c25` before scoring. The baseline is the unchanged `5ce3e84` worker. Only Cycling `minPaceSecPerKm` varies:180(current),50(source-cap reciprocal),0(sensitivity ablation). Existing20m/s cap, other speeds, gaps, accuracy, min-edge, source ownership and all A–C functions are fixed. The range is a mechanistic three-arm comparison, not an error-target search.

The original [Bergman–Oksanen §2.1](https://onlinelibrary.wiley.com/doi/10.1111/tgis.12192) uses a20m/s consecutive-point screen for Cycling routing data, with additional high-speed-track exclusions. `1000/20=50s/km` is algebraic. Applying it to an aggregate segment is an **Aetron adaptation**, not exact reproduction or a universal workout-validity criterion. No Cycling-specific value is transferred to Walking/Running.

The28 fixed Cycling views share only four physical route groups. All phones, phase/phase-code and native/masked views for one group stay together:04/06 selection(16views),05/07 development validation(12views). These are previously exposed development data. Reference route totals and all original sensor/claim hashes are fixed. Rejected/zero raw outputs remain in the error denominator. No new interpolation, labels, reference-based input filling or protected payloads are introduced.

## Component and sensitivity results

| Subset | Arm | Views /physical groups | Raw-audit MAE(m) | Signed bias(m) | Max absolute error(m) | Changed views |
|---|---|---:|---:|---:|---:|---:|
| Development selection |180 baseline |16 /2 |25.482759 |−25.482759 |58.947112 |0 |
| Development selection |50 reciprocal |16 /2 |22.232759 |−22.232759 |58.947112 |4 |
| Development selection |0 sensitivity |16 /2 |22.232759 |−22.232759 |58.947112 |4 |
| Development validation |180 baseline |12 /2 |35.723174 |−35.723174 |51.147966 |0 |
| Development validation |50 reciprocal |12 /2 |35.723174 |−35.723174 |51.147966 |0 |
| Development validation |0 sensitivity |12 /2 |35.723174 |−35.723174 |51.147966 |0 |

The selection views restore52m in aggregate; they are correlated representations, not four independent rides. Validation shows no observed regression or replicated benefit.50 and0 are identical as predicted from the retained max-leg-speed bound; their equality is not independent scientific confirmation. All seven predefined numerical/control checks pass, including30km/h correction, above-cap rejection, stationary/slow/gap controls, unchanged W/R controls and canonical scalar parity across3×1752 worker evaluations.

## Dependency failure and retained unsuccessful experiment

The isolated trial was applied to product code and regression tests, without committing or deploying the product change. New expected30km/h behavior gives a useful RED control: one above-cap test passes and two target cases fail on the unchanged baseline. After the reciprocal rule, the full backend suite has159PASS/3FAIL. Two failures retain obsolete30km/h suspicious assumptions; the third exposes a real dependency risk:

| Raw synthetic timestamp(s),north(m) | Unchanged180s/km | Reciprocal50s/km /disabled0 |
|---|---:|---:|
| `(0,0),(1,4),(2,80),(7,8)` |4m |76m |

The outer before-to-after span exceeds the existing5s spike-screen support, so it retains the80m point. The incoming76m/s leg is dropped, while the outgoing72m over5s tail passes the existing raw hard-speed screen. Relaxing aggregate pace exposes that unsupported tail. This is a synthetic dependency witness, not a calibrated false-acceptance rate. It is preserved separately as **post-hoc integration validation**, not retroactively inserted into the preregistered parameter search. No further threshold rescue or broader A–C admission experiment is attempted.

The [exact failed patch](group_d_reciprocal_candidate_20261205.patch) and source baseline allow the159/3 result to be reproduced in an isolated checkout. The [runner](../../tooling/verification/integrated_benchmark/group_d_parameter_refinement.py) reconstructs original literal180/50/0 arms directly from the pinned baseline and reproduces both the numerical result and the4→76m dependency failure. The trial was rolled back only in the two root-owned product/test files; selected product trees match `5ce3e84` again. Retained backend passes161/161. All failures remain in the new machine receipt. The initial test filter matched zero cases and was corrected before claiming RED evidence.

## Integrated evidence, traceability and remaining limitations

All1752 original client claims are evaluated against all three worker arms with identical PostgreSQL-key projection. Distance(within1mm),stored duration,moving time,steps and kcal agree with unchanged baseline and Round1 on every record. This is **worker-only affected integration**, reusing original Isar readback/client outputs; it is not a new full Record benchmark, source-to-Dart proof, original-paper reproduction, independent evaluation or physical test. Because no runtime change is retained, the original Round1 full integrated Benchmark1A remains applicable and no redundant full replay is run.

WP-15 retains gross MET arithmetic, owner-mass snapshot, six exact Running ranges and honest unavailable/rounded-zero semantics. Walking/Cycling/unmatched Running mappings are still interim: no numeric fit can identify unrecorded surface,grade,equipment,assistance,drafting,gait or source-population applicability. Existing mass/time/context missingness and unavailable energy are not measured zero physiology. Calorimetry remains unavailable.

Findings16.04/.05 retain gap,accuracy,min-edge,pace and validity-calibration limits. A controlled numerical gain is insufficient when dependency behavior is adverse. The next justified opportunity would require a compatible source/support method for the spike-gap interaction and matching validation, not continuation of an unrestricted search. [Parameter history and A/B/C gates](ALGORITHM_PARAMETER_REFINEMENT_REGISTER.md) · [All-WP code matrix](ALGORITHM_CODE_TRACEABILITY_MATRIX.md) · [Implementation flow](CORE_ENGINE_IMPLEMENTATION_FLOW.md) · [Literature comparisons](ALGORITHM_SELECTION_COMPARISON.md)

Benchmark1B remains **SEALED**, with zero protected payloads opened. Benchmark2 remains **NOT TESTED**. No final freeze, main merge or production deployment is authorized.
