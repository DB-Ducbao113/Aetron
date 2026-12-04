# WP-08/WP-09 Bounded Xu Running Step-Detection Remediation & Product-Limitation Proposal

**Date:** 2026-12-01 · **Status:** Decision Proposal for Scientific Supervisor & Product Owner Review  
**Branch / Pins:** `ekf` · HEAD `7185a35b2db60b82feeb4494b21a4fd1f07218cf` · Shipping runtime pin [`965f9c1`](https://github.com/DB-Ducbao113/Aetron/commit/965f9c10da79d72a75ccc040bd2b8f1cb9772a81) · Deferred Streaming Xu G04 candidate pin [`e2730d0`](https://github.com/DB-Ducbao113/Aetron/commit/e2730d068c7d431d3e3e6324e4b85b0adb9585c3)  
**Authority Basis:** [RESEARCH_EXECUTION_STATUS.md §5.14–§5.17](RESEARCH_EXECUTION_STATUS.md) · [WP14_TARGETED_CLOSURE_20261201.md](WP14_TARGETED_CLOSURE_20261201.md) · [WP08_WP09_STREAMING_G04_20261201.md](WP08_WP09_STREAMING_G04_20261201.md) · [WP08_RESULTS_20261201.md](WP08_RESULTS_20261201.md) · [wp14_closure_evidence_20261201.json](wp14_closure_evidence_20261201.json)

> **Executive Verdict:** **No purely algorithmic patch to `XuRunningStepDetector` is scientifically defensible for production adoption** without either (i) prohibited post-hoc threshold tuning on the exposed 50-trial Xu cohort or (ii) an unseen, rights-cleared Running Z3 validation cohort (currently **BLOCKED** with zero eligible groups). Because shipping `XuRunningStepDetector` exhibits a confirmed, release-blocking stationary-noise runaway (`107` false steps/min) that can manufacture phantom Running distance, moving time, and calories during GPS fallback, we recommend **Combined Option R2 + R3 (Owner-Reviewed Product Architecture & Limitation Package)**: remove raw-IMU `XuRunningStepDetector` from live Running dispatch, delegate live iOS Running step count/cadence to native `CMPedometer` (after fixing the verified WP-01 Swift/Dart bridge gaps in a separate bounded engineering PR), enforce **GPS-only authoritative Running distance & calories**, and formally quarantine `XuRunningStepDetector` as a non-production research comparator without silently weakening `test/xu_running_step_detector_test.dart`. An optional, zero-tuning bounded G04 specification (**Option R1-Min**) is also documented for completeness, together with the technical reasons it remains inferior to **R2 + R3**.

---

## 1. Exact Baseline State & Mechanistic Failure Anatomy (Pinned at `965f9c1`)

### 1.1 Pinned Baseline Verification & Gate Status

- **Shipping code untouched:** `lib/core/services/sensor/xu_running_step_detector.dart` (`L1–177`) is unchanged at `965f9c1`. No new empirical candidate was executed or tuned on any exposed or protected dataset.
- **Current global gate state ([§5.15–§5.17](RESEARCH_EXECUTION_STATUS.md)):** Global **G08 = FAIL** (`883 pass / 24 skip / 4 fail` full Flutter: 1 confirmed algorithm defect in `test/xu_running_step_detector_test.dart:17–30` plus 3 unavailable iPhone DB/archive fixtures). **G05 = FAIL / BLOCKED** (Xu 2022 original reproduction unresolved). **G06 / Z3 = BLOCKED** (`0` eligible protected groups in [p0_holdout_membership_20261201.json](p0_holdout_membership_20261201.json)).
- **Archived evidence sources inspected:** [wp14_closure_evidence_20261201.json](wp14_closure_evidence_20261201.json) (manifest SHA-256 `3fe1f1aeccc55d6e0a96575df372d8357f9cf423d0150752db3f774e58473a85`, execution pin `6901c429a8fdd2f4b8d49a563d09f78db70f03c0`), [wp08_results_20261201.json](wp08_results_20261201.json), [p2_p4_closure_20261201.json](p2_p4_closure_20261201.json), [WP08_INPUT_GRID_TARGETED_20261201.md](WP08_INPUT_GRID_TARGETED_20261201.md), and [WP09_SHAKE_TARGETED_20261201.md](WP09_SHAKE_TARGETED_20261201.md).

### 1.2 Line-by-Line Anatomy of Shipping `XuRunningStepDetector`

| Stage | Shipping Code (`xu_running_step_detector.dart`) | Exact Implemented Behavior |
|---|---|---|
| Magnitude & grid | `L10–12`, `L45–74` | Gravity-inclusive norm `sqrt(x² + y² + z²)` (`L46`); non-finite resets (`L47–50`); non-increasing stamps dropped (`L52`); gaps `> 250,000 µs` reset (`L11, L53`); piecewise-linear interpolation onto fixed 50 Hz grid (`periodUs = 20,000 µs`, `L61–69`). |
| FIR & 15-pt mean | `L14–15`, `L24–32`, `L76–86` | 15-sample ring `_raw`; simultaneously computes 15-pt moving average `mean = sum(values[0..14])/15` (`L83`) and 11-tap (order-10) Hamming sinc LPF (`f_c = 5 Hz` at `50 Hz`, normalized cutoff `0.2`, `L25–31`) over `values[2..12]` (`L84`), centered at `centre = time - 7 * 20,000 µs` (`140 ms` lag, `L86`). |
| 256-pt DFT | `L16`, `L87–92`, `L152–176` | 256-sample FIR buffer (`5.12 s` warmup); updated at 1 Hz (`L89`); DC-removed energy floor `energy < 1e-10 → 0 Hz` (`L160`); argmax DFT bin `k ∈ [1, 128]`, returning `k * 50 / 256` Hz (`0.1953 Hz` bin spacing, `L175`). |
| Window & threshold | `L12`, `L93–112` | Buffers `52` points (`_window + 2`, 1.0 s interior + 1 neighbor each side, `L96`). `interference = (f != null && f > 3.5)` (`L99`); `interval = (f != null && f < 1.8) ? 333000 : 286000` µs (`L100`); fixed Table 1 cap `fixed = (f == null || f >= 1.8) ? 11.6 : (f >= 1.6 ? 11.0 : 10.6)` m/s² (`L101–105`). **Adaptive minimum (`L106–112`):** scans `i = 1..50` and sets `threshold = min(threshold, _points[i].mean)` at every strict/plateau local maximum of the 15-pt mean. |
| Peak & confirmation | `L113–148` | Admits `p.fir > threshold + 1e-6` when `!interference` and local max (`L116–119`); `_offer` (`L135–148`) resolves competing peaks within `max(interval, _pendingInterval)` by keeping the taller peak; window advances to `last == 0 ? 2 : last` (`L124`); pending peak confirms once processed frontier `_points[advance].time - pending > _pendingInterval` (`L128`). **No terminal drain** at stop. |

### 1.3 Mechanism 1 — Why Shipping Xu Fails Seed-42 Stationary Noise (`107` False Counts)

In `test/xu_running_step_detector_test.dart:17–30`, 60 s of stationary 50 Hz input (`3,000` samples) is generated as `z = 9.80665 + N(0, 0.05²)` m/s² (realistic MEMS noise + hand tremor). Shipping `XuRunningStepDetector` emits **107 false steps** (first emission at capture time **`0.500 s`**, [wp08_results_20261201.json](wp08_results_20261201.json); offline Y′ emits **`110`**, `runtime_terminal` emits **`108`**, [p2_p4_closure_20261201.json](p2_p4_closure_20261201.json)). The same collapse produces **`111` false steps** on the 60 s stationary sway fixture (`test/stationary_step_gating_test.dart:57–80`) and **`42` false steps** on the 30 s screen-tap fixture (`test/stationary_step_gating_test.dart:82–106`).

Four coupled code mechanisms guarantee this failure whenever noise standard deviation `σ > 0`:

1. **Unconditional `adaptiveMin` collapse to `~9.81 m/s²` (`L106–112`):** The 15-point moving average `mean` fluctuates around `9.80665 m/s²` with `σ_mean ≈ 0.05 / sqrt(15) ≈ 0.0129 m/s²`. Any 50-sample (1.0 s) window of noisy stationary data almost certainly contains multiple local maxima of `mean`. Because `L110` takes `math.min(threshold, a)` with **no lower bound**, `threshold` collapses immediately from `11.6 m/s²` down to the smallest local maximum of `mean` (`~9.79–9.82 m/s²`). (Only mathematically exact constant input `9.810000...` avoids this because strict `a > _points[i - 1].mean` at `L109` never fires, explaining why `L10–15` passes while `L17–30` fails catastrophically.)
2. **Passband variance mismatch (`σ_fir > σ_mean`):** The 11-tap 5 Hz Hamming LPF passes more noise power (`σ_fir = 0.05 * sqrt(sum(h_i²)) ≈ 0.023 m/s²`) than the 15-point boxcar average (`σ_mean ≈ 0.0129 m/s²`). Consequently, ordinary filtered noise crests routinely exceed `threshold + 1e-6` (`L117`).
3. **No spectral suppression during startup OR steady-state noise:** For the first `5.12 s` (`256` samples), `_frequency == null` (`L89`), so `interference` (`L99`) is `false` — producing the first false step at **`0.500 s`**. After `5.12 s`, the DC-removed 256-sample noise energy is `≈ 256 × 0.023² ≈ 0.135 >> 1e-10` (`L160` never triggers), and white noise passed through a 5 Hz LPF has flat spectral power across `(0, 5] Hz`, so the argmax DFT bin falls in `(0, 3.5] Hz` (`interference == false`) on ~70% of 1 Hz updates.
4. **Identical mechanism drives unconstrained free-hand overcounting (`+28.72 steps/trial`):** In Xu's 25 unconstrained free-hand recordings (`Table 5` total `5,307`), any brief low-amplitude transition or quiet hand-hold segment pulls `threshold` down toward `~9.8–10.5 m/s²`, admitting non-step hand jitter and secondary ripples (`6,025` stock counts vs `5,307` truth; `+718` net excess; e.g., unconstrained ID 1 emits `345` vs `241` truth, `+104` false steps).

### 1.4 Mechanism 2 — Why Deferred `XuFixedTableStream` Failed Genuine-Motion Guards & ShakeUnlock

The approved WP-08/09 streaming counterfactual (`test/helpers/benchmark/xu_fixed_table_stream.dart:73–122`, frozen at `e2730d0`) deleted only the `L106–112` adaptive minimum, applying Table 1's fixed caps (`10.6 / 11.0 / 11.6 m/s²`) directly. All 50 author trials and 580 corrected ShakeUnlock trials were scored under G04 ([wp14_closure_evidence_20261201.json](wp14_closure_evidence_20261201.json)):

#### A. Paired Author Outcomes (50 Trials — Exact Archived Counts)

| Stratum (Condition & IDs) | N | Truth (Table 5) | Stock Streaming MAE / Bias / Acc | Fixed Table 1 MAE / Bias / Acc | Guard Verdict (`WP08_WP09_STREAMING_G04`) |
|---|---:|---:|---|---|---|
| **Unconstrained free-hand (1–25)** | 25 | 5,307 *(5,316 WB)* | **29.44** / +28.72 / **85.97%** *(86.24% WB)* | **4.84** / −1.96 / **97.70%** *(97.82% WB)* | **PASS** (primary MAE; IDs 11, 16 worsen >1) |
| **Constrained G1 Stroll (1–5)** | 5 | 893 | **6.00** / +6.00 / **96.61%** | **2.60** / −2.60 / **98.56%** | Group **PASS**; **FAIL per-trial ID 4 (`3 → 5`)** |
| Constrained G2 Normal Walk (6–10) | 5 | 974 | 1.60 / +0.80 / 99.05% | 2.00 / −2.00 / 98.87% | Diagnostic (ID 9 `0 → 2`) |
| **Constrained G3 Running (11–15)** | 5 | 1,280 | **3.00** / −0.20 / **98.69%** | **4.80** / −4.40 / **98.07%** | **FAIL group MAE (`3.00 → 4.80`) & IDs 11, 13** |
| Constrained G4 Upstairs (16–20) | 5 | 509 | 2.40 / +2.40 / 97.60% | 3.00 / −3.00 / 97.08% | Diagnostic (ID 18 `0 → 6`, ID 20 `0 → 5`) |
| Constrained G5 Downstairs (21–25) | 5 | 539 | 5.60 / +5.60 / 94.74% | 4.80 / −4.80 / 94.97% | Diagnostic (ID 23 `3 → 7`) |
| All Constrained (1–25, Xu-only) | 25 | 4,195 | 3.72 / +2.92 / 97.34% | 3.44 / −3.36 / 97.51% | Diagnostic (7/25 worsen >1: IDs 4,9,11,13,18,20,23) |

#### B. Exact Per-Trial Breakdown of the Predeclared Genuine-Motion Guards

| Trial | Truth (T5) | Stock Stream (err / abs) | Fixed Table 1 Stream (err / abs) | Offline `paper_offline` → `constantTableCap` (`p2_p4_closure`) | Guard Outcome |
|---|---:|---:|---:|---:|---|
| Stroll ID 1 | 186 | 194 (+8 / 8) | 185 (−1 / 1) | 195 → 183 | Pass |
| Stroll ID 2 | 150 | 151 (+1 / 1) | 149 (−1 / 1) | 154 → 150 | Pass |
| Stroll ID 3 | 170 | 186 (+16 / 16) | 166 (−4 / 4) | 186 → 165 | Pass |
| **Stroll ID 4** | **191** | **194 (+3 / 3)** | **186 (−5 / 5)** | **197 → 187** | **FAIL (`+2` extra abs error > `+1`)** |
| Stroll ID 5 | 196 | 198 (+2 / 2) | 194 (−2 / 2) | 200 → 195 | Pass |
| **Running ID 11** | **240** | **236 (−4 / 4)** | **227 (−13 / 13)** | **235 → 223** | **FAIL (`+9` extra abs error > `+1`)** |
| Running ID 12 | 343 | 339 (−4 / 4) | 339 (−4 / 4) | 342 → 341 | Pass |
| **Running ID 13** | **230** | **231 (+1 / 1)** | **225 (−5 / 5)** | **232 → 223** | **FAIL (`+4` extra abs error > `+1`)** |
| Running ID 14 | 183 | 189 (+6 / 6) | 184 (+1 / 1) | 191 → 184 | Pass |
| Running ID 15 | 284 | 284 (0 / 0) | 283 (−1 / 1) | 286 → 284 | Pass |

#### C. Mechanistic Explanation of the Running ID 11 / ID 13 / Stroll ID 4 Failures & ShakeUnlock Persistence

1. **Systematic negative bias flip across all 5 constrained strata:** Removing `adaptiveMin` flipped signed bias negative in *every* constrained activity (`+6.00 → −2.60` Stroll, `+0.80 → −2.00` Walk, `−0.20 → −4.40` Running, `+2.40 → −3.00` Upstairs, `+5.60 → −4.80` Downstairs; overall constrained `+2.92 → −3.36`). Because the identical drops occurred in the offline `constantTableCap` arm (`Running ID 11: 235 → 223`, `Running ID 13: 232 → 223`, `Stroll ID 4: 197 → 187`) while `mirrorFir` (`235 / 232 / 197`) and `nonOverlapFrontier` (`235 / 232 / 196`) were virtually invariant, the undercounting is proven to be caused specifically by enforcing `10.6 / 11.0 / 11.6 m/s²` as a hard floor.
2. **Two physical causes of hard-floor false negatives:**
   - *5.12 s startup lock at the highest threshold (`11.6 m/s²`):* In `xu_fixed_table_stream.dart:97–101` (matching stock `xu_running_step_detector.dart:101–105`), whenever `_frequency == null` during the initial 256-sample (`5.12 s`) spectral warmup, the detector forces `fixed = 11.6 m/s²` (`+1.79 m/s²` above `g`). During slow stroll onset (`Stroll ID 4`) or initial acceleration from standing to running pace (`Running ID 11, ID 13`), genuine filtered step peaks between `10.0` and `11.6 m/s²` are unconditionally clipped.
   - *Asymmetric / damped handheld running impacts:* Handheld phone carrying attenuates vertical shock relative to torso/foot mounts and introduces left–right stride asymmetry (ipsilateral vs. contralateral arm swing). In Running ID 11 (`−13` steps) and ID 13 (`−5` steps), damped half-stride FIR peaks fall below `11.6 m/s²` even when dominant cadence is `≥ 1.8 Hz`. Stock `XuRunningStepDetector` partially hid this undercount through false-positive/false-negative cancellation whenever `adaptiveMin` dipped below `11.6 m/s²`.
3. **Why ShakeUnlock stayed `289/290` positive trials per posture (`50.74` / `43.47` false steps/min):**

| ShakeUnlock Posture (580 Trials, 29 Participants) | Observed Duration | Stock Xu Total / Rate / Positive Trials | Fixed Table 1 Xu Total / Rate / Positive Trials | Stock Xu + `StepMotionGate` (`WP09`) | Stock `OxfordStepDetector` (`γ=0.36`) |
|---|---:|---|---|---|---|
| **Sitting** (`n = 290`) | `7,064.724 s` | `7,237` · **61.46/min** · `290/290` | `5,118` · **43.47/min** · `289/290` | `7,172` · **60.91/min** · `288/290` | **62.58/min** · `290/290` |
| **Standing** (`n = 290`) | `6,061.837 s` | `7,216` · **71.42/min** · `289/290` | `5,126` · **50.74/min** · `289/290` | `7,141` · **70.68/min** · `289/290` | **74.58/min** · `289/290` |

   - Deliberate phone shaking (Findling et al. 2014, `10.1145/2684103.2684122`) generates sustained, rhythmic acceleration peaks well above `11.6 m/s²` (`> 1.2 g` to `> 3 g`) at frequencies directly inside Xu's `[1.6, 3.5] Hz` passband. Raising the scalar peak floor from `~9.81` to `10.6–11.6 m/s²` clipped only ~29% of low-amplitude tail oscillations (`7,237 → 5,118` sitting; `7,216 → 5,126` standing), leaving **29/29 participants** and **289/290 trials per posture** emitting false steps. No scalar magnitude threshold can separate periodic shaking from handheld running because their amplitude and frequency distributions overlap directly.

### 1.5 Why Xu (2022) Original Paper Reproduction Remains Structurally Blocked (G05)

| Structural Blocker | Verified Evidence | Consequence |
|---|---|---|
| **Missing original author software** | BM-09/BM-10 ([WP08_G04_20261201.md](WP08_G04_20261201.md)): author GitHub hosts raw CSV/TXT traces and count workbooks only (`3da2d6e…`, `0b31ed5…`); no detector code, dependency lock, or FIR edge-padding specification exists. | Exact `Y` (`98.35%` unconstrained, `98.94%` flat running) cannot be re-executed. |
| **Unresolved internal paper ambiguity (§3.1 vs Fig. 7)** | §3.1 specifies taking the minimum of 15-pt smoothed peaks capped by Table 1, yet Fig. 7 illustrates *fewer* detections than a fixed threshold — mathematically impossible without an unpublished floor or secondary condition. | Faithful reproduction of §3.1 (`paper_offline_steps`) scores `84.85%` (`−13.50 pp`) and `110` stationary counts; omitting adaptive-min (`constantTableCap`, `97.38%`) is explicitly an **L3 deviation** ([CT-WP08-008/009](SCIENTIFIC_CITATION_APPLICATION_MATRIX.md)). |
| **50 Hz resampling vs observed phone rate (§2.1)** | Xu §2.1 filters at each phone's actual output rate (21 phone models); Aetron resamples to 50 Hz. Isolated grid test ([WP08_INPUT_GRID_TARGETED_20261201.md](WP08_INPUT_GRID_TARGETED_20261201.md)) proved only **`+0.37 pp`** (`84.85% → 85.23%`) with **`110`** stationary counts in both arms. | Resampling is *not* the root cause of the `~13 pp` gap or stationary failure. |
| **Published prose vs Table 1 frequency contradiction** | Prose §2.2 states running is `2–3.5 Hz`; Table 1 sets `[1.8, 3.5] Hz` ([SCIENTIFIC_CITATION_VERIFICATION_REPORT.md](SCIENTIFIC_CITATION_VERIFICATION_REPORT.md)). | Unreconcilable without author code. |
| **Published Table 5 vs workbook count contradiction** | Unconstrained trial #8 truth is **`171`** in Table 5 (`100.0%` author accuracy) vs **`180`** in the author workbook. Sensitivity shift is only `+0.27 pp` stock (`85.97% → 86.24%`) and `+0.12 pp` fixed (`97.70% → 97.82%`). | Cannot explain the `−12.38 pp` baseline deficit. |
| **Exhausted single-factor offline ablations** | `mirrorFir` (`84.88%`, `110` stat.), `nonOverlapFrontier` (`85.25%`, `109` stat.), `runtime_terminal` (`85.60%`, `108` stat.) ([p2_p4_closure_20261201.json](p2_p4_closure_20261201.json)). | Further blind tweaks to Xu's FIR/frontier/drain cannot resolve G05 or G08. |

---

## 2. Evaluation of Three Defensible Options (Source-Grounded, Zero Post-Hoc Tuning)

### 2.1 Option R1 — Source-Grounded Physical Motion-Energy / Stationary Guard (Zero Xu Tuning)

We evaluate three published non-running / stillness criteria without modifying Xu's internal thresholds or tuning on the 3 failed trials:

| Criterion & Source | Mechanism & Source Parameters | iOS Feasibility & Latency | Stationary Noise (Seed-42) | ShakeUnlock Resistance (580 Trials) | Genuine Running Preservation & Z3 Status |
|---|---|---|---|---|---|
| **R1a: Skog et al. (2010) MV / SHOE** (`10.1109/TBME.2010.2060723`, *paywalled full text; Eq. 13 via OA secondary & `oxford_step_detector.dart:6–7`*) + **Brajdic & Harle (2013)** (`10.1145/2493432.2493449`, *paywalled*) | Skog Eq. 13 tests 3-axis vector variance $T_{\text{MV}} = \frac{1}{W}\sum \|\mathbf{a}_k - \bar{\mathbf{a}}\|^2 < \gamma_{\text{MV}}$ for **foot-mounted** ZUPT (no handheld smartphone constant given). Brajdic & Harle / `OxfordStepDetector._zuptMvGamma = 0.36 (m/s²)²` (`σ = 0.60 m/s²`, 1 s scalar window, `oxford_step_detector.dart:25–26`) is a walking-detection setting. | High CPU feasibility; `0.5–1.0 s` window delay; raw 50 Hz `sensors_plus` stream still lacks iOS background/lock-screen delivery guarantees. | **Eliminates** seed-42 noise (`σ² = 0.0025 << 0.36`) and stationary sway (`oxford_step_detector.dart` gets `0` on sway & screen taps). | **FAILS.** Proven directly by archived `WP-09` evidence: `OxfordStepDetector` *already enforces* `_zuptMvGamma = 0.36` and still emitted **`290/290` sitting (`62.58/min`)** and **`289/290` standing (`74.58/min`)** positive ShakeUnlock trials! Phone shaking variance is `>> 1 (m/s²)²`. | Running variance is `>> 0.36 (m/s²)²`, so a pre-gate on stock Xu would leave steady running untouched, **but** (i) leaves stock Xu's `+28.72` free-hand overcount unresolved during active handling, (ii) any handheld `γ` is an L3 adaptation with no Skog parameter-free constant, and (iii) **Z3 Running is BLOCKED** (no G06 adoption). |
| **R1b: Forest Oak CWT Periodicity** (`Straczkiewicz et al. 2023`, `10.1038/s41746-022-00745-z` & `10.2196/47646`, *OA verified*, `forest_oak_step_detector.dart:108–301`) | 10 Hz resampling, 10 s bouts (`100` samples), 1 s range gate `max − min >= 0.3 g` (`2.942 m/s²`, `L120`), `≥ 3` active seconds (`L125`), synchrosqueezed Morse CWT dominant peak in **`[1.4, 2.3] Hz`** (`L242–243`), out-of-band power ratio rejection (`L264–265`), 3 s continuity (`L284–287`). | Runs on iOS (already active for Walking), **but 10 s bout latency** already conflicts with live 3 s / 8 s Auto-Pause (`WP-12`) and uses `sensors_plus` foreground-biased IMU. | **Eliminates** seed-42 noise (`range ≈ 0.03 g << 0.3 g`). | **Partial only.** Even unmodified Walking Oak emitted **`112/290` core / `97/290` adapter** (`4.17 steps/trial`) ShakeUnlock standing false positives (`WP07_RESULTS_20261201.md:12,16`). | **INCOMPATIBLE with Running.** Oak's `[1.4, 2.3] Hz` (`84–138 spm`) band **rejects genuine running cadence** (`143–223 spm = 2.38–3.72 Hz`, `research_running_step_length.dart:24–25`, RBDS mean `2.87 Hz`)! At 10 Hz sampling, running harmonics (`5.5–7.5 Hz`) alias into `[2.5, 4.5] Hz`. Retuning Oak to 50 Hz / `3.8 Hz` would be an unvalidated **L4 invention** with zero published support and **Z3 BLOCKED**. |
| **R1c: Apple `CMPedometer` Motion Coprocessor** (Official Core Motion spec, *verified in `WP-01`*) | Proprietary on-silicon sensor fusion inside Apple Motion Coprocessor (`CMPedometer`). | Native iOS, ultra-low power, **survives lock screen / background (`R02 F12`)**; batch delivery latency (`1–3+ s`) pending P8. | Managed by iOS OS gait classifier (physical verification pending P8; not replayable on offline CSVs). | Cannot be replayed offline on ShakeUnlock; evaluated empirically only on physical iPhone (P8). | Proprietary black box; zero Z3 offline Running benchmark possible. Best evaluated architecturally under **Option R2**. |

**Verdict on Option R1:** Adding a source-fixed stationary energy pre-gate (`0.36 (m/s²)²` or `0.3 g` 1 s range) in front of *stock* `XuRunningStepDetector` could only resolve the synthetic seed-42 stationary test while leaving **ShakeUnlock (`~61–71/min`)**, **free-hand overcounting (`+28.72 steps/trial`)**, **iOS background raw-IMU reliability**, and **Z3 Running validation** completely unresolved. It is **not** a defensible path to authoritative Running step-distance.

---

### 2.2 Option R2 — Native iOS `CMPedometer` Primary for Running Step Count (with Non-Authoritative Distance Restriction)

#### A. Line-by-Line Audit of Actual Running Step Wiring at `965f9c1`

Tracing the complete production Running pipeline reveals why shipping `XuRunningStepDetector` creates an active live-metrics hazard and what exactly changes under native `CMPedometer`:

1. **Dispatch (`record_providers.dart:691–712` → `workout_sensor_controller.dart:49–60` → `step_tracking_service.dart:155–171`):**
   - `WorkoutSensorController.startWorkoutStepTracking` passes `useResearchImu: activity == 'walking' || activity == 'running'` (`L57`).
   - `StepTrackingService.startTracking` binds `'running'` to `_runningResearchAdapter = ResearchWalkingStepSensorAdapter(fallback: _osAdapter, running: true)` (`L95–97, L168`), which instantiates `XuRunningStepDetector` (`research_walking_step_sensor_adapter.dart:30`) over 50 Hz `sensors_plus` raw acceleration (`L61`).
   - Setting `useResearchImu: activity == 'walking'` routes Running directly to `_osAdapter` (`CompositeStepSensorAdapter`, `step_tracking_service.dart:44, 90`), which prefers `NativeStepSensorAdapter` → `ios/Runner/AetronStepSensorPlugin.swift` (`CMPedometer`).
2. **Spike-filter bypass (`step_tracking_service.dart:408–424`):**
   - Shipping `StepTrackingService` explicitly **exempts** `StepSensorSource.xuRunning` (`L410`) from the `_kMaxStepsPerSec = 4.5` (`270 spm`) physical spike gate. Native `StepSensorSource.iosCoreMotion` *is* protected by this spike filter (`L408–424`).
3. **Downstream contamination & phantom Running distance/calories (`record_providers.dart:1638–1855`, `workout_tracking_engine.dart:600–647`):**
   - On every `_onStepUpdate`, `Record` unconditionally increments `state.stepCount`, `state.xuDetectedSteps`, `currentCadenceSpm`, `avgCadenceSpm`, buffers raw step intervals (`L1738–1744`), and forwards deltas to `_environmentController` and `iodControllerProvider` (`L1745–1746`).
   - **Active fallback hazard:** `WorkoutTrackingEngine.supportsStepFallback('running')` returns **`true`** (`workout_tracking_engine.dart:641`). Whenever GPS is absent/weak for `≥ 12 s` with `sessionSteps ≥ 8` (`L621–627`), OR GPS startup fails (`record_providers.dart:525–531`), OR legacy environment triggers `fallbackSuggested` (`record_providers.dart:1303–1336`), `gpsFallbackActive` flips `true` and `_updateIndoorDistanceFromSteps` (`L1763–1768, L1808–1855`) credits `delta * strideLengthMeters` (`~1.213 m/step` population fallback from `research_step_length_fallback.dart:15`, or `ResearchRunningStepLength` RBDS fit from `research_running_step_length.dart:9–29`) directly into **`state.distanceMeters`**, **`state.stepDistanceMeters`**, **`lapSplits`**, and **`caloriesBurned`**!
   - Furthermore, in `_startTicker` (`record_providers.dart:2199–2208`), `oakOwned` is only true for `StepSensorSource.forestOak`; therefore, phantom Xu fallback speed (`107 steps/min × 1.213 m ≈ 7.79 km/h`) ALSO credits **`movingTimeSeconds`** every second!
   - **Quantified live failure impact:** Standing completely still indoors (or during a 60 s Running GPS outage) with shipping Xu generates **~107 phantom steps → ~130 m phantom distance, ~60 s phantom moving time, and phantom Compendium Running kcal**, unless suppressed by a fresh outdoor stationary GPS fix (`L1748–1750`).
4. **Verified Native iOS Bridge Gaps (`AetronStepSensorPlugin.swift` vs `NativeStepSensorAdapter`):**
   - **Missing `requestPermission` Swift handler (`WP-01` §3.1):** `NativeStepSensorAdapter.startStream()` (`native_step_sensor_adapter.dart:82–90`) calls `_methodChannel.invokeMethod<bool>('requestPermission')` whenever `checkStatus().hasPermission == false`. However, `AetronStepSensorPlugin.swift:26–95` handles only `checkStatus`, `startTracking`, `stopTracking`, and `queryHistoricalSteps`, returning `FlutterMethodNotImplemented` for `requestPermission`! `CompositeStepSensorAdapter` (`L72–78`) silently catches this failure and degrades to `PedometerStepSensorAdapter` (`pedometer 4.2.0`), losing `nativeCadenceStepsPerSec`, `capturedAt`, and `queryHistoricalSteps`! *(Masked only if `StepTrackingService.ensurePermissionsOrThrow()` via `Permission.sensors` already obtained `.authorized` before `startStream()`.)*
   - **`queryHistoricalSteps` codec cast (`WP-01` §3.1):** Dart sends `int` (`native_step_sensor_adapter.dart:168–169`), Swift casts `as? Double` (`AetronStepSensorPlugin.swift:60–61`); unverified on physical iOS.
   - **Reboot-anchor batching & opaque pause straddle:** `AetronStepSensorPlugin.swift:116–121` starts `CMPedometer` from `Date(timeIntervalSince1970: timeNow - systemUptime)`. Delayed batches crossing manual pause/resume cannot be split sub-second (`step_tracking_service.dart:32–38`), and `CMPedometer` provides no explicit terminal drain at stop (`WP-01` §3.2).

#### B. Assessment of Option R2

- **Strengths:** Eliminates the confirmed Xu stationary runaway from production Running without any post-hoc tuning; gains hardware-accelerated iOS background/lock-screen continuity (`R02 F12`); exposes native iOS `CMPedometerData.currentCadence` (`AetronStepSensorPlugin.swift:131–134`); restores the `4.5 steps/s` spike filter.
- **Required Restriction (why R2 alone is NOT enough):** `CMPedometer` is a proprietary black box with **zero** validated Running step-count MAE or Running distance accuracy in this project (and WP-11 established `17.80–20.89 cm` LOSO Running step-length MAE, degrading `6.53 → 12.15 cm` at `3.5 m/s` on treadmill RBDS, while WP-16 confirmed `W14-counter-order-running` is rejected to `0 m` by the canonical worker). Therefore, **Option R2 MUST keep Running step counts strictly observational/non-authoritative for distance and calories** (paired with Option R3).

---

### 2.3 Option R3 — Explicit Restricted-Path / Product Limitation Decision

- **Authoritative Distance & Energy Policy for Running:**
  - **Admitted GNSS edges are the sole authoritative source of Running distance, pace, splits, and Compendium calories** — aligning Running's distance authority with Cycling (`supportsStepFallback('cycling') == false`), while still recording observational Running steps & cadence (from `CMPedometer` under R2) when available.
  - **Raw-IMU `XuRunningStepDetector` is quarantined** from production Running fallback distance, moving time, and calorie credit (and removed from live Running dispatch if paired with R2).
  - **Indoor / GPS-absent Running behavior is explicitly restricted:** Without GNSS, a Running session records elapsed active time and observational OS step count/cadence (with `distanceMeters = 0`, `stepDistanceMeters = 0`, `caloriesBurned = 0` / unavailable per the WP-15/16 joint `coverage_version: 1` contract), rather than manufacturing unverified step-length distance or triggering worker rejection (`mixed_or_step_claim_not_corroborated_archive_preserved`).
- **Strict Test & Evidence Integrity (`test/xu_running_step_detector_test.dart`):**
  - The failing stationary-noise regression (`test/xu_running_step_detector_test.dart:17–30`) is **NEVER silently deleted, skipped, or weakened**.
  - Until formal Product Owner + Scientific Supervisor sign-off on the quarantine/restricted-path decision, `test/xu_running_step_detector_test.dart:17–30` stays failing and **Global G08 remains FAIL**.
  - Upon explicit signed Owner + Supervisor approval of R2 + R3 (removing `XuRunningStepDetector` from production call paths), the test may be formally reclassified into a documented **non-production research comparator defect witness** (recording the confirmed `107`-count failure, analogous to `test/stationary_step_gating_test.dart:57–80`), with a new production Running test verifying that `XuRunningStepDetector` is NOT invoked and that Running step-fallback cannot credit unverified distance.

---

## 3. Clear Recommendation & Concrete Next Gate Request

### 3.1 Honest Scientific Conclusion on Purely Algorithmic Xu Patches

**Is ANY purely algorithmic patch to `XuRunningStepDetector` defensible without post-hoc tuning on the exposed 50-trial cohort or an unseen protected Running Z3 dataset? — NO.**

1. **Unresolvable scalar-feature overlap:** Xu (2022) relies solely on gravity-inclusive acceleration magnitude and 1D dominant frequency. Keeping `adaptiveMin` causes stationary collapse (`107` counts/min) and `+28.72` free-hand overcounting; replacing `adaptiveMin` with Table 1 fixed caps (`XuFixedTableStream`) induces genuine-motion false negatives (failing Running MAE `3.00 → 4.80`, Running ID 11 `4 → 13`, ID 13 `1 → 5`, Stroll ID 4 `3 → 5`) while leaving ShakeUnlock at `289/290` positive trials/posture (`50.74` / `43.47` false steps/min).
2. **No parameter-free handheld threshold exists in the source literature:** Selecting a hybrid floor or variance threshold after inspecting Running IDs 11/13 and Stroll ID 4 constitutes prohibited post-hoc threshold tuning on exposed data (§5.15 / §5.17).
3. **Permanent G05 & G06 blocks:** Author Xu (2022) code is unavailable, internal paper contradictions remain unresolved, and **Z3 Running has zero eligible protected cohorts** (`p0_holdout_membership_20261201.json`), precluding G06 independent validation or G07 scientific adoption of any new raw-IMU Running detector.

### 3.2 Primary Recommendation: Approve Combined Option R2 + R3 (Owner-Reviewed Decision Package)

We recommend **APPROVING Combined Option R2 + R3** as the clean, honest, release-safe resolution for Running step detection before P7 freeze:

#### Owner-Reviewed Restricted-Path / Product Limitation Decision Package

| Decision Dimension | Exact Specification & Impact |
|---|---|
| **1. Production Running Step Source (R2)** | Switch Running live step tracking from raw-IMU `XuRunningStepDetector` to native OS `CMPedometer` (`workout_sensor_controller.dart:57`: `useResearchImu: activity == 'walking'` only). Retain `XuRunningStepDetector` in `lib/core/services/sensor/` solely as a documented, non-production research comparator (`xuDetectedSteps` remains `0` in live Running). Precede iOS field testing with a minimal deterministic bridge fix for `AetronStepSensorPlugin.swift` (`requestPermission` / `queryHistoricalSteps` integer-safe cast) verified by host tests. |
| **2. Authoritative Running Distance & Energy (R3)** | **GPS-only authoritative distance for Running:** disable Running step-fallback distance/calorie credit (`WorkoutTrackingEngine.supportsStepFallback('running') → false`, matching Cycling's GPS-only distance authority, while retaining observational `CMPedometer` step count & cadence). Eliminates phantom stationary distance/time/kcal and prevents uncorroborated `live_step_distance_only` Running claims (`W14-counter-order-running` `8.494 m → 0 m` worker rejection). |
| **3. Outdoor vs. Indoor Running Behavior** | **Outdoor Running (healthy GNSS):** Identical authoritative GNSS distance, route, splits, pace, and Compendium kcal; cleaner observational step count & native cadence without Xu noise spikes; lock-screen background step continuity via Apple Motion Coprocessor. **Outdoor Running during GNSS outage:** Distance/route pause cleanly across the outage and reseed without cross-gap chord on recovery (EC-14A/EC-05 preserved); observational steps continue without fabricating unverified fallback meters; gap time is reported truthfully as unknown/unmoved coverage under the WP-15/16 `coverage_version: 1` contract. **Indoor / GPS-absent Running:** Explicitly unsupported for authoritative distance/calories; records elapsed active duration and observational step count/cadence only (`distance = 0`, `kcal = unavailable/0` with explicit product notice — no silent mode removal, no false reliability claim). |
| **4. Impact on P8 iPhone Device Scenarios (`R02`)** | **`R02 F08` (known-distance outdoor run):** Tests authoritative GNSS distance/pace/splits + observational `CMPedometer` step count/cadence (zero Xu stationary runaway at pre-run/post-run standstill). **`R02 F11` (weak GNSS if available):** Tests GNSS loss detection, safe non-fabricating behavior (no phantom Xu fallback distance), and zero-chord recovery reseed on GPS return (instead of claiming validated Running step-fallback distance). **`R02 F12` (lock screen / background recording):** Directly strengthened — Apple's `CMPedometer` runs on the Motion Coprocessor while locked, avoiding `sensors_plus` raw-IMU suspension. |
| **5. WP-15 / WP-16 Contract Alignment** | Fully aligned with §5.17 Decision **D1** ("Running step-only/mixed unsupported step authority remains restricted; Cycling never gets pedestrian credit") and **P6-M1/M2/M3** (no unaligned distance/time calories, truthful availability when GNSS is absent). Preserves existing `W14-counter-order-running` v1 fixture as an immutable historical regression baseline. |
| **6. Thesis Limitations & `TH-03` Reconciliation** | Replaces obsolete `ch1`–`ch5` claims (`TH-03` in [SCIENTIFIC_CITATION_VERIFICATION_REPORT.md](SCIENTIFIC_CITATION_VERIFICATION_REPORT.md)) with an honest scientific narrative: documents Xu (2022) L3 reproduction gap (`85.97%` vs `98.35%`), confirmed stationary collapse (`107` counts/min), G04 Streaming fixed-threshold counterfactual trade-off (`97.70%` free-hand / `0` stationary vs Running 11–15 / Stroll ID 4 guard failures and `289/290` ShakeUnlock), Z3 Running unavailability, and the principled engineering decision to restrict Running distance to GNSS-only while delegating observational Running steps on iOS to `CMPedometer`. |
| **7. Disposition of `test/xu_running_step_detector_test.dart` & Global G08** | **Before Owner + Supervisor sign-off:** Keep `test/xu_running_step_detector_test.dart:17–30` unchanged and **FAILING**; Global G08 stays **FAIL**. **Only after signed Owner + Supervisor approval of R2 + R3:** (a) Integrate the bounded R2+R3 wiring change in an isolated commit with red/green tests verifying `XuRunningStepDetector` is not dispatched by Running and Running step-fallback distance is disabled; (b) Reclassify `test/xu_running_step_detector_test.dart:17–30` (never delete or hide it!) as a documented research-comparator witness asserting the confirmed `107`-count baseline defect (with a clear header citing this decision packet), thereby resolving the *production* G08 release blocker while keeping the scientific defect permanently visible. |

#### Proposed Bounded PR Scope (NOT Applied — Awaiting Owner + Supervisor Gate Approval)

1. `lib/features/workout/presentation/screens/record/workout_sensor_controller.dart:57`: change `useResearchImu: activity == 'walking' || activity == 'running'` → `useResearchImu: activity == 'walking'`.
2. `lib/features/workout/domain/services/workout_tracking_engine.dart:639–647`: change `supportsStepFallback` to return `true` for `'walking'` only (`'running'` → `false`, GPS-only distance authority).
3. `ios/Runner/AetronStepSensorPlugin.swift:26–95`: add explicit `requestPermission` handling (or remove the unimplemented method call in `native_step_sensor_adapter.dart:82–90` consistent with `Permission.sensors`) and accept `NSNumber` (`int`/`Double`) in `queryHistoricalSteps` (`L60–61`).
4. Tests: add failing-before/passing-after Running dispatch + no-step-fallback-distance contract tests; update `test/research_walking_step_sensor_adapter_test.dart` and `test/wp12_record_causal_replay_test.dart` Running expectations explicitly where `useResearchImu`/fallback was exercised; preserve `xu_running_step_detector_test.dart` per row 7 above.

---

### 3.3 Alternative Bounded G04 Candidate Specification (Option R1-Min — Only If Owner Rejects R2 + R3)

If—and **only** if—the Product Owner explicitly rejects R2 + R3 and requires keeping raw-IMU `XuRunningStepDetector` active for Running, the *only* non-tuned, source-fixed candidate eligible for a targeted G04 review is **Option R1-Min** (a zero-Xu-tuning stillness pre-gate):

- **Exact Source-Fixed Specification (zero threshold search, zero Xu threshold changes):**
  - Keep `XuRunningStepDetector` (`xu_running_step_detector.dart:1–177`) **bit-identical** internally (preserving Table 1 caps and §3.1 adaptive minimum so Running 11–15 / Stroll ID 4 behavior is untouched during active locomotion).
  - Add a **causal 1.0 s (50-sample) pre-gate** strictly before peak admission (`L116`), using ONE pre-committed, already-published/already-shipped stillness criterion — **no grid search allowed**:
    - *Sub-option R1-Min-A (Forest Oak published activity gate):* Suppress peak emission when the trailing 1.0 s (50-sample) gravity-inclusive magnitude peak-to-peak range `< 0.3 g` (`2.941995 m/s²`, exact constant from Straczkiewicz et al. 2023 / `forest_oak_step_detector.dart:120`).
    - *Sub-option R1-Min-B (Existing shipped Oxford walking variance gate):* Suppress peak emission when the trailing 1.0 s (50-sample) scalar magnitude variance `< 0.36 (m/s²)²` (`σ < 0.60 m/s²`, exact constant from Brajdic & Harle 2013 / `oxford_step_detector.dart:25`).
- **Mandatory Predeclared G04 Guards (before any scoring):**
  1. *Deterministic stationary / nuisance:* Exact `0` emissions on seed-42 stationary (`test/xu_running_step_detector_test.dart:17–30`), `0` on 60 s stationary sway (`stationary_step_gating_test.dart:57–80`), and strictly causal/ordered/unique timestamps across duplicate, reversed, reset, gap, and NaN controls.
  2. *Genuine-motion non-degradation (same exposed 50-trial cohort, both label versions):* Zero increase in Running 11–15 group MAE (`≤ 3.00`), zero increase in Stroll 01–05 group MAE (`≤ 6.00`), `≤ 1` additional absolute error on every individual trial in Running 11–15 and Stroll 01–05, and positive count retained on `10/10` guard trials.
  3. *ShakeUnlock reporting (580 corrected trials):* Report exact standing and sitting false emissions/min and positive trial counts without claiming ShakeUnlock suppression (expected to remain `~289/290` positive).
  4. *Protected adoption boundary:* Even if all exposed guards pass, **G06/Z3 remains BLOCKED** — R1-Min can at most be classified as a bounded L3/L4 stationary-noise engineering mitigation, **never** as validated Running step-distance authority.
- **Why R1-Min is NOT recommended over R2 + R3:**
  - It still fails ShakeUnlock (`~60–71` false steps/min, `289/290` positive), still leaves unconstrained free-hand overcounting (`~86%` accuracy, `+28` bias) largely intact during active handling, still suffers `sensors_plus` lock-screen suspension risk (`R02 F12`), and still cannot validate Running fallback distance (`WP-11` / `Z3 BLOCKED`).

---

### 3.4 Concrete Next Gate Request

Request explicit **Scientific Supervisor + Product Owner sign-off** on ONE of the following two gates:

1. **Gate Decision A (Recommended — Option R2 + R3):** Approve the **Running GPS-Only Authoritative Distance + Native iOS `CMPedometer` Observational Step Policy**, authorize the bounded 4-file engineering PR (wiring switch + `AetronStepSensorPlugin.swift` permission/cast fix + red/green Running contract tests), and authorize reclassifying `test/xu_running_step_detector_test.dart:17–30` as a permanently retained non-production research-comparator defect witness upon PR integration.
2. **Gate Decision B (Fallback Only — Option R1-Min G04):** Only if Gate Decision A is rejected, select either R1-Min-A (`0.3 g` range) or R1-Min-B (`0.36 (m/s²)²` variance) as a single frozen test-only G04 candidate for paired scoring under the guards in §3.3, while still keeping Running step-distance non-authoritative until Z3 / P8 evidence exists.
