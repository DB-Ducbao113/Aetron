# WP-05 · Independent scientific reproduction of GPS distance

**2026-12-04 · Ready for owner review · Exact paper reproduction blocked.** The isolated benchmark scored six arms on **183 wheel-referenced Timed Walk tracks** from the later Caramaschi Dryad release. The Dart ports and independent references chose the same observations in every arm. Salvi's original 30 outdoor trials, Caramaschi's original 169-trial roster and distance-analysis implementation, and Ogris's full methods and original trials remain unavailable. Keep the existing accepted-edge approach as the engineering control and defer adoption of a 6MWT estimator.

## Stage 5 in the current app

The runtime source audit used research baseline `c3315123304c52a9be7ca7b876d47fda25de177e`, production source `067b3591c2ba913d47c8323c65f6f50d8afa42c4` and the provenance-remediation branch `09d5093`. The shared distance kernel is identical in these revisions. Existing [WP-05 accounting evidence](WP05_RESULTS_20261201.md) and the [1,752-session application replay](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md) provide context about implementation and custody. The experiments below call the distance kernel or standalone literature implementations on common inputs.

| Runtime boundary | Formula, rule and provenance |
| --- | --- |
| Live horizontal distance | For accepted points, compute `a = sin²(Δφ/2) + cos(φ₁)cos(φ₂)sin²(Δλ/2)`, `d = 2R asin(√a)`, with angles in radians and `R = 6,378,137 m`. Add the chord's spherical arc length to the GPS lane only when the edge is eligible. Height contributes no meters. The raw accepted anchor owns the distance. Geolocator 13.0.4 delegates to platform interface 4.2.8. The kernel is standard spherical mathematics. Its radius equals the WGS84 semimajor axis. [Pinned package](https://pub.dev/api/archives/geolocator_platform_interface-4.2.8.tar.gz) · [NGA WGS84](https://earth-info.nga.mil/index.php?dir=wgs84&action=wgs84) · [Tracking engine](../../lib/features/workout/domain/services/workout_tracking_engine.dart#L329) |
| Admission constants | Walking / Running / Cycling initial accuracy ceilings `18 / 16 / 20 m`, subsequent ceilings `50 / 42 / 32 m`, minimum edges `0.35 / 0.30 / 1.50 m`. Shared hard reported and implied speed ceilings are `80` and `80 × 1.2 m/s`. A bearing change above `120°` on an edge below `20 m` rejects the fix. A raw signal gap above `5 s` starts geometry again with zero credited meters. The route recovery branch uses jump thresholds `24 / 34 / 70 m`, weak accuracy `34 / 32 / 28 m`, speed `3.2 / 7 / 15 m/s` and a `0.65` jump multiplier after weak signal. These are app policies. [Implementation](../../lib/features/workout/domain/services/workout_tracking_engine.dart#L394) · [Mode thresholds](../../lib/features/workout/domain/services/workout_tracking_engine.dart#L749) |
| Stationarity and ownership | Local stationarity uses accepted-point separation with radii `2.2 / 2.6 / 3.5 m`. The research motion path uses a `0.8 m/s` condition with finite reported speed or an eligible implied speed. Crediting stationary support requires exact zero reported speed and finite positive accuracy and speed uncertainty, with a `5 s` freshness/support bound. A sparse edge after `5 s` below `0.3 m/s` may be suppressed with zero or stationary evidence. Aetron adapted the `0.3 m/s` value from Pedrelli's point-labeling protocol to conditional edge suppression. Pause/resume and recovery from a step-funded gap reseed or suppress bridge distance. [Pedrelli Supplement A.3](https://doi.org/10.3389/fpsyt.2020.584711) · [Stationary computation](../../lib/features/workout/domain/services/gps_smoothing_service.dart#L151) · [Record accumulation](../../lib/features/workout/presentation/screens/record/record_providers.dart#L2169) |
| Saved result | For Walking, Running and Cycling with recorded GPS, the finalizer converts the live accumulated meters to kilometers. Walking and Running can have separate step-lane contributions. The reconstructed display route and the worker's `6,371,000 m` spherical audit have separate outputs. The worker validates and preserves eligible client distance under its custody contract. [Finalizer](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart#L156) · [Worker custody](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L875) · [Audit radius](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L2154) |

There is no single source paper for Aetron's accepted-edge policy. Its closest published comparator here is Caramaschi's consecutive-arc baseline with a different admission policy. Salvi selects a subset of fixes using time, accuracy, a speed screen and available steps. Aetron's live thresholds, recovery, stationary decisions and saved-distance ownership are application-specific. The separate [parameter provenance audit](SCIENTIFIC_PARAMETER_PROVENANCE_AUDIT.md#wp-05--gps-distance) records the surrounding preprocessing, speed display and legacy audit policies.

## Salvi et al. (2020) · Outdoor tests

The original protocol ran 30 outdoor tests across eight phones with concurrent trundle-wheel distance. The paper varied walking speed, curvature and hand motion and selected its 5 s interval by sweeping 0–20 s on its available trials (Fig. 4). Table 4 reports estimate-minus-wheel errors and Fig. 8 shows Bland–Altman agreement. The 49 indoor tests in Tables 1–2 use a different turn and step algorithm. [Original paper](https://mhealth.jmir.org/2020/1/e13756/) · [Multimedia Appendix 2](https://www.jmir.org/api/download?alt_name=mhealth_v8i1e13756_app2.txt&filename=95e51c694b5ad045251fc36c6014e086.txt)

The executed appendix uses a 6,371 km sphere and `2 atan2(√a, √(1−a))` for the angle. Its signal check requires nonzero altitude and accuracy ≤15 m. The paper specifies a two-minute flag, and the appendix leaves that timing to the caller. The selector revisits the latest 1.25 s after at least 5 s since the last selected fix. It scans newest first, accepts a fix below 5 m accuracy immediately, and otherwise keeps the best accuracy below its initial 10,000 m sentinel among candidates passing the strict 2 m/s rule. The speed denominator uses current callback time minus the last selected timestamp. The code excludes unchanged nonzero step reports at selection, suppresses live preview distance for unchanged steps including zero, and returns zero terminal distance if the last report is zero. Start falls back to the latest fix when selection fails. Stop uses up to 10 s and falls back to the latest fix, with a timestamp check against double-counting. Those branches are preserved, including the less-than-5 m shortcut around the speed screen. The Dart port consumes the same GNSS rows and observed step values as the appendix.

| Table 4 metric | Original paper (30) | Aetron on later data (183) | Exact reproduction Δ | Status |
| --- | ---: | ---: | ---: | --- |
| Mean signed difference, m | −0.80 | −30.13 | N/A | Partial replay |
| Median signed difference, m | −0.63 | −6.90 | N/A | Partial replay |
| SD of signed difference, m | 18.56 | 69.32 | N/A | Partial replay |
| Mean absolute difference, m | 13.39 | 42.68 | N/A | Partial replay |
| SD of absolute difference, m | 12.65 | 62.34 | N/A | Partial replay |
| Minimum absolute difference, m | 0.00 | 0.10 | N/A | Partial replay |
| Maximum absolute difference, m | 47.27 | 380.06 | N/A | Partial replay |
| Pearson correlation | 0.99 | 0.880 | N/A | Partial replay |

The later-data window, course mix and step-delivery proxy differ. The GNSS-only sensitivity scored **42.63 m MAE** and **−27.66 m bias** on the same 183 inputs. Using observed steps changed the terminal result on 111 tracks, by up to 80.65 m. The stop call changed 62 live outputs, by up to 10.98 m. On the largest absolute-error track, the last GNSS fix was at 177.269 s of a 371.535 s recording. The appendix estimated 160.94 m and the released app recorded 160.94 m against 541 m of wheel distance. Missing GNSS near the end explains why this input cannot support a complete terminal estimate. Across all tracks, archived-versus-replayed app distance differences had a median absolute gap of 1.39 m and a maximum of 269.64 m. Archived start offsets differed on 24 tracks. The archived app outputs represent different runtime delivery and version evidence, so the exact cause of every archived-app discrepancy remains unresolved. [Session outputs](wp05_scientific_reproduction/sessions.csv) · [Meter chart PNG](wp05_scientific_reproduction/salvi_table4_m.png) · [Meter chart SVG](wp05_scientific_reproduction/salvi_table4_m.svg) · [Correlation PNG](wp05_scientific_reproduction/salvi_table4_correlation.png) · [Correlation SVG](wp05_scientific_reproduction/salvi_table4_correlation.svg)

## Caramaschi et al. (2024) · Outdoor walking

The original study used Timed Walk 0.3.2 with a handheld phone, trundle wheel and approximately 1 Hz GNSS. Oxford provided 107 six-minute records from 10 volunteers, and Malmö supplied 62 records of 3–6 minutes from four researchers. The original course labels distinguish conventional and unconventional instructions. Malmö included regular, stop and go, back and forth, and four circular conditions. Dryad v6 has **203 tracks from 19 volunteers**, including **106 UK** and **97 Sweden**. Its later Timed Walk subset is **106 UK + 77 Sweden**. It identifies curvature categories but lacks paper trial linkage, experimental path names and the original conventional/unconventional labels. The related DOI confirms the relationship. The archived dataset is CC0. The paper's Data Availability Statement indicates restrictions on its study data. [Original article](https://doi.org/10.3390/s24082632) · [Oxford PDF and Appendix A](https://ora.ox.ac.uk/objects/uuid:1e8f6e4c-befa-432c-9b41-e147d9795530/files/rmp48sf02h) · [Dryad release](https://doi.org/10.5061/dryad.n2z34tn5q) · [DataCite record](https://api.datacite.org/dois/10.5061/dryad.n2z34tn5q)

We ran consecutive arcs with and without the paper's preprocessing and ran QSS with and without the preprocessing. The published rules remove fixes with missing altitude, accuracy >25 m, nonpositive pair time or implied speed >5 m/s. When available, an interval mean gravity-free acceleration below 0.5 m/s² or unchanged device steps also excludes the fix. Both executed methods retain irregular timestamps for the relevant protocol, as specified in Fig. 8. The [frozen protocol](WP05_SCIENTIFIC_REPRODUCTION_PROTOCOL.md) records how this benchmark aligns optional sensor observations, treats invalid and missing values and chooses the distance radius where the paper lacks an executable definition. It also records use of sample SD as a declared convention. The later public dataset analysis uses population SD and rounded per-track percentages for its own summaries. Table 2 and Table A1 comparisons below show **MAE / SD of absolute error / maximum absolute error / signed limits of agreement** in that order.

### Table 2 · Preprocessed data

| Original condition and method | Original paper | Aetron on later data | Exact reproduction Δ | Status |
| --- | --- | --- | --- | --- |
| Oxford Tests, Baseline (107 → 106), m | 36.50 / 58.64 / 396.86 / [−106.95, 150.20] | 34.07 / 47.64 / 359.17 / [−125.15, 98.99] | N/A | Partial replay |
| Oxford Tests, QSS (107 → 106), m | 51.06 / 81.65 / 413.27 / [−116.16, 211.65] | 46.80 / 74.18 / 380.06 / [−193.07, 112.53] | N/A | Partial replay |
| All Tests, Baseline (169 → 183), % | 9.12 / 12.28 / 78.57 / [−23.96, 33.21] | 8.40 / 11.22 / 75.96 / [−29.58, 24.54] | N/A | Partial replay |
| All Tests, QSS (169 → 183), % | 11.77 / 15.48 / 79.93 / [−22.68, 42.68] | 10.49 / 14.57 / 79.93 / [−39.51, 24.03] | N/A | Partial replay |

[Oxford meters PNG](wp05_scientific_reproduction/caramaschi_table2_uk_m.png) · [Oxford meters SVG](wp05_scientific_reproduction/caramaschi_table2_uk_m.svg) · [All Tests percent PNG](wp05_scientific_reproduction/caramaschi_table2_all_pct.png) · [All Tests percent SVG](wp05_scientific_reproduction/caramaschi_table2_all_pct.svg)

### Table A1 · Without preprocessing

| Original condition and method | Original paper | Aetron on later data | Exact reproduction Δ | Status |
| --- | --- | --- | --- | --- |
| Oxford Tests, Baseline (107 → 106), m | 152.48 / 764.22 / 6293.09 / [−1621.68, 1402.87] | 94.64 / 482.92 / 4923.79 / [−907.31, 1011.20] | N/A | Partial replay |
| Oxford Tests, QSS (107 → 106), m | 49.11 / 81.24 / 407.72 / [−128.71, 208.75] | 45.98 / 73.68 / 380.06 / [−191.16, 113.87] | N/A | Partial replay |
| All Tests, Baseline (169 → 183), % | 26.65 / 143.83 / 1719.57 / [−301.21, 268.63] | 20.82 / 127.55 / 1721.61 / [−240.89, 263.75] | N/A | Partial replay |
| All Tests, QSS (169 → 183), % | 11.32 / 14.98 / 77.35 / [−26.79, 41.20] | 10.60 / 14.36 / 79.11 / [−39.15, 25.69] | N/A | Partial replay |

[Oxford meters PNG](wp05_scientific_reproduction/caramaschi_tablea1_uk_m.png) · [Oxford meters SVG](wp05_scientific_reproduction/caramaschi_tablea1_uk_m.svg) · [All Tests percent PNG](wp05_scientific_reproduction/caramaschi_tablea1_all_pct.png) · [All Tests percent SVG](wp05_scientific_reproduction/caramaschi_tablea1_all_pct.svg)

On the 183 matched later tracks, baseline MAPE decreased from **20.82% to 8.40%** with available-sensor preprocessing. The GNSS-only filter yielded **9.53%**. With the Fig. 7 cap of 100% applied to each trial, the four later-data before → after values were **11.75% → 8.40%** for Baseline and **10.60% → 10.49%** for QSS. The original Fig. 7 has graphic bars without printed numeric labels. Fig. 8 requires original Malmö path labels. No bars were digitized or relabeled. Step estimates were available for 47,121 of 47,399 active fixes. Acceleration was available for 42,637 fixes across 131 of 183 tracks. The available-sensor baseline changed the result on 152 tracks compared with its GNSS-only sensitivity. On the largest unfiltered absolute-error track, the raw consecutive sum was **5,209.79 m** against **286 m** on the wheel. Two individual edges contributed about 2.4 km each over 0.786 s and 2.392 s. This explains the sensitivity of uncapped error to a few large jumps. [Aggregate results](wp05_scientific_reproduction/summary.json) · [Paper comparison values](wp05_scientific_reproduction/paper_comparisons.csv)

### Unavailable original rows and estimators

| Original experiment | Published result or condition | Aetron exact result / Δ | Blocker |
| --- | --- | --- | --- |
| Table 2 and Table A1, original strata | Conventional Oxford n=55, Unconventional Oxford n=52, Conventional All n=77, Unconventional All n=92 | N/A / N/A | Trial-level labels and exact mapping unavailable |
| Fig. 8, Malmö shapes | Error distributions for regular, stop and go, back and forth and four circular paths, capped at 80% | N/A / N/A | Original shape membership and per-trial outputs unavailable |
| Table 2, Alpha-beta | MAE 39.04 m Oxford and 9.62% pooled | N/A / N/A | Eqs. 1–7 give motion equations, initial position and zero velocity, with 1 s sampling and a stated constant variance of 3. The prose assigns the phone interval to inconsistent variance roles. The distance code, unit conversions and resampling details needed to resolve this are unavailable. |
| Table 2, Kalman 1D | MAE 33.60 m Oxford and 8.94% pooled | N/A / N/A | Independent position/velocity states, 1 Hz, process position SD 6 m, speed SD 2 m/s and squared phone radius for measurement covariance are published. The executable state initialization, coordinate conversion and resampling are unavailable. |
| Table 2, Kalman 2D | MAE 36.09 m Oxford and 9.64% pooled | N/A / N/A | Joint position, velocity and acceleration state with squared phone accuracy for observations. Complete transition, control, covariance and initialization choices are unavailable. |
| Table 2, Kalman smoothing | MAE 43.50 m Oxford and 10.35% pooled | N/A / N/A | 1 Hz, missing-value padding, first-position initialization and Eq. 9 observation covariance are described. Backward smoothing, exact padding and the author comparison inputs could not be reconstructed faithfully. |
| Tables 3–5 and Appendix A2 | Quality classification | N/A / N/A | Separate prediction endpoint, outside Stage 5. |

The official `6mwt_quality` repository at `386e6c0` contains two classifier scripts. Both reference local analysis modules outside the checkout. The dataset companion at `e848859` loads the release and scores archived `distanceByApp` values. Neither supplies the original Table 2 distance pipeline. [Official classifiers](https://github.com/SaraCaramaschi/6mwt_quality/tree/386e6c042a84458327f33e0fef8c81603e051294) · [Dataset companion](https://github.com/SaraCaramaschi/walking_dataset_for_6MWT/tree/e8488599efe2b28eb907943ef786ce271c05cef9)

## Ogris et al. (2022) · GNSS filter selection

The publisher and TU Graz records establish the source and the abstract's metrics. Requests to the publisher PDF and XML endpoints returned empty HTTP 202 responses. TU Graz offers the bibliographic entry and DOI. The accessible author conference abstract also gives aggregate outcomes. No verified original table/figure identifier, filter coefficients, tested configurations, pre-processing recipe, trial-level truth or executable implementation was available. A separate Caramaschi discussion refers to 23 of 24 tests under 5%. That count is secondary evidence and was excluded from the original-value comparison. [Publisher](https://doi.org/10.1515/cdbme-2022-1057) · [TU Graz record](https://tugraz.elsevierpure.com/en/publications/22489a10-0cf4-4dcc-9e57-7362f83c42f7) · [Author conference abstract, p. 144](https://www.sci.utah.edu/~wolters/PaperWolters/2022/10.1515_bmt-2022-2001.pdf#page=144)

| Abstract metric, outdoor walk filtering | Original paper | Aetron reproduction | Difference | Status |
| --- | ---: | ---: | ---: | --- |
| Average relative error, original → improved | 4.5% → 2.0% | N/A | N/A | Blocked |
| Relative reduction in tests above the authors' 5% threshold | 90% | N/A | N/A | Blocked |

## Numerical verification and implementation parity

All **eight** analytic spherical cases passed the conditioned floating-point check. The largest residual outside the near-antipode case was **5.98 × 10⁻⁹ m**. The near-antipode residual was **0.1113 m** due to inverse-sine sensitivity when the haversine term rounds to 1. The ellipsoidal inverse and spherical result differ by **568.42 m** on the one-degree meridian case. That is Earth-model sensitivity. These eight cases do not establish global numerical robustness or the accuracy of recorded workout distance. [Spherical cases and independent WGS84 outputs](wp05_scientific_reproduction/summary.json)

| Arm | Reference | Match | Max terminal distance difference, m |
| --- | --- | ---: | ---: |
| Salvi, observed steps | Published JS Appendix 2 | 183/183 | 2.27 × 10⁻¹³ |
| Salvi, GNSS only | Published JS Appendix 2 | 183/183 | 1.14 × 10⁻¹³ |
| Caramaschi filtered QSS | Published JS selector on the reconstructed preprocessing | 183/183 | 1.14 × 10⁻¹³ |
| Caramaschi baseline, available sensors | Independent Python reconstruction and GeographicLib sphere | 183/183 | 1.41 × 10⁻⁸ |
| Caramaschi baseline, GNSS sensitivity | Same Python reference, GNSS rules only | 183/183 | 1.49 × 10⁻⁸ |
| Caramaschi baseline, unfiltered | Independent Python consecutive arcs and GeographicLib sphere | 183/183 | 1.81 × 10⁻⁸ |

## Activity applicability

| Scientific method | Walking | Running | Cycling | Supporting evidence | Limitations |
| --- | --- | --- | --- | --- | --- |
| Spherical geodesic / WGS84 inverse | Geometry | Geometry | Geometry | Same mathematical problem on accepted horizontal coordinates | Route admission, motion and GNSS error determine empirical distance accuracy |
| Current accepted-edge policy | Existing engineering control | Existing engineering control | Existing engineering control | Prior TU Wien Walking/Cycling and PedROAM replay; shared algorithm with mode-specific thresholds | Residual stationary meters and Running distance truth remain open |
| Salvi GNSS QSS | Outdoor 6MWT | Unverified | Unverified | Published wheel tests and later-data code parity | Step and speed heuristics describe a short handheld walk. Turns, gaps and callback coverage can change estimates. |
| Caramaschi Baseline and QSS | Outdoor 6MWT research comparators | Unverified | Unverified | Published wheel cohorts and later-data replays | Walking-specific gates, partly available sensors and unreconciled sample membership |
| Caramaschi Kalman variants and Ogris filters | Published Walking studies | Unverified | Unverified | The papers specify Walking evaluation | Missing executable protocol and matched original inputs |

The Running search prioritized phone GNSS streams with independent time-aligned distance truth. SHL supplies activity labels and phone fixes. OxIOD supplies Vicon and phone IMU. Magsi–Díez includes co-located phone and u-blox reference in its paper and makes original data available by request. The public TU Wien descriptions located during this run do not identify a benchmark-ready labeled Running cohort. Cycling's historical RTK comparison supports its own domain and says nothing about 6MWT transfer. [Running benchmark evidence](INTEGRATED_RUNNING_BENCHMARK_20261203.md) · [Magsi–Díez](https://doi.org/10.3390/s26020431) · [TU Wien archive](https://researchdata.tuwien.at/records/y6gxm-6mg51)

## Selection assessment

| Method | Original source verified | Original data available | Reproduction result | Activity applicability | Selection status |
| --- | --- | --- | --- | --- | --- |
| Client spherical arithmetic | Yes, pinned Geolocator and mathematical reference | Analytic inputs | 8/8 cases within roundoff bounds | W/R/C geometry | KEEP as current engineering primitive |
| Aetron accepted-edge distance | Yes, Aetron implementation and policy provenance | N/A, original Aetron design | Runtime audit and prior engineering evidence | W/R/C control | KEEP as control, efficacy review remains open |
| Salvi QSS | Yes, paper and Appendix 2 | No verified 30-trial bundle | Appendix/Dart parity and later-data replay; original experiment blocked | Short outdoor Walking | DEFER as production estimator; retain as Walking comparator |
| Caramaschi Baseline and QSS | Yes, article; QSS cites Salvi | Related later release; exact roster unavailable | Partial same-method replay and numerical parity | Short outdoor Walking | DEFER adoption |
| Caramaschi Alpha-beta, Kalman 1D/2D and smoother | Yes, paper descriptions | Exact inputs and executable conventions unavailable | Blocked | Walking evaluation only | DEFER |
| Ogris filters | Abstract and citation verified | Unavailable | Blocked on methods and inputs | Outdoor 6MWT only | BLOCKED |

The later-data results show why the sample selection and input contract matter. A filter can reduce spike error while missing distance during signal loss or undercounting tight turns. A lower aggregate error on this release cannot establish the result on another cohort or authorize a production change. G05 original reproduction remains **BLOCKED** with explicit dispositions. The run supplies implementation parity and numerical evidence for review. Protected G06, actual-device G08 and the existing owner release approvals remain pending under the [Master Research Plan](MASTER_RESEARCH_PLAN.md#12-work-package-acceptance-and-supervision).

## Reproduce and inspect

[Frozen protocol](WP05_SCIENTIFIC_REPRODUCTION_PROTOCOL.md) · [Source receipts, commands and verification](wp05_scientific_reproduction/README.md) · [Execution log](wp05_scientific_reproduction/execution.log) · [Per-track CSV](wp05_scientific_reproduction/sessions.csv) · [Summary JSON](wp05_scientific_reproduction/summary.json) · [Comparison CSV](wp05_scientific_reproduction/paper_comparisons.csv)
