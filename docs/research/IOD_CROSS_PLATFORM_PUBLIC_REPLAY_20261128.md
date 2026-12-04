# Evaluation of Aetron's indoor/outdoor classifiers on public smartphone recordings

## 1. Research questions

This evaluation addresses the environment-recognition component of Aetron's context-aware tracking design (SDD-06). It examines whether frozen CAP-ALSTM candidates improve binary indoor/outdoor detection over the classifiers currently used by the app, whether any improvement transfers to external recordings, and how the current iOS classifier responds when location and barometric pressure are withheld. The observation unit is a labelled sensor epoch. Physical doorway timing and workout-source switching are separate outcomes. [Unified research direction](../plans/UNIFIED_RESEARCH_DIRECTION.md#7-tên-hướng-chốt-khớp-tiêu-đề-thesis-và-trọng-tâm-indooroutdoor)

## 2. Methods

### 2.1 Classifiers and application scope

The app provider constructs `IodCompositeClassifier.liveMobile()`. The light-equipped Android path runs Aetron's four-channel DeepIOD C-Mobile adaptation using light, magnetometer magnitude, linear acceleration magnitude, and the daytime flag. The light-free iOS path uses MagIO-inspired magnetic features, linear acceleration and the daytime flag in an MLP. It can also use available CoreLocation accuracy and barometric change before applying a causal hidden Markov model (HMM). The app computes its own daytime flag from location and time when coordinates are available, with a local-clock fallback. [App provider](../../lib/features/iod/presentation/providers/iod_controller.dart#L65) · [Android and iOS routing](../../lib/features/iod/domain/services/iod_composite_classifier.dart#L198) · [iOS classifier](../../lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart#L202) · [Daytime flag](../../lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart#L315) · [DeepIOD](https://doi.org/10.3390/s24165125) · [MagIO](https://doi.org/10.3390/mi9100534) · [HMM transition detection](https://doi.org/10.3390/s19040786)

The experimental comparator uses frozen Aetron checkpoints based on Bakirtzis et al.'s CAP-ALSTM architecture, followed by causal HMM smoothing. The Android candidate uses the same four CIOD channels as C-Mobile. The iOS candidate uses magnetometer magnitude, linear acceleration magnitude, and the daytime flag. The ADVIO comparison therefore includes a second run of the app with location and pressure withheld to match the candidate's inputs. Both classifiers used the same chronological epochs across paired comparisons, with state reset at each recording boundary and their respective warm-up policies. Training and scaling used CIOD sessions 00–59, validation used sessions 60–71, and evaluation used sessions 72–84. The replay loaded the frozen operating points and used HAR-PMD and ADVIO without dataset-specific fitting. [CAP-ALSTM paper](https://doi.org/10.1109/JIOT.2022.3190555) · [Dart replay](../../test/helpers/iod/public_iod_replay.dart#L226)

The public-data harness calls the Dart classifiers on a macOS host with Flutter 3.47.1 and Dart 3.13.1. In the app, the recording screen displays the workout controller's accepted environment hint in both the map and large-metrics views. Its advisory rules check recording and prediction freshness, and the workout's GPS and step-routing logic remains responsible for choosing the recording source. The results below measure classifier outputs. [Workout hint policy](../../lib/features/workout/presentation/screens/record/workout_environment_controller.dart#L32) · [Recording interface](../../lib/features/workout/presentation/screens/record/record_screen.dart#L1014)

### 2.2 Datasets and preparation

| Dataset | Selected recordings | Label reference | Indoor / outdoor epochs |
|---|---|---|---:|
| Cambridge CIOD | All 13 held-out sessions (zero-based 72–84) | Original binary `IO` column | 118,964 / 82,767 |
| HAR-PMD | 52 Android phone recordings from 13 subjects, covering walking and still conditions | Published indoor/outdoor recording condition | 15,624 / 15,626 |
| ADVIO v3 | Eight iPhone 6s routes, including mall, metro, office, and urban outdoor routes | Route environment in the authors' catalogue | 406 / 1,213 |

**Cambridge CIOD.** The replay uses the published daytime field and the available sensor columns, with light withheld for iOS. CIOD supplies neither location nor barometric pressure to the iOS classifier. The original CSV is bound to the held-out protocol by its SHA-256 checksum. [Cambridge dataset](https://doi.org/10.17863/CAM.82668)

**HAR-PMD.** The analysed subset comprises the complete walking and still recordings available for subjects 1, 2, 9, 11, 19, 20, 22, 28, 32, 39, 45, 54, and 78. The replay used cached one-second averages of measured lux and the magnitudes of magnetic field and gravity-subtracted acceleration. The preparation script checks recording labels and lengths against the extraction manifest and preserves missing light. The light-free profile masks Android light measurements to test the iOS input configuration on the same recordings. [HAR-PMD primary study](https://pmc.ncbi.nlm.nih.gov/articles/PMC12890990/) · [Public HAR-PMD archive](https://doi.org/10.5281/zenodo.7939223) · [Preparation script](../../test/helpers/iod/prepare_public_iod_epochs.py#L82)

**ADVIO.** Routes 07, 12, 15, and 19 are indoor. Routes 20–23 are outdoor. The preparation checks the eight archives against the published MD5 values. It takes one-second means of the uncalibrated magnetic-field magnitude and an estimate of linear acceleration. The authors describe CoreMotion acceleration in g. In the released CSVs, first-second median vector magnitudes range from 9.58 to 9.93 across the selected routes. The replay therefore treats the released values as m/s². Gravity is estimated at each sample with the fixed per-axis filter `g[t] = 0.8*g[t-1] + 0.2*a[t]`, initialized with the first observation. The estimate approximates the app's CoreMotion user-acceleration input. At each epoch end, location accuracy is used when an observation is less than five seconds old. The prepared ADVIO CSV supplies no speed observations. Pressure is converted from kPa to hPa and a causal ten-second change is computed where possible. The replay supplies daytime to the external datasets by default because an absolute time usable by Aetron's solar calculation is unavailable. A second run flips the input flag on the same recordings. [ADVIO paper](https://openaccess.thecvf.com/content_ECCV_2018/papers/Santiago_Cortes_ADVIO_An_Authentic_ECCV_2018_paper.pdf) · [ADVIO archives](https://doi.org/10.5281/zenodo.1476931) · [Author sensor and route documentation](https://github.com/AaltoVision/ADVIO#iphone) · [Gravity-filter example](https://developer.android.com/develop/sensors-and-location/sensors/sensors_motion) · [ADVIO preparation](../../test/helpers/iod/prepare_public_iod_epochs.py#L108)

### 2.3 Measures and uncertainty

Accuracy is the fraction of all labelled epochs classified correctly. Class recall divides correct predictions for one class by the number of epochs labelled with that class. Macro-F1 averages the two class F1 scores with equal weight. An abstention lowers coverage and contributes a miss in accuracy and recall. For the true label it contributes a false negative in class F1. Metrics are pooled over epochs, so longer recordings contribute more observations. [Metric definitions](../../test/helpers/iod/public_iod_replay.dart#L22)

Differences in Macro-F1 are reported in percentage points, calculated from unrounded metrics. The evaluator drew 2,000 paired bootstrap resamples with seed `20261128`, using sessions for CIOD, participants for HAR-PMD, and routes for ADVIO. It omitted draws without both labels when computing binary Macro-F1. ADVIO retained 1,983 draws. Its interval describes sensitivity to the selected routes and provides no estimate of variation across iPhone models. [Bootstrap implementation](../../test/helpers/iod/public_iod_replay.dart#L333)

## 3. Results

### 3.1 Held-out CIOD

| Profile | Classifier | Indoor recall | Outdoor recall | Accuracy | Macro-F1 | Coverage |
|---|---|---:|---:|---:|---:|---:|
| Android | App | 93.29% | 45.27% | 73.59% | 69.57% | 99.94% |
| Android | CAP-ALSTM | 74.72% | 84.68% | 78.81% | 78.65% | 99.93% |
| iOS | App | 89.58% | 61.69% | 78.14% | 76.36% | 99.97% |
| iOS | CAP-ALSTM | 77.83% | 73.69% | 76.13% | 75.56% | 99.93% |

On Android, CAP-ALSTM correctly classified 70,084 of the 82,767 outdoor epochs. C-Mobile correctly classified 37,471. The indoor count fell from 110,985 to 88,895 of 118,964. The resulting Macro-F1 difference was +9.08 percentage points with a 95% paired interval of [−1.37, +18.44]. The iOS difference was −0.79 points [−4.23, +2.31]. Both intervals include zero. The iOS app row uses the live Dart route with the CIOD inputs. The earlier CIOD-only MLP+HMM reference used a different evaluation path. Subtracting the two rounded iOS Macro-F1 values shown in the table gives −0.80 points. [CIOD result JSON](../../tooling/benchmark/results/iod_public_replay/ciod.json) · [Earlier offline reference in the thesis](../thesis_overleaf/chapters/ch4_evaluation.tex#L160)

### 3.2 External HAR-PMD

| Profile, daytime input | Classifier | Indoor recall | Outdoor recall | Accuracy | Macro-F1 | Coverage |
|---|---|---:|---:|---:|---:|---:|
| Android | App | 49.33% | 58.88% | 54.11% | 54.42% | 98.47% |
| Android | CAP-ALSTM | 9.48% | 93.82% | 51.65% | 41.55% | 98.13% |
| iOS sensor profile | App | 42.10% | 54.91% | 48.51% | 48.46% | 99.33% |
| iOS sensor profile | CAP-ALSTM | 5.26% | 90.91% | 48.09% | 36.71% | 98.13% |

The CAP-ALSTM candidates lost Macro-F1 in both measured profiles. The Android difference was −12.87 points [−23.48, −1.83] and the light-free difference was −11.74 points [−17.83, −3.89]. The Android app itself correctly classified only 14 of 7,811 indoor walking epochs. Both candidates correctly classified zero in that subgroup. The aggregate indoor recall therefore gives an incomplete account of performance during movement. [HAR-PMD result JSON](../../tooling/benchmark/results/iod_public_replay/har_pmd.json)

### 3.3 External ADVIO and sensitivity to inputs

| iPhone 6s replay condition | Indoor recall | Outdoor recall | Accuracy | Macro-F1 | Coverage |
|---|---:|---:|---:|---:|---:|
| App with recorded location and pressure, daytime flag | 86.95% | 89.20% | 88.63% | 85.79% | 99.94% |
| App with location and pressure withheld, daytime flag | 63.55% | 6.43% | 20.75% | 19.95% | 98.02% |
| CAP-ALSTM, daytime flag | 0.00% | 96.37% | 72.21% | 42.60% | 94.56% |
| App with recorded location and pressure, night flag | 100.00% | 48.97% | 61.77% | 61.26% | 99.94% |

With location and pressure available and the daytime input, the app correctly classified 353 of 406 indoor epochs and 1,082 of 1,213 outdoor epochs. A recent location observation was available for 1,428 epochs and pressure was available for all 1,619. The joint withholding experiment shows how strongly the result depends on those two inputs in this replay. It leaves their individual contributions unresolved. With matched inputs, the CAP-ALSTM minus app Macro-F1 difference was +22.65 points [−6.73, +39.43], with zero correctly classified indoor epochs for CAP-ALSTM. [ADVIO result JSON](../../tooling/benchmark/results/iod_public_replay/advio.json)

Changing only the daytime input reduced full-input ADVIO app accuracy to 61.77%. On the HAR-PMD night-flag replay, Android Macro-F1 was 57.87% for the app and 56.82% for CAP-ALSTM. The light-free profile scored 50.28% and 48.94%, respectively. Both paired intervals for the night-flag HAR-PMD comparison include zero. The flag changes assess model sensitivity on the same recordings. [ADVIO sensitivity JSON](../../tooling/benchmark/results/iod_public_replay/night_sensitivity/advio.json) · [HAR-PMD sensitivity JSON](../../tooling/benchmark/results/iod_public_replay/night_sensitivity/har_pmd.json)

## 4. Interpretation and limitations

The held-out CIOD result identifies an Android trade-off between indoor and outdoor recall. The HAR-PMD daytime replay shows that the higher outdoor recall does not translate into higher Macro-F1 on those external recordings. The matched-input ADVIO result illustrates a second trade-off, with the candidate increasing outdoor recall and missing every indoor observation. These results support retaining the app classifiers and treating the CAP-ALSTM checkpoints as experimental comparators for this study.

HAR-PMD represents a selected 13-person subset, and its light-free replay inherits Android sensor characteristics. ADVIO covers eight routes from one iPhone model, with approximated linear acceleration, uncalibrated magnetic measurements, and a supplied daytime flag. Its route labels establish indoor/outdoor context but give no physical threshold-crossing timestamps. The reported metrics apply to classification of recorded sensor epochs. Energy, native sensor callback reliability, physical transition latency, and the effect of automatic tracking-source changes on workout distance require dedicated measurements.

## Appendix A. Reproduction and artifact identity

Use Python 3.11 or later and run from the repo root. The HAR-PMD preparation accepts the original `data_publish.zip` or the preprocessed cache with its manifest. The archive path checks the published MD5. The run reported here used the cache. Put ADVIO archives `advio-07.zip`, `advio-12.zip`, `advio-15.zip`, `advio-19.zip`, and `advio-20.zip` through `advio-23.zip` in the source directory. The checkpoint and input files are local research artifacts. The runner records their SHA-256 values in the output JSON.

| File | SHA-256 |
|---|---|
| `Data_Supporting_IOD_DL_MTSC_JIoT.csv` | `46da63af4ee24190f7db0524a1ae3b8d685a11078548c8ece4489b1a751abfe1` |
| `cap_alstm_4ch_mobile_w12_wbce.json` | `02a9a1b0f012634a4de828f62a57c63df043874c49ec23a1a7270676be84c3d8` |
| `cap_alstm_3ch_ios_lightfree_w12_wbce.json` | `39d9f0c67ef48e8fbb270426ba4eaede1b40e72999e5b0dce37009d720622c91` |

```sh
python3 test/helpers/iod/prepare_public_iod_epochs.py har_pmd \
  tooling/data/har_pmd tooling/data/har_pmd/public_iod_epochs.csv
python3 test/helpers/iod/prepare_public_iod_epochs.py advio \
  tooling/data/advio tooling/data/advio/public_iod_epochs.csv

AETRON_CIOD_CSV=tooling/data/ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv \
AETRON_HAR_PMD_EPOCHS=tooling/data/har_pmd/public_iod_epochs.csv \
AETRON_ADVIO_EPOCHS=tooling/data/advio/public_iod_epochs.csv \
flutter test --no-pub test/iod_cross_platform_public_benchmark_test.dart --reporter expanded
```

The benchmark reads the checkpoints from `assets/models/iod` or `AETRON_IOD_WEIGHTS_DIR`. To repeat the night-flag sensitivity run, prepare the two external epoch CSVs with `--daytime 0` and pass them to the same test with a separate `AETRON_IOD_REPORT_DIR`. The default output directory is `tooling/benchmark/results/iod_public_replay`. The JSON files contain class counts, precision, recall, accuracy, coverage, confusion matrices, results by scenario, and paired intervals. [Benchmark entry point](../../test/iod_cross_platform_public_benchmark_test.dart)
