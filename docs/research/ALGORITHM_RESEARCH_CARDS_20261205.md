# Algorithm research cards — completion screening

Each card contains the 23 fields required by Master Plan §8. Missing published details are recorded as `not recorded`. These are source/input screens. Runtime adoption requires all mandatory criteria and the corresponding reproduction and paired evidence.

## C07-ADI-2554

| Field | Recorded evidence |
|---|---|
| Algorithm name | ADI AN-2554 peak recurrence |
| Full citation and DOI | Analog Devices, AN-2554, Step Counting Using the ADXL367; DOI not recorded. |
| Official implementation URL | https://www.analog.com/en/resources/app-notes/an-2554.html (source download referenced via product tools) |
| Source version or commit | AN-2554 web revision inspected 2026-12-04; firmware commit not recorded |
| Formula and equations | Absolute-axis sum; moving mean; paired extrema and recurrence. |
| Published parameter table | 50 Hz; filter/threshold order 4; window 17; sensitivity 0.1 g; eight candidates. |
| Input/output contract | 14-bit XYZ acceleration to cumulative count. |
| Sampling requirements | 50 Hz. |
| Sensor requirements | ADXL367 three-axis accelerometer. |
| Activity assumptions | Walking and Running. |
| Device/carry conditions | Wrist-mounted ADXL367; ±2 g. |
| Causal or offline processing | Streaming with buffered peak-confirmation delay. |
| Original datasets | Five prototype tests. |
| Ground truth | Actual step count in validation table. |
| Original benchmark protocol | Wrist prototype trial protocol. |
| Published benchmark results | 97.4% reported aggregate accuracy; 24 microseconds mean processing on prototype. |
| Implementation availability | Vendor refers to downloadable firmware; mobile artifact/version not recorded. |
| License | Firmware redistribution terms not recorded at inspected note; verification pending. |
| Existing Aetron implementation | None. |
| Known differences | Aetron smartphone/SI acceleration and carry context differ from the source wrist/ADC profile. |
| Selection criteria results | Provenance PASS; fixed published parameters PASS; causal buffered design PASS; input/carry equivalence BLOCKED; distribution terms BLOCKED; iPhone cost not measured; nuisance/recovery evidence absent. |
| Selection decision | BLOCKED for live adoption. |
| Limitations | Source-specific setup and parameter scope preclude silently changing sensitivity or window to fit ShakeUnlock. Artifact, rights and input equivalence precede paired replay. |

## C07-KHEDR-2017

| Field | Recorded evidence |
|---|---|
| Algorithm name | Adaptive IMU/magnetic step verification |
| Full citation and DOI | Khedr, M.; El-Sheimy, N. Sensors 2017, 17, 2573. DOI 10.3390/s17112573. |
| Official implementation URL | https://www.mdpi.com/1424-8220/17/11/2573 (Algorithms 1–7) |
| Source version or commit | Published 8 November 2017; executable commit not recorded. |
| Formula and equations | Acceleration norm; adaptive filtering; gyro/magnetic peak matching; step validation. |
| Published parameter table | Source pseudocode/notation; standalone complete executable parameter artifact not recorded. |
| Input/output contract | Co-timed acceleration, angular velocity and magnetic vectors to steps. |
| Sampling requirements | Exact released acquisition-rate profile not recorded in inspected material. |
| Sensor requirements | Accelerometer, gyroscope, magnetometer. |
| Activity assumptions | Walking, slow Walking, Running and mixed motion. |
| Device/carry conditions | HTC m9 and iPhone 6, multiple phone poses. |
| Causal or offline processing | Sequential peak confirmation, one-epoch delay reported. |
| Original datasets | Ten-person source experiments and six free-motion tests. |
| Ground truth | Source reference count and manual false-positive review. |
| Original benchmark protocol | Original phone-pose/activity protocol. |
| Published benchmark results | 99.6% mixed/free-motion result; source reports false-positive-adjusted results. |
| Implementation availability | Paper pseudocode available; pinned author executable/data release not established. |
| License | Paper CC BY 4.0; executable license not recorded. |
| Existing Aetron implementation | None. |
| Known differences | Aetron nuisance roster is acceleration-only; current advisory buffers lack a compatible co-timed vector pipeline. |
| Selection criteria results | Provenance PASS; declared causal method PASS; full release/artifact parity BLOCKED; required live/input channels BLOCKED; performance on eligible nuisance/slow-walk/recovery pairs unknown. |
| Selection decision | BLOCKED. |
| Limitations | Published results do not determine present G08 nuisance performance. The source adaptive procedure would require faithful reproduction before any runtime decision. |

## C07-APPLE-NATIVE

| Field | Recorded evidence |
|---|---|
| Algorithm name | Apple native pedometer Walking authority |
| Full citation and DOI | Apple Core Motion CMPedometer official platform specification; DOI not recorded. |
| Official implementation URL | https://developer.apple.com/documentation/coremotion/cmpedometer.md |
| Source version or commit | SDK API; algorithm/weights and tested iOS build not recorded. |
| Formula and equations | System-generated cumulative counts; rebase/difference under platform contract. |
| Published parameter table | Internal detector coefficients/weights not recorded. |
| Input/output contract | Authorized platform updates/history to count and optional distance/cadence. |
| Sampling requirements | OS-managed reporting; no app-selected detector sampling rate. |
| Sensor requirements | Compatible Apple motion hardware; permission and availability. |
| Activity assumptions | Live Walking data. |
| Device/carry conditions | Supported Apple devices; carry-specific nuisance validity requires measurement. |
| Causal or offline processing | Live asynchronous OS publication. |
| Original datasets | not recorded |
| Ground truth | not recorded |
| Original benchmark protocol | not recorded |
| Published benchmark results | not recorded |
| Implementation availability | Platform SDK API available. |
| License | Apple SDK/platform terms; no redistributed detector model. |
| Existing Aetron implementation | NativeStepSensorAdapter and Walking OS fallback already present. |
| Known differences | Offline acceleration archives cannot be injected into Apple system step inference. |
| Selection criteria results | Official contract PASS; existing platform integration PASS; physical nuisance/slow-walk/recovery efficacy DEVICE_EVIDENCE; offline native count coverage absent in acceleration-only cohorts. |
| Selection decision | DEVICE_EVIDENCE; retain current interim authority pending matched device comparison. |
| Limitations | Selecting native-only Walking would remove offline step output on accelerometer-only datasets. Compare genuine steps, false steps, timing, pause/stop and coverage on the same physical input. |

## C07-ANDROID-NATIVE

| Field | Recorded evidence |
|---|---|
| Algorithm name | Android native TYPE_STEP_COUNTER Walking authority |
| Full citation and DOI | Android Sensor TYPE_STEP_COUNTER official platform specification; DOI not recorded. |
| Official implementation URL | https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER |
| Source version or commit | API level 19 contract; OEM detector version not recorded. |
| Formula and equations | Cumulative integer-valued float count since activation/reboot; event time is latest counted step. |
| Published parameter table | Detector coefficients/weights not recorded. |
| Input/output contract | Registered sensor reports cumulative steps and timestamp. |
| Sampling requirements | Hardware/OS-managed batching. |
| Sensor requirements | Available step-counter hardware plus ACTIVITY_RECOGNITION permission. |
| Activity assumptions | Fitness step counting. |
| Device/carry conditions | Android device/OEM-specific behavior. |
| Causal or offline processing | Asynchronous on-change reports. |
| Original datasets | not recorded |
| Ground truth | not recorded |
| Original benchmark protocol | not recorded |
| Published benchmark results | not recorded |
| Implementation availability | Android SDK sensor API available. |
| License | Android platform terms; no app-bundled inference model. |
| Existing Aetron implementation | Native platform adapter and Walking OS fallback already present. |
| Known differences | Replay IMU cannot reproduce vendor hardware step inference; Android supplies no native distance field here. |
| Selection criteria results | Contract PASS; existing host adapter PASS; phone/OEM nuisance and batch support DEVICE_EVIDENCE; primary iPhone physical scope does not validate Android. |
| Selection decision | DEVICE_EVIDENCE; current fallback contract retained. |
| Limitations | Hardware, resets, aggregation and background registration require observed device timelines. Native-only selection needs explicit coverage trade-off evidence. |

## C02-OUTLIER

| Field | Recorded evidence |
|---|---|
| Algorithm name | MovingPandas OutlierCleaner |
| Full citation and DOI | Anita Graser. MovingPandas: Efficient Structures for Movement Data in Python. GI_Forum. DOI 10.1553/giscience2019_01_s54. |
| Official implementation URL | https://github.com/movingpandas/movingpandas/blob/cd2ecb87f269ebcdeb392ef4af6948dc8e224b38/movingpandas/trajectory_cleaner.py |
| Source version or commit | v0.23.0, cd2ecb87f269ebcdeb392ef4af6948dc8e224b38 |
| Formula and equations | Successive accepted-edge speed against whole-trace quantile limit. |
| Published parameter table | Default maximum speed = 3 × Q.95. |
| Input/output contract | Timestamped trajectory plus required speed/coordinate column to retained records. |
| Sampling requirements | Full registered trajectory support. |
| Sensor requirements | Timestamped GNSS. |
| Activity assumptions | Generic trajectory cleaning. |
| Device/carry conditions | No iPhone carry validation in the source library contract. |
| Causal or offline processing | Offline whole-trace quantiles. |
| Original datasets | Source tests; existing TU Wien W/C assessment is development evidence. |
| Ground truth | Source unit vectors; matched RTK in Aetron screen. |
| Original benchmark protocol | Library contract tests, separate empirical development screen. |
| Published benchmark results | Original workout accuracy benchmark not recorded. |
| Implementation availability | Pinned author code and existing independent replay. |
| License | BSD-3-Clause. |
| Existing Aetron implementation | test/helpers/benchmark/movingpandas_component_replay.py comparator. |
| Known differences | Source batch support differs from live admission; current five-point coordinate median differs from both cleaners. |
| Selection criteria results | Code/parameter fidelity PASS in existing receipt; live causality FAIL; batch adoption benefit not established. |
| Selection decision | REJECTED for live admission; EVIDENCE_GAP for replacing batch median. |
| Limitations | Retains all matched phase fixes in prior W/C screen; no matched error gain. Retain admission findings 02.01/.02/.04 and batch 02.06 separately. |

## C02-IQR

| Field | Recorded evidence |
|---|---|
| Algorithm name | MovingPandas IqrCleaner |
| Full citation and DOI | Anita Graser. MovingPandas: Efficient Structures for Movement Data in Python. GI_Forum. DOI 10.1553/giscience2019_01_s54. |
| Official implementation URL | https://github.com/movingpandas/movingpandas/blob/cd2ecb87f269ebcdeb392ef4af6948dc8e224b38/movingpandas/trajectory_cleaner.py |
| Source version or commit | v0.23.0, cd2ecb87f269ebcdeb392ef4af6948dc8e224b38 |
| Formula and equations | Column quartiles with IQR fences. |
| Published parameter table | Source example alpha=3; native-speed column. |
| Input/output contract | Timestamped trajectory plus required speed/coordinate column to retained records. |
| Sampling requirements | Full registered trajectory support. |
| Sensor requirements | Timestamped GNSS. |
| Activity assumptions | Generic trajectory cleaning. |
| Device/carry conditions | No iPhone carry validation in the source library contract. |
| Causal or offline processing | Offline whole-trace quantiles. |
| Original datasets | Source tests; existing TU Wien W/C assessment is development evidence. |
| Ground truth | Source unit vectors; matched RTK in Aetron screen. |
| Original benchmark protocol | Library contract tests, separate empirical development screen. |
| Published benchmark results | Original workout accuracy benchmark not recorded. |
| Implementation availability | Pinned author code and existing independent replay. |
| License | BSD-3-Clause. |
| Existing Aetron implementation | test/helpers/benchmark/movingpandas_component_replay.py comparator. |
| Known differences | Source batch support differs from live admission; current five-point coordinate median differs from both cleaners. |
| Selection criteria results | Code/parameter fidelity PASS in existing receipt; live causality FAIL; batch adoption benefit not established. |
| Selection decision | REJECTED for live admission; EVIDENCE_GAP for replacing batch median. |
| Limitations | Prior W/C screen removed lower-error matched fixes and worsened retained RMSE. Retain admission findings 02.01/.02/.04 and batch 02.06 separately. |

## C02-TRDM

| Field | Recorded evidence |
|---|---|
| Algorithm name | Trend-residual dual modelling |
| Full citation and DOI | Xiaojian Chen; Tingting Cui; Jianhong Fu; Jianwei Peng; Jie Shan. Trend-Residual Dual Modeling for Detection of Outliers in Low-Cost GPS Trajectories. Sensors. DOI 10.3390/s16122036. |
| Official implementation URL | https://www.mdpi.com/1424-8220/16/12/2036 |
| Source version or commit | Sensors 2016, 16, 2036; executable commit not recorded. |
| Formula and equations | Spline trend plus residual time-series outlier scoring; source adaptive smoothing procedure. |
| Published parameter table | Paper critical-score setting and adaptive procedure; at least 100 points recommended per segment. |
| Input/output contract | Complete coordinate/time segment to retained trajectory. |
| Sampling requirements | Segment-level support. |
| Sensor requirements | GNSS coordinates/time. |
| Activity assumptions | Vehicle/pedestrian source experiments. |
| Device/carry conditions | Low-cost receiver trajectories. |
| Causal or offline processing | Offline iterative modelling. |
| Original datasets | Source real trajectories and ten RTK simulation tracks. |
| Ground truth | Reference trajectories and synthetic outlier membership. |
| Original benchmark protocol | Source outlier simulation protocol. |
| Published benchmark results | Source reports outlier-comparison gains; Aetron reproduction not recorded. |
| Implementation availability | Paper method; pinned executable/data package not established. |
| License | Paper CC BY; code terms not recorded. |
| Existing Aetron implementation | Screen only. |
| Known differences | Causal prefix/window substitution would alter method; original noise/model protocol unverified. |
| Selection criteria results | Provenance PASS; live causality FAIL; original executable/data equivalence BLOCKED; batch selection evidence open. |
| Selection decision | REJECTED for live; BLOCKED for batch adoption. |
| Limitations | Author-prescribed parameter selection differs from independent tuning. Aetron has no reproduced equivalent parameter-selection pipeline. |

## C02-STOPFINDER

| Field | Recorded evidence |
|---|---|
| Algorithm name | McCool stopFinderFast |
| Full citation and DOI | Danielle McCool, stopdetection 0.1.3, Stop Detection in Timestamped Trajectory Data using Spatiotemporal Clustering. DOI not recorded. |
| Official implementation URL | https://github.com/daniellemccool/stopdetection/blob/09dfab37d3491bb6eca51df86e0de809341ef46d/src/stopFinder.cpp |
| Source version or commit | 09dfab37d3491bb6eca51df86e0de809341ef46d |
| Formula and equations | Spatiotemporal dwell clustering. |
| Published parameter table | Existing source example 200 m / 200 s. |
| Input/output contract | Timestamped positions to dwell/move labels. |
| Sampling requirements | Dwell support over a trajectory. |
| Sensor requirements | GNSS. |
| Activity assumptions | Daily mobility/place stays. |
| Device/carry conditions | Source trajectory context. |
| Causal or offline processing | Offline dwell confirmation. |
| Original datasets | Author unit vectors; Aetron Hervanta development screen. |
| Ground truth | Author expected labels; static/dynamic source conditions. |
| Original benchmark protocol | Four source tests on 27 fixes. |
| Published benchmark results | Original workout short-stop benchmark not recorded. |
| Implementation availability | Source C++/R and independent comparator. |
| License | GPL >=3. |
| Existing Aetron implementation | test/helpers/benchmark/stopfinder_reference_replay.py. |
| Known differences | Workout short stops differ from source dwell scale. |
| Selection criteria results | Core parity PASS; activity/latency applicability FAIL for early workout stops. |
| Selection decision | REJECTED for causal short-stop; EVIDENCE_GAP for batch stay replacement. |
| Limitations | Prior full static traces were STOP, first 60 s were not; dynamic tracks also produced many STOP labels. Preserve 02.07 and 12.01 separately. |

## C12-STAGA

| Field | Recorded evidence |
|---|---|
| Algorithm name | Spang Stop & Go classifier |
| Full citation and DOI | Spang, R. P.; Pieper, K.; Oesterle, B.; Brauer, M.; Haeger, C.; Mümken, S.; Gellert, P.; Voigt-Antons, J.-N. Making Sense of the Noise: Integrating Multiple Analyses for Stop and Trip Classification. ISPRS Archives 2022, 435–441. DOI 10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022. |
| Official implementation URL | https://github.com/RGreinacher/Stop-Go-Classifier |
| Source version or commit | 8cb9b70 source pin from existing replay. |
| Formula and equations | Multiple geometrical-noise classification analyses with optional motion score. |
| Published parameter table | Fixed published/source configuration; existing screen includes 63 s minimum-stop support. |
| Input/output contract | GPS records and optional motion to STOP/TRIP intervals. |
| Sampling requirements | Registered daily-mobility timeline. |
| Sensor requirements | GNSS; optional acceleration. |
| Activity assumptions | Everyday transport/stays. |
| Device/carry conditions | Source mobility cohort. |
| Causal or offline processing | Future-context batch analysis. |
| Original datasets | STAGA. |
| Ground truth | Source diaries/annotations. |
| Original benchmark protocol | Original paper and prior scoped replay use distinct label/membership support. |
| Published benchmark results | 97.10% paper F1; 97.399% prior scoped Aetron author replay. |
| Implementation availability | Released author code. |
| License | BSD-3-Clause. |
| Existing Aetron implementation | test/helpers/benchmark/staga_author_replay.py. |
| Known differences | Prior run omitted motion score and differs in diary/cohort support. |
| Selection criteria results | Source executable available; scoped parity retained; short-stop causality/latency FAIL. |
| Selection decision | BLOCKED for workout stillness adoption. |
| Limitations | Prior Hervanta 60 s screen failed whole-interval STOP. Source-label F1 does not establish exercise stop/resume delay. |

## C05-SALVI

| Field | Recorded evidence |
|---|---|
| Algorithm name | Salvi 6-minute-walk GNSS distance |
| Full citation and DOI | Dario Salvi; Emma Poffley; Elizabeth Orchard; Lionel Tarassenko. The Mobile-Based 6-Minute Walk Test: Usability Study and Algorithm Development and Validation. JMIR mHealth and uHealth. DOI 10.2196/13756. |
| Official implementation URL | https://github.com/dariosalvi78/TimedWalkApp |
| Source version or commit | Source/reproduction pins recorded in WP05_SCIENTIFIC_REPRODUCTION_REPORT.md. |
| Formula and equations | Published Appendix 2 fix selection and trajectory distance. |
| Published parameter table | Source protocol constants, with existing faithful comparator. |
| Input/output contract | Walking phone observations to terminal six-minute distance. |
| Sampling requirements | Original six-minute protocol. |
| Sensor requirements | Phone positioning streams. |
| Activity assumptions | Walking 6MWT. |
| Device/carry conditions | Original tested phone/course context. |
| Causal or offline processing | Original source method; final-distance evaluation. |
| Original datasets | Original 30 outdoor trials; later Dryad data has separate membership. |
| Ground truth | Measured course/wheel distance. |
| Original benchmark protocol | Original 6MWT validation. |
| Published benchmark results | MAE 13.39 m, bias -0.80 m; later-data result remains separately scoped. |
| Implementation availability | Author app and Aetron comparator. |
| License | App/data terms retained in WP-05 receipt; new distribution terms not recorded. |
| Existing Aetron implementation | WP-05 isolated benchmark implementation. |
| Known differences | Original trial membership unavailable; W/R/C sparse/legacy source-switch contracts differ. |
| Selection criteria results | Arithmetic/fix parity verified in prior receipt; activity transfer to R/C FAIL; original protocol reproduction BLOCKED. |
| Selection decision | EVIDENCE_GAP for 05.02/.05 runtime replacement. |
| Limitations | Haversine/Vincenty primitive parity does not decide admitted edges. Current live sparse and offline legacy edge claims need their own matched evidence. |

## C13-IODETECTOR

| Field | Recorded evidence |
|---|---|
| Algorithm name | IODetector |
| Full citation and DOI | Pengfei Zhou; Yuanqing Zheng; Zhenjiang Li; Mo Li; Guobin Shen. IODetector. Proceedings of the 10th ACM Conference on Embedded Network Sensor Systems. DOI 10.1145/2426656.2426668. |
| Official implementation URL | https://github.com/zhoupf/IODetector |
| Source version or commit | bff4853e0c715fcf49c313f1b5aff9348b6c371a inspected in prior report. |
| Formula and equations | Light/cellular/magnetic detector fusion and state transitions. |
| Published parameter table | Source sub-detector/aggregation rules; exact faithful runnable bundle not established. |
| Input/output contract | Environmental channels to indoor/semi-outdoor/outdoor. |
| Sampling requirements | Source modality-specific collection/reporting. |
| Sensor requirements | Light, cellular, magnetism and auxiliary motion/context. |
| Activity assumptions | Environment recognition. |
| Device/carry conditions | Android phone environment/carry conditions. |
| Causal or offline processing | Online detector with contextual history. |
| Original datasets | Original Android site/traces. |
| Ground truth | Source environment labels. |
| Original benchmark protocol | Source field-detection protocol. |
| Published benchmark results | Exact reproduced original result not recorded. |
| Implementation availability | Named Android repository exists; prior inspection found source-paper differences. |
| License | Executable redistribution license not recorded. |
| Existing Aetron implementation | Screen comparator only. |
| Known differences | Repository also uses GNSS SNR/count and handset rules; iOS lacks required lux/cellular input. |
| Selection criteria results | Official paper PASS; full artifact fidelity BLOCKED; iOS input compatibility FAIL. |
| Selection decision | BLOCKED for iOS light-free replacement. |
| Limitations | Missing channels cannot be filled by pressure/GNSS proxies or invented emission weights. |

## C13-DEEPIOD

| Field | Recorded evidence |
|---|---|
| Algorithm name | DeepIOD full-sensor framework |
| Full citation and DOI | Muhammad Bilal Akram Dastagir; Omer Tariq; Dongsoo Han. DeepIOD: Towards A Context-Aware Indoor–Outdoor Detection Framework Using Smartphone Sensors. Sensors. DOI 10.3390/s24165125. |
| Official implementation URL | https://www.mdpi.com/1424-8220/24/16/5125 |
| Source version or commit | Published 2024 framework; Aetron artifact pins in DEEPIOD_METHOD_REPRODUCTION_REPORT.md. |
| Formula and equations | Multiple neural sensor predictors and published weighted fusion. |
| Published parameter table | Original full-source model/input checkpoint unresolved. Aetron validation-derived AMV weights 0.345367/0.320728/0.333905 are experimental artifacts, not published source coefficients; unchanged. |
| Input/output contract | Supported IMU/light/GPS features to indoor/outdoor. |
| Sampling requirements | Source feature windows. |
| Sensor requirements | IMU, light, GPS/context. |
| Activity assumptions | Indoor/outdoor recognition. |
| Device/carry conditions | Source smartphone environments. |
| Causal or offline processing | Windowed runtime inference. |
| Original datasets | Original framework data; Cambridge CIOD is separate Aetron comparison. |
| Ground truth | Environment labels. |
| Original benchmark protocol | Original six-environment protocol. |
| Published benchmark results | Original claimed 98–99% accuracy; reproduced full-source equivalence remains open. |
| Implementation availability | Aetron neural ports/fixtures; original complete checkpoint equivalence not established. |
| License | Paper CC BY; exact original weight-distribution rights not recorded. |
| Existing Aetron implementation | DeepIOD lab arms and adapted Model C-Mobile; advisory classification. |
| Known differences | Reduced sensor/model adaptation differs from original source; iOS lux absence persists. |
| Selection criteria results | Scoped numerical port parity PASS; full source checkpoint/input parity BLOCKED; iOS light-free compatibility FAIL. |
| Selection decision | BLOCKED for replacing 13.02–13.05. |
| Limitations | Current HMM/pressure/emission weights remain interim. NOAA/USNO solar verification is a separate resolved scope. |

## B1-HAMPEL-PRACMA

| Field | Recorded evidence |
|---|---|
| Algorithm name | pracma centered scalar Hampel filter |
| Full citation and DOI | Hans W. Borchers, pracma 2.4.6. Original GNSS workout publication/DOI: not recorded. |
| Official implementation URL | https://github.com/cran/pracma/blob/cdbf2d271faf031bc28bed3389de81a9fabc3504/R/hampel.R |
| Source version or commit | cdbf2d271faf031bc28bed3389de81a9fabc3504 |
| Formula and equations | Local median, MAD × 1.4826; replace when deviation exceeds t0 × scale. |
| Published parameter table | t0 = 3; k is required, with no default. |
| Input/output contract | Scalar vector to corrected vector and outlier indices. |
| Sampling requirements | Centered 2k+1-sample window. |
| Sensor requirements | Scalar time series; geospatial embedding not specified. |
| Activity assumptions | Generic scalar signals. |
| Device/carry conditions | not recorded |
| Causal or offline processing | Centered window requires future samples. |
| Original datasets | not recorded |
| Ground truth | not recorded |
| Original benchmark protocol | not recorded |
| Published benchmark results | not recorded |
| Implementation availability | Released R function. |
| License | GPL (>= 3), package metadata; redistribution review required before bundling. |
| Existing Aetron implementation | None in runtime. |
| Known differences | A source-backed smartphone/GNSS window and coordinate/noise representation are absent. |
| Selection criteria results | Live causality FAIL; batch parameter/coordinate applicability BLOCKED; source artifact available, matched benefit unestablished. |
| Selection decision | REJECTED as live replacement; BLOCKED for batch adoption. |
| Limitations | Choosing k, scalarizing position or changing to a trailing window without a compatible source would introduce unsupported procedure choices. No experiment or runtime adoption. |

## B4-APPLE-MOTION-ACTIVITY

| Field | Recorded evidence |
|---|---|
| Algorithm name | Apple CMMotionActivity platform evidence |
| Full citation and DOI | Apple Core Motion API documentation; scientific-model DOI not published. |
| Official implementation URL | https://developer.apple.com/documentation/coremotion/cmmotionactivity |
| Source version or commit | Apple API documentation accessed 2026-12-05; OS internal model unexposed. |
| Formula and equations | Platform stationary/walking/running/cycling/automotive/unknown flags plus confidence and startDate; internal equations unpublished. |
| Published parameter table | Internal weights, windows and thresholds unpublished; no Aetron parameters selected. |
| Input/output contract | Hardware-dependent asynchronous motion changes to overlapping flags; all-false does not imply stationary. |
| Sampling requirements | Change-driven best-effort delivery; no periodic rate guarantee; suspended apps receive last update on resume, history uses separate query. |
| Sensor requirements | Compatible Core Motion activity hardware, permission and native callback bridge. |
| Activity assumptions | General motion classes; automotive plus stationary may coexist at a red light. |
| Device/carry conditions | Apple supported devices; workout/carry-specific accuracy not supplied. |
| Causal or offline processing | Live event inference; suspended history retrieval distinct from live delivery. |
| Original datasets | Not published in API documentation. |
| Ground truth | Not published in API documentation. |
| Original benchmark protocol | Not published in API documentation. |
| Published benchmark results | No source workout F1/latency benchmark supplied. |
| Implementation availability | Platform API available; source scientific classifier unavailable. |
| License | Apple platform SDK terms; no copied model. |
| Existing Aetron implementation | Conditional foreground iOS bridge AetronMotionActivityPlugin → MotionActivityEvidenceService → prospective GNSS-edge eligibility; original values retained in local-only Isar workout metadata. |
| Known differences | Foreground-only app ownership; original platform classifier internal model is opaque. Native stationary only adds contiguous GNSS-edge suppression; legacy stationary/step locks remain separate. Source and app receipt times retained. |
| Selection criteria results | Source platform contract and runtime compatibility PASS at simulated-channel/iOS-build scope; no benchmark superiority gate. Physical delivery/carry/short-stop efficacy unmeasured, not prerequisite for selecting this platform contract. |
| Selection decision | LOCKED_SELECTION conditional platform transport and GNSS-edge cue; WP12 overall PARTIALLY_LOCKED, full stillness/AutoPause and shared no-GNSS nuisance behavior unresolved. |
| Limitations | Only actual supported authorized foreground events are eligible. Unknown/all-false/conflicting flags abstain. GPS gaps/reset/source recovery and edge starts before either receipt abstain. No clinical or workout F1/latency claim; no internal-model reproduction claim. |

## B2-ONE-EURO-AUTHOR-DEFAULTS

| Field | Recorded evidence |
|---|---|
| Algorithm name | One Euro fixed author constructor-default branch |
| Full citation and DOI | Casiez, Roussel, Vogel (2012), CHI, pp.2527–2530, DOI 10.1145/2207676.2208639. |
| Official implementation URL | https://github.com/casiez/OneEuroFilter/blob/3e2b68b692be3465444057698819ac258ddcdc71/python/OneEuroFilter/OneEuroFilter.py |
| Source version or commit | 3e2b68b692be3465444057698819ac258ddcdc71; Python SHA256 cdd79ec70e001a671bd8cc72351c074815e529d33a378d97725c7986404d7d14. |
| Formula and equations | Paper Eqs.1/4/5: lowpass alpha=1/(1+tau/Te), tau=1/(2*pi*cutoff); derivative from prior filtered signal in pinned Python; cutoff=mincutoff+beta*abs(filteredDerivative). |
| Published parameter table | Pinned constructor mincutoff=1Hz, beta=0, dcutoff=1Hz. Required positive frequency bootstrap affects no first identity output; subsequent frequency observed from positive timestamp intervals. No fitting/tuning. |
| Input/output contract | Scalar signal+time to filtered scalar. Aetron comparator uses independent latitude/unwrapped longitude after accepted-GNSS marker hold; output rewrapped. |
| Sampling requirements | Event timestamps determine sampling interval; first value identity. Positive time-origin adapter preserves relative intervals. |
| Sensor requirements | Scalar observations; no raw satellite/IMU input required. |
| Activity assumptions | Original interactive cursor/limb tracking; GNSS transfer evaluated separately. |
| Device/carry conditions | Original screen/input-device context, not a published iPhone workout validation. |
| Causal or offline processing | Causal constant-memory lowpass; beta0 is fixed cutoff, not speed-adaptive benefit. |
| Original datasets | Paper noisy interactive signals and author Figure1 data (archive SHA43477bb977dbf24dc024211b3af60e1e112858295ec22ce52f7d59310be62932). |
| Ground truth | Original controlled true signal; separate Aetron TU Wien RTK development support. |
| Original benchmark protocol | Original 60Hz cursor illustrative comparison; final paper arm beta.007 differs from tested constructor defaults. |
| Published benchmark results | Paper reports lower lag at comparable jitter; no GNSS accuracy result. Defaults are not a reproduction of the tuned original benchmark. |
| Implementation availability | Author Python available; 30 generated numeric observations across three irregular/zero-time vectors reproduced to1e-12. |
| License | BSD3; copyright/conditions/disclaimer retained in comparator. |
| Existing Aetron implementation | Test/helper only; acceptedGnss default unchanged; no dormant runtime enum. |
| Known differences | Aetron marker post-filter, reset/unwrapping adapter and registered component replay explicitly separate from original source benchmark and full Record. |
| Selection criteria results | Source scalar numerical parity PASS; causal timestamp/input/license compatibility PASS. Prior development error/tail trade-offs remain descriptive evidence, not a suitability veto. |
| Selection decision | DIAGNOSTIC_ONLY suitable alternative. Direct admitted platform observation remains the locked WP04 function/selection; no additional smoothing is required. Prior benchmark-only rejection is superseded. |
| Limitations | Running matched position truth absent. Reference bearing>=60deg is a noisy geometry proxy, not semantic turns. No physical onset/short-stop/latency labels; no canonical efficacy claimed. |
