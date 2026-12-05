# Literature Review: Locked Initial Core Engine for Indoor and Outdoor Activity Tracking

**Document Version:** v1.0 — Initial Coordinated Core Engine Baseline  
**Reference Configuration:** `02d353c983696beb4e8750a4ba61508e99232b4a` (`ekf`; runtime `fa735368f82cff585f20645918f6b305e7409467` with `SC-A4` shared motion dependency closure)  
**Benchmark 1A Characterization Pin:** `020ad38` (`SC-A3` coordinated sequential replay, `1,752` exposed sessions)  
**Governing Methodology:** Design Science Research Methodology (Peffers et al. [1]) & Aetron Binding Source-Fidelity Rule (`MASTER_RESEARCH_PLAN.md` v2.1)  
**Scientific Status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`**. Component selection locks apply strictly to their demonstrated scopes and do **not** constitute final scientific acceptance, Benchmark 1B independent validation (`SEALED`), or Benchmark 2 physical device validation (`NOT TESTED`).

---

## 1. Document Versioning, Scope, and Reference Configuration

This literature review documents the scientific, mathematical, platform-contract, and system-engineering foundations of the **Aetron Initial Core Engine** locked at coordinated checkpoint `02d353c983696beb4e8750a4ba61508e99232b4a` across Work Packages `WP-01` through `WP-16`. Under Aetron's *Evidence-Driven Incremental Algorithm Selection and Targeted Improvement* methodology, establishing a source-faithful, technically compatible initial configuration precedes targeted post-Benchmark-1A improvements and eventual engine freeze.

To preserve historical traceability as targeted improvements progress (such as concurrent Group A investigations on `ekf`), this review is explicitly versioned as **v1.0 (Initial Core Engine at `02d353c`)**. Future algorithm replacements or additions will be documented in subsequent versioned addenda rather than retroactively overwriting this initial selection baseline.

The review spans four functional groups—each detailed in a companion deep-dive chapter—plus a unified source traceability matrix and BibTeX database:
- **Group A — GNSS Measurement (`WP-01`–`WP-06`):** [GROUP_A_GNSS_MEASUREMENT.md](GROUP_A_GNSS_MEASUREMENT.md)
- **Group B — Pedestrian Measurement (`WP-07`–`WP-11`, Step-Lane `WP-14`):** [GROUP_B_PEDESTRIAN_MEASUREMENT.md](GROUP_B_PEDESTRIAN_MEASUREMENT.md)
- **Group C — Context & Orchestration (`WP-12`–`WP-14`):** [GROUP_C_CONTEXT_ORCHESTRATION.md](GROUP_C_CONTEXT_ORCHESTRATION.md)
- **Group D — Metrics & Finalization (`WP-15`–`WP-16`):** [GROUP_D_METRICS_FINALIZATION.md](GROUP_D_METRICS_FINALIZATION.md)
- **Traceability & Bibliography:** [SOURCE_TRACEABILITY_MATRIX.md](SOURCE_TRACEABILITY_MATRIX.md) · [REFERENCES.bib](REFERENCES.bib)

---

## 2. Epistemic Taxonomy and Selection Governance

A central thesis requirement is maintaining strict epistemic separation between peer-reviewed scientific algorithms, vendor platform APIs, standard mathematics, Aetron engineering designs, unresolved interim heuristics, and diagnostic-only comparators. Every component in `WP-01`–`WP-16` is classified under one of the following four primary categories (plus explicit separation of `DIAGNOSTIC_ONLY` and `UNSOURCED — interim` paths):

| Epistemic Category | Definition and Governance Rule | Locked / Verified Examples at `02d353c` |
|---|---|---|
| **Published Scientific Algorithm** | Peer-reviewed publication and/or pinned open-source reference with explicit equations, coefficients, and operating assumptions preserved verbatim under the Binding Source-Fidelity Rule. | MovingPandas `OutlierCleaner` (`WP-02.06`, Graser [8], [9]) with Karney geodesic inverse [10]; Fritsch–Carlson S2 (`WP-06` [26]); Forest Oak core (`WP-07` [35], [37]); Pratama Eq. (3) (`WP-11` [38]); 2024 Adult Compendium (`WP-15` [64], [65]). |
| **Official Platform API Contract** | Proprietary iOS/Android OS sensor or inference contract whose internal parameters are unpublished; validated strictly at the input/output contract, unit, ordering, and availability boundaries. | `CLLocation` [2], `android.location.Location` [6] (`WP-01`, `WP-04 acceptedGnss`); `CMPedometer` [3] / `TYPE_STEP_COUNTER` [7] (`WP-07` fallback, `WP-08` Running); `CMPedometerData.currentCadence` (`WP-10` [4]) and `distance` (`WP-11` [4]); scoped foreground `CMMotionActivity` (`WP-12` [5]). |
| **Standard Mathematical / Physical Definition** | Closed-form geometric, trigonometric, dimensional, or astronomical specification whose correctness is verified analytically and numerically rather than through empirical cohort fitting. | Spherical Haversine (`WP-05` [16]–[19]); biomechanical cadence $60\,\Delta N/\Delta t_{\text{s}}$ (`WP-10`); NOAA/USNO $-6^\circ$ civil twilight (`WP-13` [52]–[54]); exact-ms speed, pace, and lap conservation (`WP-15` [66]). |
| **Aetron System Engineering Design** | Application-specific state ownership, source arbitration, error handling, local persistence, route encoding, and worker reconciliation designed by Aetron. Never presented as published scientific algorithms. | `WP-14` GNSS-first exclusive-lane orchestration, `78ed461` recovery suppression, `2073864` stream handover, `SC-A4` motion isolation; `WP-16` Isar custody, Google Polyline [67] display cache, `B7` PostgreSQL key bridge, Deno `float8` reconciliation. |

**Suitability-Based Initial Selection (2026-12-05 Owner Correction):** Initial component locking (`COMPONENT_SELECTION_LOCKS_20261205.md`) evaluates candidates on *functional suitability, source fidelity, sensor/input compatibility, licensing, causality, and cross-component compatibility* rather than requiring retrospective error superiority over prior unsupported heuristics on development datasets. Accordingly, this review does **not** claim that every locked method outperforms all alternatives across all metrics; trade-offs (such as higher `acceptedGnss` Cycling spike tails or Pratama's `12.87 cm` fast-walking error) are reported transparently alongside the rationale for selection.

---

## 3. Integrated Core Engine Architecture Across the Four Functional Groups

The integrated architecture at `02d353c` connects the four functional groups through strictly typed, unidirectional authority boundaries so that display geometry, advisory labels, diagnostic observers, and system persistence cannot silently contaminate canonical distance, step, or energy measurements:

```mermaid
flowchart TB
    subgraph GroupA["Group A: GNSS Measurement"]
        WP01["WP-01: Platform Location & Sensor Contracts<br/>(CLLocation / Android Location / CoreMotion)"]
        WP02Live["WP-02 Live Admission<br/>(Platform Validity LOCKED; Kinematic Rules Interim)"]
        WP04["WP-04: acceptedGnss Live Display<br/>(LOCKED W/R/C)"]
        WP05["WP-05: Haversine Canonical Edges<br/>(Math LOCKED; Edge Rules Interim)"]
        WP02Batch["WP-02.06: Offline MovingPandas OutlierCleaner<br/>(LOCKED Native Core w/ GeographicLib WGS84)"]
        WP06["WP-06: Fritsch–Carlson S2 Reconstruction<br/>(LOCKED Display-Only, 2–15 s Gaps)"]
    end

    subgraph GroupB["Group B: Pedestrian Measurement"]
        WP07["WP-07: Forest Oak 10 s Core + OS Fallback<br/>(Walking; PARTIALLY_LOCKED)"]
        WP08["WP-08: Native OS Step Counter<br/>(Running Canonical LOCKED; Xu Observer Only)"]
        WP09["WP-09: False Motion Guard<br/>(BLOCKED / G08=FAIL)"]
        WP10["WP-10: Native Scalar & Count-Time Cadence<br/>(PARTIALLY_LOCKED)"]
        WP11["WP-11: Pratama Eq. (3) / CMPedometerData.distance /<br/>unavailable (LOCKED Exclusive Lanes)"]
    end

    subgraph GroupC["Group C: Context & Orchestration"]
        WP12["WP-12: Scoped Foreground CMMotionActivity (LOCKED Edge Cue) +<br/>Independent GnssStillnessService (Interim 12.01)"]
        WP13["WP-13: NOAA/USNO -6 deg Twilight (LOCKED) +<br/>Advisory IOD (Interim 13.02-.05)"]
        WP14["WP-14: GNSS-First & Exclusive-Lane Orchestrator<br/>(LOCKED Ownership Engineering; SC-A4 Isolated)"]
    end

    subgraph GroupD["Group D: Metrics & Engineering Custody"]
        WP15["WP-15: Exact-ms Kinematics & 2024 Compendium Energy<br/>(Gross kcal & 6 Running Ranges LOCKED; W/C Interim)"]
        WP16["WP-16: System Engineering (Non-Algorithmic)<br/>Isar + Polyline Cache + B7/Deno Custody Reconciliation"]
    end

    WP01 --> WP02Live --> WP04
    WP02Live --> WP05 --> WP14
    WP01 --> WP02Batch --> WP06 --> WP16
    WP01 --> WP07 --> WP10
    WP01 --> WP08 --> WP10
    WP07 --> WP09
    WP07 --> WP11 --> WP14
    WP08 --> WP11
    WP12 --> WP05
    WP12 -. "SC-A4: No suppression / Auto-Pause" .-> WP09
    WP13 -. "Advisory only" .-> WP14
    WP14 --> WP15 --> WP16
```

---

## 4. Group-by-Group Literature Synthesis

### 4.1 Group A — GNSS Measurement (`WP-01`–`WP-06`)

Smartphone GNSS streams (`CLLocation` [2], `android.location.Location` [6]) arrive asynchronously with scalar horizontal accuracy radii rather than calibrated $2 \times 2$ East/North covariance matrices or raw satellite pseudoranges. Prior Aetron versions applied a 4-state heading Adaptive Extended Kalman Filter (Running) and a Cartesian Constant-Velocity filter (Cycling) configured with unsourced process noise ($Q$), NIS rejection gates (`5.991` / `13.816`), and turn-rate inflation (`03.03–03.10`, `04.02`, `04.04`), alongside an unsourced 5-point coordinate median cleaner (`02.06`).

In the locked `02d353c` configuration:
- **Live Display (`WP-04`):** `acceptedGnss` (`D1` `40c7da4`) unifies Walking, Running, and Cycling onto direct identity projection of admitted platform fixes, eliminating fabricated filter parameters while isolating display marker hold behind the `B4` `GnssStillnessService` boundary (`b0e2bc2`). Piché's Normalized Innovation Squared (NIS) [29] (`20,000` 2D parity `<= 1e-10`) and Casiez et al.'s One Euro filter [34] (`30` vector parity `<= 1e-12`) are retained strictly as `DIAGNOSTIC_ONLY` comparators.
- **Offline Trajectory Cleaning (`WP-02.06`):** Graser's `MovingPandas v0.23.0 OutlierCleaner` [8], [9] ($v_{\max} = 3 \times Q_{0.95}$ over consecutive unrounded Karney WGS84 geodesic speeds [10], BSD-3-Clause) replaces the unsourced 5-point median in post-workout batch Pass 2 (`SC-B2` `5b030eb`), with deterministic timestamp normalization and successor-edge propagation. Non-causal `IqrCleaner` [9], `TRDM` [14], and `pracma` Hampel were excluded from live admission.
- **Canonical Distance (`WP-05`):** Spherical Haversine arithmetic [16], [17] with the `B3` inverse-domain guard (`min(1, max(0, a))`) preserves client WGS84 semimajor ($6{,}378{,}137\,\text{m}$ [18]) and worker mean ($6{,}371{,}000\,\text{m}$ [19]) radius conventions ($+0.112\%$ scale ratio). Clinical 6MWT distance algorithms (`Salvi` [22], `Ogris` [23], `Caramaschi` [24]) were not transferred across Running/Cycling or sparse workout edges.
- **Display-Only Gap Reconstruction (`WP-06`):** Fritsch–Carlson monotone cubic interpolation [26] (§4 Bessel slopes constrained to region $S_2$: $\alpha_k^2 + \beta_k^2 \le 9$) replaces Cycling's custom `Kinematic Hermite` so all three modes share a single, overshoot-free, `0 m` canonical-distance display interpolant over `2–15 s` gaps on `WP-02.06` knots (`Fig. 4d` parity `<= 1e-10`).

### 4.2 Group B — Pedestrian Measurement (`WP-07`–`WP-11`, Step-Lane `WP-14`)

Pedestrian tracking must function across unconstrained phone carry modes (`hand`, `pocket`, `bag`) and asynchronous step batching (`10 s` Forest Oak bouts and delayed hardware pedometer updates):
- **Step Detection (`WP-07`, `WP-08`):** Walking uses Onnela Lab's open-source `Forest Oak` (`10 Hz` resampled acceleration, `ssqueezepy` generalized Morse CWT $\beta=90, \gamma=3$, $[1.4, 2.3]\,\text{Hz}$ step band, $\ge 3\,\text{s}$ continuity [35], [37]) with native OS counter fallback (`509/509` split-oracle parity; causal `10 s` partition gap `07.03` and `G08` stationary-shake nuisance `77/290` sitting / `78/290` standing remain open). Running assigns canonical step ownership to native OS counters (`CMPedometer` [3] / `TYPE_STEP_COUNTER` [7]), isolating Xu et al.'s `50 Hz` detector [44] (`85.13%` vs. published `98.35%` free-hand gap) as `DIAGNOSTIC_ONLY`. Alternative detectors `Oxford` [45] (`99.8%` ShakeUnlock FP) and `Verisense` (`Patterson` / `Rowlands` [49], [50]) failed functionally in `A1`, while `Robust SmartStep` [46], `Khedr` [47], and `ADI AN-2554` [48] remain `BLOCKED` on licensing, missing 6-axis gyro+acc channels, or hardware constraints.
- **Cadence (`WP-10`):** Native scalar conversion (`round(currentCadence * 60)` [4]) and exact count-time arithmetic (`round(60 * steps / dt_sec)`) separate warm-up unavailability (`null`) from measured stationary `0` (`A3`) and remove the legacy `270 spm` runtime clamp while retaining at least two queue anchors across $> 6\,\text{s}$ OS batch gaps (`DEP-B1`). Trailing `6 s / 1.5 s / 4 s` fallback parameters (`10.02`) and generic `4.5 steps/s` burst filtering (`10.03`) remain `UNSOURCED — interim`.
- **Step Length & Indoor Distance (`WP-11`):** Eliminating Aetron's removed OLS fits to Renaudin Eq. (8) (`11.02–11.04`, `11.06` [40]), `WP-11` (`D2` `b09980b` + `a7841f7` + `2073864`) locks two mutually exclusive, cadence-independent sources compatible with batched counts (`DEP-B2`, `DEP-B4`): **Pratama et al. (2012) Eq. (3)** ($0.415\,H$ male, $0.413\,H$ female [38]) for Walking with verified owner-bound stature and sex ($0.0\%$ carry-placement variance vs. $1.989\times$ median acceleration excursion in Brajdić & Harle [39]), and **Apple `CMPedometerData.distance`** [4] monotonic deltas (including zero-step positive distance ticks) for Running and profile-less Walking, defaulting honestly to `unavailable` (`0 m`, `hasUnavailableStepDistance = true`) when neither eligible input exists. `Tian` Eq. (9) [41] (needs single-step $\Delta t$), `Zrenner` Table 3 [42] (needs 200 Hz shoe sensors), and `Malisoux` Table 5 [43] (needs independent speed) are incompatible with smartphone GNSS outages.

### 4.3 Group C — Context & Orchestration (`WP-12`–`WP-14`)

Context awareness must respect platform sensor ceilings and causal timing without corrupting measurement ownership:
- **Scoped Core Motion (`WP-12`):** `AetronMotionActivityPlugin.swift` (`fa73536`, `SC-B3`) delivers unmodified foreground `CMMotionActivity` flags [5] without suspended-history backfill or invented confidence/expiry thresholds, acting solely as an additional stationary veto on wholly supported prospective contiguous GNSS edges. `SC-A4` explicitly rejects `CMMotionActivity` for `WP-09` step suppression, Group B metrics, `WP-12` Auto-Pause, and `WP-14` `step_fallback`/`78ed461` recovery. Full scientific short-stop stillness (`12.01`, `SHL` F1 = `17.20%`) remains `OPEN_SELECTION`, as daily-mobility detectors `STAGA` [55] (`>= 63 s` future-context) and `StopFinder` [56] (`200 m / 200 s`) fail sport pause latency.
- **Civil Twilight & Advisory IOD (`WP-13`):** Solar elevation follows Meeus [52] / NOAA Day ODS [53] with USNO's $-6^\circ$ geometric civil twilight boundary [54] (`MAE 4.67e-12°` vs. 240 NOAA cells, `24/24` USNO labels exact), resolving Finding `13.07`. Full multi-sensor IOD frameworks (`IODetector` [58], `MagIO` [59], `Zhu` [60], `CAP-ALSTM` [61], `DeepIOD` [62]) remain `BLOCKED` on iOS due to absent `lux`, cellular, and raw $C/N_0$ APIs; Aetron's interim HMM/MLP classifier (`13.02–13.05`, `SHL` indoor F1 = `0.00%`) remains strictly advisory.
- **Exclusive-Lane Orchestration (`WP-14`):** Aetron's engineering state machine enforces a single canonical distance owner per epoch (GNSS accepted edges vs. exclusive `WP-11` step lane), suppresses cross-outage GNSS recovery chords (`78ed461`), preserves Walking auxiliary-to-OS stream continuity (`2073864`), and excludes pedestrian steps/distance from Cycling—chosen over tight EKF/PDR state fusion (`Rehman` [63]) to avoid uncalibrated smartphone heading drift and double-counting.

### 4.4 Group D — Metrics (`WP-15`)

All terminal metrics (`speed`, `pace`, `cadence`, `duration`, `lapSplits`) follow standard mathematical ratios over exact-millisecond active/moving/paused partitions (`P6`) with lap conservation. Energy estimation adopts the **2024 Adult Compendium of Physical Activities** (`Herrmann et al.` [64], `10.1016/j.jshs.2023.10.010`; `1 MET = 3.5 mL/kg/min`, 22 major headings, 1,114 activities, target adult population aged 19–59 years) and its gross expenditure formula $E_{\text{gross}} = \text{MET} \times m_{\text{kg}} \times (t_{\text{active,s}}/3600)$ [65]. Owner-bound mass provenance, qualification-first `alignedGpsEdges` energy gating (`B6`), and **six exact published Running speed ranges** (`12028`, `12029`, `12030`, `12045`, `12050`, `12115`) are `LOCKED_SELECTION`, while Walking (`15.04`), Cycling (`15.08`), and out-of-range Running midpoint mappings (`15.06`) remain `EVIDENCE_GAP` due to unobserved surface, grade, drafting, and effort context. Physiological calorimetry validation is explicitly excluded.

---

## 5. System Engineering Boundary (Non-Algorithmic Literature): Persistence and Worker Reconciliation (`WP-16`)

In strict adherence to thesis epistemic hygiene, **`WP-16` is documented as System Engineering, not scientific algorithm literature**. Its mechanisms ensure data durability, privacy custody, and deterministic client–server parity:
1. **Local Custody & Route Serialization:** Terminal results, raw GNSS/step observations, `MeasurementCoverage`, and the local-only `platform_motion_activity` version-1 audit block (`fa73536`) are persisted in Isar (`workout_session_finalizer.dart`). Display route geometry is cached using Google's **Encoded Polyline Algorithm Format** [67] at precision 6 ($10^{-6}$ deg) and never decoded to compute canonical distance.
2. **Privacy Projection & Transport Bridge (`B7`):** `withoutLocalEvidence` strips `platform_motion_activity` recursively before cloud upload, while `B7` aligns client and backend PostgreSQL `(timestamp_us, lat, lng)` upsert keys (`0 / 1,044` Walking worker mismatches across both Benchmark 1A arms).
3. **Worker Reconciliation (`B6` & `float8` Guard):** The Deno finalizer worker (`deterministic-finalize-worker/index.ts`) preserves canonical client distance within `matchesPostgresFloat8RoundTrip()` (`<= 5e-14` relative tolerance) while rejecting `>= 1e-9 km` tampering and propagating `B6` `unavailable` energy metadata. Raw audit gap/accuracy caps (`16.04`) and segment pace bands (`16.05`, citing Bergman & Oksanen [68] `20 m/s` bicycle-routing screening as dataset-specific rather than universal validation) remain interim `OPEN_SELECTION`.

---

## 6. Scientific Status, Verification Boundaries, and Permitted Thesis Claims

The `02d353c` configuration was characterized on **Benchmark 1A (`SC-A3`, `020ad38`)** across `1,752` exposed development sessions (`1,044` Walking, `680` Running, `28` Cycling), passing all four regression guards (`G-a` `1,752/1,752` step parity, `G-b` `334/334` GNSS-only parity, `G-c` `0` unexpected diffs, `G-d` `0/1,044` Walking worker mismatches) alongside `1,107` Flutter pass / `6` skip / `0` fail, `0` analyzer issues, `161/161` Deno tests, and `12/12` Python checks (`RESEARCH_EXECUTION_STATUS.md`).

**Mandatory Interpretation Guardrails for Thesis Reporting:**
1. **Selection Lock $\ne$ Final Scientific Acceptance:** All locked components carry status **`DEVELOPMENT CANDIDATE — NOT FROZEN`**.
2. **Benchmark 1A $\ne$ Independent Validation:** Benchmark 1A characterizes behavior on exposed development cohorts (`TuWien`, `PedROAM`, `Caramaschi`, `ULISS`, `OxfordWPD`, `Cambridge`, `PedEval`, `SHL`, `ShakeUnlock`, `Hervanta`, `HAPT`, `XuFlatRunning`, `OxIOD`); it is **not** independent generalization evidence (`Benchmark 1B` remains **`SEALED`** with `0` protected payloads opened) and **not** physical device proof (`Benchmark 2` on physical iPhone remains **`NOT TESTED`**).
3. **Disclosed Open Blockers:**
   - **Missing-GNSS Walking nuisance (`WP-09`, `G08 = FAIL`):** `77/290` sitting (`986` steps) and `78/290` standing (`976` steps) on `ShakeUnlock` (`0 m` distance post-D2).
   - **Interim Parameters Preserved Openly:** `02.01/.02/.04/.07` (live GNSS & stay thresholds), `05.02/.05` (edge thresholds), `07.03` (`10 s` Forest Oak bout vs. offline full bout), `10.02/.03` (`6/1.5/4 s` cadence window & `4.5 steps/s` generic gate), `12.01` (`SHL` stillness F1 = `17.20%`), `13.02–.05` (`SHL` indoor F1 = `0.00%`), `15.04/.06/.08` (W/C/unmatched R Compendium contexts), `16.04/.05` (worker raw audit bands).
   - **Reference & Hardware Gaps:** Running lacks distance ground truth across all `680` Benchmark 1A sessions; physical iOS `CMPedometerData.distance`, `currentCadence`, `CMMotionActivity`, and `R01–R03` / `F01–F14` field behavior await Benchmark 2.

---

## 7. Master IEEE Reference List

[1] K. Peffers, T. Tuunanen, M. A. Rothenberger, and S. Chatterjee, "A Design Science Research Methodology for Information Systems Research," *Journal of Management Information Systems*, vol. 24, no. 3, pp. 45–77, 2007, doi: 10.2753/MIS0742-1222240302.  
[2] Apple Inc., "Core Location: `CLLocation` and `CLLocationManager`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/corelocation/cllocation  
[3] Apple Inc., "Core Motion: `CMPedometer`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/coremotion/cmpedometer  
[4] Apple Inc., "Core Motion: `CMPedometerData.distance`, `CMPedometerData.currentCadence`, and `CMPedometer.isDistanceAvailable()`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/coremotion/cmpedometerdata/distance  
[5] Apple Inc., "Core Motion: `CMMotionActivity` and `CMMotionActivityManager`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/coremotion/cmmotionactivity  
[6] Google LLC, "Android Developers: `android.location.Location`," Android SDK Reference. [Online]. Available: https://developer.android.com/reference/android/location/Location  
[7] Google LLC, "Android Developers: `android.hardware.Sensor#TYPE_STEP_COUNTER`," Android SDK Reference. [Online]. Available: https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER  
[8] A. Graser, "MovingPandas: Efficient Structures for Movement Data in Python," *GI_Forum*, vol. 7, no. 1, pp. 54–68, 2019, doi: 10.1553/giscience2019_01_s54.  
[9] MovingPandas Developers, "MovingPandas v0.23.0 `OutlierCleaner` (`trajectory_cleaner.py`)," GitHub, commit `cd2ecb87f269ebcdeb392ef4af6948dc8e224b38`, BSD-3-Clause, 2026. [Online]. Available: https://github.com/movingpandas/movingpandas/blob/cd2ecb87f269ebcdeb392ef4af6948dc8e224b38/movingpandas/trajectory_cleaner.py  
[10] C. F. F. Karney, "Algorithms for Geodesics," *Journal of Geodesy*, vol. 87, no. 1, pp. 43–55, 2013, doi: 10.1007/s00190-012-0578-z.  
[11] Y. Zheng, "Trajectory Data Mining: An Overview," *ACM Trans. Intell. Syst. Technol.*, vol. 6, no. 3, pp. 29:1–29:41, 2015, doi: 10.1145/2743025.  
[12] Y. Zheng, L. Zhang, X. Xie, and W.-Y. Ma, "Mining Interesting Locations and Travel Sequences from GPS Trajectories," in *Proc. 18th Int. Conf. World Wide Web (WWW '09)*, 2009, pp. 791–800, doi: 10.1145/1526709.1526816.  
[13] P. Li, Z. Tian, Y. Yang, and Y. Lin, "Trajectory Data Preprocessing: Methods and Models," *Electronics*, vol. 14, no. 23, art. no. 4694, 2025, doi: 10.3390/electronics14234694.  
[14] X.-J. Chen, T. Cui, J. Fu, J. Peng, and J. Shan, "Trend-Residual Dual Modeling for Detection of Outliers in Low-Cost GPS Trajectories," *Sensors*, vol. 16, no. 12, art. no. 2036, 2016, doi: 10.3390/s16122036.  
[15] K. Adhinugraha, W. Rahayu, T. Hara, and D. Taniar, "Dealing with Noise in Crowdsourced GPS Human Trajectory Logging Data," *Concurr. Comput.: Pract. Exp.*, vol. 33, no. 19, e6139, 2021, doi: 10.1002/cpe.6139.  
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
[35] M. Straczkiewicz, N. L. Keating, E. Thompson, U. A. Matulonis, S. M. Campos, A. A. Wright, and J.-P. Onnela, "Open-Source, Step-Counting Algorithm for Smartphone Data Collected in Clinical and Nonclinical Settings: Algorithm Development and Validation Study," *JMIR Cancer*, vol. 9, art. no. e47646, Nov. 2023, doi: 10.2196/47646.  
[36] M. Straczkiewicz, E. J. Huang, and J.-P. Onnela, "A 'One-Size-Fits-Most' Walking Recognition Method for Smartphones, Smartwatches, and Wearable Accelerometers," *npj Digital Medicine*, vol. 6, no. 1, art. no. 29, 2023, doi: 10.1038/s41746-022-00745-z.  
[37] Onnela Lab, "Forest Oak: Author Python Implementation (`src/forest/oak/base.py`)," GitHub, commit `45fb41038bd46c25d9e6a4442aa74fa03b501317`, BSD-3-Clause. [Online]. Available: https://github.com/onnela-lab/forest/blob/45fb41038bd46c25d9e6a4442aa74fa03b501317/src/forest/oak/base.py  
[38] A. R. Pratama, Widyawan, and R. Hidayat, "Smartphone-Based Pedestrian Dead Reckoning as an Indoor Positioning System," in *Proc. 2012 Int. Conf. System Engineering and Technology (ICSET)*, Sep. 2012, pp. 1–6, doi: 10.1109/ICSEngT.2012.6339316.  
[39] A. Brajdić and R. Harle, "Walk Detection and Step Counting on Unconstrained Smartphones," in *Proc. 2013 ACM Int. Joint Conf. Pervasive and Ubiquitous Computing (UbiComp '13)*, 2013, pp. 225–234, doi: 10.1145/2493432.2493449.  
[40] V. Renaudin, M. Susi, and G. Lachapelle, "Step Length Estimation Using Handheld Inertial Sensors," *Sensors*, vol. 12, no. 7, pp. 8507–8525, 2012, doi: 10.3390/s120708507.  
[41] Q. Tian, Z. Salcic, K. I-K. Wang, and Y. Pan, "A Multi-Mode Dead Reckoning System for Pedestrian Tracking Using Smartphones," *IEEE Sensors Journal*, vol. 16, no. 7, pp. 2079–2093, Apr. 2016, doi: 10.1109/JSEN.2015.2510364.  
[42] M. Zrenner, S. Gradl, U. Jensen, M. Ullrich, and B. M. Eskofier, "Comparison of Different Algorithms for Calculating Velocity and Stride Length in Running Using Inertial Measurement Units," *Sensors*, vol. 18, no. 12, art. no. 4194, 2018, doi: 10.3390/s18124194.  
[43] L. Malisoux, P. Gette, N. Delattre, A. Urhausen, and D. Theisen, "Reference Values and Determinants of Spatiotemporal and Kinetic Variables in Recreational Runners," *Orthopaedic Journal of Sports Medicine*, vol. 11, no. 10, 2023, doi: 10.1177/23259671231204629.  
[44] Y. Xu et al., "Smartphone-Based Unconstrained Step Detection Fusing a Variable Sliding Window and an Adaptive Threshold," *Remote Sensing*, vol. 14, no. 12, art. no. 2926, 2022, doi: 10.3390/rs14122926.  
[45] D. Salvi, C. Velardo, J. Brynes, and L. Tarassenko, "An Optimised Algorithm for Accurate Steps Counting From Smart-Phone Accelerometry," in *Proc. 40th Annu. Int. Conf. IEEE EMBC*, 2018, pp. 4423–4427, doi: 10.1109/EMBC.2018.8513319.  
[46] N. Al Abiad, Y. Kone, V. Renaudin, and T. Robert, "Smartstep: A Robust STEP Detection Method Based on SMARTphone Inertial Signals Driven by Gait Learning," *IEEE Sensors Journal*, vol. 22, no. 12, pp. 12288–12297, Jun. 2022, doi: 10.1109/JSEN.2022.3169621.  
[47] M. Khedr and N. El-Sheimy, "A Smartphone Step Counter Using IMU and Magnetometer for Navigation and Health Monitoring Applications," *Sensors*, vol. 17, no. 11, art. no. 2573, Nov. 2017, doi: 10.3390/s17112573.  
[48] Analog Devices, Inc., *AN-2554: Step Counting Using the ADXL367*. [Online]. Available: https://www.analog.com/en/resources/app-notes/an-2554.html  
[49] A. V. Rowlands et al., "Stepping Up with GGIR: Validity of Step Cadence Derived from Wrist-Worn Research-Grade Accelerometers Using the Verisense Step Count Algorithm," *Journal of Sports Sciences*, vol. 40, no. 19, pp. 2182–2190, 2022, doi: 10.1080/02640414.2022.2147134.  
[50] B. D. Maylor et al., "Stepping Towards More Intuitive Physical Activity Metrics with Wrist-Worn Accelerometry: Validity of an Open-Source Step-Count Algorithm," *Sensors*, vol. 22, no. 24, art. no. 9984, Dec. 2022, doi: 10.3390/s22249984.  
[51] W. Shao, H. Luo, F. Zhao, C. Wang, A. Crivello, and M. Z. Tunio, "DePedo: Anti Periodic Negative-Step Movement Pedometer with Deep Convolutional Neural Networks," in *Proc. IEEE Int. Conf. Communications (ICC)*, 2018, pp. 1–6, doi: 10.1109/ICC.2018.8422308.  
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
[64] S. D. Herrmann et al., "2024 Adult Compendium of Physical Activities: A Third Update of the Energy Costs of Human Activities," *Journal of Sport and Health Science*, vol. 13, no. 1, pp. 6–12, 2024, doi: 10.1016/j.jshs.2023.10.010.  
[65] Compendium of Physical Activities, "2024 Adult Compendium Activity Tables (Walking, Running, Bicycling) and Adult Corrected METs Workbook," 2024. [Online]. Available: https://pacompendium.com/running/  
[66] Compendium of Physical Activities, "Unit Conversions," Companion Reference for the Adult Compendium of Physical Activities. [Online]. Available: https://pacompendium.com/unite-conversions/  
[67] Google LLC, "Encoded Polyline Algorithm Format," Google Maps Platform Utilities Documentation. [Online]. Available: https://developers.google.com/maps/documentation/utilities/polylinealgorithm  
[68] C. Bergman and J. Oksanen, "Conflation of OpenStreetMap and Mobile Sports Tracking Data for Automatic Bicycle Routing," *Transactions in GIS*, vol. 20, no. 6, pp. 848–868, 2016, doi: 10.1111/tgis.12192.  
