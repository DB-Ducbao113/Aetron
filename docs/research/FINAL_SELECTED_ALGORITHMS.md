# Final selected algorithms on the `ekf` branch

These adopted defaults are the controls for the subsequent exhaustive search. Its [execution checkpoint](EXHAUSTIVE_CONFIGURATION_RESULTS.md) preserves this build and report while new selection is unresolved.

Record selects the activity's live GNSS display estimator at session start. The finalizer selects the offline display interpolator using the same activity. The [frozen development manifest](global_system_development_selection.json) supplies the selected settings. This adoption applies to the research integration branch.

| Activity | Live GNSS display | Offline display reconstruction | Step and distance ownership |
| --- | --- | --- | --- |
| Walking | Accepted GNSS coordinates with a stationary marker hold | Fritsch–Carlson S2 monotone cubic | GNSS-first accepted edges. The causal Forest Oak adapter with operating-system counter fallback supplies authorized steps. Existing source cadence and Renaudin height–frequency step-length estimator retain their fallbacks. |
| Running | Four-state heading adaptive extended Kalman filter with Joseph covariance and Piché-style normalized innovation monitoring | Fritsch–Carlson S2 monotone cubic | GNSS-first accepted edges. The native pedometer owns steps and authorized step-distance fallback. Xu's detector stays observational. |
| Cycling | Four-state Cartesian constant-velocity Kalman filter with Joseph covariance and its own fixed observation update | Monotone piecewise cubic Hermite interpolation with kinematic bounds | GNSS-only accepted edges. Pedestrian step counts and distance do not enter Cycling metrics. |

All three activities share kinematic GNSS admission and the existing GPS stationary evidence, source timers, indoor/outdoor advisory classifier and Auto-Pause policy. Walking and Cycling bypass the heading-specific innovation correction for display. The stationary distance rules still use the same accepted-fix evidence as Running. A gap or explicit route break reanchors each display estimator. A new workout receives fresh filter state.

Record derives saved distance from accepted edges and authorized fallback, and it keeps elapsed and moving time, coverage, provenance and raw observation storage under the existing contract. The finalizer's interpolated coordinates are display-only. The persisted scientific audit identifies the live estimator and the interpolation method when reconstruction contributes geometry. The worker continues to apply the existing recorded-distance and coverage validation rules to the canonical client and raw observations. The historical heading-filter and interpolation compile-time switches and explicit finalizer override remain available for diagnostic callers. The selected app uses the mode defaults.

The evidence used to choose these algorithms remains development evidence. Walking's stationary nuisance failure, unsupported Running accuracy, independent validation and the physical-device release gates remain open. See the [development results](GLOBAL_SYSTEM_CONFIGURATION_SEARCH.md) and [release gates](RESEARCH_EXECUTION_STATUS.md).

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
