# Group C Literature Review — Context & Orchestration (`WP-12`–`WP-14`)

**Document Version:** v1.0 — Initial Coordinated Core Engine (`02d353c983696beb4e8750a4ba61508e99232b4a`)  
**Executable Runtime Pin:** `fa735368f82cff585f20645918f6b305e7409467` (incorporating `SC-B3` Apple platform motion contract and `SC-A4` shared motion dependency closure; Benchmark 1A characterization at `020ad38`)  
**Parent Chapter:** [LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md](LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md)  
**Scientific Status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`**. Component locks cover scoped platform transport (`fa73536`), solar elevation/twilight verification, and exclusive source-ownership engineering (`WP-14`), while scientific short-stop classification (`WP-12.01`: `SHL` stillness F1 = `17.20%`) and iOS light-free indoor/outdoor classification (`WP-13.02–.05`: `SHL` indoor F1 = `0.00%`) remain `BLOCKED` / `OPEN_SELECTION`.

---

## 1. Group Overview and Component Relationships

Group C translates environmental, solar, and motion-state context into source-ownership decisions without distorting canonical measurements:

1. **`WP-12` (Motion Stillness & Auto-Pause):** Combines a locked engineering Auto-Pause timer workflow (`3 s` step fallback, `8 s` indoor watchdog), an `B4`-isolated interim accepted-fix stillness module (`GnssStillnessService`, `12.01` thresholds unsourced), and a newly locked conditional Apple foreground `CMMotionActivity` contract (`fa73536`) restricted strictly to prospective contiguous GNSS edges.
2. **`WP-13` (Indoor/Outdoor Context):** Combines a verified astronomical NOAA/USNO civil twilight calculator ($-6^\circ$ geometric solar elevation) and guarded sensor acquisition (`B5` `a7fd356`) with an interim advisory classifier (`13.02–13.05` HMM/MLP weights unsourced). Advisory IOD output never overrides canonical distance ownership.
3. **`WP-14` (Measurement-Source Orchestration):** Enforces Aetron's system-engineering rule of **single canonical distance owner per epoch** across mutually exclusive GNSS (`WP-05`) and pedestrian step (`WP-11`) lanes, suppresses GNSS-recovery jump edges (`78ed461`), preserves Walking auxiliary-to-OS step streams (`2073864`), excludes pedestrian metrics from Cycling, and preserves `SC-A4` isolation between foreground `CMMotionActivity` and Group B step lanes.

```mermaid
flowchart LR
    CMA["WP-12: Apple Foreground CMMotionActivity<br/>(fa73536 LOCKED Transport Contract)"] --> EdgeGate{"Prospective Contiguous<br/>GNSS Edge?<br/>(hasGap=false, start >= receipts)"}
    Still["WP-12: GnssStillnessService<br/>(B4 Isolated; Thresholds Interim 12.01)"] --> EdgeSuppress["GNSS Edge Suppression &<br/>Moving-Time Accounting"]
    EdgeGate -->|"Yes: stationary=true"| EdgeSuppress
    EdgeGate -->|"SC-A4: REJECTED for Group B / Auto-Pause"| Abstain["No effect on WP-07..11 or step_fallback"]

    NOAA["WP-13: NOAA/USNO Solar -6 deg<br/>(LOCKED_SELECTION)"] --> IOD["WP-13: Advisory IOD Classifier<br/>(HMM/MLP Interim 13.02-.05;<br/>BLOCKED for full-model replacement)"]
    IOD -->|"Advisory label only<br/>(never owns meters)"| WP14

    GNSS["WP-05 Accepted GNSS Edges"] --> WP14{"WP-14: Exclusive Lane Orchestrator<br/>(LOCKED Engineering Ownership)"}
    EdgeSuppress --> WP14
    StepLane["WP-11 Step Lane<br/>(Pratama / CMPedometer / unavailable)"] -->|"Outage / step_fallback (W/R only;<br/>78ed461 recovery guard)"| WP14
    WP14 --> Canonical["Single Canonical Distance & Time Owner<br/>(0 double-counting; Cycling = GNSS-only)"]
```

---

## 2. Locked and Source-Verified Group C Components

### 2.1 Scoped Apple Core Motion Evidence (`CMMotionActivity`, `WP-12`)

**Epistemic Classification:** `Official Platform API Contract` + `Aetron Engineering Support Contract`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` for iOS foreground transport and prospective contiguous GNSS-edge stationary cue (`fa73536`, `SC-B3`, `SC-A4`); `WP-12` overall `PARTIALLY_LOCKED` (`12.01` scientific stillness `OPEN_SELECTION`)

#### 1. Research Problem
Accepted-fix GNSS stillness rules (`GnssStillnessService`, `0.8 m/s`, `2.2/2.6/3.5 m` radii) rely on interim geometric thresholds that perform poorly on slow/stationary classification (`SHL` Running stillness F1 = `17.20%`) and can mistake stationary GNSS drift for motion. At the same time, standard daily-mobility stay detectors (`StopFinder` [56], `STAGA` [55]) require future trajectory context or $>63\,\text{s}$ dwells incompatible with live workouts. Aetron evaluated whether Apple's built-in `CMMotionActivity` updates could supply source-faithful stationary cues without inventing classifier weights, confidence cutoffs, or expiries, and determined the exact causal boundary within which those cues are valid (`SC-A4`).

#### 2. Original Publication and Full Citation
Apple Inc., *Core Motion Framework: `CMMotionActivity` and `CMMotionActivityManager` (`startActivityUpdates(to:withHandler:)`, `authorizationStatus()`)*, Apple Developer Documentation [5].

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (proprietary platform API specification).
- **Accessible Link:** [Apple `CMMotionActivity`](https://developer.apple.com/documentation/coremotion/cmmotionactivity) [5].

#### 4. Mathematical Foundation
Apple's internal motion-activity classifier operates on device motion coprocessor signals; its feature extraction, windowing, model weights, and transition latencies are unpublished vendor internals. At the Aetron interface (`motion_activity_evidence_service.dart:9-219`), platform observations are modeled as Boolean flag tuples $(b_{\text{stat}}, b_{\text{walk}}, b_{\text{run}}, b_{\text{cyc}}, b_{\text{auto}}, b_{\text{unk}})$ with ordinal confidence $c \in \{0, 1, 2\}$, source start timestamp $t_{\text{start}}$, native receipt timestamp $t_{\text{native}}$, and Dart receipt timestamp $t_{\text{app}}$, mapped to three-valued evidence $E \in \{\text{stationary}, \text{nonStationary}, \text{unavailable}\}$.

#### 5. Original Equation and Parameter Values
No internal classifier coefficients or thresholds exist in Apple's public specification, and Aetron applies **zero** confidence cutoffs, expiry timers, or rate filters (`AetronMotionActivityPlugin.swift:5-86`, `motion_activity_evidence_service.dart:64-74,195-210`):
1. **Flag Interpretation (`MotionActivityObservation.evidence`):**
   $$E = \begin{cases} \text{unavailable}, & \text{if } b_{\text{unk}} \lor \big(b_{\text{stat}} \land (b_{\text{walk}} \lor b_{\text{run}} \lor b_{\text{cyc}})\big) \lor \neg\text{any\_flag} \\ \text{stationary}, & \text{if } b_{\text{stat}} \land \neg(b_{\text{walk}} \lor b_{\text{run}} \lor b_{\text{cyc}}) \\ \text{nonStationary}, & \text{if } b_{\text{walk}} \lor b_{\text{run}} \lor b_{\text{cyc}} \lor b_{\text{auto}} \end{cases}$$
   Note that `stationary + automotive` is explicitly permitted as `stationary` (stopped vehicle at a traffic light per Apple documentation [5]), whereas `stationary + locomotion` (walking/running/cycling) and all-false flags abstain as `unavailable`.
2. **Prospective Contiguous Edge Eligibility (`evidenceForEdge`):** Given a contiguous admitted GNSS edge $[t_a, t_b]$ ($t_b > t_a$, `hasGap == false`, `recoveringFromSteps == false`, `shouldBreakRouteForDisplay == false`), the native cue is eligible iff:
   $$\text{available} = \text{true} \;\land\; t_a \ge t_{\text{native}} \;\land\; t_a \ge t_{\text{app}}$$
   When $E = \text{stationary}$ and eligible, `nativeStationary` suppresses that GNSS edge's distance credit and positive GNSS moving-time support (`record_providers.dart:2321-2364`).

#### 6. Input/Output Requirements
- **Inputs:** Active foreground iOS state (`UIApplication.shared.applicationState == .active`), `CMMotionActivityManager.isActivityAvailable()`, authorized Motion & Fitness permission, and `com.aetron.app/motion_activity` events.
- **Outputs:** Scoped `GnssStillnessEvidence` for prospective contiguous GNSS edges, plus local-only version-1 `platform_motion_activity` audit envelope in `routeMatchMetricsJson`.

#### 7. Original Operating Conditions and Assumptions
`startActivityUpdates(to:withHandler:)` delivers the current state and subsequent transitions on a best-effort, change-driven basis during foreground execution [5]. Suspended/backgrounded apps do not receive live continuous callbacks; Aetron deliberately invalidates the cue (`inactive`) on `willResignActiveNotification`, restarts on `didBecomeActiveNotification`, and performs zero suspended-history backfill (`queryActivityStarting`) so stale background states never contaminate prospective edges.

#### 8. Published Validation Results
Not published (Apple does not publish workout precision/recall/F1 or transition-latency tables for `CMMotionActivity`).

#### 9. Advantages and Limitations
- **Advantages:** Zero invented Aetron thresholds (`Binding Source-Fidelity Rule`); handles overlapping Apple activity flags faithfully; preserves raw source payloads locally (`Isar`) while recursively stripping them from cloud/field-client projection (`withoutLocalEvidence`); prevents stale background cues via native generation tokens.
- **Limitations:** Foreground-only (invalidates when screen locks); change-driven coarse confidence (`0/1/2`) lacks slow-walking sensitivity guarantees; incompatible with 10 s `Forest Oak` bouts, delayed OS step batches, offline IMU cohorts (`ShakeUnlock`, `OxfordWPD`, `SHL`), and Android (`SC-A4`); physical iPhone short-stop specificity/latency remains `DEVICE_EVIDENCE` (Benchmark 2 `NOT TESTED`).

#### 10. Relevance to Aetron
Provides an additional source-contract stationary veto on contiguous foreground iOS GNSS edges without adding unsourced heuristic parameters (`SC-B3`), while `SC-A4` cleanly protects Group B step lanes and `step_fallback`/Auto-Pause from incompatible foreground activity gating.

#### 11. Applicable Activity Modes
Walking, Running, and Cycling (solely on prospective contiguous foreground iOS GNSS edges).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` at `fa73536` (`SC-B3` + `SC-A4`) for foreground platform transport, local-only custody, and contiguous GNSS-edge suppression. **Explicitly excluded (`SC-A4` `REJECTED`):** `WP-09` step suppression, `WP-07`/`WP-08` step counts, `WP-10` cadence, `WP-11` step distance, `WP-12` Auto-Pause gating, and `WP-14` `step_fallback`/`78ed461` recovery. **Explicitly unresolved (`WP-12` overall `PARTIALLY_LOCKED`):** Interim `GnssStillnessService` (`12.01`: `0.8 m/s`, `2.2/2.6/3.5 m` radii) remains `OPEN_SELECTION`.

#### 13. Differences Between Platform Contract and Aetron Implementation
Aetron enforces foreground-only `willResignActiveNotification` invalidation (no suspended-history backfill), generation-guarded stream restart, strict `start >= max(t_native, t_app)` causal edge bracketing, and local-only JSON custody stripping on cloud sync (`WP12_PLATFORM_MOTION_CONTRACT_20261205.md`).

#### 14. Existing Verification Evidence
- **Contract & custody (`SC-B3`, `SC-A4`):** `9` targeted native/codec tests, `35` independent checks (including NaN/malformed boundary inputs and `withoutLocalEvidence` cloud-strip tests), `4/4` `test/sc_a4_shared_motion_dependency_test.dart` cross-component tests, and iOS builds pass (`wp12_platform_motion_integration_20261205.json`, `SC_A4_SHARED_MOTION_DEPENDENCY_20261205.md`).
- **Benchmark 1A (`02d353c` / `020ad38`):** Host offline cohorts emit no live `CMMotionActivity` events (`available: false`), so `0` GNSS distances changed in Benchmark 1A; interim `12.01` `SHL` Running stillness F1 remains `0.1720` (`TP 164, FP 1,562, FN 17`). Physical iPhone delivery remains Benchmark 2 `NOT TESTED`.

---

### 2.2 NOAA/USNO Civil Twilight Calculation (`WP-13`)

**Epistemic Classification:** `Standard Physical / Astronomical Specification`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (solar elevation equation, $-6^\circ$ civil twilight boundary, and advisory ownership; `WP-13` overall `PARTIALLY_LOCKED` due to interim HMM/MLP IOD weights `13.02–.05`)

#### 1. Research Problem
Indoor/outdoor classifiers that incorporate ambient light (`lux`) or daytime heuristics require an accurate, location- and UTC-time-aware distinction between daytime and astronomical/civil darkness so nighttime outdoor runs are not misclassified as indoor due to low ambient light. Hardcoded clock hours (e.g., `06:00–18:00`) fail across latitudes, seasons, and longitudes.

#### 2. Original Publication and Full Citation
- **Astronomical Foundation:** J. Meeus, *Astronomical Algorithms*, 2nd ed. Richmond, VA, USA: Willmann-Bell, 1998 [52].
- **Solar Ephemeris Algorithm:** National Oceanic and Atmospheric Administration (NOAA) Global Monitoring Laboratory, *Solar Calculation Details (`NOAA_Solar_Calculations_day.ods`, 1901–2099)* [53].
- **Civil Twilight Boundary:** U.S. Naval Observatory (USNO) Astronomical Applications Department, *Rise, Set, and Twilight Definitions* [54].

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (standard astronomical specification / government technical reference).
- **Accessible Links:** [NOAA GML Solar Calculation Details](https://gml.noaa.gov/grad/solcalc/calcdetails.html) [53]; [USNO Rise, Set, and Twilight Definitions](https://aa.usno.navy.mil/faq/RST_defs) [54].

#### 4. Mathematical Foundation
Using low-precision solar orbital elements derived from Meeus [52] and tabulated in NOAA's daily spreadsheet (`Calculations` columns `F–V` and `AB–AE`) [53], the sun's apparent ecliptic longitude $\lambda_{\text{app}}$, obliquity of the ecliptic $\varepsilon$, solar declination $\delta$, and equation of time $\text{EoT}$ are computed from the Julian century $T$ since J2000.0. Combining $\text{EoT}$ with observer longitude $\lambda_{\text{obs}}$ yields true solar time and solar hour angle $H$, from which spherical trigonometry gives solar zenith angle $\theta_z$ and geometric solar elevation $h = 90^\circ - \theta_z$. USNO [54] defines **civil twilight** as occurring when the **geometric center** of the sun is $6^\circ$ below an unobstructed horizon ($h = -6^\circ$, $\theta_z = 96^\circ$), evaluated without atmospheric refraction or solar semi-diameter offsets.

#### 5. Original Equation and Parameter Values
Exact implementation in `lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart:477-536` (valid UTC years `1901–2099`, $|\phi| \le 90^\circ$, $|\lambda_{\text{obs}}| \le 180^\circ$):
1. **Julian Day and Century:**
   $$JD = 2440587.5 + \frac{t_{\mu\text{s}}}{8.64 \times 10^{10}}, \qquad T = \frac{JD - 2451545.0}{36525}$$
2. **Orbital Elements & Apparent Longitude ($\text{rad}$ / $\text{deg}$):**
   $$L_0 = (280.46646 + T(36000.76983 + 0.0003032\,T)) \bmod 360^\circ$$
   $$M = (357.52911 + T(35999.05029 - 0.0001537\,T)) \cdot \frac{\pi}{180}$$
   $$e = 0.016708634 - T(0.000042037 + 0.0000001267\,T)$$
   $$C = \sin(M)(1.914602 - T(0.004817 + 0.000014\,T)) + \sin(2M)(0.019993 - 0.000101\,T) + 0.000289\sin(3M)$$
   $$\Omega = (125.04 - 1934.136\,T)\cdot\frac{\pi}{180}, \qquad \lambda_{\text{app}} = (L_0 + C - 0.00569 - 0.00478\sin\Omega)\cdot\frac{\pi}{180}$$
3. **Obliquity, Declination, and Equation of Time ($\text{min}$):**
   $$\varepsilon_0 = 23^\circ + \frac{26' + (21.448 - T(46.815 + T(0.00059 - 0.001813\,T)))/60}{60}$$
   $$\varepsilon = (\varepsilon_0 + 0.00256\cos\Omega)\cdot\frac{\pi}{180}, \qquad \delta = \arcsin(\sin\varepsilon \sin\lambda_{\text{app}}), \qquad y = \tan^2(\varepsilon/2)$$
   $$\text{EoT} = \frac{4}{\pi/180}\Big[y\sin(2L_0) - 2e\sin M + 4ey\sin M\cos(2L_0) - 0.5y^2\sin(4L_0) - 1.25e^2\sin(2M)\Big]$$
4. **Solar Hour Angle & Geometric Elevation ($^\circ$):**
   $$\text{TST} = (t_{\text{UTC,min}} + \text{EoT} + 4\lambda_{\text{obs}}) \bmod 1440, \qquad H = \left(\frac{\text{TST}}{4} - 180\right)\cdot\frac{\pi}{180}$$
   $$\cos\theta_z = \sin\phi\sin\delta + \cos\phi\cos\delta\cos H, \qquad h = 90^\circ - \frac{180}{\pi}\arccos\!\big(\operatorname{clamp}(\cos\theta_z, -1, 1)\big)$$
   **Civil Twilight Night Flag:** `isNightTime = true` iff `hasDaytimeContext && h <= -6.0`.

#### 6. Input/Output Requirements
- **Inputs:** Finite WGS84 latitude $\phi \in [-90^\circ, 90^\circ]$, longitude $\lambda_{\text{obs}} \in [-180^\circ, 180^\circ]$, and UTC timestamp within `1901–2099`.
- **Outputs:** Geometric solar elevation $h$ (degrees) and Boolean `isNightTime` + `hasDaytimeContext` inside `IodSensorSnapshot`.

#### 7. Original Operating Conditions and Assumptions
NOAA Day ODS [53] equations are specified for Gregorian calendar years **1901–2099** with typical solar-position accuracy within $\sim 0.01^\circ$ for modern dates; USNO civil twilight ($-6^\circ$) assumes an unobstructed sea-level horizon and geometric solar center [54].

#### 8. Published Validation Results
NOAA GML [53] provides exact worked spreadsheet formulas (`NOAA_Solar_Calculations_day.ods`) derived from Meeus [52], and USNO [54] publishes official civil twilight almanac tables.

#### 9. Advantages and Limitations
- **Advantages:** Deterministic closed-form trigonometric evaluation ($O(1)$, zero network calls, zero fitted parameters); explicit domain validation (`hasDaytimeContext = false` when GPS fix or valid date range is absent, resolving Finding `13.07`).
- **Limitations:** Solar elevation informs daytime/nighttime light interpretation only; it does not directly classify indoor vs. outdoor environments on its own, and iOS lacks ambient `lux` sensors where daytime lighting context would otherwise apply.

#### 10. Relevance to Aetron
Resolves Finding `13.07` within `WP-13` by replacing coarse hour heuristics with a standard astronomical calculation while keeping missing-position daytime context explicitly unavailable (`iod_sensor_acquisition_service.dart:349-367`).

#### 11. Applicable Activity Modes
Walking, Running, and Cycling (advisory daytime context only).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for the NOAA/USNO $-6^\circ$ solar calculation, domain guards (`1901–2099`, finite lat/lng), and advisory-only `WP-13` ownership boundary (`a7fd356`). **Explicitly unresolved (`PARTIALLY_LOCKED` / `BLOCKED`):** The downstream CIOD/HMM/MLP classifier (`13.02–13.05`, `pStayOut = 0.985/0.930`, `_kMagIoValThreshold = 0.200`, `_kIosMlpValThreshold = 0.700`, and emission weights) remains `UNSOURCED — interim`, and full-sensor literature replacements (`IODetector` [58], `DeepIOD` [62], `CAP-ALSTM` [61]) are `BLOCKED` on missing iOS `lux`/cellular/raw-$C/N_0$ modalities or incompatible checkpoints.

#### 13. Differences Between Standard Specification and Aetron Implementation
Aetron computes geometric solar elevation prior to atmospheric refraction (`h <= -6°`) matching USNO's geometric center definition [54] and NOAA's unrefracted geometric equations, and gates execution on `hasDaytimeContext` when coordinates are absent.

#### 14. Existing Verification Evidence
- **Workbook & USNO parity (`ALGORITHM_REPRODUCTION_MATRIX.md`):** Against `240` NOAA Day ODS cells, Dart `calculateSolarElevationDeg` achieves **MAE `4.67e-12°`** (`max 2.01e-11°`); against `11` USNO almanac reference checks, **MAE `0.001688°`**; across `24` civil dawn/dusk boundary labels, **`24/24` exact** (`0` errors).
- **Host input reliability (`B5`, `wp13_b5_input_reliability_20261205.json`):** `300` synthetic frames match `b75a668` across all 3 iOS modes; Benchmark 1A `SHL` Running (`n=88`) retains `0.00%` indoor F1 (`0/169` indoor epochs detected) due to unresolved interim classifier weights (`13.02–13.05`).

---

### 2.3 GNSS-First and Exclusive Measurement-Source Orchestration (`WP-14`)

**Epistemic Classification:** `Aetron System Engineering Design` *(explicitly NOT a published scientific algorithm)*  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` for single canonical distance owner, mutually exclusive GNSS/step lanes, recovery suppression (`78ed461`), handover continuity (`2073864`), and `SC-A4` isolation (`WP-14` overall `PARTIALLY_LOCKED` only where classifier-driven outage triggers depend on open `WP-12`/`WP-13`)

#### 1. Research Problem
Multi-sensor mobile tracking must reconcile asynchronous GNSS updates, pedestrian step updates, GNSS dropouts, and GNSS reacquisitions without double-counting distance across overlapping intervals, inventing fake indoor geographic coordinates, leaking pedestrian meters into Cycling, or allowing stale step/activity states to corrupt recovery boundaries.

#### 2. Original Publication and Full Citation
This component is an **Aetron System Engineering Design**, not a published scientific algorithm. Its contracts are specified in Aetron's architecture and dependency governance records (`record_providers.dart:2152-2370`, `step_tracking_service.dart`, `CORE_ENGINE_INTEGRATION_MATRIX.md`, `SC_A4_SHARED_MOTION_DEPENDENCY_20261205.md`) and contrasted against published joint GNSS/PDR Kalman fusion (`Rehman et al.` [63]).

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (Aetron system-engineering design; contrasting fusion paper Rehman et al. [63] DOI `10.1134/S2075108720020054`).

#### 4. Mathematical Foundation
`WP-14` implements a **mutually exclusive state-partitioned distance accumulator** rather than a joint Bayesian state-space filter. At any active epoch $k$, total canonical distance $D_{\text{total}}$ is the exact disjoint sum of GNSS-owned accepted-edge increments (`WP-05`) and step-lane-owned increments (`WP-11`), governed by lane authority $\mathcal{L}_k \in \{\text{gnss}, \text{step\_fallback}, \text{cycling\_gnss\_only}\}$:
$$D_{\text{total}}(t_k) = \sum_{j \in \mathcal{E}_{\text{gnss}}} \Delta d_{\text{hav},j} + \sum_{m \in \mathcal{E}_{\text{step}}} \Delta d_{\text{step},m}$$
with strict disjointness $\mathcal{E}_{\text{gnss}} \cap \mathcal{E}_{\text{step}} = \emptyset$ and Cycling invariant $\mathcal{E}_{\text{step}} \equiv \emptyset$.

#### 5. Original Equation and Parameter Values
Key engineering invariants and transition rules (`record_providers.dart:2152-2370`):
1. **GNSS-First Authority:** While GNSS is live (`!state.gpsFallbackActive`), accepted GNSS edges own canonical distance; concurrent pedestrian step counts are recorded for steps/cadence (`WP-07`/`08`/`10`) with **`0.0 m`** added to distance.
2. **Exclusive Step-Lane Outage Fallback (`_updateIndoorDistanceFromSteps`):** During confirmed indoor/GNSS-outage fallback (`step_fallback`) in Walking or Running, distance credits exclusively one of three mutually exclusive `WP-11` branches: `pratama_2012_eq3` (Walking + owner profile), `apple_cmpedometer_distance` (Running or profile-less Walking with available native distance), or `unavailable` (`0.0 m`, sticky coverage flag).
3. **GNSS Recovery Boundary (`78ed461`, `record_providers.dart:2285-2293`):** On the first accepted GNSS fix returning from `step_fallback` (`recoveringFromSteps == true`), `shouldAddDistance` is forced `false` and `shouldBreakRouteForDisplay` is forced `true` so the cross-outage chord is never double-counted on top of step-lane meters.
4. **Cycling Exclusion:** When `activity == 'cycling'`, `_updateIndoorDistanceFromSteps` returns immediately (`0` pedestrian steps, `0.0 m` step distance).
5. **`SC-A4` / `2073864` Continuity:** Walking raw-to-OS stream handover preserves the auxiliary `CMPedometer` baseline (`2073864`); foreground `CMMotionActivity` cannot gate `step_fallback` or suppress Group B step lanes (`SC-A4`).

#### 6. Input/Output Requirements
- **Inputs:** Admitted GNSS segments (`WP-02`/`05`), independent GNSS stillness evidence (`WP-12`), scoped foreground `CMMotionActivity` edge cues (`fa73536`), authorized step/distance updates (`WP-07`/`08`/`11`), activity mode, and owner profile.
- **Outputs:** Canonical `distanceMeters`, `gpsDistanceMeters`, `stepDistanceMeters`, `stepLengthSource`, `hasUnavailableStepDistance`, `lapSplits`, and `measurement_coverage`.

#### 7. Original Operating Conditions and Assumptions
Operates causally during live `Record` sessions across mobile foreground/background states (`CMPedometer` and Core Location background modes) while keeping indoor trajectories non-geographic (preserving the last genuine GNSS route without fabricating indoor map polylines).

#### 8. Published Validation Results
Not applicable (system engineering architecture; not a published empirical algorithm).

#### 9. Advantages and Limitations
- **Advantages:** Guarantees zero double-counting between GNSS chords and pedestrian step distance (`G-b`, `78ed461`); keeps missing step distance honest (`unavailable`); prevents uncalibrated smartphone heading drift from inventing false indoor coordinates; isolates Cycling completely from pedestrian sensors.
- **Limitations:** Leaves indoor spatial route geometry indeterminate; multi-outage real-world transition behavior on a physical iPhone awaits Benchmark 2 (`NOT TESTED`).

#### 10. Relevance to Aetron
Forms the architectural backbone unifying Groups A, B, and C into a single auditable measurement ledger (`WP-15`/`WP-16`).

#### 11. Applicable Activity Modes
Walking, Running (GNSS-first + exclusive `WP-11` step fallback), and Cycling (GNSS-only; pedestrian lanes excluded).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for source ownership, mutually exclusive GNSS/step lanes, `78ed461` recovery suppression, `2073864` Walking stream handover, `SC-A4` motion isolation, and Cycling step exclusion. Classifier-triggered outage transitions remain `PARTIALLY_LOCKED` only where dependent on open `WP-12`/`WP-13` scientific classifiers.

#### 13. Differences Between Published Fusion Literature and Aetron Design
Published GNSS/PDR papers such as Rehman et al. [63] tightly couple GNSS positions with PDR step-length and heading estimates inside a single EKF state vector (`UnifiedBayesianEstimator` H3). Aetron evaluated H3 experimentally and rejected runtime adoption because uncalibrated smartphone heading drift and step-length errors degraded joint displacement/coverage contracts (`WP14_CORE_ENGINE_INTEGRATION_20261201.md`).

#### 14. Existing Verification Evidence
Verified by `25/25` WP-14 integration regressions, `test/wp14_a5_step_orchestration_test.dart`, `test/wp14_b8_native_transition_contract_test.dart`, `test/wp14_b8_native_transition_stop_contract_test.dart`, and `4/4` `test/sc_a4_shared_motion_dependency_test.dart`. Benchmark 1A (`02d353c` / `020ad38`) passed `G-b` (`334/334` positive credited GNSS cases exact, `1,752/1,752` `gps_live_distance_m` exact) and `G-a` (`1,752/1,752` step match).

---

## 3. Comparative and Blocked Literature (Group C)

### Table C1 — Stillness, Stay-Point, and Motion-State Models (`WP-12`)

| Method / Source | Epistemic Class | Causality & Dwell Scale | Published Validation | Compatibility & Disposition (`02d353c`) |
|---|---|---|---|---|
| **Apple `CMMotionActivity`** [5] | Official Platform API | Live foreground change-driven | Unpublished | **`LOCKED_SELECTION` (foreground contiguous GNSS edges only, `fa73536`)**; `REJECTED` for Auto-Pause / Group B (`SC-A4`). |
| **Spang et al. (2022) STAGA** [55] | Published Algorithm | Offline/future-context (`>= 63 s` min stop) | `97.10%` paper F1 (`97.399%` scoped diary replay) | `BLOCKED` for workout stillness (`C12-STAGA`); `0/2` STOP on 60 s Hervanta; incompatible with short exercise pauses. |
| **McCool `stopFinderFast`** [56] | Published Algorithm | Offline dwell (`200 m / 200 s` example) | `4/4` unit checks on 27 fixes | `REJECTED` for short workout stops (`C02-STOPFINDER`); GPL-3.0; mislabels 60 s static traces and dynamic tracks. |
| **Zheng et al. (2009)** [12] | Published Algorithm | Offline visit mining (`200 m / 20 min`) | Urban visit clustering [12] | Inapplicable scale (`12.01` requires sub-10 s causal workout stops). |
| **Blom & Bar-Shalom IMM** [57] | Published Algorithm | Causal Markov regime switching | Target tracking theory [57] | Experimental comparator; lacks validated workout Markov transition matrix & sensor noise calibration. |
| **Aetron `GnssStillnessService`** | Interim Heuristic | Causal (`<= 0.8 m/s`, `2.2/2.6/3.5 m`) | `SHL` Running stillness F1 = `17.20%` | `UNSOURCED — interim` (`12.01`); isolated via `B4` from display output. |

### Table C2 — Indoor/Outdoor Detection Literature (`WP-13`)

| Method / Source | Epistemic Class | Required Channels | Published Validation (Verbatim) | Compatibility & Disposition (`02d353c`) |
|---|---|---|---|---|
| **NOAA/USNO Civil Twilight** [52]–[54] | Standard Physical Spec | Lat, lng, UTC time (`1901–2099`) | Exact solar elevation (`MAE 4.67e-12°` vs NOAA ODS; `24/24` USNO labels) | **`LOCKED_SELECTION`** (advisory daytime context only). |
| **IODetector** (Zhou et al. [58]) | Published Algorithm | Light (`lux`), cellular RSS, magnetometer | Multi-environment Android field evaluation [58] | **`BLOCKED`** for iOS (`C13-IODETECTOR`) — iOS lacks `lux` and cellular APIs; repo differs from paper. |
| **DeepIOD** (Dastagir et al. [62]) | Published Algorithm | IMU, light (`lux`), GPS/context | `98–99%` claimed accuracy across 6 environments [62] | **`BLOCKED`** (`C13-DEEPIOD`) — iOS lacks `lux`; full source checkpoints absent; `Model C-Mobile` & AMV weights (`0.345/0.321/0.334`) are Aetron experimental adaptations. |
| **CAP-ALSTM / CIOD** (Bakirtzis et al. [61]) | Published Algorithm | Cellular/Wi-Fi/BLE/sensor multivariate sequences | Cambridge CIOD multivariate benchmarks [61] | Incompatible iOS live channels; Aetron `SHL` Running indoor F1 remains `0.00%` under interim HMM/MLP (`13.02–.05`). |
| **MagIO** [59] & **Zhu et al. (2019)** [60] | Published Algorithms | Magnetic variance / Android raw GNSS + Viterbi | MagIO smartphone magnetic IOD [59]; Zhu transition HMM [60] | Raw GNSS $C/N_0$ unavailable on iOS; `13.02–13.05` remain `BLOCKED`. |

---

## 4. Rationale for Initial Group C Selection

1. **Source Fidelity Without Parameter Fabrication:** Adopting `fa73536` foreground `CMMotionActivity` with zero invented confidence/expiry thresholds and adopting NOAA/USNO $-6^\circ$ geometric civil twilight eliminated heuristic clock bounds (`13.07`) while keeping `12.01` and `13.02–13.05` honestly flagged as interim blockers rather than overclaiming classification accuracy.
2. **Strict Boundary Protection (`SC-A4` & Advisory IOD):** Confining `CMMotionActivity` solely to prospective contiguous GNSS edges and restricting `WP-13` to advisory labels ensures imperfect context classifiers (`SHL` `17.20%` stillness / `0.00%` indoor F1) cannot corrupt canonical pedestrian distance or Cycling metrics.
3. **Deterministic Exclusive Ownership (`WP-14`):** Separating GNSS and step-lane distance into mutually exclusive intervals with explicit recovery suppression (`78ed461`) provides complete auditability without unverified EKF/PDR coupling (`Rehman` [63]).

---

## 5. References (Group C)

[5] Apple Inc., "Core Motion: `CMMotionActivity` and `CMMotionActivityManager`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/coremotion/cmmotionactivity  
[12] Y. Zheng, L. Zhang, X. Xie, and W.-Y. Ma, "Mining Interesting Locations and Travel Sequences from GPS Trajectories," in *Proc. 18th Int. Conf. World Wide Web (WWW '09)*, 2009, pp. 791–800, doi: 10.1145/1526709.1526816.  
[52] J. Meeus, *Astronomical Algorithms*, 2nd ed. Richmond, VA, USA: Willmann-Bell, 1998.  
[53] National Oceanic and Atmospheric Administration (NOAA) Global Monitoring Laboratory, "Solar Calculation Details (`NOAA_Solar_Calculations_day.ods`, 1901–2099)." [Online]. Available: https://gml.noaa.gov/grad/solcalc/calcdetails.html  
[54] U.S. Naval Observatory (USNO) Astronomical Applications Department, "Rise, Set, and Twilight Definitions." [Online]. Available: https://aa.usno.navy.mil/faq/RST_defs  
[55] R. P. Spang et al., "Making Sense of the Noise: Integrating Multiple Analyses for Stop and Trip Classification," *Int. Arch. Photogramm. Remote Sens. Spatial Inf. Sci.*, vol. XLVIII-4/W1-2022, pp. 435–441, 2022, doi: 10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022.  
[56] D. McCool, "`stopdetection` 0.1.3: Stop Detection in Timestamped Trajectory Data Using Spatiotemporal Clustering (`stopFinder.cpp`)," GitHub, commit `09dfab37d3491bb6eca51df86e0de809341ef46d`, GPL-3.0. [Online]. Available: https://github.com/daniellemccool/stopdetection/blob/09dfab37d3491bb6eca51df86e0de809341ef46d/src/stopFinder.cpp  
[57] H. A. P. Blom and Y. Bar-Shalom, "The Interacting Multiple Model Algorithm for Systems with Markovian Switching Coefficients," *IEEE Trans. Autom. Control*, vol. 33, no. 8, pp. 780–783, Aug. 1988, doi: 10.1109/9.1299.  
[58] P. Zhou, Y. Zheng, Z. Li, M. Li, and G. Shen, "IODetector: A Generic Service for Indoor Outdoor Detection," in *Proc. 10th ACM Conf. Embedded Network Sensor Systems (SenSys '12)*, 2012, pp. 113–126, doi: 10.1145/2426656.2426668.  
[59] I. Ashraf, S. Hur, and Y. Park, "MagIO: Magnetic Field Strength Based Indoor–Outdoor Detection with a Commercial Smartphone," *Micromachines*, vol. 9, no. 10, art. no. 534, 2018, doi: 10.3390/mi9100534.  
[60] Y. Zhu et al., "A Fast Indoor/Outdoor Transition Detection Algorithm Based on Machine Learning," *Sensors*, vol. 19, no. 4, art. no. 786, 2019, doi: 10.3390/s19040786.  
[61] S. Bakirtzis, K. Qiu, I. Wassell, M. Fiore, and J. Zhang, "Deep-Learning-Based Multivariate Time-Series Classification for Indoor/Outdoor Detection," *IEEE Internet Things J.*, vol. 9, no. 23, pp. 24529–24540, Dec. 2022, doi: 10.1109/JIOT.2022.3190555.  
[62] M. B. A. Dastagir, O. Tariq, and D. Han, "DeepIOD: Towards a Context-Aware Indoor–Outdoor Detection Framework Using Smartphone Sensors," *Sensors*, vol. 24, no. 16, art. no. 5125, 2024, doi: 10.3390/s24165125.  
[63] A. Rehman, H. Shahid, M. A. Afzal, and H. M. A. Bhatti, "Accurate and Direct GNSS/PDR Integration Using Extended Kalman Filter for Pedestrian Smartphone Navigation," *Gyroscopy and Navigation*, vol. 11, no. 2, pp. 124–137, 2020, doi: 10.1134/S2075108720020054.  
