# Integrated Running Core Engine benchmark

Running has two independent replay cohorts. The Sussex–Huawei Locomotion and Transportation Dataset (SHL) supplies running, walking, stationary and selected environment labels. OxIOD contributes seven IMU-only runs with a Vicon trajectory and no synchronized phone-position input for Aetron. The original Magsi–Díez outdoor recordings remain available by request to the authors. Running position, distance, speed, step and cadence accuracy remain **—**. [SHL protocol](INTEGRATED_RUNNING_SHL_PROTOCOL_20261203.md) · [OxIOD protocol](INTEGRATED_RUNNING_CYCLING_PROTOCOL_20261203.md) · [OxIOD coverage](integrated_running_coverage_20261203.json)

## SHL dataset and eligibility

The official HTTP portal provides Preview v1, covering three participants and four placements on nine recording days, and Complete User 1 Hips v2, covering 88 recording sessions across 74 calendar days for one participant and phone placement. The dataset paper reports the larger research collection. The publisher releases contain a subset of those recordings. This study audited the published ZIP directories, recording metadata and primary label tracks, and verified three overlapping Hips files by label hash and sensor size/CRC. The frozen selector retains 54 recording/placement jobs comprising 88 windows. Several placements depict the same walk or run and share activity labels. [Publisher portal and terms](http://www.shl-dataset.org/download/) · [Dataset paper](https://doi.org/10.1109/ACCESS.2018.2858933) · [Reproducible benchmark paper](https://doi.org/10.1109/ACCESS.2019.2890793) · [SHL coverage matrix](integrated_running_shl_coverage_20261203.json)

The archive provides the 100 Hz resampled motion grid and irregular phone location fixes with horizontal accuracy. It provides no native pedometer count or cadence, native speed/course quality, or independent path or distance reference. Android-only optical and satellite-status files appear in the source inventory. They are outside the pinned light-free iOS acquisition contract used by the host. Record receives the synchronized sensor observations, while timestamped annotation tracks are held back for scoring. Fine Still/Walk labels give inside/outside truth. The Run class has no environment label. Participants manually annotated activities, with time-lapse review at 30-second camera intervals. [Source file format](https://web.archive.org/web/20241212152116/http://www.shl-dataset.org/wp-content/uploads/2017/11/doc_dataset.pdf) · [Dataset paper §III](https://doi.org/10.1109/ACCESS.2018.2858933)

The published SHL methods perform multi-class transportation recognition on their published splits. The Aetron outputs here are GPS stationary evidence, terminal motion support and binary indoor/outdoor prediction. The classes, eligible epochs and output meanings differ. There is no matched published comparator for these tasks. Tracked Aetron sources previously documented access limitations, with no prior SHL Record scoring located. Protected G06/Z3 remains open. [Published benchmark protocols](https://doi.org/10.1109/ACCESS.2019.2890793) · [Prior exposure audit](INDEPENDENT_DATASET_ELIGIBILITY_20261201.md)

## SHL integrated results

Both pinned Record lifecycles and workers completed **88/88** episodes. Input extraction covered 8,988,348 motion-grid rows. Each arm received the finite readings from the supported motion channels and 88,485 valid phone location fixes. All windows had both raw acceleration and phone location. The grid has 10 ms spacing within the windows, and the median of per-window location intervals was 1.003 s. Nineteen windows had a location gap longer than two seconds. The complete replay inputs and primary annotation manifest are stored separately in the ignored `tooling/data/shl_2018` directory. The official ZIP indexes and primary label members covered both public releases. HTTP byte-range acquisition covered all 88 replay windows. The whole ZIP parts, which also hold media and non-Running recordings, remain partial and lack complete-file checksums. The machine output records matched input SHA-256 and result receipts per batch. [Coverage matrix](integrated_running_shl_coverage_20261203.json) · [Per-window CSV](integrated_running_shl_sessions_20261203.csv) · [Aggregate and strata](integrated_running_shl_summary_20261203.json)

| Output and positive reference | Arm | Eligible seconds | Precision | Recall | F1 | Coverage |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Live GPS stationary flag · Still | PRE | 80,994 | 0.29% | 76.80% | 0.59% | 99.57% |
| Live GPS stationary flag · Still | POST | 80,994 | 9.50% | 90.61% | 17.20% | 99.10% |
| Terminal motion support · moving | PRE | 80,941 | — | — | — | — |
| Terminal motion support · moving | POST | 80,941 | 99.92% | 98.85% | 99.38% | 98.71% |
| IOD · indoors | PRE | 2,195 | — | — | — | — |
| IOD · indoors | POST | 2,195 | — | 0.00% | 0.00% | 100% |

On the **80,220** shared GPS stationary decisions, false stationary seconds decreased from **46,927 to 1,533** and F1 rose from **0.59% to 16.22%**. POST still has low precision, and full-support GPS decision coverage fell by **0.47 percentage points**. The terminal motion support score is dominated by moving labels. Among 176 Still midpoints, POST reported moving at 62 and unknown at 114. The terminal coverage contract established no stationary intervals at the scored midpoints in this input set.

All **2,195** independently labelled IOD seconds were classified outdoors. That captured the **2,026** outdoor seconds and missed all **169** indoor seconds. None of the published Run labels establishes the environment. Both arms held GPS as the measurement lane across all scored and unscored 1 Hz samples after warm-up. POST IOD recorded magnetometer, accelerometer and pressure availability on 88,960/88,961 samples. Android light and GNSS-status channels were unavailable in the host configuration. Both runtimes emitted zero Auto-Pause entries. Exercise Auto-Pause precision, recall and F1 remain **—**. The archive contains no independently timed exercise stop/resume truth, and zero boundaries met the frozen 10-second pre-context and 30-second post-context requirement for the authored-boundary proxy. Transition latency remains **—**.

PRE produced 212,378 estimated saved steps across 88 terminal records without a step sensor stream. POST saved zero metric steps and retained 214,674 Xu detections in 111,633 observation-only intervals. Independent step and cadence accuracy remain **—**. Client and worker agreed on steps, duration and moving time in all 88 cases per arm. Distance agreement within 1 mm improved from **1/88 to 88/88**. POST preserved the client-owned distance in all worker cases. This measures custody. The archive has no independent distance or trajectory reference. POST verified all 88 saves through native host Isar. PRE's Isar failed with `IllegalArg: Collection id is invalid`, so its metrics come from the captured terminal save boundary. [Historical finalizer](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/workout/presentation/screens/record/workout_session_finalizer.dart) · [Running source authority](POST_IMPLEMENTATION_VALIDATION_20261203.md)

The SHL and OxIOD evidence stays paired within each dataset. OxIOD establishes the IMU-only lifecycle behavior, while SHL adds phone-location support and independent activity/context labels. Neither dataset scores GPS-loss distance, pace, step count or cadence. Regression verification used Flutter 3.47.1 / Dart 3.13.1, Deno 2.9.7 and Python 3.15.0 on the host. Flutter analyze passed. Flutter regression passed 1,001 tests with six skips and the external-data tag excluded. Deno passed 148. Python benchmark tests passed 11. [Reproduction commands](../../tooling/verification/integrated_benchmark/README.md#running-with-shl)

## Source availability and published comparator

| Source | Evidence and eligibility |
| --- | --- |
| Magsi and Díez 2026 | 40 trials across 10 subjects and four gait modes. Two laps of a roughly 100 m rectangular course in Bilbao. Smartphone GNSS and IMU recorded by GetsensorsData, with a co-located u-blox ANN-MB-00-00 / ZED-F9P trajectory and an offline common-time interpolation. The paper gives data access by reasonable request to the corresponding author. No original Running or Jogging input bytes, per-epoch KF/FGO results, data license or checksum were available in the verified public sources. The article's CC BY license covers the article. |
| Chen et al., OxIOD 2.0 | Downloaded all 28 Running `raw` and `syn` IMU/Vicon CSV members and the archive README. Original ZIP directory CRC and size were verified per member and SHA-256 recorded. Public research availability is documented, and the dataset redistribution terms were unverified. Keep underlying data in ignored local storage. Raw phone IMU supplies gyro, gravity, user acceleration and magnetometer on the recorded time axis. Vicon supplies independent local positions. Synchronized CSV timestamps collapse to one literal value per run. The archive README distinguishes unsynchronized raw clocks from synchronized data with imprecise timestamps. |
| Other Running evidence | Czerwiński et al. (2026) evaluate three sparse smartphone GPX streams against an averaged Garmin proxy. The downloaded public supplement contains only an analysis PDF. The 400 m RTK sprint paper gives independent reference equipment and GoPro footfalls with no corresponding Aetron-ready phone stream located. RBDS offers force/treadmill reference, lacks paired phone sensors and was used in Aetron step-length model fitting. FitRec has recorded GPS but lacks paired independent position/distance and native horizontal-accuracy inputs needed for this benchmark. |

[Magsi–Díez paper](https://doi.org/10.3390/s26020431) · [OxIOD author project](http://deepio.cs.ox.ac.uk/) · [OxIOD paper](https://arxiv.org/abs/1809.07491) · [OxIOD archive](https://drive.google.com/file/d/1UCHY3ENCybcBNyiC2wx1gQEWSLqzJag0/view) · [Archive member receipt](integrated_running_archive_members_20261203.json) · [Czerwiński et al.](https://doi.org/10.3390/app16188972) · [400 m sprint](https://doi.org/10.3390/s25041073) · [RBDS](https://doi.org/10.6084/m9.figshare.4543435.v5) · [FitRec](https://cseweb.ucsd.edu/~jmcauley/datasets/fitrec.html)

| External result from Magsi–Díez | KF mean HPE | FGO mean HPE | SWFGO mean HPE, 1 / 10 / 30 poses |
| --- | ---: | ---: | ---: |
| Running | 9.77 m | 9.34 m | 9.57 / 9.44 / 9.40 m |
| Jogging | 7.43 m | 6.01 m | 7.24 / 6.12 / 6.06 m |

Mean HPE is the mean magnitude of horizontal position error. Table 4 rounds the Jogging batch result to 6.02 m while Table 3 prints 6.01 m. Table 3 also reports Running P90 of 14.84 m for KF and 15.56 m for FGO, a degradation despite the lower mean. The Aetron position-RMSE row is unavailable. There is no matched difference to these published methods. [Tables 3–4](https://www.mdpi.com/1424-8220/26/2/431#sec4-sensors-26-00431)

## OxIOD paired runtime replay

[Coverage matrix](integrated_running_coverage_20261203.json) · [Session CSV](integrated_running_sessions_20261203.csv) · [Aggregate JSON](integrated_running_summary_20261203.json)

Both arms received the same **374,047** timestamped IMU sample rows (plus their recorded magnetic vectors). The archived synchronized Vicon XY paths sum to 4,355.41 m, consistent with the paper's approximately 4.356 km across seven Running sequences. This distance describes the Vicon recording support. Aetron received no Vicon points, step labels or reconstructed GNSS. PRE and POST were exactly `52b774a877fb0898836e82a51ec6a774a5af9246` and `e595ff1e5e73261fb936e01d85b53a6487e49dea`, as in Walking. POST processed the raw IMU through its Running adapter with its native OS metric authority unchanged.

| Runtime observation | PRE | POST |
| --- | ---: | ---: |
| Record terminal results | 7/7 | 7/7 |
| Native host Isar readback | 0/7, historical schema error | 7/7 |
| Worker canonical results | 7/7 | 7/7 |
| Sessions with available distance/step measurement source | 0/7 | 0/7 |
| Client and worker zero-distance placeholders | 7/7 | 7/7 |
| Client and worker zero metric-step records | 7/7 | 7/7 |
| POST observation-only Xu steps / raw intervals | — | 9,286 / 4,705 |
| Client / worker moving-time equality | 0/7 | 7/7 |

PRE ended with zero moving seconds in each client session and the historical worker attributed the duration as moving time on all seven. POST kept the unknown motion in its measurements, with the worker returning the same stored moving scalar. The POST worker reported `unsupported_client_contract` in all seven cases. No step, cadence or distance accuracy is inferred from the zero placeholders or from Xu telemetry. Sensor replay with no observed GNSS does not establish recovery after a measured loss. Independently labeled stop/resume, calibrated energy, native platform behavior and outdoor GPS accuracy are —. The current archived evidence leaves P8 device and protected G06/Z3 open. [Runner](../../tooling/verification/integrated_benchmark/README.md) · [Source audit](integrated_running_cycling_sources_20261203.json)
