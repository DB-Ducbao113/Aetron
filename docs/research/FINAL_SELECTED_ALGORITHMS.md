# Final selected algorithms on the `ekf` branch

This page records the integrated defaults on `ekf` under [Incremental Algorithm Selection and Integration](MASTER_RESEARCH_PLAN.md#4-incremental-algorithm-selection-and-integration). Record chooses the activity-specific live GNSS estimator. Finalization uses Fritsch–Carlson S2 for eligible display gaps in all three modes.

The [frozen factorial study](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md) retains its historical combinations and scores, including Cycling's Kinematic Hermite arm. The later Cycling decision selects S2 for its source-backed slopes and limiter, supported by matched gap measurements and finalizer regression. [Implementation evidence](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md#kiểm-chứng-triển-khai-0602)

| Activity | Live GNSS display | Offline display reconstruction | Step and distance ownership |
| --- | --- | --- | --- |
| Walking | Accepted GNSS coordinates with a stationary marker hold | Fritsch–Carlson S2 monotone cubic | GNSS-first accepted edges. The causal Forest Oak adapter with operating-system counter fallback supplies authorized steps. The step-length fallback uses the form of Renaudin Eq. (8) with Aetron's Walking fit and imputation. |
| Running | Four-state heading adaptive extended Kalman filter with Joseph covariance and Piché-style normalized innovation monitoring | Fritsch–Carlson S2 monotone cubic | GNSS-first accepted edges. The OS counter owns authorized steps. The Running step-length fallback applies Aetron's treadmill-based fit of Renaudin Eq. (8). The 50 Hz Xu adaptation, including the noise-contrast rule, is observational. |
| Cycling | Four-state Cartesian constant-velocity Kalman filter with Joseph covariance and a position-only observation. Velocity is a latent state | Fritsch–Carlson S2 monotone cubic | GNSS-only accepted edges. Pedestrian step counts and distance do not enter Cycling metrics. |

All three activities share kinematic GNSS admission and the existing GPS stationary evidence, source timers, indoor/outdoor advisory classifier and Auto-Pause policy. Walking and Cycling bypass the heading-specific innovation correction for display. The stationary distance rules still use the same accepted-fix evidence as Running. A gap or explicit route break reanchors each display estimator. A new workout receives fresh filter state.

Record derives saved distance from accepted edges and authorized fallback, and it keeps elapsed and moving time, coverage, provenance and raw observation storage under the existing contract. The finalizer's interpolated coordinates are display-only. The persisted scientific audit identifies the live estimator and the interpolation method when reconstruction contributes geometry. The worker continues to apply the existing recorded-distance and coverage validation rules to the canonical client and raw observations. The historical heading-filter and interpolation compile-time switches and explicit finalizer override remain available for diagnostic callers. The selected app uses the mode defaults.

The evidence used to choose these algorithms remains development evidence. Walking's stationary nuisance failure, unsupported Running accuracy, independent validation and the physical-device release gates remain open. See the [development results](GLOBAL_SYSTEM_CONFIGURATION_SEARCH.md) and [release gates](RESEARCH_EXECUTION_STATUS.md).

## Integrated provenance corrections

- The Heading EKF evaluates Piché's normalized innovation with the projected position residual and covariance in the same local East/North frame. The adaptation, noise values and gate policy retain their open findings. [WP-03 evidence](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md#kiểm-chứng-wp-03--residual-và-covariance-cùng-hệ-tọa-độ)
- The IOD advisory receives geometric solar elevation from the NOAA workbook equations and the USNO civil twilight boundary of −6°. Missing or stale position leaves daytime unavailable. The DeepIOD GPS-only cue is scoped to Android's source input domain. [WP-13 evidence](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md#kiểm-chứng-triển-khai-1307)
- New Compendium estimates require a valid mass from the workout owner's profile and supported active time. An unavailable estimate carries through Record, storage and iOS Live Activities. Activity-code mapping remains open. [WP-15 evidence](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md#kiểm-chứng-wp-15--khối-lượng-cơ-thể-trong-công-thức-compendium)

## Scientific attribution

The live research choices and the historical evaluation arms use different inputs and parameters. Piché §2.2 Eq. (7) gives the NIS statistic for a specified observation model. The Running decision bands, turn-driven process noise, measurement inflation, deadband and consecutive rejection recovery are Aetron policies with open provenance. The historical Cycling kinematic Hermite arm adds Aetron slope bounds. Renaudin §5.1 Fig. 8 reports the original Walking fit protocol. The published text does not supply the universal coefficients used in Aetron, and the Aetron Running fit is from a different activity and protocol. [Piché](https://doi.org/10.1002/acs.2571) · [Renaudin](https://doi.org/10.3390/s120708507) · [Remediation evidence](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md)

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
    Geometry["Batch-preprocessed raw GNSS geometry"] --> S2["Fritsch–Carlson S2 for eligible gaps"]
    S2 --> Display["Display reconstruction and provenance"]
    Final --> Local["Isar terminal workout"]
    Display --> Local
    Observations["Raw observations with admission provenance and source intervals"] --> Raw["Isar raw GPS and steps"]
    Local --> Claim["Versioned client claim"]
    Raw --> Worker["Deterministic backend worker"]
    Claim --> Worker --> Canonical["Reconciled metrics and audit reason"]
```

The [interactive runtime and GNSS diagrams](../archify_review/aetron_archify.html) and [Core Engine floorplan](../archify_review/aetron_floorplan.html) show the same activity routing.
