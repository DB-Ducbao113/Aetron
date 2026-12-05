# Group A Literature Review — GNSS Measurement (`WP-01`–`WP-06`)

**Document Version:** v1.0 — Initial Coordinated Core Engine (`02d353c983696beb4e8750a4ba61508e99232b4a`)  
**Executable Runtime Pin:** `fa735368f82cff585f20645918f6b305e7409467` (with `SC-A4` closure; Benchmark 1A characterization at `020ad38`)  
**Parent Chapter:** [LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md](LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md)  
**Scientific Status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`**. Component selection locks apply strictly to their verified functional and input scopes and do **not** constitute final scientific acceptance, independent Benchmark 1B validation (`SEALED`), or physical device validation (Benchmark 2 `NOT TESTED`).

---

## 1. Group Overview and Component Relationships

Group A governs how Global Navigation Satellite System (GNSS) observations enter the Aetron Core Engine, are screened for validity and offline outliers, are projected for live display, contribute canonical horizontal distance over accepted edges, and are reconstructed into smooth visual routes for display. Across the six constituent work packages (`WP-01` through `WP-06`), the locked initial configuration strictly distinguishes four epistemic categories:

1. **Official Platform API Contracts:** Native location acquisition (`CLLocation` [2], `android.location.Location` [6]) and direct admitted-fix display (`acceptedGnss`).
2. **Published Scientific Algorithms:** Offline `MovingPandas` `OutlierCleaner` (`WP-02.06`, Graser [8], [9] over Karney's WGS84 geodesic inverse [10]) and display-only Fritsch–Carlson monotone cubic interpolation (`WP-06`, Fritsch & Carlson [26]).
3. **Standard Mathematical Definitions:** Spherical Haversine distance (`WP-05`, Robusto [16], Sinnott [17], WGS84/GRS80 earth radii [18], [19]).
4. **Unresolved Interim Heuristics and Diagnostic-Only Comparators:** Live kinematic admission (`02.01/.02/.04`), batch stay segmentation (`02.07`), accepted-edge minimum lengths and sparse speed screens (`05.02/.05`) remain explicitly interim (`OPEN_SELECTION` / `EVIDENCE_GAP`). Recursive consistency testing (Piché [29]), Kalman filtering [30], [31], [32], [33], and the One Euro filter (Casiez et al. [34]) are retained strictly as `DIAGNOSTIC_ONLY` comparators.

```mermaid
flowchart LR
    OS["WP-01: Platform GNSS Contract<br/>(CLLocation / Android Location)"] --> Admission["WP-02: Causal Admission<br/>(Platform Validity LOCKED;<br/>Kinematic Limits Interim 02.01/.04)"]
    Admission --> Display["WP-04: acceptedGnss Live Display<br/>(LOCKED_SELECTION, W/R/C)"]
    Admission --> Stillness["WP-12: Independent GnssStillnessService<br/>(B4 Boundary; Thresholds Interim 12.01)"]
    Admission --> Edges["WP-05: Haversine Canonical Distance<br/>(Math LOCKED; Edge Rules Interim 05.02/.05)"]
    Stillness --> Edges
    Stillness --> Display
    OS --> RawArchive["Raw GNSS Custody Archive"]
    RawArchive --> BatchNorm["WP-02.06: MovingPandas OutlierCleaner<br/>(Offline Batch LOCKED_SELECTION<br/>with GeographicLib WGS84 Inverse)"]
    BatchNorm --> S2["WP-06: Fritsch–Carlson S2<br/>(Display-Only LOCKED_SELECTION, 2–15 s Gaps)"]
    S2 --> DisplayCache["Display Route Geometry<br/>(Zero Canonical Meters)"]

    Admission -. "Bypassed in Default Runtime" .-> Diag["DIAGNOSTIC_ONLY:<br/>WP-03 Piché NIS / Heading AEKF /<br/>Cartesian CV / One Euro"]
```

As shown above, **data authority flows strictly in one direction** from admitted platform fixes to canonical `WP-05` Haversine edges, while `WP-02.06` offline outlier cleaning and `WP-06` Fritsch–Carlson S2 interpolation operate exclusively on the post-workout display geometry path and contribute **zero canonical meters**.

---

## 2. Locked and Source-Verified Group A Components

### 2.1 Native Location Acquisition and Sensor Contracts (`WP-01`)

**Epistemic Classification:** `Official Platform API Contract` + `Aetron Engineering Normalization`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION`

#### 1. Research Problem
Smartphone fitness tracking consumes asynchronous, irregularly sampled position and inertial streams from heterogeneous mobile operating systems. Platform frameworks return pre-processed sensor estimates with distinct coordinate metadata, accuracy fields, timestamp domains, and missing-field semantics (for example, omitted speed or horizontal accuracy fields defaulting to zero in wrapper deserialization). Without a deterministic input contract separating capture time from delivery time and rejecting non-finite or non-monotonic observations, downstream filtering, distance accumulation, and cross-device replay produce irreproducible or silently corrupted state transitions.

#### 2. Original Publication and Full Citation
This component is governed by official vendor platform specifications rather than a single peer-reviewed scientific paper:
- **Apple Core Location:** Apple Inc., *Core Location: `CLLocation` and `CLLocationManager`*, Apple Developer Documentation [2].
- **Android Location:** Google LLC, *Android Developers: `android.location.Location`*, Android SDK Reference [6].
- **Core Motion / Android Step Sensors (companion WP-01 contracts):** Apple Inc., *Core Motion: `CMPedometer`* [3], [4] and Google LLC, *`android.hardware.Sensor#TYPE_STEP_COUNTER`* [7] (analyzed in Group B).

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (proprietary platform API specifications).
- **Accessible Links:** [Apple Core Location (`CLLocation`)](https://developer.apple.com/documentation/corelocation/cllocation) [2]; [Android `Location`](https://developer.android.com/reference/android/location/Location) [6].

#### 4. Mathematical Foundation
Platform GNSS acquisition relies on internal GNSS/INS/Wi-Fi fusion performed by the device baseband and operating system location daemon; internal receiver equations are unpublished. At the application boundary, `WP-01` enforces a deterministic coordinate and temporal domain model:
- Geodetic coordinates $(\phi_k, \lambda_k)$ on the WGS84 reference datum [18] with bounds $\phi_k \in [-90^\circ, 90^\circ]$ and $\lambda_k \in [-180^\circ, 180^\circ]$.
- Scalar horizontal uncertainty $\sigma_{h,k} \ge 0$ (meters, 68% confidence radius semantics on iOS/Android), instantaneous horizontal speed $v_k \ge 0$ ($\text{m/s}$), and course/heading $\psi_k \in [0^\circ, 360^\circ)$.
- Monotonic UTC capture-time ordering $t_{\text{cap},k}$ distinct from application receipt time $t_{\text{rec},k}$.

#### 5. Original Equation and Parameter Values
No published scientific equation or parameter table is exposed by the OS APIs. Aetron enforces platform-contract validation invariants (`lib/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart`, `lib/core/services/sensor/native_step_sensor_adapter.dart:122-178`):
- Reject non-finite coordinates, timestamps outside Dart UTC `DateTime` bounds ($|\text{ms}| \le 10^8 \times 86{,}400{,}000$), and negative or non-finite step counts (`rawSteps < 0`).
- Preserve raw `latitude`, `longitude`, `accuracy`, `speed`, `speedAccuracy`, and `timestamp` without altering physical values (`32fc021`, `406d701`, `a7fd356`).

#### 6. Input/Output Requirements
- **Inputs:** Native `CLLocation` (iOS) or `android.location.Location` (Android) events via Flutter `geolocator` / platform channels, accompanied by OS authorization status.
- **Outputs:** Typed `Position` / `TrajectorySample` records containing WGS84 latitude/longitude (decimal degrees), horizontal accuracy ($\text{m}$), speed ($\text{m/s}$), speed accuracy ($\text{m/s}$), heading ($\text{deg}$), altitude ($\text{m}$), UTC capture timestamp, and availability/validity flags.

#### 7. Original Operating Conditions and Assumptions
Designed for mobile consumer smartphones (primarily iOS in Aetron's evaluation scope) operating with location services enabled. Platforms may deliver cached fixes, zero-filled invalid speed fields (`geolocator_apple` mapping omitted invalid `speed`/`speedAccuracy` to `(0.0, 0.0)`), delayed batches during screen lock, or multi-fix bursts with identical timestamps.

#### 8. Published Validation Results
Not published (proprietary platform specifications). Platform vendors do not publish standardized peer-reviewed accuracy or F1 tables for `CLLocation` or `android.location.Location` under Walking, Running, or Cycling protocols.

#### 9. Advantages and Limitations
- **Advantages:** Universally available across consumer smartphones without external RTK hardware or raw GNSS carrier-phase entitlements; respects OS power management and background recording permissions; avoids inventing synthetic observations.
- **Limitations:** iOS does not expose raw GNSS pseudoranges, carrier phase, or per-satellite $C/N_0$ ratios to standard third-party Core Location apps; `CLLocation.horizontalAccuracy` represents a single scalar radius rather than a calibrated $2 \times 2$ East/North covariance matrix; proprietary OS smoothing cannot be inspected or independently reproduced on offline IMU/GNSS datasets.

#### 10. Relevance to Aetron
`WP-01` forms the foundational sensor contract feeding every downstream stage (`WP-02`–`WP-16`). Explicit separation of capture vs. receipt timestamps and explicit missingness semantics prevent future-dated timestamps (`_future_at_receipt`) and ambiguous zero-speed defaults from corrupting admission, cadence, or indoor/outdoor inference.

#### 11. Applicable Activity Modes
Walking, Running, and Cycling.

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for host sensor normalization, UTC capture/receipt separation, finite/non-negative validation, and raw observation custody across `406d701`, `b09980b`, `a7fd356`, and `2073864`. Physical iOS sensor delivery timing and background behavior remain `DEVICE_EVIDENCE` (Benchmark 2, `NOT TESTED`).

#### 13. Differences Between Original Contract and Aetron Implementation
Aetron wraps the OS interfaces with explicit validity guards: (i) distinguishing genuine zero speed with valid accuracy from Apple's ambiguous `(speed == 0, speedAccuracy == 0)` deserialization default (`iod_sensor_acquisition_service.dart:339-347`), and (ii) preserving all raw arrivals in original arrival order while providing a deterministic normalized view for offline batch cleaning (`SC-B2`).

#### 14. Existing Verification Evidence
Host contract suites (`test/wp01_sensor_contract_test.dart`, `wp13_b5_input_reliability_20261205.json`) verify unit conversions, timestamp ordering, malformed-count rejection, and zero/zero Apple speed disambiguation. Benchmark 1A (`02d353c` / `020ad38`) verified `0` raw custody diffs across `1,752` exposed sessions. Physical iPhone acquisition under `F01`–`F14` remains `NOT TESTED` (Benchmark 2).

---

### 2.2 MovingPandas `OutlierCleaner` — Offline Batch Scope (`WP-02.06`)

**Epistemic Classification:** `Published Scientific Algorithm` (`MovingPandas v0.23.0` [8], [9]) + `Standard Geodesic Inverse` (Karney [10])  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (normalized native offline batch core); `WP-02` overall `PARTIALLY_LOCKED` (live kinematic/stay heuristics remain interim)

#### 1. Research Problem
Consumer GNSS trajectories recorded during outdoor workouts frequently contain isolated spatial spikes caused by multipath reflections, satellite constellation switches, or cold-start reacquisition jumps. In post-workout visualization, feeding single-fix position outliers directly into spline interpolation (`WP-06`) produces severe geometric distortions. An offline cleaner must detect and flag extreme implied-speed spikes using global trajectory statistics without altering raw archived GNSS custody.

#### 2. Original Publication and Full Citation
- **Framework Paper:** A. Graser, "MovingPandas: Efficient Structures for Movement Data in Python," *GI_Forum*, vol. 7, no. 1, pp. 54–68, 2019 [8].
- **Reference Implementation:** MovingPandas Developers, *MovingPandas v0.23.0 `OutlierCleaner`* (`movingpandas/trajectory_cleaner.py`, lines 134–172, commit `cd2ecb87f269ebcdeb392ef4af6948dc8e224b38`, BSD-3-Clause) [9].
- **Underlying Geodesic Metric:** C. F. F. Karney, "Algorithms for Geodesics," *Journal of Geodesy*, vol. 87, no. 1, pp. 43–55, 2013 [10] (via `geopy` / `GeographicLib-C` on the WGS84 ellipsoid [18]).

#### 3. DOI and Accessible Source Link
- **DOIs:** `10.1553/giscience2019_01_s54` (Graser 2019) [8]; `10.1007/s00190-012-0578-z` (Karney 2013) [10].
- **Accessible Links:** [Graser 2019 DOI](https://doi.org/10.1553/giscience2019_01_s54); [MovingPandas `trajectory_cleaner.py` (`cd2ecb87`)](https://github.com/movingpandas/movingpandas/blob/cd2ecb87f269ebcdeb392ef4af6948dc8e224b38/movingpandas/trajectory_cleaner.py) [9].

#### 4. Mathematical Foundation
`OutlierCleaner` models a timestamped trajectory $T = \{(p_i, t_i)\}_{i=0}^{n-1}$ as a sequence of geodesic displacements on the WGS84 reference ellipsoid ($a = 6{,}378{,}137\,\text{m}$, $f = 1/298.257223563$) [10], [18]. Rather than imposing fixed sport-specific speed ceilings, it derives a trace-adaptive threshold from the 95th percentile ($Q_{0.95}$) of consecutive implied speeds across the full trajectory and removes spikes sequentially against the most recently retained point (`last-retained anchor`) so that a single large jump does not falsely cascade into rejecting valid subsequent fixes.

#### 5. Original Equation and Parameter Values
Given consecutive WGS84 geodesic distances $d_{\text{WGS84}}(p_{i-1}, p_i)$ computed via Karney's inverse geodesic solution [10] and positive time differences $\Delta t_i = t_i - t_{i-1} > 0$, consecutive speeds for $i = 1, \dots, n-1$ are:
$$s_i = \frac{d_{\text{WGS84}}(p_{i-1}, p_i)}{\Delta t_i} \quad [\text{m/s}]$$
Following MovingPandas `add_speed()` row-0 padding, the speed distribution vector is $\mathbf{s} = [s_1, s_1, s_2, \dots, s_{n-1}]$. The default speed limit (zero fitted parameters) is:
$$v_{\max} = 3 \times Q_{0.95}(\mathbf{s})$$
Sequential retention initializes the kept index set $\mathcal{K} = \{0\}$ with last-retained index $k_{\text{last}} = 0$. For each $i = 1, \dots, n-1$:
$$\text{if } \frac{d_{\text{WGS84}}(p_{k_{\text{last}}}, p_i)}{t_i - t_{k_{\text{last}}}} \le v_{\max}, \quad \text{then } \mathcal{K} \leftarrow \mathcal{K} \cup \{i\}, \; k_{\text{last}} \leftarrow i$$
**Minimum-length fallback:** If $|\mathcal{K}| < 2$, the cleaner returns the original accepted trajectory unmodified.

#### 6. Input/Output Requirements
- **Inputs:** Ordered sequence of accepted WGS84 positions $\{(\phi_i, \lambda_i, t_i)\}$ with strictly increasing timestamps $t_i > t_{i-1}$ (`movingpandas_outlier_cleaner.dart:73-81`).
- **Outputs:** Annotated `ProcessedTrajectoryPoint` list in which rejected points carry `TrajectoryQualityFlag.statisticalOutlier` and `isAccepted = false`, while preserving all raw sample records intact.

#### 7. Original Operating Conditions and Assumptions
Requires the complete offline trajectory to compute $Q_{0.95}(\mathbf{s})$; strictly non-causal (offline batch only). Assumes genuine motion dominates $>95\%$ of consecutive intervals and that consecutive points have positive $\Delta t_i$. MovingPandas uses Pandas/NumPy quantile estimation and GeoPy geodesic distances on WGS84.

#### 8. Published Validation Results
Graser (2019) [8] introduces the MovingPandas trajectory data structures and architecture; neither Graser (2019) nor the MovingPandas v0.23.0 repository [9] publishes a workout accuracy benchmark (MAE/RMSE/precision/recall) for `OutlierCleaner` on human fitness trajectories. Library verification consists of unit/integration tests on synthetic vector trajectories in MovingPandas (`cd2ecb87`).

#### 9. Advantages and Limitations
- **Advantages:** Zero fitted or sport-specific arbitrary thresholds; scale-invariant across Walking, Running, and Cycling speeds via $3 \times Q_{0.95}$; unrounded Karney WGS84 inverse eliminates sub-half-metre rounding discrepancies (`5b030eb`); preserves raw observations while marking outliers cleanly.
- **Limitations:** Strictly offline (unsuitable for live `WP-02` admission); in development testing on TU Wien Cycling, whole-trace outlier removal can slightly modify display interpolation coverage without guaranteeing lower RTK RMSE (worse RTK error is explicitly not a rejection criterion under the 2026-12-05 suitability rule [8]).

#### 10. Relevance to Aetron
Replaces Aetron's earlier unsourced 5-point coordinate median filter (`TrajectoryOutlierDetector`, Finding `02.06`) in post-workout batch Pass 2 (`batch_trajectory_preprocessor.dart:216`) before `WP-06` display-only Fritsch–Carlson S2 gap reconstruction.

#### 11. Applicable Activity Modes
Walking, Running, and Cycling (offline post-workout display preprocessing only).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for the normalized native offline batch `OutlierCleaner` core (`f3524a7`, `5b030eb`, native `GeographicLib-C` package `packages/aetron_geodesic` at `1adddeb`). **Explicitly unresolved (`PARTIALLY_LOCKED` / `OPEN_SELECTION` for `WP-02` overall):**
- Live causal kinematic limits (`02.01`: `maxSpeedMs = 3.5/8.0/22.0 m/s`, `maxAccelerationMs2 = 2.5/4.5/6.0 m/s²`, `maxAccuracyMeters = 25/25/30 m`, `minSegmentMeters = 0.8/1.2/2.5 m`, `outageGapThresholdSeconds = 5.0 s`; `02.02` acute heading reversal `140°/130°`; `02.04` stock accuracy ceilings `18/16/20 m` initial, `50/42/32 m` subsequent) remain `UNSOURCED — interim`.
- Batch stay detection (`02.07`: `8.0/10.0/12.0 m`, `10.0 s`) remains `UNSOURCED — interim` (distinct from Zheng et al.'s `200 m / 20 min` [12]).
- Web global geodesic inverse remains `OPEN_SELECTION` (Web retains limited Vincenty); Android native execution of `aetron_geodesic` is unexecuted.

#### 13. Differences Between Original Method and Aetron Implementation
1. **Input normalization (`SC-B2`):** Aetron enforces deterministic stable timestamp ordering keeping the first arrival per unique UTC epoch on the normalized view (avoiding Pandas' unstable quicksort tie choice) while preserving all raw arrivals in original order.
2. **Dependent metadata propagation:** When points are flagged by `OutlierCleaner`, `batch_trajectory_preprocessor.dart` recomputes successor segment distances, implied speeds, accelerations, inherited bearings, and outage boundaries before `WP-06` consumes knots.
3. **Pass 1 isolation:** Native `GeographicLib-C` inverse in batch Pass 1 / stay detection retains Aetron's existing whole-metre rounding policy so Pass 1 threshold behavior does not drift, whereas Pass 2 `OutlierCleaner` uses unrounded WGS84 inverse (`movingpandas_outlier_cleaner.dart:54-55`).

#### 14. Existing Verification Evidence
- **Source parity (`Y'`):** 3/3 source Python `MovingPandas` test vectors (`cd2ecb87`) and author default equivalence verified in `test/wp02_source_cleaner_integration_contract_test.dart` (`12/12` focused tests PASS, `wp02_source_cleaner_integration_20261205.json`).
- **Regression & builds:** Full Flutter `1,094` pass / `6` skip / `0` fail at `SC-B2` (`5b030eb`), plus iOS simulator/device no-codesign builds.
- **Benchmark 1A (`02d353c` / `020ad38`):** Affected `26` offline display-only `timed_reconstruction` sessions and shifted `cycling/phase/dataset_06/Google Pixel 9 Pro` from `None -> fritschCarlsonS2` (`0 -> 290` display points), with `0` changes to canonical client/worker distance.

---

### 2.3 Direct Accepted Platform GNSS (`acceptedGnss`, `WP-04`)

**Epistemic Classification:** `Official Platform API Contract` + `Aetron Engineering Design` (`D1` `40c7da4`, `B4` `b0e2bc2`)  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (W/R/C live display default)

#### 1. Research Problem
Real-time workout tracking requires live map-marker coordinates and display polyline updates across Walking, Running, and Cycling. Prior Aetron configurations ran a 4-state heading-based Adaptive Extended Kalman Filter (AEKF) for Running and a Cartesian Constant-Velocity (CV) filter for Cycling, both parameterized with unsourced process noise ($Q$), observation noise bounds ($R$), NIS rejection gates, and maneuver inflation factors (`03.03–03.10`, `04.02`, `04.04`). Furthermore, smartphone platform APIs provide scalar horizontal accuracy radii rather than calibrated $2 \times 2$ East/North covariance matrices. Under the Binding Source-Fidelity Rule, unsupported filter tuning had to be eliminated from the canonical live display path.

#### 2. Original Publication and Full Citation
- Apple Inc., *Core Location: `CLLocation`* [2]; Google LLC, *`android.location.Location`* [6].
- Aetron D1 Selection & B4 Ownership Boundary (`40c7da4`, `b0e2bc2`; `lib/features/workout/domain/services/gps_smoothing_service.dart:107,284`).

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (platform coordinate contract).
- **Accessible Links:** [Apple `CLLocation`](https://developer.apple.com/documentation/corelocation/cllocation) [2]; [Android `Location`](https://developer.android.com/reference/android/location/Location) [6].

#### 4. Mathematical Foundation
Direct admitted GNSS performs an **identity coordinate projection** from the admitted platform geodetic fix $(\phi_k, \lambda_k)$ at capture time $t_k$ to the live display coordinate $\hat{\mathbf{p}}_k$, without latent velocity/heading states or fabricated Kalman gain matrices ($K_k = I$ trivially on admitted fixes, zero $Q, R, P$ matrices). Display marker jitter suppression uses an independent stationary-freeze cue computed from admitted-fix evidence (`GnssStillnessService` via `record_providers.dart:2311`, `B4` boundary).

#### 5. Original Equation and Parameter Values
$$\hat{\mathbf{p}}_k = \begin{cases} \hat{\mathbf{p}}_{k-1}, & \text{if } s_{\text{still},k} \land d(\mathbf{p}_{k-1}, \mathbf{p}_k) < r_{\text{freeze}}(m) \\ (\phi_k, \lambda_k), & \text{otherwise} \end{cases}$$
where $(\phi_k, \lambda_k)$ is the admitted platform fix, $s_{\text{still},k}$ is the B4 accepted-fix stationary indicator (`GnssStillnessService`), and $r_{\text{freeze}}(m) \in \{1.6, 2.0, 2.5\}\,\text{m}$ (W/R/C) is an interim display freeze radius (`gps_smoothing_service.dart:278-286,412`). Direct `acceptedGnss` introduces **zero** scientific filter parameters.

#### 6. Input/Output Requirements
- **Inputs:** Admitted platform GNSS coordinate $(\phi_k, \lambda_k)$, capture timestamp, gap/reset flags, and B4 `stationaryEvidence` boolean.
- **Outputs:** `GpsSmoothingUpdate` containing `smoothedPoint` ($\hat{\mathbf{p}}_k$), `shouldAppendRoutePoint`, `isStationary` (compatibility display cue only — never consumed by canonical `Record`), and `GpsConfidence`.

#### 7. Original Operating Conditions and Assumptions
Assumes `WP-01` and `WP-02` supply valid WGS84 fixes. Causal, zero lookahead, $O(1)$ per fix.

#### 8. Published Validation Results
Not published (identity pass-through of OS `CLLocation` / `android.location.Location` coordinates).

#### 9. Advantages and Limitations
- **Advantages:** Eliminates all unsourced $Q/R/P$/NIS tuning parameters (`03.03–03.10`, `04.02`, `04.04`) from default W/R/C runtime; strictly causal; immune to filter divergence or turn lag after sharp corners; ensures display coordinates match the platform location estimate directly.
- **Limitations:** Does not damp isolated noisy GNSS spikes in the live display track (demonstrated in D1 Cycling `phase_code_*` max error increase from `33.601 m` to `50.759 m`); depends on `WP-02` admission quality and interim `WP-12` marker-hold thresholds.

#### 10. Relevance to Aetron
Resolves the unsupported filter-parameter provenance defects across Walking, Running, and Cycling display estimation (`D1` `40c7da4`) while preserving `WP-03`/`WP-04` Kalman filters strictly as explicit `DIAGNOSTIC_ONLY` overrides (`gps_smoothing_service.dart:108`).

#### 11. Applicable Activity Modes
Walking, Running, and Cycling (`acceptedGnss` unified default).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for live display coordinate generation across Walking, Running, and Cycling (`40c7da4`), coupled with `B4` (`b0e2bc2`) decoupling so `GpsSmoothingUpdate.isStationary` cannot alter canonical `Record` distance or moving time. The underlying stationary hold thresholds (`0.8 m/s`, `2.2/2.6/3.5 m`, freeze `1.6/2.0/2.5 m`) remain explicitly `UNSOURCED — interim` (`WP-12.01`).

#### 13. Differences Between Platform Contract and Aetron Implementation
Platform APIs emit raw/OS-fused fixes without workout marker freeze; Aetron adds the `B4` stationary marker hold for display stability and `shouldAppendRoutePoint` polyline decimation (`gps_smoothing_service.dart:202-208`).

#### 14. Existing Verification Evidence
- **Exposed component & Benchmark 1A (`02d353c` / `020ad38`):** Common matched epochs for `acceptedGnss` yield: `TuWienWalk` (`1,535` epochs) MAE `2.270 m`, RMSE `2.997 m`, P95 `4.258 m`, max `19.765 m`; `PedROAM` (`2,753` epochs) MAE `13.231 m`, RMSE `16.720 m`, P95 `36.996 m`, max `51.649 m`; `TuWienBike:phase_code_native` (`2,113` epochs) MAE `4.630 m`, RMSE `6.217 m`, P95 `13.375 m`, max `50.759 m`; `TuWienBike:phase_native` (`793` epochs) MAE `3.864 m`, RMSE `4.940 m`, P95 `7.578 m`, max `20.312 m`. Running matched position ground truth remains absent.
- **Boundary tests:** B4 adversarial cue-inversion tests (`48` affected contracts) confirm `GpsSmoothingUpdate.isStationary` cannot alter canonical distance or moving time (`wp12_b4_stillness_ownership_20261205.json`).

---

### 2.4 Spherical Haversine Distance (`WP-05`)

**Epistemic Classification:** `Standard Mathematical Definition`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (spherical Haversine arithmetic & domain guard); `WP-05` overall `PARTIALLY_LOCKED` (edge-admission & sparse-gap rules remain interim `OPEN_SELECTION`)

#### 1. Research Problem
Canonical outdoor distance in `WP-05` requires summing great-circle arc lengths between consecutive accepted WGS84 latitude/longitude pairs $(\phi_1, \lambda_1)$ and $(\phi_2, \lambda_2)$ in both real-time Dart client tracking and the deterministic TypeScript/Deno backend worker. Naive spherical law-of-cosines formulas suffer catastrophic floating-point cancellation for short workout edges ($<10\,\text{m}$), and inverse-haversine arguments can exceed $1.0$ by machine epsilon near antipodal points.

#### 2. Original Publication and Full Citation
- C. C. Robusto, "The Cosine-Haversine Formula," *The American Mathematical Monthly*, vol. 64, no. 1, pp. 38–40, Jan. 1957 [16].
- R. W. Sinnott, "Virtues of the Haversine," *Sky and Telescope*, vol. 68, no. 2, pp. 158–159, Aug. 1984 [17].
- National Geospatial-Intelligence Agency, *Department of Defense World Geodetic System 1984*, NGA.STND.0036_1.0.0_WGS84, Jul. 2014 [18] (defining semimajor axis $a = 6{,}378{,}137\,\text{m}$).
- H. Moritz, "Geodetic Reference System 1980," *Journal of Geodesy*, vol. 74, no. 1, pp. 128–133, 2000 [19] (defining IUGG mean sphere radius $R_1 = 6{,}371{,}000\,\text{m}$).

#### 3. DOI and Accessible Source Link
- **DOIs:** `10.2307/2309088` (Robusto 1957) [16]; `10.1007/s001900050278` (Moritz 2000) [19].
- **Accessible Links:** [NGA WGS84 Standard](https://earth-info.nga.mil/index.php?dir=wgs84&action=wgs84) [18]; [Moritz 2000 DOI](https://doi.org/10.1007/s001900050278) [19].

#### 4. Mathematical Foundation
On a sphere of radius $R$, the central angle $\theta$ between two points $(\phi_1, \lambda_1)$ and $(\phi_2, \lambda_2)$ in radians is related to the half-chord squared $\operatorname{hav}(\theta) = \sin^2(\theta/2)$ by spherical trigonometry [16], [17]. Because $\sin^2(\Delta\phi/2)$ and $\sin^2(\Delta\lambda/2)$ remain well-conditioned as $\Delta\phi, \Delta\lambda \to 0$, the Haversine formula retains full double-precision significance at meter-scale workout edges without requiring iterative ellipsoidal solvers (`Vincenty` [20] or `Karney` [10]).

#### 5. Original Equation and Parameter Values
Let $\Delta\phi = \phi_2 - \phi_1$ and $\Delta\lambda = \lambda_2 - \lambda_1$ in radians:
$$a = \sin^2\!\left(\frac{\Delta\phi}{2}\right) + \cos(\phi_1)\cos(\phi_2)\sin^2\!\left(\frac{\Delta\lambda}{2}\right)$$
Applying the B3 floating-point domain guard (`min(1, max(0, a))` in Dart `geolocator` / worker `haversineMeters` at `deterministic-finalize-worker/index.ts:2185`):
$$a' = \min(1, \max(0, a)), \qquad c = 2\operatorname{atan2}\!\left(\sqrt{a'}, \sqrt{1 - a'}\right), \qquad d = R \cdot c$$
**Preserved Radius Conventions:**
- **Client (`workout_tracking_engine.dart:391` via `geolocator_platform_interface 4.2.8`):** $R_{\text{client}} = 6{,}378{,}137.0\,\text{m}$ (WGS84 semimajor axis $a$ [18]).
- **Backend Worker (`deterministic-finalize-worker/index.ts:2176`):** $R_{\text{worker}} = 6{,}371{,}000\,\text{m}$ (standard spherical mean radius [19]).
- **Systematic Scale Difference:** $R_{\text{client}} / R_{\text{worker}} = 6{,}378{,}137 / 6{,}371{,}000 \approx 1.0011202$ ($\approx +0.112\%$); both conventions are intentionally preserved and explicitly documented rather than arbitrarily altered.

#### 6. Input/Output Requirements
- **Inputs:** Two finite WGS84 coordinates $(\phi_1, \lambda_1)$ and $(\phi_2, \lambda_2)$ in decimal degrees.
- **Outputs:** Non-negative spherical arc length $d \ge 0$ in meters (`m`).

#### 7. Original Operating Conditions and Assumptions
Assumes spherical Earth geometry with constant radius $R$. Relative to the WGS84 ellipsoid, spherical Haversine differs from true ellipsoidal geodesic length (`Karney` [10]) by at most $\sim 0.3\%$–$0.5\%$ depending on latitude and azimuth, which is an order of magnitude smaller than consumer smartphone GNSS noise.

#### 8. Published Validation Results
Haversine is an exact spherical trigonometric identity rather than an empirical estimator. In Aetron's `WP-05` numerical verification (`WP05_SCIENTIFIC_REPRODUCTION_REPORT.md`), against analytical great-circle reference distances across 8 test geometries, maximum non-antipodal residual error was `5.98e-9 m` (`0.1113 m` near the exact antipode prior to domain clamping).

#### 9. Advantages and Limitations
- **Advantages:** Exact analytical closed-form, numerically stable for small edges, $O(1)$ time and zero iteration divergence (unlike Vincenty [20] near antipodes), identical domain safety across Dart client and Deno worker (`B3`).
- **Limitations:** Arithmetic accuracy of Haversine does **not** validate edge-admission thresholds, stationary GPS jitter accumulation (Ranacher et al. [21]), or sparse-gap bridging errors.

#### 10. Relevance to Aetron
Computes every accepted-edge distance increment on the client (`evaluateGpsUpdate`) and raw-GPS audit distance on the backend worker.

#### 11. Applicable Activity Modes
Walking, Running, and Cycling (canonical GNSS distance edges).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for spherical Haversine primitive arithmetic and the `B3` inverse-domain guard (`3c40a76`), plus `fa73536` prospective foreground `CMMotionActivity` GNSS-edge eligibility (`SC-B3` / `SC-A4`). **Explicitly unresolved (`OPEN_SELECTION` / `EVIDENCE_GAP`):**
- Minimum accepted edge thresholds (`05.02`/`05.05`: `0.35 / 0.30 / 0.30 m` W/R/C) and sparse gap speed screen (`d/dt < 0.3 m/s` when `dt > 5.0 s`, adapted from Pedrelli et al. [25] Appendix A.3 for depression mobility, `UNSOURCED` for workout edges) remain interim.
- `GnssStillnessService` edge suppression radii (`2.2/2.6/3.5 m`, `0.8 m/s`, `12.01`) remain interim.

#### 13. Differences Between Standard Definition and Aetron Implementation
Aetron wraps the mathematical primitive in activity-specific edge gating (`WorkoutTrackingEngine`), stationary suppression (`GnssStillnessService` + prospective foreground `CMMotionActivity`), and GNSS-recovery jump suppression (`78ed461`). Client and worker preserve distinct radius constants ($6{,}378{,}137\,\text{m}$ vs. $6{,}371{,}000\,\text{m}$), which affects raw audit comparisons by $+0.112\%$ while leaving canonical client distance preservation (`matchesPostgresFloat8RoundTrip`) exact.

#### 14. Existing Verification Evidence
- **Mathematical verification (`B01` / `B02`):** 8 analytical spherical cases (`<= 5.98e-9 m` non-antipode), 5/5 Vincenty Table II Rainsford comparisons, and 183 Caramaschi Dryad v6 tracks matching JS/Python references within `1.81e-8 m` (`WP05_SCIENTIFIC_REPRODUCTION_REPORT.md`).
- **Benchmark 1A (`02d353c` / `020ad38`):** Descriptive exposed cohort MAPE (`ref > 0`): `TuWienWalk` (`n=10`) `1.35%` (`Good`), `PedROAM` (`n=4`) `7.48%` (`Moderate`), `TuWienBike:all_28` `12.81%` (`Poor`, `phase_masked` `5.53%`), `Caramaschi:all_203` `16.85%` (`avail/partial`, `n=198`; host `userProfile: null` & absent iOS `CMPedometerData.distance`), `Hervanta` (`n=3`) `0.000 m`. Running lacks distance ground truth across all `680` Benchmark 1A sessions (`UNAVAILABLE`).

---

### 2.5 Fritsch–Carlson Monotone Cubic Interpolation — Display-Only Scope (`WP-06`)

**Epistemic Classification:** `Published Scientific Algorithm`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (display-only trajectory reconstruction across Walking, Running, and Cycling)

#### 1. Research Problem
When GNSS fixes drop out for $2$–$15\,\text{s}$ during outdoor workouts, connecting the flanking endpoints with a straight chord visibly cuts across curved paths, whereas unconstrained cubic splines can overshoot or oscillate wildly near flat plateaus or sharp speed changes. A shape-preserving piecewise cubic interpolant is needed strictly to reconstruct visually plausible display geometry between batch-cleaned knots without contaminating canonical distance.

#### 2. Original Publication and Full Citation
F. N. Fritsch and R. E. Carlson, "Monotone Piecewise Cubic Interpolation," *SIAM Journal on Numerical Analysis*, vol. 17, no. 2, pp. 238–246, Apr. 1980 [26].

#### 3. DOI and Accessible Source Link
- **DOI:** `10.1137/0717021` [26].
- **Accessible Link:** [SIAM J. Numer. Anal. 17(2):238–246](https://epubs.siam.org/doi/10.1137/0717021) [26].

#### 4. Mathematical Foundation
Given strictly increasing knots $t_0 < t_1 < \dots < t_n$ and values $y_k = y(t_k)$, a $C^1$ piecewise cubic Hermite interpolant $p(t)$ on $[t_k, t_{k+1}]$ is uniquely defined by endpoint values $(y_k, y_{k+1})$ and shared knot derivatives $(d_k, d_{k+1})$. Fritsch and Carlson [26] proved necessary and sufficient conditions on the normalized slope ratios $\alpha_k = d_k / \Delta_k$ and $\beta_k = d_{k+1} / \Delta_k$ (where $\Delta_k = (y_{k+1} - y_k)/(t_{k+1} - t_k)$) for $p(t)$ to be monotone on $[t_k, t_{k+1}]$. They introduced the sufficient circular region $S_2$: $\alpha_k^2 + \beta_k^2 \le 9$, radial rescaling when $(\alpha_k, \beta_k) \notin S_2$, and initialization with Bessel three-point parabolic derivatives (§4, Step 1 and Step 2A).

#### 5. Original Equation and Parameter Values
For interval widths $h_k = t_{k+1} - t_k$ and secants $\Delta_k = (y_{k+1} - y_k)/h_k$ (`fritsch_carlson_spline.dart:16-65`):
1. **Bessel Initial Slopes (§4, Step 1):**
   - Interior knots ($k = 1, \dots, n-1$):
     $$d_k = \frac{h_k \Delta_{k-1} + h_{k-1}\Delta_k}{h_{k-1} + h_k}$$
   - Left endpoint ($a=0, b=1$) and symmetric right endpoint ($a=n-1, b=n-2$):
     $$d_{\text{end}} = \frac{(2h_a + h_b)\Delta_a - h_a \Delta_b}{h_a + h_b}$$
   - Two-point fallback ($n=1$): $d_0 = d_1 = \Delta_0$.
2. **Sign and Plateau Enforcement:** For each interval $k$, if $\Delta_k = 0$ or $d_k \Delta_k < 0$, set $d_k \leftarrow 0$; if $\Delta_k = 0$ or $d_{k+1}\Delta_k < 0$, set $d_{k+1} \leftarrow 0$.
3. **Region $S_2$ Monotonicity Limiter (§4, Step 2A):** For $\Delta_k \ne 0$, let $\alpha_k = d_k/\Delta_k$ and $\beta_k = d_{k+1}/\Delta_k$. Whenever $\alpha_k^2 + \beta_k^2 > 9$:
   $$\tau_k = \frac{3}{\sqrt{\alpha_k^2 + \beta_k^2}}, \qquad d_k \leftarrow \tau_k d_k, \qquad d_{k+1} \leftarrow \tau_k d_{k+1}$$
4. **Cubic Evaluation ($u = (t - t_k)/h_k \in [0, 1]$):**
   $$p(t) = y_k + (3u^2 - 2u^3)(y_{k+1} - y_k) + h_k \Big[(u^3 - 2u^2 + u)d_k + (u^3 - u^2)d_{k+1}\Big]$$

#### 6. Input/Output Requirements
- **Inputs:** Strictly increasing timestamps $\{t_k\}$ and coordinate scalars (latitude and unwrapped longitude) from batch-cleaned `WP-02.06` knots across eligible non-stay gaps.
- **Outputs:** Display-only interpolated coordinate sequence at intermediate timestamps (`route_reconstruction_method = fritschCarlsonS2`), contributing `0.0 m` to canonical workout distance.

#### 7. Original Operating Conditions and Assumptions
Formulated for scalar 1D monotonic/piecewise-monotonic function interpolation over exact knot data [26]. Assumes knot timestamps are strictly ordered and free of wild spikes (satisfied downstream of `WP-02.06`). Does not model vehicle dynamics or road constraints inside unobserved gaps.

#### 8. Published Validation Results
Fritsch and Carlson (1980) [26] validate the algorithm mathematically and numerically on benchmark test curves, notably §5 / Fig. 4d (radiochemical/plateau test set, 10 intervals), demonstrating elimination of overshoot compared to standard cubic splines and unconstrained Bessel interpolants. The original paper does not evaluate GPS trajectories.

#### 9. Advantages and Limitations
- **Advantages:** Exact mathematical reproduction of Fritsch–Carlson §4 S2 with zero fitted parameters; prevents cubic overshoot across stationary plateaus and sharp axis reversals; preserves antimeridian ($\pm 180^\circ$) continuity via longitude unwrapping.
- **Limitations:** Scalar separation of $\phi(t)$ and $\lambda(t)$ means coordinate-wise monotonicity does not guarantee minimum-curvature 2D path length on arbitrary turns; cannot reconstruct an unrecorded detour inside a real GNSS outage.

#### 10. Relevance to Aetron
Provides a single source-verified, overshoot-free display reconstruction method across all three sports after batch outlier cleaning (`WP-02.06`), unifying Walking, Running, and Cycling display routes (`WP06_METHOD_SELECTION.md`).

#### 11. Applicable Activity Modes
Walking, Running, and Cycling (post-workout display geometry only).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for display-only Fritsch–Carlson S2 across Walking, Running, and Cycling (`COMPONENT_SELECTION_LOCKS_20261205.md`). Gap eligibility (`2–15 s` non-stay gaps) and display-only ownership (`0` canonical meters) are locked engineering boundaries; Cycling's earlier `Kinematic Hermite` (`monotonePchip`) variant is superseded in canonical runtime by S2.

#### 13. Differences Between Original Method and Aetron Implementation
Aetron applies the 1D Fritsch–Carlson S2 spline independently to latitude $\phi(t)$ and unwrapped longitude $\lambda_{\text{unwrapped}}(t)$ (followed by rewrapping to $[-180^\circ, 180^\circ]$ across $\pm 180^\circ$), restricts execution to eligible `2–15 s` gaps on `WP-02.06` cleaned knots, and isolates output strictly to display/audit metadata (`workout_session_finalizer.dart`).

#### 14. Existing Verification Evidence
- **Paper reproduction (`Y'` / `Z1`, `fritsch_carlson_paper_benchmark_test.dart`):** On Fritsch & Carlson Fig. 4d (10 intervals × 100 samples), runtime matches independent reference within `<= 1e-10`, preserving all flat plateaus and monotonicity bounds. Antimeridian `179.9999° -> -179.9999°` crossing verified.
- **Matched masked-gap studies (`WP06_METHOD_SELECTION.md`):** On TU Wien Walking (`11,189` masked epochs), S2 achieves MAE `1.992 m` / RMSE `2.245 m` / P95 `3.794 m` (and `2.325 m` RMSE on $\ge 60^\circ$ turns vs `2.558 m` Linear); on TU Wien Cycling (`4,640` masked epochs), S2 achieves MAE `3.590 m` / RMSE `4.454 m` / P95 `8.620 m` (and on PedROAM Walking `12,305` masked epochs, Linear achieves lower overall RMSE `15.860 m` vs `15.929 m` S2, while S2 is lower on $\ge 60^\circ$ turns `8.082 m` vs `8.136 m`). Real gaps in TU Wien Cycling lack interior RTK coordinates (`120` missing interior epochs), and Running lacks matched GNSS position truth.
- **Benchmark 1A (`02d353c` / `020ad38`):** With `WP-02.06` MovingPandas upstream, `TuWienBike:phase_code_masked` mean reconstruction RMSE shifted `4.424 m -> 4.621 m` (`n=10`), `phase_masked` remained `3.379 m` (`n=4`), and `1` additional Cycling trace (`cycling/phase/dataset_06/Google Pixel 9 Pro`) became eligible (`290` S2 points), with `0` changes to canonical distance.

---

## 3. Diagnostic-Only and Comparative GNSS Methods (Non-Canonical)

Consistent with Section 5 of the research governance protocol, diagnostic-only methods are strictly separated from locked canonical runtime selections:

1. **Normalized Innovation Squared & Adaptive Kalman Filtering (`WP-03`, `WP-04` — `DIAGNOSTIC_ONLY`):**
   - **Piché (2016) NIS (`10.1002/acs.2571` Eq. 7 [29]):** Defines the quadratic consistency statistic $q_k = \nu_k^\top S_k^{-1} \nu_k \sim \chi^2_m$ for innovation $\nu_k$ and innovation covariance $S_k$. Aetron verified 20,000 2D NIS fixture calculations within `<= 1e-10` and repaired the heading-EKF East/North projection frame (`1.928345... -> 1.928346...`). However, full Piché Table 1–2 simulation reproduction remains incomplete, and Aetron's EKF gate bands (`<= 5.991`, `(5.991, 13.816]`, `> 13.816` with 4th-fix re-anchor), process noise std (`0.6`, `1.2`, `0.5`), turn-rate inflation (`> 15°/s`), low-speed deadband (`< 1.2 m/s`), and Cartesian CV bounds (`1.0 m/s²`, `[1.0, 2500.0] m²`) remain `UNSOURCED`. Both `ekf4State` and `cartesianCv` (alongside Kalman [30], Joseph-form covariance [31], IAE [32], and IGG-III [33]) are bypassed in default D1 runtime and retained solely for diagnostic environment overrides (`gps_smoothing_service.dart:88-108`).
2. **One Euro Filter (`WP-04` — `DIAGNOSTIC_ONLY`):**
   - **Casiez, Roussel, & Vogel (2012) (`10.1145/2207676.2208639` [34]):** Speed-adaptive causal low-pass filter ($\alpha = 1/(1 + \tau/T_e)$, $\tau = 1/(2\pi f_c)$, $f_c = f_{c,\min} + \beta |\hat{\dot{x}}|$). Using pinned author constructor defaults (`mincutoff = 1 Hz`, `beta = 0`, `dcutoff = 1 Hz`), Aetron reproduced 30 irregular/zero-time Python vector outputs within `<= 1e-12` (`wp0304_b2_position_selection_20261205.json`). Because `beta = 0` reduces to a fixed 1 Hz low-pass filter and the locked `acceptedGnss` contract requires no additional coordinate smoother, One Euro is retained strictly as a `DIAGNOSTIC_ONLY` test helper (and worsened Walking/native Cycling MAE and P95 on TU Wien development screens relative to `acceptedGnss`).

---

## 4. Comparative Literature Tables (Group A)

### Table A1 — Trajectory Preprocessing & Outlier Detection Methods (`WP-02`)

| Method / Source | Epistemic Class | Causality | Core Criterion & Parameters | Primary Published Validation | Suitability & Disposition in Aetron (`02d353c`) |
|---|---|---|---|---|---|
| **MovingPandas `OutlierCleaner`** (Graser [8], [9]; Karney [10]) | Published Algorithm | Offline (whole-trace $Q_{0.95}$) | $v_{\max} = 3 \times Q_{0.95}$ consecutive WGS84 geodesic speeds; last-retained anchor | Library contract tests (`cd2ecb87`); no workout MAE table published | **`LOCKED_SELECTION` (WP-02.06 offline batch)** — zero fitted parameters, BSD-3-Clause, `12/12` source/integration parity (`5b030eb`). |
| **MovingPandas `IqrCleaner`** (Graser [8], [9]) | Published Algorithm | Offline | Upper/lower quartile fences with $\alpha = 3$ on speed column | Library contract tests | Rejected for batch replacement; clipped lower-error matched RTK fixes and worsened retained RMSE on TU Wien W/C (`C02-IQR`). |
| **TRDM** (Chen et al. [14]) | Published Algorithm | Offline iterative | Cubic smoothing spline trend + residual outlier scoring; $\ge 100$ pts/segment recommended | Authors report outlier comparison gains on vehicle/pedestrian & 10 RTK sim tracks | `BLOCKED` for batch (`C02-TRDM`); `REJECTED` for live (non-causal; pinned adaptive parameter pipeline unavailable). |
| **`pracma` Centered Hampel** | Published Software | Offline centered ($2k+1$) | Local median + $1.4826 \times \text{MAD}$, $t_0 = 3$, unspecified $k$ | None for GNSS workouts | `REJECTED` live / `BLOCKED` batch (`B1-HAMPEL-PRACMA`); requires future samples, unspecified $k$, GPL ($\ge 3$) review. |
| **Aetron P01 Live Kinematic Rules** | Interim Engineering Heuristic | Causal (live) | `3.5/8.0/22.0 m/s`, `2.5/4.5/6.0 m/s²`, accuracy `25/25/30 m`, reversals `140°/130°` | None (internal development) | `UNSOURCED — interim` (`02.01/.02/.04`); retained provisionally pending labeled causal outlier/turn cohort. |

### Table A2 — GNSS Distance & Geodesic Estimation Methods (`WP-05`)

| Method / Source | Epistemic Class | Scale / Metric | Target Domain & Reference | Published Validation (Verbatim Scope) | Suitability & Disposition in Aetron (`02d353c`) |
|---|---|---|---|---|---|
| **Spherical Haversine** (Robusto [16]; Sinnott [17]; WGS84 [18]; Moritz [19]) | Standard Math | $R = 6{,}378{,}137\,\text{m}$ (client) / $6{,}371{,}000\,\text{m}$ (worker) | General spherical arc length | Exact spherical identity (`<= 5.98e-9 m` analytical check) | **`LOCKED_SELECTION` (WP-05 math)** — closed-form, $O(1)$, domain-guarded (`B3`); edge rules (`05.02/.05`) remain interim. |
| **Karney Ellipsoidal Geodesic** (`GeographicLib` [10]) | Published Algorithm | WGS84 ($a = 6{,}378{,}137\,\text{m}$, $1/f = 298.257223563$) | Global ellipsoidal inverse | $\sim 15\,\text{nm}$ accuracy globally including antipodes [10] | **`LOCKED_SELECTION` inside `WP-02.06` (`MovingPandasOutlierCleaner`)** via `aetron_geodesic`. |
| **Salvi 6MWT Distance** [22] | Published Algorithm | Phone positioning fix selection | Clinical outdoor 6-Minute Walk Test | 30 outdoor trials: MAE `13.39 m`, bias `-0.80 m`, $r = 0.99$ [22] | `EVIDENCE_GAP` (`C05-SALVI`); 6MWT clinical protocol does not transfer to Running/Cycling or sparse workout edges. |
| **Caramaschi 6MWT Quality** [24] | Published Study | Baseline vs. Quality-Score Selection (QSS) | Smartphone outdoor 6MWT | 169 trials: Baseline `9.12%` (`36.50 m`), QSS `11.77%` (`51.06 m`) [24] | Comparative benchmark evidence (`WP05_SCIENTIFIC_REPRODUCTION_REPORT.md`); not a cross-mode runtime rule. |
| **Ogris GNSS Filtering** [23] | Published Algorithm | Filtered 6MWT distance | Mobile 6MWT | Reduced relative error `4.5% -> 2.0%` [23] | Original artifacts unavailable; Walking 6MWT scope only. |

### Table A3 — Shape-Preserving Gap Interpolation Methods (`WP-06`)

| Method / Source | Epistemic Class | Continuity & Monotonicity | Parameter / Derivative Rule | Published / Matched Development Behavior | Suitability & Disposition in Aetron (`02d353c`) |
|---|---|---|---|---|---|
| **Fritsch–Carlson S2** [26] | Published Algorithm | $C^1$, monotone via $\alpha^2+\beta^2 \le 9$ | Bessel endpoint & interior slopes + radial S2 scaling | Reproduces Fig. 4d (`<= 1e-10`); lower $\ge 60^\circ$ turn RMSE on TU Wien W (`2.325 m`) & PedROAM W (`8.082 m`) vs Linear (`2.558 m`, `8.136 m`) | **`LOCKED_SELECTION` (WP-06 W/R/C display-only)** — zero fitted parameters, overshoot-free, `0 m` canonical distance. |
| **Fritsch–Butland `DPCHIM`** [27] | Published Algorithm | $C^1$, local monotone | Harmonic weighted derivative (Eq. 5 [27]) | `DPCHQ3` `9/9` (`9.6974e-10`); TU Wien W overall RMSE `2.241 m` vs S2 `2.245 m` | Validated comparator; marginally higher turn RMSE than S2 on TU Wien W $\ge 60^\circ$ (`2.366` vs `2.325 m`). |
| **Linear Interpolation** (McCool et al. [28]) | Standard Math / Published Study | $C^0$, trivial chord | Affine between endpoints | Lowest overall RMSE on PedROAM W (`15.860 m` vs S2 `15.929 m`) and short 3–5 s masked gaps; distorts $\ge 60^\circ$ turns | Retained as mathematical comparator; S2 preferred for shape-preserving turns in `2–15 s` gaps. |

---

## 5. Rationale for Initial Group A Selection

The locked Group A selections (`WP-01`, `WP-02.06`, `WP-04 acceptedGnss`, `WP-05` Haversine, `WP-06` S2) were chosen under Aetron's suitability and source-fidelity framework rather than retrospective development-error optimization:
1. **Zero Fabricated Noise or Tuning Parameters:** Replacing Running Heading AEKF and Cycling Cartesian CV with `acceptedGnss` (`D1`) and replacing the 5-point coordinate median with MovingPandas `OutlierCleaner` (`SC-B2`) eliminated unsourced $Q/R/P$/NIS tuning parameters while acknowledging higher Cycling spike tails (`50.759 m`).
2. **Sensor Contract Realism:** Smartphone Core Location provides scalar horizontal accuracy, not calibrated East/North covariance matrices or raw satellite observables, making `acceptedGnss` + Haversine edge accumulation + S2 display reconstruction technically matched to available iOS/Android interfaces.
3. **Strict Causality vs. Batch Isolation:** Real-time display (`WP-04`) and canonical distance (`WP-05`) are strictly causal, whereas non-causal `MovingPandas` `OutlierCleaner` (`WP-02.06`) and `Fritsch–Carlson S2` (`WP-06`) execute solely during post-workout finalization without adding canonical meters.

---

## 6. References (Group A)

[2] Apple Inc., "Core Location: `CLLocation` and `CLLocationManager`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/corelocation/cllocation  
[3] Apple Inc., "Core Motion: `CMPedometer`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/coremotion/cmpedometer  
[4] Apple Inc., "Core Motion: `CMPedometerData.distance`, `CMPedometerData.currentCadence`, and `CMPedometer.isDistanceAvailable()`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/coremotion/cmpedometerdata/distance  
[6] Google LLC, "Android Developers: `android.location.Location`," Android SDK Reference. [Online]. Available: https://developer.android.com/reference/android/location/Location  
[7] Google LLC, "Android Developers: `android.hardware.Sensor#TYPE_STEP_COUNTER`," Android SDK Reference. [Online]. Available: https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER  
[8] A. Graser, "MovingPandas: Efficient Structures for Movement Data in Python," *GI_Forum*, vol. 7, no. 1, pp. 54–68, 2019, doi: 10.1553/giscience2019_01_s54.  
[9] MovingPandas Developers, "MovingPandas v0.23.0 `OutlierCleaner` (`trajectory_cleaner.py`)," GitHub, commit `cd2ecb87f269ebcdeb392ef4af6948dc8e224b38`, BSD-3-Clause, 2026. [Online]. Available: https://github.com/movingpandas/movingpandas/blob/cd2ecb87f269ebcdeb392ef4af6948dc8e224b38/movingpandas/trajectory_cleaner.py  
[10] C. F. F. Karney, "Algorithms for Geodesics," *Journal of Geodesy*, vol. 87, no. 1, pp. 43–55, 2013, doi: 10.1007/s00190-012-0578-z.  
[12] Y. Zheng, L. Zhang, X. Xie, and W.-Y. Ma, "Mining Interesting Locations and Travel Sequences from GPS Trajectories," in *Proc. 18th Int. Conf. World Wide Web (WWW '09)*, 2009, pp. 791–800, doi: 10.1145/1526709.1526816.  
[14] X.-J. Chen, T. Cui, J. Fu, J. Peng, and J. Shan, "Trend-Residual Dual Modeling for Detection of Outliers in Low-Cost GPS Trajectories," *Sensors*, vol. 16, no. 12, art. no. 2036, 2016, doi: 10.3390/s16122036.  
[16] C. C. Robusto, "The Cosine-Haversine Formula," *The American Mathematical Monthly*, vol. 64, no. 1, pp. 38–40, Jan. 1957, doi: 10.2307/2309088.  
[17] R. W. Sinnott, "Virtues of the Haversine," *Sky and Telescope*, vol. 68, no. 2, pp. 158–159, Aug. 1984.  
[18] National Geospatial-Intelligence Agency, *Department of Defense World Geodetic System 1984: Its Definition and Relationships with Local Geodetic Systems*, NGA.STND.0036_1.0.0_WGS84, Jul. 2014.  
[19] H. Moritz, "Geodetic Reference System 1980," *Journal of Geodesy*, vol. 74, no. 1, pp. 128–133, 2000, doi: 10.1007/s001900050278.  
[20] T. Vincenty, "Direct and Inverse Solutions of Geodesics on the Ellipsoid with Application of Nested Equations," *Survey Review*, vol. 23, no. 176, pp. 88–93, 1975, doi: 10.1179/sre.1975.23.176.88.  
[21] P. Ranacher, R. Brunauer, W. Trutschnig, S. Van der Spek, and S. Reich, "Why GPS Makes Distances Bigger Than They Are," *Int. J. Geogr. Inf. Sci.*, vol. 30, no. 2, pp. 316–333, 2016, doi: 10.1080/13658816.2015.1086924.  
[22] D. Salvi, E. Poffley, E. Orchard, and L. Tarassenko, "The Mobile-Based 6-Minute Walk Test: Usability Study and Algorithm Development and Validation," *JMIR mHealth and uHealth*, vol. 8, no. 1, e13756, 2020, doi: 10.2196/13756.  
[23] M. Ogris, K. Edegger, A. Rzepka, A. Ziegl, and G. Schreier, "Improved Global Navigation Satellite System Filtering Methods for the Mobile Six-Minute Walk Test," *Current Directions in Biomedical Engineering*, vol. 8, no. 2, pp. 221–224, 2022, doi: 10.1515/cdbme-2022-1057.  
[24] S. Caramaschi, C. M. Olsson, E. Orchard, J. Molloy, and D. Salvi, "Assessing the Effect of Data Quality on Distance Estimation in Smartphone-Based Outdoor 6MWT," *Sensors*, vol. 24, no. 8, art. no. 2632, 2024, doi: 10.3390/s24082632.  
[25] P. Pedrelli et al., "Monitoring Changes in Depression Severity Using Wearable and Mobile Sensors," *Frontiers in Psychiatry*, vol. 11, art. no. 584711, 2020, doi: 10.3389/fpsyt.2020.584711.  
[26] F. N. Fritsch and R. E. Carlson, "Monotone Piecewise Cubic Interpolation," *SIAM J. Numer. Anal.*, vol. 17, no. 2, pp. 238–246, Apr. 1980, doi: 10.1137/0717021.  
[27] F. N. Fritsch and J. Butland, "A Method for Constructing Local Monotone Piecewise Cubic Interpolants," *SIAM J. Sci. Stat. Comput.*, vol. 5, no. 2, pp. 300–304, 1984, doi: 10.1137/0905021.  
[28] D. McCool, P. Lugtig, and B. Schouten, "Maximum Interpolable Gap Length in Missing Smartphone-Based GPS Mobility Data," *Transportation*, vol. 51, pp. 297–327, 2024, doi: 10.1007/s11116-022-10328-2.  
[29] R. Piché, "Online Tests of Kalman Filter Consistency," *Int. J. Adapt. Control Signal Process.*, vol. 30, no. 1, pp. 115–124, Jan. 2016, doi: 10.1002/acs.2571.  
[30] R. E. Kalman, "A New Approach to Linear Filtering and Prediction Problems," *J. Basic Eng.*, vol. 82, no. 1, pp. 35–45, 1960, doi: 10.1115/1.3662552.  
[31] R. S. Bucy and P. D. Joseph, *Filtering for Stochastic Processes with Applications to Guidance*. New York, NY, USA: Interscience Publishers, 1968.  
[32] A. H. Mohamed and K. P. Schwarz, "Adaptive Kalman Filtering for INS/GPS," *J. Geodesy*, vol. 73, no. 4, pp. 193–203, 1999, doi: 10.1007/s001900050236.  
[33] Y. Yang, H. He, and G. Xu, "Adaptively Robust Filtering for Kinematic Geodetic Positioning," *J. Geodesy*, vol. 75, no. 2–3, pp. 109–116, 2001, doi: 10.1007/s001900000157.  
[34] G. Casiez, N. Roussel, and D. Vogel, "1€ Filter: A Simple Speed-Based Low-Pass Filter for Noisy Input in Interactive Systems," in *Proc. SIGCHI Conf. Human Factors in Computing Systems (CHI '12)*, 2012, pp. 2527–2530, doi: 10.1145/2207676.2208639.  
