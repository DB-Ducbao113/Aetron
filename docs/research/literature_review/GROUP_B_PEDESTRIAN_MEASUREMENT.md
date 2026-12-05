# Group B Literature Review — Pedestrian Measurement (`WP-07`–`WP-11`, Step-Lane `WP-14`)

**Document Version:** v1.0 — Initial Coordinated Core Engine (`02d353c983696beb4e8750a4ba61508e99232b4a`)  
**Executable Runtime Pin:** `fa735368f82cff585f20645918f6b305e7409467` (incorporating Agent A `a7841f7`/`c7ac478`, B8 `2073864`, and `SC-A4` closure; Benchmark 1A characterization at `020ad38`)  
**Parent Chapter:** [LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md](LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md)  
**Scientific Status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`**. Component locks apply solely to their demonstrated contracts and do **not** close `G08 = FAIL` (`WP-09` missing-GNSS stationary shake nuisance), causal 10 s vs. offline full-bout equivalence (`07.03`), interim cadence fallback windows (`10.02/.03`), Benchmark 1B (`SEALED`), or Benchmark 2 physical iPhone testing (`NOT TESTED`).

---

## 1. Group Overview and Component Relationships

Group B governs pedestrian step detection (`WP-07` Walking, `WP-08` Running), non-locomotion nuisance suppression (`WP-09`), cadence estimation (`WP-10`), and step-based distance estimation during indoor or GNSS-outage intervals (`WP-11`, feeding the step-lane fallback of `WP-14`). Cycling explicitly excludes all pedestrian step counts and step distance (`0 m`).

Within the locked initial Core Engine (`02d353c`), Group B exhibits five explicit cross-component couplings (`DEP-B1`–`DEP-B5` documented in `GROUP_B_COMPONENT_LOCK_20261205.md` and `SC_A4_SHARED_MOTION_DEPENDENCY_20261205.md`):

```mermaid
flowchart LR
    IMU["10 Hz Accel (Walking)"] --> Oak["WP-07: Forest Oak Core<br/>(PARTIALLY_LOCKED, 45fb410)"]
    OS["WP-07 Fallback / WP-08 Running:<br/>Native Step Counters<br/>(CMPedometer / TYPE_STEP_COUNTER)"] --> Cadence["WP-10: Native Scalar &<br/>Count-Time Cadence<br/>(PARTIALLY_LOCKED)"]
    Oak -->|"DEP-B1: 10s bout + epoch Hz"| Cadence
    Oak -->|"Stationary GNSS veto only"| Nuisance["WP-09: False Motion<br/>(BLOCKED / OPEN_SELECTION; G08=FAIL)"]
    Oak -->|"DEP-B2/B3"| StepDist{"WP-11: Exclusive Step-Lane Distance<br/>(LOCKED_SELECTION)"}
    OS -->|"DEP-B4: monotonic delta"| StepDist
    Profile["Owner-Bound Height & Group<br/>(Walking only)"] --> StepDist
    StepDist -->|"W + valid profile"| Pratama["Pratama Eq. (3)<br/>0.415H (M) / 0.413H (F)"]
    StepDist -->|"W no profile or R + valid native delta"| AppleDist["Apple CMPedometerData.distance<br/>(delta >= 0)"]
    StepDist -->|"Missing eligible input"| Unavail["unavailable (0 m, flagged)"]
    CMA["WP-12: Apple Foreground CMMotionActivity<br/>(SC-A4: REJECTED for Group B)"] -. "No suppression / override" .-> Oak
    CMA -. "No override" .-> StepDist
```

Key architectural invariants:
- **`DEP-B1` (`WP-07`/`08` $\to$ `WP-10`):** Batched 10 s Forest Oak bouts supply an epoch cadence scalar (`nativeCadenceStepsPerSec`), while delayed OS batches preserve at least two `_windowQueue` entries across $>6\,\text{s}$ gaps and distinguish warm-up unavailability (`null`) from measured stationary `0 spm`.
- **`DEP-B2` (`WP-07`/`08` + `WP-10` $\to$ `WP-11`):** Because neither 10 s Forest Oak bouts nor batched OS pedometers emit per-step $\Delta t$ timestamps, `WP-11` selects cadence-independent `Pratama Eq. (3)` (for Walking with valid owner profile) and `CMPedometerData.distance` (for Running and profile-less Walking), rather than single-step $\Delta t$-dependent formulas (`Tian` [41]) or circular speed models (`Malisoux` [43]).
- **`DEP-B3` (`WP-07` + `WP-09` $\to$ `WP-11`):** Without GNSS, stationary shaking (`ShakeUnlock`) still admits `Forest Oak` steps (`G08 = FAIL`), but absent profile/native distance cleanly yields `0 m` (`unavailable`) rather than fabricating distance.
- **`DEP-B4` (`WP-07`/`08` + `WP-14` $\to$ `WP-11`):** Native cumulative distance deltas propagate even on `rawDelta == 0` ticks (`a7841f7`), and Walking auxiliary-to-OS stream handover avoids restarting `CMPedometer` (`2073864`).
- **`DEP-B5` (`SC-A4`):** Foreground-only `CMMotionActivity` is explicitly rejected from suppressing `WP-07`/`08` counts, `WP-10` cadence, or `WP-11` distance.

---

## 2. Locked and Source-Verified Group B Components

### 2.1 Forest Oak Source-Verified Core (`WP-07`)

**Epistemic Classification:** `Published Scientific Algorithm`  
**Lock Status (`02d353c`):** `PARTIALLY_LOCKED` (`509/509` split-oracle core and OS fallback contract locked; causal 10 s vs. offline full-bout gap `07.03` and no-GNSS nuisance `G08 = FAIL` remain open)

#### 1. Research Problem
Clinical and free-living smartphone accelerometry requires detecting walking steps across unconstrained body carry locations (hand, pocket, bag) and varying sampling rates without device-specific amplitude calibration. Simple peak-threshold detectors either double-count non-gait arm swings or fail when phone orientation changes.

#### 2. Original Publication and Full Citation
- **Primary Step-Counting Paper:** M. Straczkiewicz, N. L. Keating, E. Thompson, U. A. Matulonis, S. M. Campos, A. A. Wright, and J.-P. Onnela, "Open-Source, Step-Counting Algorithm for Smartphone Data Collected in Clinical and Nonclinical Settings: Algorithm Development and Validation Study," *JMIR Cancer*, vol. 9, art. no. e47646, Nov. 2023 [35].
- **Companion Walking-Recognition Paper:** M. Straczkiewicz, E. J. Huang, and J.-P. Onnela, "A 'One-Size-Fits-Most' Walking Recognition Method for Smartphones, Smartwatches, and Wearable Accelerometers," *npj Digital Medicine*, vol. 6, no. 1, art. no. 29, 2023 [36].
- **Pinned Author Python Code:** Onnela Lab, *Forest Oak (`src/forest/oak/base.py`)*, GitHub commit `45fb41038bd46c25d9e6a4442aa74fa03b501317`, BSD-3-Clause [37].

#### 3. DOI and Accessible Source Link
- **DOIs:** `10.2196/47646` [35]; `10.1038/s41746-022-00745-z` [36].
- **Accessible Links:** [JMIR Cancer e47646](https://doi.org/10.2196/47646) [35]; [Onnela Lab `oak/base.py` (`45fb410`)](https://github.com/onnela-lab/forest/blob/45fb41038bd46c25d9e6a4442aa74fa03b501317/src/forest/oak/base.py) [37].

#### 4. Mathematical Foundation
Forest Oak maps tri-axial smartphone acceleration into a time-frequency representation via a **synchrosqueezed continuous wavelet transform (SSQ-CWT)** using a generalized **analytic Morse wavelet**, concentrates energy along instantaneous frequency ridges (`ssqueezepy 0.6.6`), screens 1-second epochs by peak-to-peak acceleration range, extracts dominant step-frequency peaks inside the human walking cadence band, rejects low-frequency sway and high-frequency harmonics via spectral peak-ratio checks, and enforces temporal cadence continuity across at least three consecutive seconds.

#### 5. Original Equation and Parameter Values
From Straczkiewicz et al. [35], pinned source `45fb410` [37], and Aetron's exact port (`lib/core/services/sensor/forest_oak_step_detector.dart:12-334`):
1. **Resampling & Gravity-Normalized Magnitude:** Tri-axial acceleration $(a_x, a_y, a_z)$ is linearly interpolated onto a uniform $f_s = 10\,\text{Hz}$ grid ($\Delta t = 100{,}000\,\mu\text{s}$), and normalized against standard gravity $g_0 = 9.80665\,\text{m/s}^2$:
   $$a_m[n] = \frac{\sqrt{a_x[n]^2 + a_y[n]^2 + a_z[n]^2}}{9.80665} - 1$$
2. **1-Second Activity Screen:** Each non-overlapping 10-sample (1 s) window passes iff:
   $$\max_{n \in W_s} a_m[n] - \min_{n \in W_s} a_m[n] \ge 0.3\,g$$
   At least $T_{\min} = 3$ active seconds are required to evaluate a bout.
3. **Synchrosqueezed Generalized Morse CWT (`ssqueezepy 0.6.6`):** Using analytic generalized Morse parameters $\beta = 90, \gamma = 3$ (center frequency $\omega_{\beta,\gamma} = 30^{1/3}$), reflected padding, and Tukey window ($\alpha = 0.02$), the frequency-domain filter at scale $a_j$ and angular frequency $\omega_k$ is:
   $$\hat{\psi}(a_j \omega_k) = 2 \exp\!\left(90 \ln\!\left(\frac{a_j \omega_k}{30^{1/3}}\right) + 30 - (a_j \omega_k)^3\right)$$
   Instantaneous frequency reassignment is evaluated wherever wavelet power exceeds the amplitude floor $(10\,\epsilon_{\text{float32}})^2$ ($\epsilon_{\text{float32}} \approx 1.19209 \times 10^{-7}$), and summed power per 1 s epoch is linearly interpolated onto an 80-bin grid from $0.50\,\text{Hz}$ to $4.45\,\text{Hz}$ ($\Delta f = 0.05\,\text{Hz}$).
4. **Peak Selection & Harmonic Veto:** Searching step-band bins $18\text{--}36$ ($[1.40, 2.30]\,\text{Hz}$), let $p_{\text{in}}$ be the highest local peak in $[1.40, 2.30]\,\text{Hz}$ and $p_{\max}$ the global spectral peak across $[0.50, 4.45]\,\text{Hz}$. The epoch peak is rejected (`-1`) if:
   - $f(p_{\max}) < 1.40\,\text{Hz}$ and $P(p_{\max})/P(p_{\text{in}}) \ge 0.6$, or
   - $f(p_{\max}) > 2.30\,\text{Hz}$ and $P(p_{\max})/P(p_{\text{in}}) \ge 2.5$.
5. **Continuity & Step Accumulation:** Valid peaks must persist across $\ge 3$ consecutive 1 s epochs with adjacent bin jumps $|\Delta b| \le 20$ ($\le 1.0\,\text{Hz}$). Each surviving second $s$ contributes $f_s \times 1\,\text{s}$ steps (tracked in integer $0.05\,\text{Hz}$ units, rounded at bout completion).

#### 6. Input/Output Requirements
- **Inputs:** Timestamped tri-axial raw accelerometer samples $(t_{\mu\text{s}}, a_x, a_y, a_z)$ in $\text{m/s}^2$ (including gravity).
- **Outputs:** Cumulative rounded walking steps, 10 s bout delta steps, `movingIntervals` (`startUs`, `endUs`), 1 s advisory activity epoch (`activityEpoch`), and final-epoch cadence in Hz.

#### 7. Original Operating Conditions and Assumptions
Designed for offline processing of smartphone accelerometer bouts (typically $\ge 10\,\text{Hz}$ or resampled to $10\,\text{Hz}$), assuming walking step frequencies fall within $1.4\text{--}2.3\,\text{Hz}$ ($84\text{--}138\,\text{spm}$) across unconstrained phone placements [35].

#### 8. Published Validation Results
Straczkiewicz et al. [35] evaluated Forest Oak across eight independent datasets grouped into three validation frameworks:
1. **Cross-body validation** ($n = 103$ participants, 5 datasets, mixed controlled/free-living placements; mean $751.7 \pm 581.2$ steps): mean bias **$-7.2$ steps** ($-0.5\%$), limits of agreement (LoA) $-47.6$ to $33.3$ steps.
2. **Visually assessed validation** ($n = 107$ participants, 2 datasets, manual observation ground truth; mean $367.4 \pm 359.4$ steps): mean bias **$-0.4$ steps** ($+0.1\%$), LoA $-75.2$ to $74.3$ steps.
3. **Commercial wearable comparison** ($n = 45$ patients with advanced cancer, 1 dataset vs. Fitbit Charge 2; Fitbit mean $1{,}931.2 \pm 2{,}338.4$ steps): mean difference **$-67.1$ steps** ($3.4\%$), LoA $-603.8$ to $469.7$ steps.

#### 9. Advantages and Limitations
- **Advantages:** Orientation-invariant via vector magnitude, no amplitude calibration, open-source BSD-3-Clause weights/grid, and high accuracy across carry placements during genuine walking bouts [35].
- **Limitations:** 10 s chunking creates up to 10 s publication latency; offline full-bout execution differs from causal 10 s streaming (`07.03`); fails to reject periodic stationary shaking (`ShakeUnlock`, `G08 = FAIL`) because rhythmic hand shaking mimics $1.4\text{--}2.3\,\text{Hz}$ periodicity; step-band upper limit $2.3\,\text{Hz}$ ($138\,\text{spm}$) is unsuitable for Running.

#### 10. Relevance to Aetron
Serves as the canonical Walking step detector (`ResearchWalkingStepSensorAdapter` when `!running && !preferOperatingSystem`), supplemented by OS pedometer fallback when accelerometer streaming is unavailable or disabled.

#### 11. Applicable Activity Modes
**Walking only.** Not applicable to Running (`WP-08`) or Cycling (pedestrian counts excluded).

#### 12. Exact Scope of Current Aetron Selection
`PARTIALLY_LOCKED`: the source CWT grid/weights (`45fb410`), `509/509` split-oracle core parity, 10 s causal adapter lifecycle, and OS fallback boundary are locked. **Explicitly unresolved:** Finding `07.03` (causal 10 s partition difference vs. author full-bout concatenation) and `WP-09` missing-GNSS stationary nuisance (`G08 = FAIL`).

#### 13. Differences Between Original Method and Aetron Implementation
1. **Causal 10 s Bout Partitioning:** The author's reference concatenates all active seconds across an entire recording before running one global SSQ-CWT, whereas Aetron runs an online causal 10 s (`100`-sample) streaming buffer (`_boutSamples = 100`) and flushes partial remainders (`>= 7` samples padded, `< 7` trimmed) on `finishBout()`. On the 509-record parity corpus, full-bout vs. 10 s split changes totals on `287/509` records (`ALGORITHM_REPRODUCTION_MATRIX.md`).
2. **Stationary-GNSS Veto:** In `Record`, confirmed GNSS stillness suppresses Walking step crediting (`forestOak_stationary_observational` archival custody), whereas missing-GNSS periods retain raw Forest Oak admissions.

#### 14. Existing Verification Evidence
- **Split-oracle parity (`Y' -> Z1`):** `509/509` exact step match against pinned split-core Python reference (`45fb410`); live adapter matches `432/509` after capture-time ingress fixes (`427/509` prior).
- **Benchmark 1A (`02d353c` / `020ad38`):** `Cambridge` (`n=117`) step MAE `18.436`; `PedEval` (`n=90`) MAE `77.389`; `OxfordWPD` (`n=12`) MAE `24.0`; `ShakeUnlock` Walking nuisance `77/290` sitting (`986` steps) and `78/290` standing (`976` steps) — `G08 = FAIL` retained openly.

---

### 2.2 Native Step Counters — Walking Fallback (`WP-07`) and Canonical Running (`WP-08`)

**Epistemic Classification:** `Official Platform API Contract`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (canonical Running step authority in `WP-08`; retained OS fallback contract in `WP-07`)

#### 1. Research Problem
Walking step detectors tuned to $1.4\text{--}2.3\,\text{Hz}$ saturate below running cadences ($150\text{--}200+\,\text{spm}$), while Aetron's experimental 50 Hz Xu Running detector (`WP-08`) could not reproduce the published `98.35%` free-hand accuracy (`85.13%` on repo labels) and produced heavy false positives during stationary shaking. A reliable, power-efficient, OS-authorized step source is required for Running and as a hardware fallback for Walking.

#### 2. Original Publication and Full Citation
- Apple Inc., *Core Motion Framework: `CMPedometer`* [3], [4].
- Google LLC, *Android Developers: `android.hardware.Sensor#TYPE_STEP_COUNTER`* [7].

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (proprietary platform API specifications).
- **Accessible Links:** [Apple `CMPedometer`](https://developer.apple.com/documentation/coremotion/cmpedometer) [3]; [Android `TYPE_STEP_COUNTER`](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER) [7].

#### 4. Mathematical Foundation
Both APIs expose hardware-coprocessor cumulative step counters whose internal signal-processing / ML classification pipelines are proprietary and unpublished. At the application layer, Aetron models the sensor stream as a monotonic cumulative sequence $N_{\text{raw}}(t_k) \in \mathbb{Z}_{\ge 0}$ rebased at session start $N_0$ and adjusted for paused intervals $N_{\text{paused}}$:
$$N_{\text{active}}(t_k) = \max\!\big(0,\; (N_{\text{raw}}(t_k) - N_0) - N_{\text{paused}}(t_k)\big)$$
with hardware counter reset/reboot detection when $N_{\text{raw}}(t_k) < N_{\text{raw}}(t_{k-1})$.

#### 5. Original Equation and Parameter Values
Internal detector weights, filter cutoffs, and thresholds are unpublished vendor internals. Aetron enforces official API contract rules (`ios/Runner/AetronStepSensorPlugin.swift:136-180`, `lib/core/services/sensor/native_step_sensor_adapter.dart:122-178`, `lib/core/services/step_tracking_service.dart:519-560`):
- Apple `CMPedometer.startUpdates(from: dateOfLastReboot)` emits `data.numberOfSteps.intValue` and `data.endDate` capture timestamps (`iosCoreMotion`).
- Android `TYPE_STEP_COUNTER` emits cumulative steps since last device reboot with event timestamp at the latest counted step (`androidStepCounter`).
- Both ordered native sources bypass Aetron's legacy unbatched `4.5 steps/s` burst gate (`step_tracking_service.dart:522-527`).

#### 6. Input/Output Requirements
- **Inputs:** OS Motion & Fitness permission (iOS) or `ACTIVITY_RECOGNITION` permission (Android) + active motion coprocessor stream.
- **Outputs:** Monotonic integer `rawSteps`, UTC capture timestamp `timestampMs`, optional `nativeCadenceSps` (iOS `currentCadence`), and optional cumulative `distance` (iOS `CMPedometerData.distance`).

#### 7. Original Operating Conditions and Assumptions
Operates asynchronously under OS hardware batching (`CMPedometer` / Android hardware FIFO). Cannot be injected with offline CSV accelerometer archives (`Oxford`, `ShakeUnlock`, `SHL`), so offline host benchmarks evaluate contract logic or fall back to accelerometer detectors where applicable.

#### 8. Published Validation Results
Not published (proprietary platform specifications).

#### 9. Advantages and Limitations
- **Advantages:** Ultra-low power (runs on M-series / sensor hub coprocessor), screen-lock resilient, officially supported by iOS/Android, immune to Android/iOS background throttling of raw high-rate IMU listeners.
- **Limitations:** Opaque internal model; cannot be replayed on offline raw-accelerometer benchmark datasets; asynchronous batch delivery delays require Benchmark 2 physical iPhone testing (`DEVICE_EVIDENCE`).

#### 10. Relevance to Aetron
Owns canonical Running step counts (`WP-08`) and provides the hardware fallback step counter for Walking (`WP-07`) when `Forest Oak` is unavailable or bypassed.

#### 11. Applicable Activity Modes
Running (canonical primary owner) and Walking (OS fallback). Excluded from Cycling.

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` for canonical Running step authority and native counter contract semantics (`a7841f7`, `2073864`, `SC-A4`). Physical iPhone step accuracy, batching latency, and nuisance rejection remain `DEVICE_EVIDENCE` (Benchmark 2 `NOT TESTED`).

#### 13. Differences Between Platform Contract and Aetron Implementation
Aetron wraps the raw OS counters with reboot-reset rebasing, pause-offset isolation, equal-timestamp delta admission, and bypass of the legacy `4.5 steps/s` unbatched burst guard (`wp08_running_native_contract_test.dart`).

#### 14. Existing Verification Evidence
Host contract suites (`test/wp08_running_native_contract_test.dart`, `test/wp01_sensor_contract_test.dart`, `test/sc_a4_shared_motion_dependency_test.dart`) verify reset recovery, delayed batch admission, equal-timestamp updates, pause subtraction, and isolation from foreground `CMMotionActivity`. In Benchmark 1A (`02d353c`), `SHL` Running (`n=88`) lacks step ground truth (`UNAVAILABLE`), and `ShakeUnlock` Running negative controls emit `0/580` false steps; physical iPhone `CMPedometer` timing and count accuracy await Benchmark 2.

---

### 2.3 Native Cadence and Count-Time Arithmetic (`WP-10`)

**Epistemic Classification:** `Official Platform API Contract` (Apple `currentCadence` [4]) + `Standard Mathematical Definition` (biomechanical count-rate conversion)  
**Lock Status (`02d353c`):** `PARTIALLY_LOCKED` (exact rate arithmetic, `currentCadence * 60`, and `null` warm-up vs. `0` zero separation locked; trailing `6 s / 1.5 s / 4 s` fallback window `10.02` and `4.5 steps/s` generic burst gate `10.03` remain interim `OPEN_SELECTION`)

#### 1. Research Problem
Workout cadence (steps per minute, $\text{spm}$) must combine hardware-provided scalar cadence rates with count-over-time fallback when hardware cadence is absent, without conflating initial sensor warm-up unavailability (`null`) with stationary rest (`0 spm`), without truncating high-cadence sprinting via arbitrary ceilings, and without dividing step counts by UI refresh tick intervals rather than capture-time observation support.

#### 2. Original Publication and Full Citation
- Apple Inc., *Core Motion: `CMPedometerData.currentCadence`* [4] (native scalar rate in steps/second).
- Standard biomechanical rate definition (steps per minute $= 60 \times \text{steps} / \Delta t_{\text{s}}$; verified in `lib/core/services/cadence_calculator_service.dart:146-187`).

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (standard dimensional unit conversion & Apple SDK specification).
- **Accessible Link:** [Apple `CMPedometerData.currentCadence`](https://developer.apple.com/documentation/coremotion/cmpedometerdata/currentcadence) [4].

#### 4. Mathematical Foundation
Cadence is the temporal step-event rate $f_{\text{step}}$ expressed in $\text{min}^{-1}$ ($\text{spm}$):
$$c = 60 \cdot f_{\text{step}} = \frac{60 \cdot \Delta N}{\Delta t_{\text{s}}} \quad [\text{spm}]$$
using exact capture-time support $\Delta t_{\text{s}} > 0$ rather than delivery ticks.

#### 5. Original Equation and Parameter Values
From `cadence_calculator_service.dart:69-187`:
1. **Native Scalar Conversion (`sourceCadenceSpm`):** Given finite $f_{\text{native}} \ge 0$ ($\text{steps/s}$ from iOS `CMPedometerData.currentCadence` or Forest Oak epoch Hz):
   $$c_{\text{native}} = \operatorname{round}(60.0 \cdot f_{\text{native}})$$
2. **Count-Time Conversion (`computeCountRateSpm`):** Given $\Delta N \ge 0$ and finite $\Delta t_{\text{s}} > 0$:
   $$c_{\text{count}} = \operatorname{round}\!\left(\frac{60.0 \cdot \Delta N}{\Delta t_{\text{s}}}\right)$$
3. **Warm-up Unavailability vs. Measured Zero (`computeInstantCadenceOrNull`, `A3`):**
   - Returns `null` (`isCadenceAvailable = false`) during single-sample initialization or when fallback span $\Delta t_{\text{s}} < 1.5\,\text{s}$ without native scalar cadence.
   - Returns `0` (`isCadenceAvailable = true`) when native `currentCadence == 0.0`, when $\Delta N = 0$ over $\Delta t_{\text{s}} \ge 1.5\,\text{s}$, or after inactivity $> 4\,\text{s}$.
   - Preserves high rates $> 270\,\text{spm}$ without runtime clamping (`kMaxCadenceSpm = 270.0` retained solely as an inactive legacy diagnostic constant).

#### 6. Input/Output Requirements
- **Inputs:** `activeSteps` ($\mathbb{Z}_{\ge 0}$), UTC capture `timestamp`, optional `nativeCadenceStepsPerSec` ($\text{steps/s}$), and active moving duration ($\text{s}$) for session average cadence.
- **Outputs:** Nullable instantaneous cadence `int?` ($\text{spm}$ or `null`), `isCadenceAvailable` flag, and integer average cadence ($\text{spm}$).

#### 7. Original Operating Conditions and Assumptions
Assumes monotonic capture timestamps and positive observation intervals. `CMPedometerData.currentCadence` is available on iOS 9.0+ hardware (`CMPedometer.isCadenceAvailable()`); Android `TYPE_STEP_COUNTER` does not emit scalar cadence, triggering the count-window fallback.

#### 8. Published Validation Results
Exact unit conversion ($1\,\text{steps/s} = 60\,\text{spm}$) and count-rate arithmetic are mathematical identities. Apple does not publish peer-reviewed cadence MAE tables for `CMPedometerData.currentCadence`.

#### 9. Advantages and Limitations
- **Advantages:** Exact unit parity across native scalar, Forest Oak epoch scalar, and count-time intervals; honest `null` warm-up abstention (`A3`); retains minimum 2 queue entries across $> 6\,\text{s}$ delayed OS batches (`DEP-B1`); removes arbitrary `270 spm` truncation.
- **Limitations:** Fallback trailing window parameters (`windowDuration = 6 s`, `kMinWindowDurationSec = 1.5 s`, `inactivityTimeout = 4 s`, Finding `10.02`) and generic unbatched burst gate (`4.5 steps/s` for `delta > 5`, Finding `10.03`) remain `UNSOURCED — interim` measurement-affecting rules (`EVIDENCE_GAP`).

#### 10. Relevance to Aetron
Supplies live and session-average cadence for Walking and Running metrics (`WP-15`), UI feedback, and `WP-10` contract compliance.

#### 11. Applicable Activity Modes
Walking and Running. Excluded from Cycling (no pedal cadence sensor).

#### 12. Exact Scope of Current Aetron Selection
`PARTIALLY_LOCKED`: native `currentCadence * 60`, count/support-time conversion `60 * steps / dt_sec`, `null` warm-up vs. `0` stationary separation, and removal of the `270 spm` runtime clamp are `LOCKED_SELECTION`. Findings `10.02` (`6 s / 1.5 s / 4 s` fallback window) and `10.03` (`4.5 steps/s` generic plugin gate) remain `OPEN_SELECTION` / `EVIDENCE_GAP`, and physical iOS `currentCadence` latency is `DEVICE_EVIDENCE`.

#### 13. Differences Between Standard Definition and Aetron Implementation
Aetron layers the interim `6 s / 1.5 s / 4 s` sliding queue (`_windowQueue` retaining $\ge 2$ samples across long batch gaps) when `nativeCadenceStepsPerSec` is absent, and retains pure engineering publication/liveness limits (`kSensorStaleThreshold = 15 s`, `_kEmitThrottleMs = 300 ms`).

#### 14. Existing Verification Evidence
- **Contract & analytical parity (`A3`):** `wp10_a3_cadence_contract_test.dart` (`4/4` pass) and `wp10_cadence_selection_test.dart` (`14/14` pass on `OxfordWPD` `oak_whole_record` MAE `7.226 spm`, Android paired `0.998 spm`, and `Xu` flat-running trials `11–15` MAE `2.023 spm`), plus fixtures preserving `276/300/360 spm` and fractional-time `96 spm`.
- **Benchmark 1A (`02d353c` / `020ad38`):** Correctly shifted `24` initial `[1 s, 2 s]` warm-up `cadence_epochs` across the `12` `OxfordWPD` sessions from false `0` to `null` (`2,335` post-warmup `OxfordWPD` epochs retain `19.585 spm` MAE).

---

### 2.4 Pratama Height-Based Step-Length Equation (`WP-11`)

**Epistemic Classification:** `Published Scientific Algorithm`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (Walking indoor/outage step lane when valid owner-bound height and sex group exist)

#### 1. Research Problem
During indoor walking or outdoor GNSS outages (`step_fallback`), step counts alone cannot yield distance without an individual step-length estimate $L$. Prior Aetron versions shipped unsourced Ordinary Least Squares (OLS) fits to Renaudin Eq. (8) over `SLEDataset2` and `RBDS`, dataset-mean defaults, and arbitrary stride clamps (`11.02`–`11.04`, `11.06`). Meanwhile, dynamic acceleration-amplitude estimators (`Weinberg`, `Kim`) exhibit nearly $2\times\text{--}3\times$ excursion shifts across phone carry placements (`Brajdić & Harle` [39]), and frequency-based formulas (`Tian` [41]) require per-step $\Delta t$ unavailable from 10 s `Forest Oak` bouts or batched OS counters. A published, carry-invariant, source-faithful Walking step-length equation compatible with batched step counts was needed.

#### 2. Original Publication and Full Citation
A. R. Pratama, Widyawan, and R. Hidayat, "Smartphone-Based Pedestrian Dead Reckoning as an Indoor Positioning System," in *Proc. 2012 International Conference on System Engineering and Technology (ICSET)*, Bandung, Indonesia, Sep. 2012, pp. 1–6 [38].

#### 3. DOI and Accessible Source Link
- **DOI:** `10.1109/ICSEngT.2012.6339316` [38].
- **Accessible Link:** [IEEE ICSET 2012 (`10.1109/ICSEngT.2012.6339316`)](https://doi.org/10.1109/ICSEngT.2012.6339316) [38].

#### 4. Mathematical Foundation
Pratama et al. [38] formulate three step-length estimators for smartphone Pedestrian Dead Reckoning (PDR): a static anthropometric model (proportional to standing height $H$ with sex-stratified constants) and two dynamic acceleration-based models (`Kim` and `Weinberg`). The static anthropometric formulation treats average step length $L$ as a fixed sex-specific proportion of body stature $H$.

#### 5. Original Equation and Parameter Values
From Pratama et al. §II.D Eq. (3) [38] (exact port in `lib/features/workout/domain/services/research_walking_step_length.dart:11-21`):
$$L_{\text{step}}(H, g) = \begin{cases} 0.415 \cdot H, & g = \text{male} \\ 0.413 \cdot H, & g = \text{female} \end{cases}$$
where $H > 0$ is finite body height in meters ($\text{m}$), and $L_{\text{step}}$ is meters per individual step ($\text{m/step}$). For $H = 1.75\,\text{m}$, $L_{\text{male}} = 0.72625\,\text{m}$ and $L_{\text{female}} = 0.72275\,\text{m}$.

#### 6. Input/Output Requirements
- **Inputs:** Finite owner-bound standing height $H > 0$ ($\text{m}$) and verified binary sex group (`male` / `female`) matching `_recordingOwnerId`, plus admitted Walking step delta $\Delta N > 0$.
- **Outputs:** Step length $L_{\text{step}}$ ($\text{m/step}$) and step-lane distance increment $\Delta d = \Delta N \cdot L_{\text{step}}$ ($\text{m}$), tagged `step_length_source = 'pratama_2012_eq3'`.

#### 7. Original Operating Conditions and Assumptions
Evaluated by Pratama et al. [38] on **15 participants** walking at natural self-selected pace along **10 m, 20 m, and 30 m indoor corridors** using a smartphone PDR setup. Assumes adult human walking at typical corridor pace and accurate self-reported/measured stature; does not model cadence-dependent stride lengthening at very slow or fast walking speeds, and is **not** applicable to Running.

#### 8. Published Validation Results
In Pratama et al. Table 1 (*Displacement Estimation Error*) [38], across the 10/20/30 m indoor walking trials:
- **Static model (Eq. 3, `0.415 H` / `0.413 H`):** mean displacement estimation error **$2.5815\,\text{m}$**, standard deviation **$1.5859\,\text{m}$** (compared against Kim mean $1.6917\,\text{m}$, SD $1.2858\,\text{m}$).

#### 9. Advantages and Limitations
- **Advantages:** Exact published coefficients with zero local fitting; $0.0\%$ carry-placement sensitivity across handheld/pocket/bag carry modes; requires zero per-step $\Delta t$ timestamps (fully compatible with 10 s `Forest Oak` bouts and batched OS counters); zero circular speed coupling.
- **Limitations:** Ignores cadence/speed variation within Walking (in Aetron's `SLEDataset2` comparison, per-step MAE is `9.23 cm` overall and rises to `12.87 cm` at fast walking paces, `WP11_METHOD_SELECTION.md`); unavailable when owner profile height or sex is absent or unverified (`userProfile == null`).

#### 10. Relevance to Aetron
Eliminates all unsourced Aetron OLS fits (`11.02`, `11.03`), cohort means (`11.04`), and legacy stride multipliers (`11.06`) from `lib/`, providing a source-faithful, deterministic Walking step-distance lane whenever owner stature and sex are verified (`D2` `b09980b`).

#### 11. Applicable Activity Modes
**Walking only** (indoor or GNSS-outage `step_fallback` lane when valid owner-bound height and sex group are available). Never applied to Running or Cycling.

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` (`b09980b`, `COMPONENT_SELECTION_LOCKS_20261205.md`) for Walking with valid owner-bound profile (`profile.ownerId == _recordingOwnerId`). When profile is absent or invalid, Walking falls back exclusively to `CMPedometerData.distance` (if available) or `unavailable` (`0 m`).

#### 13. Differences Between Original Method and Aetron Implementation
1. **All-Cadence Walking Application:** Pratama et al. [38] tested natural corridor pace, whereas Aetron applies Eq. (3) across every Walking cadence within an indoor/outage step lane when an owner profile is valid (explicitly preserving the `0.415`/`0.413` constants unmodified).
2. **Owner-Binding & Missingness:** Aetron enforces strict profile-owner binding (`record_providers.dart:2160-2169`) and abstains (`unavailable`) rather than defaulting height or sex.

#### 14. Existing Verification Evidence
- **Analytical & contract parity (`D2`):** Verified exact values at $H = 1.75\,\text{m}$ (`0.72625 m` / `0.72275 m`), static scan confirming removal of all legacy OLS constants from `lib/` (`test/wp11_d2_step_length_contract_test.dart`), and `DEP-B2` independence from cadence state (`test/group_b_dependency_contract_test.dart`).
- **Offline component comparison (`WP11_METHOD_SELECTION.md`):** On `SLEDataset2` (`n=114` treadmill sessions), Pratama Eq. (3) yields per-step MAE `9.23 cm` / RMSE `11.13 cm` (`5.06 cm` at normal pace, `12.87 cm` at fast pace).
- **Benchmark 1A (`02d353c` / `020ad38`):** Host replay uses `userProfile: null`, so Pratama is not credited in Benchmark 1A (`350` host Walking sessions shift to `unavailable`, exposing `W-D2-LOSS` honestly). Physical iPhone accuracy remains Benchmark 2 `DEVICE_EVIDENCE`.

---

### 2.5 Apple `CMPedometerData.distance` (`WP-11`)

**Epistemic Classification:** `Official Platform API Contract` + `Aetron Engineering Delta Accounting`  
**Lock Status (`02d353c`):** `LOCKED_SELECTION` (Running step lane and profile-less Walking step lane when `CMPedometer.isDistanceAvailable() == true`; else explicit `unavailable` = `0 m`)

#### 1. Research Problem
For Running (where Pratama's Walking equation is biomechanically invalid and `Zrenner` [42] / `Malisoux` [43] require unavailable shoe-mounted 200 Hz stride timing or independent treadmill speed) and for Walking without a verified owner profile, Aetron must either obtain an official platform-estimated pedestrian distance or honestly report distance as unavailable without fabricating meters.

#### 2. Original Publication and Full Citation
Apple Inc., *Core Motion Framework: `CMPedometerData.distance` and `CMPedometer.isDistanceAvailable()`*, Apple Developer Documentation [4].

#### 3. DOI and Accessible Source Link
- **DOI:** Not applicable (proprietary platform API specification).
- **Accessible Link:** [Apple `CMPedometerData.distance`](https://developer.apple.com/documentation/coremotion/cmpedometerdata/distance) [4].

#### 4. Mathematical Foundation
Apple Core Motion computes cumulative pedestrian distance internally using proprietary sensor fusion and user calibration on iOS (`>= iOS 8.0`); internal equations and calibration constants are unpublished. At the Aetron boundary, `CMPedometerData.distance` is treated as a cumulative monotonic scalar $D(t_k) \ge 0$ ($\text{m}$) from which non-negative session-rebased incremental meters $\Delta d_k$ are extracted.

#### 5. Original Equation and Parameter Values
From `ios/Runner/AetronStepSensorPlugin.swift:163-173`, `native_step_sensor_adapter.dart:143-155`, and `step_tracking_service.dart:595-609`:
- Availability guard: `CMPedometer.isDistanceAvailable() == true`.
- Finite, non-negative, non-regressing validation: $D(t_k) \in \mathbb{R}_{\ge 0}$, $D(t_k) \ge D(t_{k-1})$.
- Session rebasing at first sample: $D_{\text{base}} = D(t_0)$; cumulative session distance $D_{\text{sess}}(t_k) = D(t_k) - D_{\text{base}}$.
- Active delta:
  $$\Delta d_k = \begin{cases} 0.0, & \text{if paused} \\ D_{\text{sess}}(t_k) - D_{\text{sess}}(t_{k-1}), & \text{if active and } D(t_k) \ge D(t_{k-1}) \end{cases}$$
- When `isDistanceAvailable() == false` (including Android and offline host archives) or input is invalid/regressing, the lane records `step_length_source = 'unavailable'`, adds `0.0 m`, and sets `hasUnavailableStepDistance = true`.

#### 6. Input/Output Requirements
- **Inputs:** iOS `CMPedometerData` event stream with `CMPedometer.isDistanceAvailable()`.
- **Outputs:** Non-negative incremental meters (`apple_cmpedometer_distance`) or explicit `unavailable` (`0.0 m`, sticky coverage flag).

#### 7. Original Operating Conditions and Assumptions
Available exclusively on supported iOS hardware (`>= iOS 8.0`) during live Core Motion sessions; unavailable on Android's current adapter and offline acceleration-only archives.

#### 8. Published Validation Results
Not published (proprietary platform estimator).

#### 9. Advantages and Limitations
- **Advantages:** Eliminates Aetron's unsourced `RBDS` Running OLS fit (`11.03`) and cohort defaults (`11.04`); requires zero app-invented coefficients; cleanly forwards zero-step positive distance ticks (`rawDelta == 0`, `a7841f7`); preserves stream continuity across Walking auxiliary-to-OS handover (`2073864`).
- **Limitations:** Opaque proprietary estimation; unavailable on offline host datasets and Android; physical Running/Walking distance accuracy on iPhone remains unmeasured until Benchmark 2 (`DEVICE_EVIDENCE`).

#### 10. Relevance to Aetron
Provides the sole source-backed canonical distance fallback for Running and profile-less Walking when GNSS is absent (`D2` `b09980b` + `a7841f7` + `2073864`).

#### 11. Applicable Activity Modes
Running (when in `step_fallback` / indoor) and Walking (only when valid owner profile for Pratama Eq. (3) is absent). Never added simultaneously with Pratama meters; excluded from Cycling.

#### 12. Exact Scope of Current Aetron Selection
`LOCKED_SELECTION` (`COMPONENT_SELECTION_LOCKS_20261205.md`, `GROUP_B_COMPONENT_LOCK_20261205.md`) for native contract validation, rebasing, pause isolation, handover continuity, and `unavailable` abstention. Physical iPhone distance accuracy is `DEVICE_EVIDENCE` (`NOT TESTED`).

#### 13. Differences Between Platform Contract and Aetron Implementation
Aetron enforces monotonic non-regression guards, pause-interval zeroing, stream handover preservation (`2073864`), explicit separation from `pratama_2012_eq3` (`DEP-B2`/`B4`), and `unavailable` abstention when the OS reports no distance.

#### 14. Existing Verification Evidence
- **Contract & integration tests (`D2`, `A4`, `B8`):** Verified in `test/wp11_d2_step_length_contract_test.dart`, `test/wp14_b8_native_transition_contract_test.dart`, `test/wp14_b8_native_transition_stop_contract_test.dart`, and `test/group_b_dependency_contract_test.dart` (covering `_startFallback` forwarding, `rawDelta == 0` ticks, Walking auxiliary stream continuity, and regression/NaN rejection).
- **Input-semantics diagnostic (`DIAGNOSTIC_ONLY`):** Auditing 77 Caramaschi iOS `steps.csv` files (`9,792` rows, `wp11_caramaschi_ios_native_distance_audit_20261205.json`) confirmed `0` negative/regressing distances, `47` genuine CoreMotion `delta_steps == 0 & delta_distance > 0` ticks, and `77/77` non-zero row-0 distance baselines (`2.463–14.400 m`, median `7.600 m`) — confirming Aetron's `D_base` subtraction and `rawDelta == 0` handling against real iOS hardware behavior (while respecting author `"(not to consider)"` caveats).
- **Benchmark 1A (`02d353c`):** Host replay mocks `isDistanceAvailable = false`; physical iPhone evaluation awaits Benchmark 2.

---

## 3. Diagnostic-Only, Rejected, and Blocked Pedestrian Methods (Non-Canonical)

1. **Xu et al. (2022) Running Step Detector (`WP-08` — `DIAGNOSTIC_ONLY`):**
   - Xu et al. [44] (`10.3390/rs14122926`) propose a 50 Hz accelerometer running step detector combining a low-pass FIR filter, dominant spectral frequency, and variable sliding window with adaptive peak thresholds, reporting `98.94%` flat-running and `98.35%` free-hand accuracy.
   - In Aetron's reproduction audit (`ALGORITHM_REPRODUCTION_MATRIX.md`), Aetron achieved `2.023 spm` MAE on Xu flat-running trials `11–15`, but free-hand accuracy reached only `85.13%` (`Y'`) / `86.24%` (`Z1` fixed 50 Hz) — a `13.22 pp` gap due to unresolved preprocessing and trial #8 discrepancies — and Aetron's `0.08174224971368503 m/s²` noise-contrast threshold is an unsourced Aetron observer heuristic (`08.03–08.05`). Consequently, `XuRunningStepDetector` emits non-canonical `xu_detected_step_count` telemetry only and owns **zero** canonical steps (`LOCKED_SELECTION` assigns Running steps to native OS counters).
2. **Evaluated & Rejected Step/False-Motion Alternatives (`WP-07` / `WP-09`):**
   - **Oxford Step Counter** (Salvi et al. [45], `10.1109/EMBC.2018.8513319`): Reproduced `12/12` vs. Java (`4,224` steps, `93.12%`), but triggered false steps in `290/290` sitting and `289/290` standing `ShakeUnlock` trials (`99.8%`). Retained as comparator only.
   - **Verisense Patterson (2020) & Rowlands (2022) / Maylor (2022)** [49], [50]: Evaluated in `A1` (`wp0709_a1_motion_evaluation_20261205.json`) with exact `GGIR` fixed parameters. Rejected functionally: Patterson yielded `86/290` sitting (`431` steps) and `83/290` standing (`513` steps) while degrading genuine Walking MAE (`OxfordWPD` `77.833` vs `24.0`, `Cambridge` `36.966` vs `18.436`, `PedEval` `140.478` vs `77.389`); Rowlands yielded `260/290` sitting (`2,479` steps) and `246/290` standing (`2,298` steps).
3. **Blocked False-Motion Candidates (`WP-09` — `BLOCKED`):**
   - **Robust SmartStep** (Al Abiad et al. [46], `10.1109/JSEN.2022.3169621`): `20,745/20,745` author Linux/ONNX row parity (`171` steps vs. published table `179`, video `170`), but `BLOCKED` on unresolved AGPL-3.0/GPLv3/ONNX licensing, absent synchronized 100 Hz calibrated 6-axis gyro+acc inputs on 3-axis datasets, and unverified iOS CoreML/C++ execution.
   - **Khedr & El-Sheimy (2017)** [47] (`10.3390/s17112573`): `BLOCKED` on missing pinned author executable artifact and absent co-timed acc+gyro+mag channels.
   - **Analog Devices AN-2554** [48]: `BLOCKED` on ADXL367 wrist-mounted 14-bit ADC hardware profile and unclear firmware redistribution terms.
   - **DePedo** (Shao et al. [51], `10.1109/ICC.2018.8422308`): Comparative deep CNN anti-periodic nuisance method; lacks public pinned smartphone weights/training cohort compatible with Aetron's iOS contract.
4. **Removed Historical Step-Length Comparators (`WP-11` — `DIAGNOSTIC_ONLY`):**
   - Aetron's historical `SLEDataset2` Walking OLS fit (`a=0.13276, b=0.02166, c=0.27546`), `RBDS` Running OLS fit (`a=0.32106, b=0.72525, c=-1.68095`), dataset means (`1.8836 Hz / 0.7541 m` W; `2.8687 Hz / 1.2134 m` R), and legacy stride multipliers (`11.02–11.04, 11.06`) were removed from `lib/` in `D2` (`b09980b`) and remain solely in `test/helpers/benchmark/legacy_step_length_comparators.dart`.

---

## 4. Comparative Literature Tables (Group B)

### Table B1 — Pedestrian Step Detection & Nuisance Suppression (`WP-07`, `WP-08`, `WP-09`)

| Method / Source | Epistemic Class | Required Sensors & Rate | Primary Published Validation | Aetron `ShakeUnlock` (290 sit / 290 stand) | Disposition (`02d353c`) |
|---|---|---|---|---|---|
| **Forest Oak** (Straczkiewicz et al. [35], [37]) | Published Algorithm | 3-axis accel ($\ge 10\,\text{Hz}$ resampled) | Cross-body ($n=103$): $-0.5\%$ bias; Visual ($n=107$): $+0.1\%$ bias; Clinical ($n=45$): $3.4\%$ vs Fitbit | `77/290` sit (`986` steps), `78/290` stand (`976` steps) in `Record` (`G08 = FAIL`) | **`PARTIALLY_LOCKED` (WP-07 Walking canonical)** — causal 10 s partition & `G08` open. |
| **Apple `CMPedometer` / Android `TYPE_STEP_COUNTER`** [3], [7] | Official Platform API | OS hardware motion coprocessor | Unpublished vendor internal models | Offline acceleration-only replay unsupported (`DEVICE_EVIDENCE`) | **`LOCKED_SELECTION` (WP-08 Running canonical; WP-07 fallback)**. |
| **Oxford Step Counter** (Salvi et al. [45]) | Published Algorithm | 3-axis accel | 12 validation files: `93.36%` accuracy (`4,220` vs `4,107` manual) | `290/290` sit, `289/290` stand | Rejected (`99.8%` nuisance FP); comparator only. |
| **Verisense** (Patterson / Rowlands / Maylor [49], [50]) | Published Algorithm | Wrist 3-axis accel | GGIR wrist free-living cadence & daily steps [49], [50] | Patterson: `86/290` sit, `83/290` stand; Rowlands: `260/290` sit, `246/290` stand | Rejected (`A1`): worse genuine Walking MAE & high nuisance FP. |
| **Xu et al. (2022)** [44] | Published Algorithm | 3-axis accel (`50 Hz`) | `98.94%` flat running, `98.35%` free-hand [44] | High stationary-shake FP without contrast guard | **`DIAGNOSTIC_ONLY` (WP-08 observer)** — free-hand `85.13%` gap. |
| **Robust SmartStep** (Al Abiad et al. [46]) | Published Algorithm | Calibrated 6-axis acc+gyro (`100 Hz`) | 20-trial aggregate `8,936` vs `8,969` video (`MAE 28.75`) | Not runnable on 3-axis `ShakeUnlock` | **`BLOCKED`** (AGPL-3.0/GPLv3, missing gyro, no iOS build). |

### Table B2 — Step-Length & Indoor Distance Models (`WP-11`)

| Method / Source | Epistemic Class | Equation / Model Form | Required Inputs & Assumptions | Published Validation | Suitability & Disposition in Aetron (`02d353c`) |
|---|---|---|---|---|---|
| **Pratama et al. (2012) Eq. (3)** [38] | Published Algorithm | $L = 0.415\,H$ (M), $0.413\,H$ (F) | Owner height $H$ (m), sex group; natural walking | 15 subjects, 10/20/30 m corridors: mean error `2.5815 m`, SD `1.5859 m` | **`LOCKED_SELECTION` (Walking w/ valid profile)** — $0.0\%$ carry sensitivity [39], compatible with batched counts. |
| **Apple `CMPedometerData.distance`** [4] | Official Platform API | Monotonic cumulative delta $\Delta D(t_k)$ | iOS Core Motion hardware + permission | Unpublished proprietary OS model | **`LOCKED_SELECTION` (Running & profile-less Walking)** when `isDistanceAvailable`. |
| **Renaudin et al. (2012) Eq. (8)** [40] | Published Algorithm | $L = H(a f + b) + c$ | Height, step frequency $f$, universal/RLS $(a,b,c)$ | Universal `5.7%`, RLS personalized `4.2%` distance error (12-subject Walking fit) [40] | `BLOCKED` (`11.05`) — original universal $(a,b,c)$ vector unpublished; Aetron OLS refits removed in `D2`. |
| **Tian et al. (2016) Eq. (9)** [41] | Published Algorithm | $L = k \cdot H \cdot \sqrt{f}$, $f = 1/\Delta t$ ($k=0.3139$ M, $0.2975$ F) | Consecutive step-event timestamps $\Delta t$ (holding mode, 10 subjects, 28 m) | Multi-mode indoor PDR trajectories [41] | Incompatible with live batched `10 s` Forest Oak / OS counts lacking single-step $\Delta t$ (`DEP-B2`). |
| **Zrenner et al. (2018) Table 3** [42] | Published Algorithm | Sex-stratified stride-time ratio $\times H$ | `200 Hz` shoe-mounted same-side stride segmentation | Mean absolute stride error `45.2 cm` vs Vicon [42] | Ineligible (`BLOCKED` input): smartphone OS lacks same-side `200 Hz` shoe contact timing. |
| **Malisoux et al. (2023) Table 5** [43] | Published Study | $L = -0.255 - 0.001\,\text{age} + 0.279\,H + 0.083\,v$ | Age, height $H$, independent running speed $v$ (km/h); 860 treadmill runners | Speed/sex-stratified treadmill R² regression [43] | Ineligible during GNSS outage (`WP-11`): independent speed $v$ is unavailable without circular distance coupling. |

---

## 5. Rationale for Initial Group B Selection

Group B selections reflect strict sensor-contract and functional compatibility rather than claiming universal accuracy superiority over all literature:
1. **Carry-Mode & Batching Compatibility:** Brajdić and Harle [39] demonstrated large placement-dependent acceleration variance (`1.989x` median / `2.989x` max excursion across body placements in `wp11_a4_step_distance_evaluation_20261205.json`), while `Forest Oak` (`10 s` bouts) and batched OS counters omit per-step $\Delta t$ timestamps (`DEP-B2`). `Pratama Eq. (3)` and `CMPedometerData.distance` satisfy both constraints without fabricating calibration constants.
2. **Honest Missingness Over Imputed Constants:** Removing Aetron's unsourced OLS fits (`D2`) and distinguishing `null` cadence warm-up from measured `0` (`A3`) ensures missing user profiles or absent native distance propagate transparently as `unavailable` rather than masked estimates.
3. **Mode-Specific Authority:** Walking retains open-source `Forest Oak` (`1.4–2.3 Hz`) with OS fallback, whereas Running (`> 2.3 Hz`) delegates canonical step ownership to the native OS counter rather than an un-reproduced `Xu` observer.

---

## 6. References (Group B)

[3] Apple Inc., "Core Motion: `CMPedometer`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/coremotion/cmpedometer  
[4] Apple Inc., "Core Motion: `CMPedometerData.distance`, `CMPedometerData.currentCadence`, and `CMPedometer.isDistanceAvailable()`," Apple Developer Documentation. [Online]. Available: https://developer.apple.com/documentation/coremotion/cmpedometerdata/distance  
[7] Google LLC, "Android Developers: `android.hardware.Sensor#TYPE_STEP_COUNTER`," Android SDK Reference. [Online]. Available: https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER  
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
