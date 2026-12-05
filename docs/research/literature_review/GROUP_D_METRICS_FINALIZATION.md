# Group D Literature Review — Metrics & Finalization (`WP-15`–`WP-16`)

**Document Version:** v1.0 — Initial Coordinated Core Engine (`02d353c983696beb4e8750a4ba61508e99232b4a`)  
**Executable Runtime Pin:** `fa735368f82cff585f20645918f6b305e7409467` (incorporating `B6` energy provenance, `B7` PostgreSQL GPS-key bridge, and `fa73536` local-only motion custody; Benchmark 1A characterization at `020ad38`)  
**Parent Chapter:** [LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md](LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md)  
**Scientific Status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`**. Part I (`WP-15`) covers standard kinematic definitions and the 2024 Adult Compendium of Physical Activities (energy formula, owner-mass provenance, and six exact Running speed ranges locked; Walking/Cycling/out-of-range Running speed-MET mappings remain `EVIDENCE_GAP`, and physiological calorimetry is out of scope). Part II (`WP-16`) is documented strictly as **System Engineering (Non-Algorithmic Literature)**; its transport/custody contracts are locked while raw-audit gap/pace bands (`16.04/.05`) remain `OPEN_SELECTION`.

---

## 1. Group Overview and Scientific-vs-Engineering Boundary

Group D converts validated distance, motion-support time, owner mass, and activity context into summary metrics (`WP-15`) and ensures deterministic local persistence, cloud synchronization, and server-side custody auditing (`WP-16`). A critical methodological boundary governs this group:

- **Part I (`WP-15` — Mathematical Definitions & Epidemiological Reference):** Standard definitions of duration, speed, pace, cadence, and lap conservation (`Standard Mathematical Definition`) combined with the 2024 Adult Compendium of Physical Activities (`Published Scientific Reference / Compendium` [64], [65], [66]).
- **Part II (`WP-16` — System Engineering, NOT Scientific Algorithm Literature):** Local Isar persistence, Google Encoded Polyline serialization [67], Supabase/PostgREST upload idempotency, and Deno worker custody reconciliation (`matchesPostgresFloat8RoundTrip`, `B6`, `B7`). Transport consistency and `1 mm` client–worker parity establish **software custody integrity**, never physical measurement accuracy.

```mermaid
flowchart LR
    subgraph PartI["Part I: Scientific & Mathematical Metrics (WP-15)"]
        Support["Matched Exact-ms Time &<br/>Canonical Distance (WP-05/11/14)"] --> Kin["Standard Kinematics<br/>(Speed, Pace, Cadence, Laps)<br/>[LOCKED]"]
        Mass["Owner-Bound Body Mass<br/>(null -> unavailable)"] --> Energy{"Gross MET Energy<br/>kcal = MET * kg * h<br/>[LOCKED Formula]"}
        Comp["2024 Adult Compendium<br/>(6 Exact Running Ranges LOCKED;<br/>W/C/Unmatched R Interim 15.04/.06/.08)"] --> Energy
        Energy --> Cov["Qualification-First<br/>MeasurementCoverage (B6)"]
    end

    subgraph PartII["Part II: System Engineering — Non-Algorithmic (WP-16)"]
        Cov --> Local["Local Isar Persistence +<br/>Precision-6 Polyline Cache<br/>(Retains local platform_motion_activity)"]
        Local -->|"withoutLocalEvidence<br/>+ B7 GPS-Key Projection"| Cloud["Supabase / PostgREST Upload"]
        Cloud --> Worker["Deterministic Deno Worker<br/>(Preserves Client Claim w/ float8 Guard;<br/>Interim Audit Bands 16.04/.05)"]
    end
```

---

## Part I — Scientific & Mathematical Metrics Literature (`WP-15`)

### 2.1 Standard Time, Speed, Pace, Cadence, and Lap Definitions (`WP-15`)

**Epistemic Classification:** `Standard Mathematical Definition`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (exact-millisecond support, unit conversions, and lap conservation)

#### 1. Research Problem
Fitness applications frequently suffer internal inconsistencies when average speed, pace, cadence, and lap splits are derived from mismatched numerators and denominators (for example, dividing GNSS-plus-step distance by stopwatch time while ignoring pauses, or rounding integer lap durations independently of total elapsed active time). Standard mathematical definitions over matched exact-millisecond support are required to guarantee dimensional and conservation consistency across client finalization, Live Activities, and backend verification.

#### 2. Original Publication and Full Citation
Standard SI / international kinematic definitions and dimensional unit conversions, supplemented by the Compendium unit conversion reference:
- Compendium of Physical Activities, *Unit Conversions* (`1 mile = 1.609344 km`, `1 h = 3,600 s`) [66].
- Verified in Aetron `P6` exact-metric closure (`workout_session_finalizer.dart:250-405`, `ALGORITHM_REPRODUCTION_MATRIX.md`).

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (standard physical/mathematical definitions).
- **Accessible Link:** [Compendium Unit Conversions](https://pacompendium.com/unite-conversions/) [66].

#### 4. Mathematical Foundation
All summary rates are defined strictly over common exact-millisecond temporal support partitions (`MeasurementCoverage` in `workout_session_finalizer.dart:314-360`):
- Total wall duration partitions into elapsed active time and manual pause time:
  $$t_{\text{elapsed,ms}} = t_{\text{active,ms}} + t_{\text{paused,ms}}$$
- Elapsed active time partitions into sensor-supported moving, confirmed stationary, and unknown active intervals:
  $$t_{\text{active,ms}} = t_{\text{moving,ms}} + t_{\text{stationary,ms}} + t_{\text{unknown,ms}}$$

#### 5. Original Equation and Parameter Values
With canonical distance $d_{\text{m}} = 1000\,d_{\text{km}} \ge 0$ and matched positive time support $\Delta t_{\text{s}} = \Delta t_{\text{ms}} / 1000 > 0$:
1. **Average Speed:**
   $$v_{\text{m/s}} = \frac{d_{\text{m}}}{\Delta t_{\text{s}}}, \qquad v_{\text{km/h}} = 3.6 \cdot v_{\text{m/s}} = \frac{d_{\text{km}}}{\Delta t_{\text{s}} / 3600}, \qquad v_{\text{mph}} = \frac{v_{\text{km/h}}}{1.609344}$$
2. **Average Pace (defined strictly for $d_{\text{km}} > 0$):**
   $$p_{\text{s/km}} = \frac{\Delta t_{\text{s}}}{d_{\text{km}}} = \frac{3600}{v_{\text{km/h}}}, \qquad p_{\text{min/km}} = \frac{p_{\text{s/km}}}{60}$$
3. **Average Cadence (Walking & Running only):**
   $$c_{\text{avg}} = \operatorname{round}\!\left(\frac{60 \cdot N_{\text{active}}}{\Delta t_{\text{moving,s}}}\right) \quad [\text{spm}]$$
4. **Lap Split Conservation (`workout_session_finalizer.dart:384-404`):**
   $$d_{\text{km}} = \sum_{l=1}^{L} d_{\text{lap},l} + d_{\text{unallocated}}, \qquad t_{\text{active,s}} = \sum_{l=1}^{L} t_{\text{lap},l} + t_{\text{unallocated}}$$

#### 6. Input/Output Requirements
- **Inputs:** Canonical distance (`km` / `m`), exact-millisecond active/moving/paused/stationary/unknown partitions, active step count (W/R), and lap splits.
- **Outputs:** Consistent speed ($\text{km/h}$), pace ($\text{s/km}$ or $\text{min/km}$), average cadence ($\text{spm}$), unallocated lap remainders, and `DistanceTimeAlignment` (`alignedGpsEdges` / `unalignedPartialOrAggregate` / `notApplicable`).

#### 7. Original Operating Conditions and Assumptions
Exact mathematical identities requiring matched numerator/denominator support and finite positive denominators; pace is undefined (`null`/unavailable) when distance is zero.

#### 8. Published Validation Results
Exact mathematical identities (not empirical estimators).

#### 9. Advantages and Limitations
- **Advantages:** Eliminates rounding drift, unit mismatches, and conflicting client/server rate formulas (`P6 M1/M3/M4` fixtures); explicitly flags unaligned distance/time intervals when mixed GNSS/step or unknown time segments occur.
- **Limitations:** Arithmetic consistency guarantees internal parity, not the physical accuracy of upstream GNSS or step distances.

#### 10. Relevance to Aetron
Governs all summary metrics across `Record`, `WorkoutSessionFinalizer`, `WorkoutLiveActivityManager.swift`, and the backend worker.

#### 11. Applicable Activity Modes
Walking, Running, and Cycling (cadence excluded for Cycling).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` (`COMPONENT_SELECTION_LOCKS_20261205.md`) for exact-ms support partitions, SI/imperial unit conversions (`1.609344 km/mi`), speed/pace/cadence ratios, and lap conservation.

#### 13. Differences Between Standard Definition and Aetron Implementation
Aetron enforces explicit `DistanceTimeAlignment` qualification so speed/energy claims are gated when wall-clock reversals, conflicting overlaps, or unavailable step distances break matched support (`workout_session_finalizer.dart:250-265`).

#### 14. Existing Verification Evidence
Verified across shared Dart and Deno `P6` fixtures (`50` Flutter tests and `69` Deno tests in `T7a`; full `1,752/1,752` canonical client/worker parity in Benchmark 1A `SC-A3`).

---

### 2.2 2024 Adult Compendium of Physical Activities (`WP-15`)

**Epistemic Classification:** `Published Scientific Reference / Compendium`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (official reference source & 6 exact Running ranges; `WP-15` overall `PARTIALLY_LOCKED` due to unresolved Walking/Cycling/out-of-range Running speed-MET mappings `15.04/.06/.08`)

#### 1. Research Problem
Wearable fitness trackers estimate energy expenditure during workouts using Metabolic Equivalents of Task (METs) when direct indirect calorimetry ($\dot{V}\text{O}_2$) or heart-rate calibration is unavailable. Prior Aetron versions used unverified continuous midpoint MET interpolations and mixed contexts without citing the authoritative 2024 update or enforcing its scope constraints.

#### 2. Original Publication and Full Citation
- **Primary Paper:** S. D. Herrmann, E. A. Willis, B. E. Ainsworth, T. V. Barreira, M. Hastert, C. L. Kracht, J. M. Schuna Jr., Z. Cai, M. Quan, C. Tudor-Locke, M. C. Whitt-Glover, and D. R. Jacobs Jr., "2024 Adult Compendium of Physical Activities: A Third Update of the Energy Costs of Human Activities," *Journal of Sport and Health Science*, vol. 13, no. 1, pp. 6–12, 2024 [64].
- **Companion Reference Tables & Workbook:** Compendium of Physical Activities, *2024 Adult Compendium Activity Tables (Walking, Running, Bicycling) and Adult Corrected METs Workbook* [65].

#### 3. DOI and Accessible Source Link
- **DOI:** `10.1016/j.jshs.2023.10.010` [64].
- **Accessible Links:** [J. Sport Health Sci. (`10.1016/j.jshs.2023.10.010`)](https://doi.org/10.1016/j.jshs.2023.10.010) [64]; [Official 2024 Running Table](https://pacompendium.com/running/) [65].

#### 4. Mathematical Foundation
The Compendium standardizes human energy cost as multiples of resting metabolic rate, where **$1\,\text{MET} = 3.5\,\text{mL O}_2 \cdot \text{kg}^{-1} \cdot \text{min}^{-1}$** ($\approx 1\,\text{kcal} \cdot \text{kg}^{-1} \cdot \text{h}^{-1}$) for adults sitting quietly [64]. The 2024 third update catalogs **1,114 specific activities** grouped under **22 major headings** using 5-digit activity codes, derived from published primary physiological energy-cost studies (`Adults aged 19–59 years`, separated from the 60+ Older Adult Compendium) [64].

#### 5. Original Equation and Parameter Values
The 2024 Adult Compendium provides discrete 5-digit code-to-MET lookup entries [64], [65]. Within Aetron's verified Running subset (`user_profile.dart:121-140`), the **six exact published Running speed-range entries** (inclusive endpoints, converted via $1\,\text{mi} = 1.609344\,\text{km}$) are:

| Compendium Code | Official Descriptor (`pacompendium.com/running/`) [65] | Speed Range ($\text{mph}$) | Speed Range ($\text{km/h}$) | Published MET |
|---|---|---|---|---|
| `12028` | Running, 4 to 4.2 mph (13 min/mile) | $[4.0, 4.2]$ | $[6.437376, 6.7592448]$ | `6.5` |
| `12029` | Running, 4.3 to 4.8 mph | $[4.3, 4.8]$ | $[6.9201792, 7.7248512]$ | `7.8` |
| `12030` | Running, 5.0 to 5.2 mph (12 min/mile) | $[5.0, 5.2]$ | $[8.04672, 8.3685888]$ | `8.5` |
| `12045` | Running, 5.5 to 5.8 mph | $[5.5, 5.8]$ | $[8.851392, 9.3341952]$ | `9.0` |
| `12050` | Running, 6–6.3 mph (10 min/mile) | $[6.0, 6.3]$ | $[9.656064, 10.1388672]$ | `9.3` |
| `12115` | Running, 9.3 to 9.6 mph | $[9.3, 9.6]$ | $[14.9668992, 15.4497024]$ | `14.8` |

#### 6. Input/Output Requirements
- **Inputs:** Activity category (`Running` for exact ranges; `Walking`/`Cycling` interim) and positive matched speed ($\text{km/h}$).
- **Outputs:** Official 5-digit Compendium code and standard MET value.

#### 7. Original Operating Conditions and Assumptions
1. Validated as population-average standardized estimates for **healthy adults aged 19–59 years** [64]; not individualized for sex, resting metabolic rate variance, cardiorespiratory fitness, or adolescents/older adults ($60+$).
2. Many Compendium codes specify environmental and contextual qualifiers omitted by smartphone GPS speed alone: firm/level surface (`17152`, `17170`, `17190`), grade/incline, carried load, self-selected pace (`17255`, `12145`), bicycle type/electric assist, drafting (`01060` explicitly specifies racing without drafting), and subjective effort (`wp15_mapping_screen_20261205.json`).

#### 8. Published Validation Results
Herrmann et al. [64] synthesize peer-reviewed indirect calorimetry and doubly labeled water literature across 1,114 activities; the Compendium itself is an epidemiological reference table rather than a predictive tracker algorithm, and explicit inter-individual variance around tabular MET means is acknowledged by the authors.

#### 9. Advantages and Limitations
- **Advantages:** Internationally standardized, peer-reviewed 5-digit taxonomy; exact table values eliminate arbitrary calorie constants; transparent citation to primary descriptors.
- **Limitations:** Speed-only mapping leaves gaps between published Running intervals (e.g., `4.8–5.0 mph`, `5.2–5.5 mph`, `5.8–6.0 mph`, `6.3–9.3 mph`), omits surface/grade/drafting/effort context for Walking and Cycling, and cannot claim individual physiological calorimetry accuracy.

#### 10. Relevance to Aetron
Provides the authoritative MET reference table backing Aetron's energy expenditure estimates (`WP-15`).

#### 11. Applicable Activity Modes
Running (6 exact published speed ranges locked), Walking and Cycling (interim midpoint lookup `15.04/.08` retained with disclosed `EVIDENCE_GAP`).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for the 2024 Adult Compendium reference source [64] and the 6 exact Running speed ranges (`user_profile.dart:121-140`, `publishedRunningMetForSpeed`). **Explicitly unresolved (`EVIDENCE_GAP` / `UNSOURCED — interim`):**
- Walking speed-MET midpoint mapping (`15.04`: `17151`–`17231`, `2.0..4.95 mph`), Cycling midpoint mapping (`15.08`: `01010`–`01060`, `<10..>20 mph`), and legacy out-of-range Running midpoint bands (`15.06`: `3.85..13.5 mph` filling unrepresented speed gaps) remain interim because surface, grade, drafting, and equipment context are unobserved.
- Adult age (`19–59` years) is not enforced as a runtime hard filter in the current worker profile input (`wp15_b6_metric_applicability_20261205.json`).

#### 13. Differences Between Official Compendium and Aetron Implementation
Where speed falls inside one of the 6 exact Running intervals, Aetron matches the official Compendium range boundaries inclusively without interpolation (`sourceGeneration` tagged). Outside those 6 intervals (and in Walking/Cycling), Aetron retains legacy continuous midpoint bands (`compendiumDistanceMet` at `user_profile.dart:144-198`) explicitly flagged as interim rather than inventing new official Compendium ranges.

#### 14. Existing Verification Evidence
- **Table & unit parity (`ALGORITHM_REPRODUCTION_MATRIX.md`):** `35` MET codes / `38` table checks verified; exact `6` Running range boundary checks verified (`wp15_mapping_screen_20261205.json`); `50` Flutter + `69` Deno focused tests pass (`T7a`, `B6`).
- **Benchmark 1A (`02d353c`):** Verifies deterministic arithmetic and `unavailable` abstention parity (`1,752/1,752`); physiological calorimetry validation is out of scope.

---

### 2.3 Gross MET-Based Energy Expenditure and Verified Activity-Mapping Scope (`WP-15`)

**Epistemic Classification:** `Published Scientific Equation` (Compendium Workbook [64], [65]) + `Aetron Qualification Contract` (`B6` `b1efafd`)  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (gross kcal formula, owner-bound mass provenance, exact-ms duration support, and qualification-first unavailability metadata)

#### 1. Research Problem
Translating a Compendium MET value into workout kilocalories ($\text{kcal}$) requires validated body mass ($m_{\text{kg}}$), active time support ($t_{\text{active}}$), and explicit semantics distinguishing **gross** expenditure (resting + activity energy) from **active/net** expenditure, while preventing silent fallback to fabricated body-mass defaults (e.g., `60 kg`) or emitting positive calories when distance/time support is misaligned.

#### 2. Original Publication and Full Citation
- S. D. Herrmann et al., "2024 Adult Compendium of Physical Activities," *J. Sport Health Sci.*, 2024 [64].
- Compendium of Physical Activities, *Adult Corrected METs Workbook* (`Adult Corrected METs!N4 = L4 * F4 * (M4 / 60)`) [65], [66].

#### 3. DOI and Accessible Source Link
- **DOI:** `10.1016/j.jshs.2023.10.010` [64].
- **Accessible Link:** [2024 Adult Compendium (`10.1016/j.jshs.2023.10.010`)](https://doi.org/10.1016/j.jshs.2023.10.010) [64].

#### 4. Mathematical Foundation
By definition of $1\,\text{MET} = 1\,\text{kcal}\cdot\text{kg}^{-1}\cdot\text{h}^{-1}$ (under the standard $3.5\,\text{mL O}_2\cdot\text{kg}^{-1}\cdot\text{min}^{-1}$ and $5\,\text{kcal}/\text{L O}_2$ convention), gross energy expenditure over an activity duration in hours ($t_{\text{active,s}}/3600$) is bilinear in $\text{MET}$ and body mass $m_{\text{kg}}$.

#### 5. Original Equation and Parameter Values
Exact equation implemented in `workout_session_finalizer.dart:271-312` and mirrored in the backend worker:
$$E_{\text{gross}} = \text{MET} \times m_{\text{kg}} \times \frac{t_{\text{active,s}}}{3600} \quad [\text{kcal}]$$
**Qualification & Missingness Contract (`B6` `b1efafd`):**
- **Owner-bound mass:** $m_{\text{kg}}$ must belong to the authenticated recording owner (`weightProvenance`); absent/unowned mass yields `caloriesAvailability = unavailable` and `0` kcal (never a fabricated `60 kg` default).
- **Support alignment:** In `isCompendiumDistance` terminal finalization, Compendium energy requires `alignment == DistanceTimeAlignment.alignedGpsEdges` (meaning `supportedMovingMs > 0`, `conflictingOverlapUs == 0`, `!wallClockReversalObserved`, `stepDistanceMeters == 0`, `!hasUnavailableStepDistance`, and single GNSS moving-support source matching `distanceKm`). Unaligned sessions retain distance but report `unavailable` energy metadata (`0 kcal`, `B6`).

#### 6. Input/Output Requirements
- **Inputs:** Selected `MET`, owner-verified body mass $m_{\text{kg}} > 0$, exact-millisecond active duration, and `DistanceTimeAlignment`.
- **Outputs:** Gross `calories` ($\text{kcal}$, labeled as Compendium estimate) plus `weightProvenance`, `energyBasis`, `metCodeUsed`, `metValueUsed`, `sourceGeneration`, and `caloriesAvailability`.

#### 7. Original Operating Conditions and Assumptions
Represents **gross** energy cost (including resting metabolic expenditure during the active workout window), assuming healthy adult resting metabolism ($1\,\text{MET}$) and unmeasured steady-state effort [64].

#### 8. Published Validation Results
Table and workbook algebraic identity (`Adult Corrected METs!N4`) [65]. Individual physiological accuracy against indirect calorimetry is **not** established by tabular parity alone.

#### 9. Advantages and Limitations
- **Advantages:** Exact parity with official Compendium workbook formula (`N4`); prevents cross-account mass leakage or fabricated 60 kg defaults; aligns client, Live Activity, and Deno worker provenance (`B6`).
- **Limitations:** Gross kcal cannot be validated as individual clinical/calorimetric expenditure without laboratory $\dot{V}\text{O}_2$ references; strict `alignedGpsEdges` gating withholds Compendium kcal on mixed GNSS/step-fallback workouts (`unalignedPartialOrAggregate`).

#### 10. Relevance to Aetron
Provides auditable, reproducible energy estimation and honest `unavailable` abstention across `Record`, finalization, and backend reconciliation.

#### 11. Applicable Activity Modes
Walking, Running, and Cycling (subject to `alignedGpsEdges` qualification and owner-mass availability; W/C and out-of-range R mappings retain interim `15.04/.06/.08` status).

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` (`b1efafd`, `COMPONENT_SELECTION_LOCKS_20261205.md`) for the gross MET equation, owner-mass provenance, exact-ms duration, and qualification-first `unavailable` metadata. Physiological calorimetry validation is explicitly excluded from scope (`MASTER_RESEARCH_PLAN.md` §1).

#### 13. Differences Between Official Workbook and Aetron Implementation
Aetron wraps the `MET * massKg * hours` formula in strict owner-mass provenance checks and `DistanceTimeAlignment.alignedGpsEdges` gating so unsupported workouts abstain cleanly rather than emitting misleading calorie numbers.

#### 14. Existing Verification Evidence
- **Formula & metadata parity (`B6`, `P6`):** `50` focused Flutter tests, `69` focused Deno tests, and `161` full Deno backend tests pass (`wp15_b6_metric_applicability_20261205.json`); owner mass (`60 kg` real vs. `null` absent) verified across `Record`, `WorkoutLiveActivityManager.swift`, and worker.
- **OpenMetabolics smoke check (`ALGORITHM_REPRODUCTION_MATRIX.md`):** Diagnostic-only check (`58,678` rows, `383.646 W` median) confirms reference tooling only; no physiological calorie accuracy claim is made.

### Table D1 — Energy Expenditure Methods Comparison (`WP-15`)

| Method / Reference | Epistemic Class | Inputs Required | Output Meaning | Suitability & Disposition (`02d353c`) |
|---|---|---|---|---|
| **2024 Adult Compendium Gross MET** (`Herrmann et al.` [64], [65]) | Published Reference & Equation | Activity code/MET, owner mass $m_{\text{kg}}$, active time $t$ | Gross $\text{kcal}$ estimate (population average, ages 19–59) | **`LOCKED_SELECTION` (formula, owner mass, 6 exact Running ranges)**; W/C & unmatched R interim (`15.04/.06/.08`). |
| **Individual Metabolic / Calorimetry Models** (e.g., $\dot{V}\text{O}_2$ / HR / body-comp) | Physiological Methods | Respiratory gas exchange, calibrated HR, or wearable power | Individualized net/gross energy expenditure | Out of Aetron smartphone scope (lacks metabolic gas analyzer / chest-strap HR requirement in core contract). |

---

## Part II — System Engineering (Non-Algorithmic Literature): Persistence, Transport, and Worker Reconciliation (`WP-16`)

> **Epistemic Boundary Notice:** `WP-16` is **System Engineering**, **NOT** published scientific algorithm literature. Encoding specifications, local database schemas, idempotent cloud synchronization, and client–worker reconciliation establish **data custody and software reproducibility**, not physical sensor accuracy.

### 3.1 Local Terminal Persistence and Route Serialization (`WP-16`)

1. **Local Database & Raw Custody (`Isar`):** `WorkoutSessionFinalizer` (`lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:413-460`) persists terminal workout summaries alongside raw GPS observations (`raw_gps_observation_count`, unique `(timestamp_us, lat, lng)` fix counts), raw step intervals, `MeasurementCoverage` JSON, and the local-only `platform_motion_activity` version-1 audit block (`fa73536`, `WP12_PLATFORM_MOTION_CONTRACT_20261205.md`).
2. **Route Geometry Serialization (`Google Encoded Polyline Algorithm Format` [67]):**
   - **Specification:** Google LLC, *Encoded Polyline Algorithm Format* [67] (`https://developers.google.com/maps/documentation/utilities/polylinealgorithm`).
   - **Engineering Role:** Quantizes coordinate deltas into variable-length base-64 ASCII strings at **precision 6** ($10^{-6}$ degree quantization, $\sim 0.11\,\text{m}$ at the equator) for compact display route caching.
   - **Boundary:** Strictly a lossy display compression format; canonical distance and worker raw audits never decode polylines to measure distance.

### 3.2 Cloud Transport, Privacy Stripping, and Worker Reconciliation (`WP-16`)

1. **Privacy/Local-Only Custody Stripping (`fa73536`):** `ScientificResultMetadata.mergeCache` preserves `platform_motion_activity` across local remote-refresh merges, whereas `withoutLocalEvidence` recursively strips `platform_motion_activity` before cloud or field-client result projection so raw platform activity timelines are not uploaded remotely (`WP12_PLATFORM_MOTION_CONTRACT_20261205.md`).
2. **PostgreSQL Key Projection & `float8` Round-Trip Guard (`B7` / `2B` / `2C`):**
   - Historical `T4b` exposed `6` Caramaschi Walking client–worker distance mismatches caused by duplicate-coordinate key differences and PostgreSQL `float8` default serialization rounding.
   - **`B7` GPS-Key Bridge:** Standardizes PostgreSQL `(timestamp_us, lat, lng)` upsert conflict key projection (`workout_session_finalizer.dart:452-460`) while preserving raw custody (`wp16_b7_measurement_integrity_20261205.json`).
   - **Worker Canonical Preservation (`deterministic-finalize-worker/index.ts`):** `matchesPostgresFloat8RoundTrip()` tolerates PostgreSQL default float8 serialization rounding (`<= max(|a|, |b|) * 5e-14`) on `input.workout.distance_km` while retaining exact `audit.live_distance_km` JSONB equality and `>= 1e-9 km` tamper rejection (`RESEARCH_EXECUTION_STATUS.md`).
   - **Qualification-First Energy Metadata (`B6`):** The worker emits `unavailable` energy metadata alongside aligned GPS distance whenever body mass or Compendium applicability is absent (`161/161` Deno backend tests pass at `SC-A3`).
3. **Unresolved Interim Audit Thresholds (`16.04` / `16.05` — `OPEN_SELECTION`):**
   - **Raw GPS audit caps (`16.04`, `deterministic-finalize-worker/index.ts:132`):** `GAP = 5 s`, `HARD_GAP = 90 s`, `HIGH = 20 m`, `POOR = 50 m`, `MAX = 100 m`, `MIN_SEG = 0.75 m` remain `UNSOURCED — interim` (`EVIDENCE_GAP`).
   - **Segment pace & speed audit bands (`16.05`, `deterministic-finalize-worker/index.ts:1990`):** Walking `300–1800 s/km` (`9 km/h` cap) and Cycling `180–900 s/km` remain `UNSOURCED — interim`. The worker's `20 m/s` (`72 km/h`) Cycling speed cap cites Bergman and Oksanen (2016) §2.1 [68] (`10.1111/tgis.12192`, a bicycle-routing conflation study), which is explicitly recorded as dataset-specific screening rather than universal workout validation (`LINKED_COMPONENT_SELECTION_20261205.md`).
4. **Verification Scope (`SC-A3` `02d353c` / `020ad38`):** `0 / 1,044` Walking client/worker `1 mm` mismatches in both control and candidate (`G-d` PASS), `0` raw custody diffs across `1,752` sessions (`G-c`), `161/161` Deno tests pass, and `35/35` Supabase migrations + PostgREST checks verified on disposable staging. Hosted physical evidence and scientific audit-rule validation (`16.04/.05`) remain open.

---

## 4. Rationale for Initial Group D Selection

1. **Exact Metrology Before Physiological Claims:** Locking exact-ms support partitions, SI/imperial conversions, and `DistanceTimeAlignment` (`P6`/`B6`) ensures every reported speed, pace, cadence, lap, and kcal metric has an auditable denominator and honest `unavailable` behavior when support is absent.
2. **Traceable Compendium Grounding:** Adopting Herrmann et al. (2024) [64] for the gross MET equation and the 6 exact Running ranges replaces opaque calorie heuristics while openly disclosing Walking/Cycling/unmatched Running context gaps (`15.04/.06/.08`) instead of interpolating unverified MET rows.
3. **Custody Separated from Scientific Truth:** Preserving client canonical results under `float8` round-trip guards (`WP-16`) ensures reproducible server reconciliation without mistaking deterministic serialization for physical sensor validation.

---

## 5. References (Group D)

[64] S. D. Herrmann et al., "2024 Adult Compendium of Physical Activities: A Third Update of the Energy Costs of Human Activities," *Journal of Sport and Health Science*, vol. 13, no. 1, pp. 6–12, 2024, doi: 10.1016/j.jshs.2023.10.010.  
[65] Compendium of Physical Activities, "2024 Adult Compendium Activity Tables (Walking, Running, Bicycling) and Adult Corrected METs Workbook," 2024. [Online]. Available: https://pacompendium.com/running/  
[66] Compendium of Physical Activities, "Unit Conversions," Companion Reference for the Adult Compendium of Physical Activities. [Online]. Available: https://pacompendium.com/unite-conversions/  
[67] Google LLC, "Encoded Polyline Algorithm Format," Google Maps Platform Utilities Documentation. [Online]. Available: https://developers.google.com/maps/documentation/utilities/polylinealgorithm  
[68] C. Bergman and J. Oksanen, "Conflation of OpenStreetMap and Mobile Sports Tracking Data for Automatic Bicycle Routing," *Transactions in GIS*, vol. 20, no. 6, pp. 848–868, 2016, doi: 10.1111/tgis.12192.  
