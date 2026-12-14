# Selected configuration and parameter provenance

The selected method table is [FINAL_SELECTED_ALGORITHMS.md](FINAL_SELECTED_ALGORITHMS.md). The final configuration freezes after bounded formative development and before the final System Benchmark. [Current structured registry](FINAL_CONFIGURATION_REGISTRY_20261206.json) assigns each parameter a Published, Engineering adaptation, Development-calibrated, Inherited application constraint, or Unsupported/pending physical calibration category.

| Parameter | Value / units | Provenance |
|---|---|---|
| Walking state / observation | [position m, velocity m/s], A=[[1,dt],[0,1]], H=[1,0] | Caramaschi §3.3; independent longitude/latitude axes expressed in local metres to keep Q/R units consistent |
| Walking Q | [[36,12],[12,4]] per 1Hz update | Published std_pos6m/std_speed2m/s, Eq.8 |
| Walking R | reported accuracy_m² | Published confidence-interval definition; selected path bypasses historical covariance inflation |
| Walking P0 / v0 | diag(first-used accuracy²,4), 0m/s | Aetron initialization; original full convention unavailable |
| Walking sampling | causal current observation after >=1s accumulated observed time, actual dt | Aetron real-time adaptation of published 1Hz processing; no future interpolation, no filler observations |
| Coordinate projection | local east/north, radius6378137m; longitude wrap | Engineering unit adapter; pole reanchor at origin latitude magnitude >=89.999 degrees; not a geodesic claim |
| Running structure | two cascaded second-order Butterworth IIR biquads | Published second-order cascade structure; coefficients are Aetron adaptation because original sets are unavailable |
| Running cutoff | min(0.1,0.4/dt)Hz | Aetron explicit 10s smoothing period for 1Hz trend observations; cap below Nyquist on irregular samples. No development score fit or paper attribution for this number. |
| Running pace reset | abs(new-previous observed speed)>=3/3.6m/s | Published3km/h trigger adapted to available speed; unavailable accelerometer/satellite switching is not simulated |
| Running distance | filtered speed_mps × actual interval seconds | Aetron causal backward rectangle; seed/missing/rejected/pause spans reanchor; route remains independent |
| Cycling quality | speed>25m/s, accuracy>50m rejected | Lißner & Huber causal subset; inherited independent validation also applies |
| Haversine radius | 6378137m | Existing verified Geolocator/worker parity convention |
| Walking population stride | male0.415H; female0.413H; H metres | Owner-approved Pratama Eq.3; missing measurements unavailable |
| Running fallback stride | H(0.3210564550962659×cadence/60+0.7252540911327735)−1.680950042382748m | Existing Aetron RBDS development fit, not original Renaudin coefficients. H=height metres162.7–187.2cm; actual native cadence143–223spm. Optional Android measured metres/native increments supersede default only on matching platform/profile; missing supported inputs unavailable. |
| Environment daylight | 2000lux + independent corroboration | IODetector source threshold adapted to multi-cue authorization |
| Default temporal environment | N=10 real1Hz epoch means, sample varianceV=5.586760182306787µT², GPS accuracyG=10m, fix freshness5s | Bounded exposed ADVIO development fit; [receipt](adaptive_temporal_default_development_20261205.json), optional device refinement. Unknown/conflicting evidence remains Uncertain. |
| Source arbitration | GPS freshness5s; two new admitted recovery captures after support loss; Indoor uses existing first-fix gates18m Walking/16m Running instead of route gates50m/42m | Engineering continuity/hysteresis, not scientific constants or benchmark-tuned parameters. Running also needs nonnegative observed GNSS speed. Cycling bypasses pedestrian arbitration. |

The corrected benchmark freezes the reusable default rules and supported fallback models as well as absence of optional personal profiles. Missing calibration remains an explicit configuration state; it does not gate unrelated components. New physical calibration later requires a new configuration receipt and separate evaluation sessions.

Authoritative interpretation: [consolidated report, section 6](AETRON_FINAL_RESEARCH_REPORT.md#6-scientific-equations-and-parameter-provenance). The native-count denominator is implemented in both the guarded calibrator and packet diagnostics. Manual/video references remain separate count-validation evidence; no Running profile is installed.

**Completed corrected evaluation — 2026-12-06:** [paired report](ADAPTIVE_CORRECTED_SYSTEM_BENCHMARK_20261206.md), [complete summary](adaptive_corrected_system_benchmark_20261206.json) and [seals/build identity](adaptive_corrected_paired_receipt_20261206.json) evaluate the unchanged frozen runtime9c7800d2. [Continuation software checks](adaptive_correction_closure_verification_20261206.json) include the actual default-classifier Record path. Unsupported fallback/native-device/physical-transition accuracy remains explicit; physical Field Evaluation is NOT_TESTED.


## Quality-aware continuation — 6 December 2026

Runtime `3cbc33331e02c2c84625c2c75f2353250857e62f` adds two reviewed admission
refinements without changing selected algorithm families. The inherited80m/s
hard-speed guard now applies before seeding; UI locks use tracker admission and
hard-invalid speed/accuracy cannot mutate the stateful preprocessor. H1 allows
Walking reversals >120degrees over <20m only when displacement>2×current reported
horizontal accuracy. The ratio is an engineering uncertainty heuristic, not a
published coefficient or guaranteed statistical confidence. H2 removal of the
heading rule was rejected for validation/stationary regressions.

The [current freeze](FINAL_ENGINE_FREEZE.json) and [structured parameter registry](FINAL_CONFIGURATION_REGISTRY_20261206.json)
preserve all prior Kalman/IIR/Cycling/stride/environment defaults. The latter
also records inherited Record kinematic limits, which the public domain bridge
does not execute. [Baseline freeze](DEVELOPMENT_BASELINE_ENGINE_FREEZE_20261206.json)
retains9c7800d2. See [bounded log](ITERATIVE_REFINEMENT_LOG_20261206.md).
Under owner§21, families are conditionally locked; replacement requires an
intrinsic justified requirement failure after refinement and explicit owner
approval. No such replacement is supported by the present evidence.

## 7 December 2026 — QA-001 motion-screening provenance, no parameter promotion

The **selected runtime continues to use Native Pedometer as step authority**; no experimental gyro, accelerometer or combined IMU rejection gate is active or accepted. The fixed QA experiment constants of **2.5-second windows, 1.25-second hop, 6.25-second persistence, 7.5 rad/s RMS and 0.35 coupling** remain **experimental, uncalibrated candidate values**, not published native accuracy results or locked shipping parameters. The independent raw-data component screen compared **24 predeclared arms** on ShakeUnlock/HAPT, with only **146/580 eligible shake traces**, source placement mismatch and no synchronized OS step packets, true per-footfall labels or shake→Walking/Running native transitions. Its exploratory code-selected `ACC_6_2500` descriptor is **not** a new AETRON selected method; the independent review flagged ambiguous preregistration tie-breaks and locomotion exclusions. See `../qa/pre_field_20261206/QA001_GROUPED_IMU_COMPONENT_RESULTS_20261207.md`.

The required motion parameter gate is still **PENDING PHYSICAL FORMATIVE CALIBRATION AND INDEPENDENT RUNTIME REVIEW**. A bounded development and clock-contract procedure, rejection/uncertainty policy, true-footfall/independent distance references and same-phone shake/gait transitions are specified in `../qa/pre_field_20261206/QA001_PERSISTENT_MOTION_FORMATIVE_PLAN_20261207.md` and `../qa/pre_field_20261206/QA001_PHYSICAL_FORMATIVE_PILOT_PROTOCOL_20261207.md`. The WP12 native-Record candidate still fails on a 2.5s interval after earlier shaking (`expected0`, actual5), so **no threshold can be installed on the basis of the component screening**. Historical selected GPS, IIR, stride and environment parameters and the existing structured configuration freeze remain unchanged. Physical false steps/minute, genuine error/retention, unknown coverage and recovery latency are NOT_MEASURED.
