# Integrated Running Core Engine benchmark

Both pinned runtimes completed all **seven** real OxIOD Running replays. OxIOD supplies phone IMU and independent Vicon tracks. It contains neither solved phone GNSS nor native pedometer observations in the Running release. The original Magsi–Díez outdoor inputs remain unavailable without obtaining them from the authors. The completed replay measures behavior and custody under missing metric inputs. Running position, distance and speed accuracy remain **—**. [Frozen protocol](INTEGRATED_RUNNING_CYCLING_PROTOCOL_20261203.md) · [Coverage matrix](integrated_running_coverage_20261203.json) · [Session CSV](integrated_running_sessions_20261203.csv) · [Aggregate JSON](integrated_running_summary_20261203.json)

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
