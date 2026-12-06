# Scientific Reference Performance Matrix

Thesis: **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**.
Original-publication review: 6 December 2026, independent `reference_review`.
All public replay data is historically exposed. Results below are the preserved
Development Baseline; refined results belong to the final quality-aware report.

| Component | Reference publication | Published metric/result | Aetron metric/result | Comparability | Interpretation |
|---|---|---|---|---|---|
| Walking GPS | [Caramaschi 2024, Table 2](https://www.mdpi.com/1424-8220/24/8/2632) | Kalman 1D MAPE 4.06% conventional (77), 13.03% unconventional (92), 8.94% all (169); Oxford MAE 33.60 m (107) | Caramaschi release: 198/203 scored views, MAPE 20.8416%, MAE 87.1967 m. Equal-dataset Walking MAPE 11.5311% is a different aggregate | PARTIALLY_COMPARABLE | Same distance endpoint/family; membership, sampling and admission differ. Published values are context, not acceptance thresholds |
| Running GPS | [Biernacki 2023, Tables 1–2](https://www.mdpi.com/1424-8220/23/5/2678) | Phone distance error on 5/10/20 km: 0.63/1.03/1.70% before, 0.29/0.41/0.49% after correction. Interval speed errors 1.11/1.03/0.87% before, 0.67/0.51/0.33% after | Independent Running speed/distance NOT_SUPPORTED | CONTEXT_ONLY | Aetron has explicit Butterworth coefficients; original numeric coefficient equivalence is unsupported |
| Cycling GPS | [Lißner & Huber 2021, §4](https://link.springer.com/article/10.1186/s12544-020-00462-2) | 82% tracks correctly segmented; 87.8% Cycling-mode recognition | TU Wien distance MAPE 12.4983%, MAE 20.1095 m; 14 correlated views, 4 rides | CONTEXT_ONLY | Segmentation/recognition percentages are not distance accuracy |
| Native step count | [Android](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER), [Apple](https://developer.apple.com/documentation/coremotion/cmpedometer) | API measurement/availability contracts; no universal accuracy target | Oxford co-logged hardware/reference-device MAPE 0.9702%; 6/12 views, 1 supported participant | CONTEXT_ONLY | Does not validate actual Android SensorEvent or iOS native acquisition accuracy |
| Walking fallback | [Pratama 2012, Eq. 3/Table 1](https://widyawan.staff.ugm.ac.id/files/2011/07/azka_sminar_ITB.pdf) | Static height method 0.415H/0.413H; displacement mean error 2.5815 m, SD 1.5859 m | Independent fallback metres NOT_SUPPORTED | CONTEXT_ONLY | 1.3913 m belongs to Scarlet; 2.925% step error belongs to the custom detector, neither to Aetron's selected native/height combination |
| Running fallback | [Renaudin 2012, Eq. 8/Table 2](https://www.mdpi.com/1424-8220/12/7/8507), [Fukuchi 2017](https://doi.org/10.7717/peerj.3298) | Walking height/frequency form; mean traveled-distance error 5.7% universal / 4.2% personalized | Existing Aetron RBDS LOSO development MAPE 15.2855% step length; native-phone fallback metres NOT_SUPPORTED | CONTEXT_ONLY | Published form, published Walking coefficients and Aetron-fitted Running coefficients are distinct |
| Environment | [IODetector §4.2.2](https://www.cs.cityu.edu.hk/~zhenjili/2012-SenSys-IODetector.pdf), [SUNS §4.2/Fig. 9](https://www.mdpi.com/2072-4292/14/20/5263) | IODetector stateless overall accuracy about 82%, aggregate precision/recall >88%; SUNS about 90% Indoor, 92% Outdoor, 81% semi-indoor | Dataset-balanced Macro F1 0.336930, Uncertain 70.2679%; conditional/coverage pairs in quality-aware report | CONTEXT_ONLY | Different sensors, labels, aggregation and abstention; not equivalent numerical endpoints |
| Source switching / exclusive ledger / canonical metrics | Aetron integration design | No corresponding published system-wide accuracy score | Automated source/ownership/canonical checks; physical switching latency and mixed-route accuracy NOT_SUPPORTED publicly, NOT_TESTED physically | NOT_SUPPORTED | Verify software separately; do not manufacture a paper comparison |

## Scope, preprocessing and reference alignment

Caramaschi studies smartphone outdoor walking-distance estimation. Its
coordinate Kalman uses position/velocity, reported uncertainty and 1 Hz
processing following quality/movement rejection. Wheel measurements provide
distance references. The evaluated cohort is Oxford 107 + Malmö 62 recordings
from 14 people. The actual local Dryad v6 archive has UK 106 + SE 97 recordings
from 19 people, checksum `6b99cfd72b4917ac38464186d6b0ce1ad11a6c9da2709602993d2f5d2bbcee63`.
Release curvature labels 0/1/2 do not establish conventional/unconventional
membership. The [release methods](https://datadryad.org/dataset/doi:10.5061/dryad.n2z34tn5q)
also describe shared wheel references for simultaneous walks. No exact paper
cohort roster was established in the release or inspected
[author repository](https://github.com/SaraCaramaschi/walking_dataset_for_6MWT/tree/e8488599efe2b28eb907943ef786ce271c05cef9).
Consequently no matched-cohort numerical claim is made. Aetron retains causal
current observations, actual elapsed time, explicit initialization and no future
resampling; a paper score cannot authorize unobserved distance.

Biernacki studies runner speed correction using GNSS speed plus information
available to the original correction system. Reported track/interval references
support the original author's experiments, not GPS-derived pseudo-truth. Aetron
uses two second-order Butterworth stages, 0.1 Hz cutoff and a 3 km/h change reset
adapted to observed speed. Missing independent speed/distance in the current
Running sources prevents an Aetron error comparison or new accuracy fitting.

Lißner & Huber process bicycle traces through cleaning, smoothing, segmentation
and mode recognition. Aetron retains the causal speed/quality subset and fitness
distance accumulation. The original §3.3 accuracy sentence says “below 50 m”
while describing error greater than 50 m; Aetron's rejection above 50 m is an
interpreted engineering adaptation, not asserted exact reproduction. Offline
Gaussian smoothing and classification endpoints are not inherited performance.

Pedometer references depend on acquisition, cadence, height and reference scope.
The existing Running fit uses 84 treadmill trials/28 people with belt-speed and
force-cadence evidence; shared cadence and population imbalance limit transfer.
Native hardware counts, reference-device counts, manual footfalls, model step
length and independently measured fallback metres remain separate endpoints.
No mandatory personal calibration is introduced.

IODetector/SUNS corroborate multiple cues, including light, cellular/magnetic and
GNSS information. Aetron's actual inputs lack some of those features and its
Uncertain state differs from semi-indoor physical truth. Magnetic magnitude is
not temporal variance. Published classification and transition results therefore
remain context until features, classes, units and references are matched.

No DIRECTLY_COMPARABLE paper-performance cell is currently supported. This is a
positive statement about comparison scope, not an assertion that the components
meet application performance needs. Physical wheel/step/boundary assessment is
still the primary practical evaluation.
