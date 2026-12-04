# Final selected algorithms on the `ekf` branch

This page records the frozen defaults on `ekf`. On the separate provenance-remediation branch, the Cycling finalizer now uses Fritsch–Carlson S2. [Branch implementation and validation](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md#kiểm-chứng-triển-khai-0602)

These adopted defaults are the controls for the subsequent exhaustive search. Its [execution checkpoint](EXHAUSTIVE_CONFIGURATION_RESULTS.md) preserves this build and report while new selection is unresolved.

Record selects the activity's live GNSS display estimator at session start. The finalizer selects the offline display interpolator using the same activity. The [frozen development manifest](global_system_development_selection.json) supplies the selected settings. This adoption applies to the research integration branch.

| Activity | Live GNSS display | Offline display reconstruction | Step and distance ownership |
| --- | --- | --- | --- |
| Walking | Accepted GNSS coordinates with a stationary marker hold | Fritsch–Carlson S2 monotone cubic | GNSS-first accepted edges. The causal Forest Oak adapter with operating-system counter fallback supplies authorized steps. The step-length fallback uses the form of Renaudin Eq. (8) with Aetron's Walking fit and imputation. |
| Running | Four-state heading adaptive extended Kalman filter with Joseph covariance and Piché-style normalized innovation monitoring | Fritsch–Carlson S2 monotone cubic | GNSS-first accepted edges. The OS counter owns authorized steps. The Running step-length fallback applies Aetron's treadmill-based fit of Renaudin Eq. (8). The 50 Hz Xu adaptation, including the noise-contrast rule, is observational. |
| Cycling | Four-state Cartesian constant-velocity Kalman filter with Joseph covariance and a position-only observation. Velocity is a latent state | Monotone piecewise cubic Hermite interpolation with kinematic bounds | GNSS-only accepted edges. Pedestrian step counts and distance do not enter Cycling metrics. |

All three activities share kinematic GNSS admission and the existing GPS stationary evidence, source timers, indoor/outdoor advisory classifier and Auto-Pause policy. Walking and Cycling bypass the heading-specific innovation correction for display. The stationary distance rules still use the same accepted-fix evidence as Running. A gap or explicit route break reanchors each display estimator. A new workout receives fresh filter state.

Record derives saved distance from accepted edges and authorized fallback, and it keeps elapsed and moving time, coverage, provenance and raw observation storage under the existing contract. The finalizer's interpolated coordinates are display-only. The persisted scientific audit identifies the live estimator and the interpolation method when reconstruction contributes geometry. The worker continues to apply the existing recorded-distance and coverage validation rules to the canonical client and raw observations. The historical heading-filter and interpolation compile-time switches and explicit finalizer override remain available for diagnostic callers. The selected app uses the mode defaults.

The evidence used to choose these algorithms remains development evidence. Walking's stationary nuisance failure, unsupported Running accuracy, independent validation and the physical-device release gates remain open. See the [development results](GLOBAL_SYSTEM_CONFIGURATION_SEARCH.md) and [release gates](RESEARCH_EXECUTION_STATUS.md).

## Scientific attribution

The live research choices and the historical evaluation arms use different inputs and parameters. Piché §2.2 Eq. (7) gives the NIS statistic for a specified observation model. The Running decision bands, turn-driven process noise, measurement inflation, deadband and consecutive rejection recovery are Aetron policies with open provenance. Cycling kinematic Hermite adds Aetron slope bounds. Renaudin §5.1 Fig. 8 reports the original Walking fit protocol. The published text does not supply the universal coefficients used in Aetron, and the Aetron Running fit is from a different activity and protocol. [Piché](https://doi.org/10.1002/acs.2571) · [Renaudin](https://doi.org/10.3390/s120708507) · [Remediation evidence](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md)

| Recorded arm | Attribution and authority |
| --- | --- |
| Legacy GpsDbscanService and experimental MobileGvioQualityGate | Aetron's sequential-centroid dwell and shifted-Cauchy quality comparators, respectively. T-DBSCAN uses temporal continuity and density. Mobile-GVIO is a multimodal visual–inertial/GNSS method. |
| Walking and Cycling P02 sets, IAE, IGG-III, fixed α and iteration v4 | Alternative or historical settings. Current modes bypass those parameter sets. IAE and IGG-III labels distinguish Aetron comparator branches from the navigation source implementations. |
| Streaming Xu and StepMotionGate | Xu supplies a peak and adaptive-window reference. Aetron's fixed 50 Hz adapter, warmup and noise-contrast rule run only as observation for Running. StepMotionGate is an Aetron test/benchmark comparator. |
| Legacy stride and energy | Aetron height-based or fixed-length fallbacks and the generic 0.95 energy multiplier belong to historical or noncanonical paths. Current W/R fit and missing-input imputation are tracked separately. |
| Stop alternatives | Standalone Zheng-family stay comparisons and the fixed Aetron IMM experiment take no part in Record's live evidence ownership. Zheng reports 200 m/20 min place visits. The IMM persistence and velocities in the experiment are Aetron choices. |
| Indoor/outdoor laboratory models | CAP-ALSTM and DeepIOD lab arms and the reduced-input artifacts are explicit scoped reproductions or adaptations. Model C-Mobile and the light-free HMM have their own live eligibility and provenance. The GPS-only Table 4 cue is advisory telemetry. |
| Joint GNSS/PDR | Experimental Aetron joint estimator under H3. Current Walking/Running step fallback adds scalar distance. Cycling relies on accepted GNSS edges. |

## Runtime and authority diagrams

```mermaid
flowchart LR
    Sensors["GNSS fixes, IMU, native pedometer"]
    Admission["Record capture and kinematic admission"]
    Activity{"Activity"}
    Walk["Walking · accepted GNSS display"]
    Run["Running · heading AEKF"]
    Bike["Cycling · Cartesian CV"]
    HUD["Record position and route"]
    Sensors --> Admission --> Activity
    Activity --> Walk --> HUD
    Activity --> Run --> HUD
    Activity --> Bike --> HUD
    Admission --> Edges["Accepted GNSS edges and stationary evidence"]
    Sensors --> Steps["Forest Oak / native count by activity"]
    Steps --> Metrics["Record metric and coverage ownership"]
    Edges --> Metrics
    Sensors --> IOD["Indoor/outdoor advice"]
    IOD --> HUD
```

```mermaid
flowchart LR
    Clock["Recorded distance, time, steps and coverage"] --> Final["Workout finalization"]
    Geometry["Batch-preprocessed raw GNSS geometry"] --> Split{"Activity"}
    Split --> S2["Walking / Running · Fritsch–Carlson S2"]
    Split --> PCHIP["Cycling · Monotone PCHIP"]
    S2 --> Display["Display reconstruction and provenance"]
    PCHIP --> Display
    Final --> Local["Isar terminal workout"]
    Display --> Local
    Observations["Raw observations with admission provenance and source intervals"] --> Raw["Isar raw GPS and steps"]
    Local --> Claim["Versioned client claim"]
    Raw --> Worker["Deterministic backend worker"]
    Claim --> Worker --> Canonical["Reconciled metrics and audit reason"]
```

The [interactive runtime and GNSS diagrams](../archify_review/aetron_archify.html) and [Core Engine floorplan](../archify_review/aetron_floorplan.html) show the same activity routing.
