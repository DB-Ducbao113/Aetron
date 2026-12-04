# Parameter provenance audit

**Scope:** selected iOS Walking, Running and Cycling measurement and result paths at [`816681f`](https://github.com/DB-Ducbao113/Aetron/tree/816681faa1cad3926a9031ed4f00064889e9359e). Inactive or historical settings are marked where they could be mistaken for defaults. The [paper-to-code trace](PAPER_TO_CODE_TRACEABILITY.md) supplies per-method file, function and immutable line links. The [register](UNSUPPORTED_MODIFICATIONS_REGISTER.md) assigns an explicit disposition to each unsupported family.

**Interpretation:** A author artifact; B preserved formula, numerical constant or specification component; C parameter constrained by the original reference for the stated input; D integration, exact unit math or protocol choice; E unsupported as a scientific setting. “No procedure” means no original calibration or selection mechanism justifying these deployed values was established. “No fit” means no dataset fitting is claimed for the implementation choice. Rows with fitted coefficients explain fit exposure separately. This audit covers parameters that affect observation, classification, distance, time, cadence, energy, reconstruction, availability and derived result custody. Pure language indices, logging precision, UI layout and unrelated security/account defaults are outside the measurement scope.

## WP-01 · Input and clocks

| Parameter family | Source and preservation | As built | Calibration, exposure and fidelity |
|---|---|---|---|
| GNSS coordinate, speed/course, accuracy, and clock units | Core Location contracts, WGS84 degrees and optional quality. The platform reports an uncertainty radius and optional validity, without a calibrated Gaussian variance guarantee. | Signed API values mapped by pinned plugin; ms capture, receipt tracked separately; missing native values can become compatibility zeros. Early or duplicate captures are checked per consumer. | D interface. Mode-specific estimator interpretations of accuracy are audited separately. No fit. |
| Native acquisition and startup lock | API supports desired accuracy, filters, service authorization and activity type. It supplies no workout radii or stability scale. | iOS best-for-navigation, fitness, distance filter 0 m, background enabled and automatic pause off. Startup targets 16/14/18 m W/R/C; stable radius max(6 m, .7×target), strong fix .65×target, freshness ≤10 s, startup timeout 15 s, direct fix timeout 4 s. | D configuration, E measurement cutoff calibration. A request is neither an observed update rate nor a guarantees claim. |
| Raw IMU, unit conversion and stream health | Core Motion raw acceleration in g; adapter receives SI, with pinned conversion. Author Oak uses 9.80665 m/s² and 10 Hz. | W/R requests 10/20 ms; sensors_plus conversion 9.81; Oak normalization 9.80665. Adapter checks startup 2 s, receipt watchdog tick 1 s and >2 s stall, 15 slow intervals with W 105 ms/R 45 ms limits, >250 ms detector gap and monotone time shift 1 µs when needed. | B Oak constant, D units/lifecycle, E efficacy of feed thresholds. No fit. Device timing and units across OS versions unverified. |
| Native count, optional cadence and pressure | Core Motion interval timestamps/count and optional steps/s; altimeter kPa. Internal detector unavailable. | Native first with generic plugin fallback; count rebasing, pause/epoch ownership. Pressure conversion ×10 hPa/kPa and advisory input. Historical plugin callback time can represent receipt. Sort time has different meaning at acquisition, persistence, and evaluation. | D. No author detector claims. Actual native Running reference remains unavailable. |

## WP-02 · Observation admission

| Parameter family | Original settings | Running application of the settings | Calibration, exposure and fidelity |
|---|---|---|---|
| P01 activity limits | Zheng and Li describe cleaning. No source procedure fixes exercise thresholds. | In W/R/C order: max speed 3.5/8/22 m/s; acceleration 2.5/4.5/6 m/s²; accuracy 25/25/30 m; profile min segment 0.8/1.2/2.5 m; reversal 140/140/130°. | E cutoff calibration, D stage placement. No fit documented for values. |
| Live parallel legacy admission | No matching original table. | Actual legacy min segment 0.35/0.30/1.5 m; accuracy max 50/42/32 m and startup 18/16/20 m. Preview 60/45/35 m and ×3; speed hard cap 80 m/s, apparent speed factor 1.2; reversal >120° and chord <20 m. Recovery jump 24/34/70 m, weak accuracy 34/32/28 m, plausible speed 3.2/7/15 m/s, weakness scale .65. | E. P01 runs alongside the stock decision; one table cannot be substituted for another. Debug relaxed 100 m and 0.25 m settings do not define Release. |
| Causal measurements and batch median | No source provides Aetron's angle and robust-scale combination. | Heading refresh >0.1 m, calculate implied speed for Δt>0.05 s and acceleration for Δt>0.1 s. Reversal gate Δt≤4 s, chord>10 m, speed>.75×mode max. Median window 5, ≥3 accepted neighbors, threshold max(12 m, 3×median radial deviation, 2×accuracy). | D stage separation; E effect parameters. Median rules apply to batch handling. |
| Dwell and outage | Zheng et al. use 200 m and >20 min for significant visits. | 8/10/12 m dwell radius, 10 s, at least 3 points, 5 s outage. Separate raw and accepted clocks. | E context transfer. Different semantic endpoint. Exact choices lack published calibration. |
| Experimental GPS quality gate | Mobile-GVIO and survey baselines define different validation settings. | Stock quality remains authoritative; alternative shadow/experimental logic and its robust settings have no selected quality authority. | D diagnostic distinction. No calibration credit for disabled settings. |

## WP-03 · GNSS correction

| Parameter family | Original settings | Actual | Calibration and classification |
|---|---|---|---|
| Piché NIS and published diagnostic | Eq. 7 and §3, linear-Gaussian predictive model. Table 1 uses 100 steps, nominal qF=rF=1, scalar two-sided 95% bounds (0.001, 5.024); original random sequences not available. | 2D positional innovation, corresponding covariance matrix and closed-form inverse. Actual running gates use upper χ²₂ thresholds 5.991/13.816, corresponding to .95/.999 quantiles. | B for statistic/quantiles at stated dimension. E for policy choosing the upper tails and empirical false-rejection interpretation. Original exact reproduction blocked. |
| Conditioning and observation interpretation | Paper assumes a consistent covariance, with no mobile proxy calibration. | dt .05–5 s default 1; accuracy 1–500 m default 10; variance floor 2.25 m²; prior diagonal .5–10,000 m² default 4; correlation magnitude cap .99; determinant threshold 1e-4; local sphere 6,378,137 m. | D for representation and invertibility; E for deployed stochastic interpretation and effect of clipping. No fit. |
| Running adaptation | No documented exact operating rule or calibration in Piché, Groves or Sukhenko. | 1.2 m/s heading deadband, 15°/s turn trigger, multiplier min(4, 1+.8×ratio²); inflated accuracy a×√(NIS/5.991); four consecutive critical fixes permit acceptance with 2a. | E. Fourth-fix acceptance does not reset the entire filter state. W and C constructor branches (.8/1.8 m/s, 20/10°/s, 3/5 caps) are not selected measurement correction. |

## WP-04 · State estimation and stationary display

| Family | Original settings | Actual | Calibration and classification |
|---|---|---|---|
| Heading transition, initialization and process noise | Kalman Theorem 3 gives general recurrence; no workout state or noise. | Running [e,n,v,ψ], e'=e+v sinψΔt and n'=n+v cosψΔt. Runtime σp/σv/σψ=.6/1.2/.5, overriding constructor .5/1.2/.35. Q uses σ²×Δt with turn multiplier. Initial P position max(2.25,a²) on both axes, velocity 4, heading 1. dt .05–5 s, fallback 1. | B generic recursion, D chosen model/interface, E process scales/timing calibration. |
| Heading observation and numerical covariance | General K/R and Joseph covariance algebra, no smartphone parameters. | Full update with usable heading and speed >.6 m/s, otherwise position only. Native heading positive accuracy ≤45°; derived heading requires ≥2 m displacement. R position max(2.25,a²), velocity 1, heading clamp(a/(max(1,v)Δt), .1, 1.5). Matrix symmetry; floor 1e-4, cross cap .999. | B Joseph form; D numerical guards; E source observation/covariance operating choices. Heading behavior and R calibration unverified. |
| Cycling CV and fixed position-only observation | Linear system allows any specified F/H/Q/R; no applicable athlete prior in original. | [e,n,ve,vn], H=[I₂,0], σa=1 m/s²; Q per axis uses Δt⁴/4, Δt³/2, Δt². Initial velocity zero, variance 4; rNom=clamp(a²,1,2500) m², missing a=5 m; max gap 5 s; local 111,320 m/deg, inverse cos floor 1e-6. | B for linear update, D local projection/coordinate adapter and Joseph arithmetic, E for uncertainty assumptions/scales. The Q values model interval-constant random acceleration; code wording about continuous white noise does not define an equivalent model. |
| Robust candidates | Yang–He–Xu distinguish observation weights and adaptive predicted-state factors. Mohamed–Schwarz §4.1 uses 100 epochs and a 15-state INS/GPS study. | IAE window 10 and IGG cutoffs 1.5/3 are dormant in selected Cycling. Shadow and experimental configuration retains other paths. | Comparators only. E changes when proposed as faithful reproduction. Exact original reference interfaces and calibration blocked. |
| Display hysteresis and confidence | No original source prescribes these settings. | Low confidence gap >5 s or accuracy >30 m; medium accuracy >15 m, Δt>2.5 s or speed≤.4 m/s. Hold radii 1.6/2.0/2.5 m and append 2/2.5/4 m W/R/C. | D display policy, E numerical effect. Display points do not define accepted distance. |

## WP-05 · Edge distance and clock support

| Family | Original settings | Actual | Calibration and classification |
|---|---|---|---|
| Position geometry and distance units | Vincenty inverse ellipsoidal equations 13–20. Haversine uses a spherical radius; unit conversion fixed. | P01/display helper uses latlong2 default Vincenty rounded metres where `Distance()` is used; explicit unrounded helper in selected smoothing. Live accumulation uses Geolocator haversine R=6,378,137 m; worker haversine R=6,371,000 m. | B/standard kernels, D numerical selections. These paths should not be substituted during proof of custody. |
| Edge suppressor and reported stillness | Pedrelli et al. Supp. A.3 geometric d/Δt <.3 m/s. Salvi and Caramaschi wheel studies are protocol context. | Record sparse accepted anchor >5 s, geometric <.3 m/s with additional motion/accuracy/support gates; strictly supported native zero evidence and freshness <5 s have separate rules. Worker checks short geometric legs in its own audit, including distance <.75 m and speed <.3 m/s. | B source comparator literal, D guard implementation, E cross-domain calibration. Historical reports describe other worker thresholds at earlier pins. |
| HUD and Cycling benchmark speed | Speed is distance/time; no source sets the display averaging window or cap. | Record uses recency weights 1..N over up to 12 retained samples and clips samples to [0,60] km/h. Cycling benchmark uses actual consecutive original RTK interval 0.75–1.25 s and right-end matched epoch; the legacy nominal 1 s benchmark is separate. | D display and frozen evaluation choices; E efficacy of clipping. Endpoint freeze is distinct from tuning. |

## WP-06 · Reconstruction

| Family | Original settings | Actual | Calibration and classification |
|---|---|---|---|
| Fritsch–Carlson S2 | Bessel-based slopes, exact zero secants and radius 3 for normalized pair, Step 2A. | Shared knot derivatives, flatten zero/wrong-sign slopes, scale 3/√(α²+β²) when sum of squares exceeds 9. Degree coordinates and independent lat/unwrapped lon axes. | B numerical core; D input and display handling. Exact author Fig. 4d ordinates absent. |
| Cycling Hermite and reconstruction policy | S2 monotonic limiter supports local cubic shape; Fritsch–Butland computes derivatives from neighboring secants. | Per-gap endpoint velocity/bearing or secant fallback; Cycling speed cap 22 m/s; flat coordinate <1e-4 m, sphere 6,378,137 m. For both methods default interpolation gaps above 2 s through 15 s and 1 s output grid; no corresponding step-fallback geometry. | B limiter, D display scope, E kinematic choices and gap limits. No exact original chosen-gap calibration. Masks exposed. |
| Runtime eligibility and Release | No published calibration. | At least two raw fixes, outdoor, no adaptive step count or step distance, no synthetic route, at most one filtered segment; no-override Cycling selects PCHIP. Define-presence exception can select S2 in Release. | D product rules and configuration defect candidate. Static branch finding, not a physical outcome. |

## WP-07 · Walking steps

| Family | Source values and procedure | Actual | Calibration and classification |
|---|---|---|---|
| Oak signal domain and screening | Pinned Python baseline: 10 Hz interpolation, tail ≥70%, gravity 9.80665 m/s² if mean norm >5, subtract 1g; 1 s swing ≥.3g, ≥3 active seconds. | Dart preserves main constants on the SI input contract; tail ≥7 of 10, same activity threshold. Direct author implementation is the test reference only. | A author fixture, B numeric sub-rules, D SI adapter and streaming. Component datasets support only their recorded devices and reference conditions. |
| Oak cadence/transform | Morse β=90, γ=3; 5 s padding each side; Tukey α=.02; grid [0.5,4.5) at .05 Hz; band 1.4–2.3 Hz, ratios .6/2.5, continuity ≥3 s and ≤20 bins (1 Hz). | Generated finite plans based on ssqueezepy 0.6.6; values preserved on verified input/plan domain, finite transform and edges differ in detail. Exact table references in [source trace](PAPER_TO_CODE_TRACEABILITY.md#wp-07wp-13--steps-motion-and-context). | B components and D deployment. Empirical parity 504/509 does not imply full equivalence. Source data profile includes 10 s on/20 s off; live 10 s nonoverlapping publication and partial flush are D. |
| Native fallback cadence authority | Apple interface only; no published OS detection rules. | Native-first composite, then generic fallback on unsupported or error; per-source rebasing. | D. Report native sensor verification separately from raw replay. |

## WP-08 · Running observer and native source

| Family | Source values and procedure | Actual | Calibration and classification |
|---|---|---|---|
| Xu filter and spectrum | Hamming FIR 11 taps with observed fs, 5 Hz cutoff, 15-point mean, 256 samples and 1 s slide; paper has 1.8 vs 2 Hz table/text ambiguity. | 50 Hz grid (20,000 µs), magnitude interpolation, gap >250,000 µs reset, 50-sample processing block, 256-point DFT every ≥1,000,000 µs. Hamming .54/.46 and normalized frequency .2. | B shared numerical core, D causal buffering, E modified sampling and frequency boundary as source-equivalent. |
| Xu peaks, rejection and synthetic-noise contrast | Original thresholds for compared bands include 10.6/11.0/11.6 m/s² and minimum intervals 333/286 ms. | Uses those amplitude/time values with app bands 1.6/1.8/3.5 Hz, spectral energy floor 1e-10, comparison epsilon 1e-6. Separate finite-Gaussian-model contrast 0.08174224971368503 m/s² is active by default; legacy replay disables it. | B preserved matched rules, D numerical floors, E added contrast and empirical transfer. Synthetic assumptions and analyzed grid are traceable, exact original or phone calibration absent. |
| Official Running authority | Native API; no comparable paper detector parameters. | Count and cadence flow from OS path; Xu publishes observation-only events with zero authoritative steps. | D. No native step accuracy can be derived from zero official steps in IMU-only ShakeUnlock. |

## WP-09 · False motion

| Setting | Original precedent | Actual and decision |
|---|---|---|
| GPS-bracketed Oak veto | No original synchronization rule. DePedo's 20 Hz trained classifier and six-cycle motion logic are comparator literature only. | D coverage/custody rule. All contributing intervals need synchronized confirmed stationary support with no moving overlap. E if presented as validated nuisance suppression in missing-GNSS use. No fit. [Veto results](../WALKING_MOTION_TARGETED_CLOSURE_20261203.md) |
| Candidate gates and acceptance | No original author thresholds copied for live authority. | The 24/290 nuisance acceptance limit is a project screen, not a runtime value. Rejected duration/veto or positive SVM/RF changes remain exposed results; no inference of independent train/test performance for adopted code. [Rejected alternatives](../v2_locomotion/PRODUCTION_ADOPTION_DECISION.md) |

## WP-10 · Cadence

| Setting | Original precedent | Actual and decision |
|---|---|---|
| Native and source rate | Core Motion steps/s, exact ×60 conversion. Renaudin Eq. 11 spectral threshold τ=1.4 Hz is a comparator. | D unit and source semantics. Count window 6 s, support 1.5 s, 4 s timeout, 270 spm cap; implementation keeps a minimum number of anchors so nominal window does not always bound effective interval. E operating points. |
| Count delivery bounds | Native API does not specify spike gates. | Active raw count guard >5 steps and >4.5 steps/s, stale 15 s and legacy stream throttle 300 ms. D stream handling; E acceptance bounds and their impact on genuine gait unvalidated. No fit. |

## WP-11 · Step length

| Setting | Original precedent | Exact implemented values and disposition |
|---|---|---|
| Universal form | Renaudin Eq. 8 s=h(af+b)+c. The article presents fit context, without exact universal a/b/c in the reviewed text. Eqs. 9–10 describe personalized RLS initialized at the universal coefficients using separate DGPS calibration walks. | h in m and f in Hz, B form. Ranges and coefficients are E. Aetron fits exposed datasets by OLS, with no evidence of using the exact original reference/calibration mechanism. |
| Walking | 12 original calibration subjects under the paper's apparatus and separate test; no source-backed transfer of these exact values. | (a,b,c)=(0.13276343484996747, 0.02165970371270505, 0.27545807799439775); height 160–188 cm, 94–144 spm. SLEDataset2 optical/stride-derived reference and full-cohort fit are exposed. |
| Running | Original §5 baseline is Walking; published procedure does not specify the treadmill coefficient transfer. | (a,b,c)=(0.3210564550962659, 0.7252540911327735, −1.680950042382748); height 162.7–187.2 cm, 143–223 spm; result positive. RBDS belt speed/force-cadence reference shares cadence with predictor. |
| Missing cadence/height | No original imputation mechanism prescribed. | Walking mean 1.8835808833567846 Hz and 0.754066389702336 m; Running 2.868713395240551 Hz and 1.213448418900747 m. Valid height uses fitted mean cadence, otherwise mean step length. Cycling 0. E numerical imputation. |
| Leakage and transfer | Source fit/test are distinct. | LOSO refits excluded held participants in documented folds; this provides scoped within-dataset evidence. Shipped full-cohort fit descriptions reuse the training cohorts; they are in-sample. RBDS's reference dependence is distinct from fold leakage. Running/Walking pace subgroups worsened, and original/protected transfer remains unestablished. [WP-11](../WP11_RESULTS_20261201.md) |

## WP-12 · Stop and Auto-Pause

| Setting | Original precedent | Actual and decision |
|---|---|---|
| GPS stationary | Spang and IMM handle other time-support and modeling assumptions. No settings for these activity radii. | D explicit evidence policy; E 0.8 m/s speed bound, 2.2/2.6/3.5 m W/R/C displacement radii, geometric fallback only when supported speed absent, stationarity inhibited by pending gap. Separate exact native zero condition for recording. |
| Auto-Pause | Author Oak one-second screen informs activity evidence; it supplies no pause timer cutoffs. | Closed 1 s capture units, 3 contiguous quiet seconds and <3 s age; watchdog tick 2 s, grace 4 s, stall 8 s; manual pause stop after 15 min; 1 s UI tick. D asynchronous lifecycle and E timer transfer. Captured evidence can retain an existing pause through missing observations and cannot assert a fresh one from an absent interval. [Capture-time closure](../AUTO_PAUSE_CAPTURE_TIME_CLOSURE.md) |

## WP-13 · Indoor/outdoor detection

| Setting | Original precedent | Actual and decision |
|---|---|---|
| Feature extraction and model artifacts | MagIO §6.2, triaxial norm and magnetic stats with different sampling. DeepIOD/CAP-ALSTM describe distinct channels and training. | 10 epochs of iOS feature context; at least 5 warmup under live light-free dispatch; internal gap reset >3 s; composite reset >2 s. App CIOD MLP/GNB constants .700/.200 thresholds, normalization, matrices and biases are exact immutable [code arrays](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart#L470-L633). Each embedded weight/moment is E under the original-procedure criterion. CIOD tuning/held-tail split is known for reported replays; full generator and no-leakage audit for each deployed artifact remain open. |
| Causal HMM settings | Zhu uses symmetric .8 persistence under Android features and Viterbi decoding. | Starts .5/.5; asymmetric normal out/in .985/.980 and fast .930/.920; probability bounds .02–.98, split .5. D causal recurrence, E transition and decision parameters. |
| iOS weighted emission | No verified original numeric defaults for this joint emission. Bui's satellite features do not specify position accuracy bands. Kelishomi's motion model does not specify pressure rule. | IMU .45×clamp(warmup,.3,1); internal Mag-only .35; GPS ≤12 m uses .55×.94/.88 (speed cutoff .7 m/s), ≤25 m .35×.68, <42 m .20×.42, ≥42 m .55×(.06 with steps and speed<.5, else .14); missing ≥8 s plus steps .55×.08. Weak GPS and pressure abs Δ≥.35 hPa adds .30×.10. E values and transfer. |
| Advisory/input freshness and fallback | DeepIOD Eq. 34 reports 5 m Android decision threshold. No source sets iOS advisory age or epoch cache. | Fallback strict <5 m outdoor and >5 m indoor, equality/invalid unknown, confidence 0. B rule literal, D advice, E platform transfer. Position cache <5 s, advice ≤2 s, 10 epochs for current advice and pressure FIFO, valid pressure >100 hPa; sample clock compatibility and thresholds remain limited. Composite prerequisites keep the internal mag-only branch out of ordinary missing-accelerometer live path. |

## WP-14 · Fusion and fallback

| Setting | Original precedent | Actual and decision |
|---|---|---|
| GNSS ownership and recovery | Rehman Eqs. 4–8/19–25 use GNSS/PDR state integration, with estimate and calibration roles separate. | GNSS-first/only, 5 s staleness/health checks, 3 s recovery window, 15 s recovery cooldown, 30 s mode cooldown, confidence .95 conditional mode gate, accepted-fix reanchor and no overlap edge. D engineering eligibility; E chosen operational values where they affect measurement. No calibration copied from Rehman. |
| Timestamp and count arbitration | No original measurement threshold. | Future = capture strictly after receipt; monotone session-active count, capture ownership union and exclusion of ambiguous crossing windows. No inferred cutoff when language uses exact ordering. D consistency rule, no empirical distance implication. |

## WP-15 · Workout metrics and energy

| Setting | Original precedent | Actual and decision |
|---|---|---|
| Rate, pace and energy units | Exact units and official conventional ≈1 kcal/kg/h/MET; standard oxygen equivalent 3.5 mL/kg/min. | Rates computed from support-compatible ms, kcal MET×kg×ms/3,600,000 and rounded terminal kcal. No positive estimate with missing owned support; distinction between confirmed zero and unavailable. B exact arithmetic, D selection and availability. |
| Code→MET map and speed edges | Published direct codes in [Walking](https://pacompendium.com/walking/), [Running](https://pacompendium.com/running/) and [Cycling](https://pacompendium.com/bicycling/). Exact selected code values, labels and archive comparison in [WP-15 §3.2](../WP15_PREPARATORY_RESEARCH.md#32-complete-35-code--38-row-audit-table-official-2024-compendium-vs-dart-vs-deno). | C published MET magnitudes for their original classes. E application speed mapping, beginning at Walking 2.0 mph, Running 3.85 mph and Cycling 10 mph for positive bands after the lowest. Cycling uses 01050 through 20 mph inclusive and 01060 above 20, even without drafting or racing context. Exact current W/R/C intervals and METs below. |
| Weight, fallback and legacy | The source convention needs body mass. No source-derived default mass or gender multiplier for generic activities. | D fallback compatible with label/availability only, default profile 60 kg and legacy non-distance .95 female multiplier E for physiological inference. Old display formulas (distance×62 kcal and speed×1.35) are historical defects rather than selected W/R/C scientific methods. [WP-15 discrepancies](../WP15_PREPARATORY_RESEARCH.md#22-critical-discrepancies--defects-register-surfaced-at-pin-965f9c1--dc59883) |

## WP-16 · Validation, persistence, and numeric custody

| Setting | Original precedent | Actual and decision |
|---|---|---|
| Polyline, quantization and compatibility | Google uses scale 10⁵, signed deltas, 5-bit groups and ASCII offset +63. | B encoding form, D local precision 6 with `polyline6:` and mixed-version reader restriction. Rounding to 10⁻⁶ degree has bounded quantization only. Native route display geometry and original physical distance have different errors. |
| Raw support and worker audit | No reviewed paper establishes the application audit thresholds. Bergman and Oksanen provide related Cycling screening context; exact section and source transfer remain limited. | Gap 5 s, hard gap 90 s, high/poor/max accuracy 20/50/100 m, minimum leg .75 m; max speed W/R/C 3/7.2/20 m/s. Pace intervals W 300–1800 s/km, R 150–720, C 180–900 with distinct speed caps; Cycling 45 s/km legacy client counterpart and worker 180 differ. D processing chain and E audit calibration. |
| Worker quality score and Verified | No published/calibrated probability-of-correctness rule. | Starts at 100 (35 with no points), acceptance-loss coefficient 35, suspicious 3.5, dropped 4.5, invalid 6.5, gaps 6 and poor-fix fraction 15; clipped to 0–100 and rounded to 2 decimals. E as empirical validation, D as documented reason/label. |
| Numeric transport and identity | PostgreSQL float8 and JSONB have different serialization boundaries. No paper setting. | Worker relative comparison 5e-14 with exact zero; legacy cross-check tolerance 0.001 km + 1% of raw km; lap upper rounding guard 1e-9 km; metrics version 2, retry cap 3, insert chunk 250 raw rows; exact identity and timestamp conflict handling. D implementation/transport. Published host and staging evidence verify specific ingress and canonical pairs; no application truth claim. |

## Parameter source attachments and data exposure

The per-method rows above group related numbers to preserve their role. The model array links expose every stored fitted element at an immutable source range. The compact source snapshots below provide exact code text for range endpoints, checksum-backed coefficients and remaining measurement-affecting cutoffs, including fallback and conditional branches. Approval requires an identified source procedure and independently supported validation for E parameters. The absence of a fitted model does not imply the absence of development exposure. Thresholds and candidate choices inherited or compared on the public primary cohorts remain exposed, whether hand-set or fitted. The registered factorial and later parity run are further exposure. The 4 December public component protocols used reserved participant groups and froze their supported endpoints before scoring; these members are now exposed and do not constitute an approved integrated Z3 holdout. [Independent dataset ledger](../INDEPENDENT_EVALUATION_REPORT.md)

## Exact code values and source ranges

### Implemented speed-to-MET code table

Band limits are applied in mph after conversion from km/h using 1.609344 km/mi. The lower bound of each positive interval is the preceding cutoff. All upper bounds are exclusive except the Cycling 20 mph boundary. The missing/nonpositive selector is shown for matching the lookup, independently of whether the energy caller has enough support to produce an estimate. Code/MET mappings are C for a known source category. Positive speed-band assignment by itself is E where the published activity conditions are unobserved.

| Activity | Lookup criterion | Code | MET |
|---|---|---:|---:|
| Walking | `mph <= 0` | `17255` | 4.0 |
| Walking | `mph < 2.0` | `17151` | 2.3 |
| Walking | `mph < 2.45` | `17152` | 2.8 |
| Walking | `mph < 2.65` | `17170` | 3.0 |
| Walking | `mph < 3.45` | `17190` | 3.8 |
| Walking | `mph < 3.95` | `17200` | 4.8 |
| Walking | `mph < 4.45` | `17220` | 5.5 |
| Walking | `mph < 4.95` | `17230` | 7.0 |
| Walking | `remaining upper interval` | `17231` | 8.5 |
| Running | `mph ≤ 0 or unavailable` | `12145` | 10.5 |
| Running | `mph < (3.7 + 4.0) / 2` | `12026` | 3.3 |
| Running | `mph < 4.25` | `12028` | 6.5 |
| Running | `mph < 4.9` | `12029` | 7.8 |
| Running | `mph < 5.35` | `12030` | 8.5 |
| Running | `mph < 5.9` | `12045` | 9.0 |
| Running | `mph < 6.5` | `12050` | 9.3 |
| Running | `mph < 6.85` | `12060` | 10.5 |
| Running | `mph < 7.25` | `12070` | 11.0 |
| Running | `mph < 7.75` | `12080` | 11.8 |
| Running | `mph < 8.3` | `12090` | 12.0 |
| Running | `mph < 8.8` | `12100` | 12.5 |
| Running | `mph < 9.15` | `12110` | 13.0 |
| Running | `mph < 9.8` | `12115` | 14.8 |
| Running | `mph < 10.5` | `12120` | 14.8 |
| Running | `mph < 11.5` | `12130` | 16.8 |
| Running | `mph < 12.5` | `12132` | 18.5 |
| Running | `mph < 13.5` | `12134` | 19.8 |
| Running | `remaining upper interval` | `12135` | 23.0 |
| Cycling | `mph <= 0` | `01014` | 7.0 |
| Cycling | `mph < 10.0` | `01010` | 4.0 |
| Cycling | `mph < 12.0` | `01020` | 6.8 |
| Cycling | `mph < 14.0` | `01030` | 8.0 |
| Cycling | `mph < 16.0` | `01040` | 10.0 |
| Cycling | `mph <= 20.0` | `01050` | 12.0 |
| Cycling | `remaining upper interval` | `01060` | 16.8 |

### Pinned implementation ranges

These source ranges include the conditions and defaults that give the numerical values their meaning. For embedded vectors the link and SHA-256 identify every stored element without duplicating learned arrays. Numeric simulation constants in tests remain protocol inputs. A linked range is source evidence for the implementation, not scientific justification for a cutoff.

| Layer | Source and additional values | Classification and exposure |
|---|---|---|
| WP-01 | [Location requested settings and startup lock](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/core/services/location_tracking_service.dart#L96-L274). | D exact platform flags and lifecycle; E admission cutoffs. No fitted calibration. |
| WP-01/07/08 | [Raw request, startup/stall, delayed and fallback inputs](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/core/services/sensor/research_walking_step_sensor_adapter.dart#L45-L325). | D acquisition, E thresholds that change source/coverage. No matched native timing study. |
| WP-02 | [Complete profile constructors](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart#L39-L109). | E numeric bounds, exposed development. |
| WP-02/05 | [Actual legacy guard constants and branch-specific conditions](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/workout_tracking_engine.dart#L144-L837). | B geometric arithmetic, D custody and dependency use, E cutoffs and mode-specific rate admission. |
| WP-02 | [Streaming angle/speed and batch median](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/trajectory_preprocessing/trajectory_outlier_detector.dart#L25-L218). | E numeric gates; D batch separation. |
| WP-03 | [NIS plus numerical and empirically uncalibrated knobs](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart#L15-L282). | B Eq. 7 and dimensional quantiles; D conditioning; E threshold policy and R/Q multipliers. |
| WP-04 | [Heading initialization, Δt, Q/R, full and position-only observations](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/ekf/extended_kalman_filter.dart#L130-L448). | B Joseph and recurrence; E mobile settings; D state/coordinate plumbing. |
| WP-04 | [All Cycling Cartesian defaults including dormant IAE/IGG](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/ekf/innovation_adaptive_filter.dart#L51-L373). | B recurrence, E noise settings; D observation boundary; IAE/IGG disabled. |
| WP-04/05/12 | [Motion, display, anchor, covariance and fallback routes](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/gps_smoothing_service.dart#L135-L425). | E thresholds; D source/marker handling; historical Fixed Alpha branch is alternative. |
| WP-05/14 | [GNSS accepted-distance and stationarity lifecycle](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/presentation/screens/record/record_providers.dart#L2166-L2329). | D distance/capture ownership and standard math; E eligibility effect. |
| WP-06 | [Gap, time-grid and monotone methods](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/trajectory_reconstruction/kinematic_trajectory_reconstruction_engine.dart#L33-L409). | B limiter/hermite algebra; D display; E gap/slope decisions. |
| WP-07 | [Exact detector values and wavelet generator input roles](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/core/services/sensor/forest_oak_step_detector.dart#L11-L328). | B matched mathematical constants; D SI and finite adaptation. See method rows for scope. |
| WP-08 | [Fixed observer parameters and additional contrast](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/core/services/sensor/xu_running_step_detector.dart#L10-L186). | B shared kernel; E modifications; D timestamp/observer authority. |
| WP-09/12/14 | [Observe, bracket, clip, map and union interval support](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/presentation/screens/record/workout_motion_accounting.dart#L190-L430). | D exact support rules; E threshold efficacy. |
| WP-10 | [Cadence interval, window, units, cap and rate handling](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/core/services/cadence_calculator_service.dart#L27-L153). | D conversion; E window and cutoff calibration. |
| WP-11 | [Walking exact shipped fit and domain](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/research_walking_step_length.dart#L8-L32). | E exposed full-cohort fit; B equation form. |
| WP-11 | [Running exact shipped fit and domain](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/research_running_step_length.dart#L9-L29). | E exposed full-cohort fit; B equation form. |
| WP-11 | [Population means and valid-height fallback](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/domain/services/research_step_length_fallback.dart#L10-L46). | E exposed imputation. Cycling zero is D ownership. |
| WP-12/14 | [Observed quiet intervals and freshness](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/presentation/screens/record/record_providers.dart#L1991-L2033). | D integration, E threshold efficacy on natural motion. |
| WP-13 | [iOS emission and HMM selections](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart#L202-L347). | D recurrence and E exact emissions/transitions; physical transfer unsupported. |
| WP-13 | [iOS GNB/MLP thresholds, vectors, matrices and biases](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart#L470-L633). SHA-256 `ff207928a2f929cc210761d4f1aa7d31824fad6bfcf129284ac32bf2d47f4d17`. | E fitted artifact and independent source-process validation pending. |
| WP-13 | [Dispatch, model warmup and 5 m comparator](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/iod/domain/services/iod_composite_classifier.dart#L198-L335). | B source literal only, D dispatch, E platform threshold transfer. |
| WP-13 | [Sampling, pressure units, caches and aggregate support](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart#L54-L433). | D units and observation contract; E cutoff calibration. |
| WP-14/15 | [Advice availability and precedence](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/workout/presentation/screens/record/workout_environment_controller.dart#L28-L132). | D advisory isolation; E operating thresholds. |
| WP-15 | [Client METs, bands and separate legacy coefficients](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/lib/features/profile/domain/entities/user_profile.dart#L48-L174). | C official code values under matching class, E code selection/legacy; D units and availability. |
| WP-15 | [Deno MET mapping and conditional bands](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/backend/supabase/functions/_shared/compendium_met.ts#L1-L53). | Same scope as client. D transport parity is not physiological accuracy. |
| WP-16 | [Primary worker constants](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/backend/supabase/functions/deterministic-finalize-worker/index.ts#L125-L133). | D version/retry and E scientific audit thresholds. |
| WP-16 | [Exact reconciliation tolerances and reason gates](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/backend/supabase/functions/deterministic-finalize-worker/index.ts#L828-L1115). | D versioned evidence contract and E uncalibrated acceptance efficacy. |
| WP-16 | [Raw audit, pace/speed thresholds and quality score weights](https://github.com/DB-Ducbao113/Aetron/blob/816681faa1cad3926a9031ed4f00064889e9359e/backend/supabase/functions/deterministic-finalize-worker/index.ts#L1538-L2175). | B geometric arithmetic, D audit policy, E threshold and label calibration. |
